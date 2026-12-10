#!/usr/bin/env bash
#
# Runs bin/scratchpad with a stub wm-msg (in a fake HOME) on fake trees
# (sway's and i3's shapes) and checks the commands it sends: toggle shows
# the last shown window (else the first) and enters the mode "scratchpad",
# or hides the shown one and leaves it; next/prev swap the shown window
# for the next one by id; the dropdown terminal is never one of them.
# watch leaves the mode when the focus goes to another window or
# workspace, and ends with the mode. The i3 and sway configs' mode takes
# the shown window out of the scratchpad with $mod+Shift+space.
#
# Usage: test/scratchpad/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT="$HERE/../../bin/scratchpad"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly FAKE_HOME="$TMP/home" CALLS="$TMP/calls" TREE="$TMP/tree" EVENTS="$TMP/events" RUN="$TMP/run"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then
        ok "$name"
    else
        fail "$name: want '$want', got '$got'"
    fi
}

# wm-msg answers get_tree with TREE, subscribe with EVENTS, and records
# commands.
write_stubs() {
    mkdir -p "$FAKE_HOME/bin" "$RUN"
    cat > "$FAKE_HOME/bin/wm-msg" <<EOF
#!/bin/sh
case "\$1 \$2" in
    "-t get_tree") cat "$TREE"; exit 0 ;;
    "-t subscribe") cat "$EVENTS"; exit 0 ;;
esac
printf 'wm-msg' >> "$CALLS"
for a in "\$@"; do printf ' <%s>' "\$a" >> "$CALLS"; done
echo >> "$CALLS"
EOF
    chmod +x "$FAKE_HOME/bin/wm-msg"
}

# WS: the focused workspace's floating nodes, SCRATCH the hidden ones,
# OTHER another workspace's; FOCUSED: whether the workspace itself has the
# focus.
tree() {
    printf '{"type":"root","nodes":[{"type":"output","name":"__i3","nodes":[{"type":"workspace","name":"__i3_scratch","id":1,"nodes":[],"floating_nodes":[%s]}]},{"type":"output","name":"eDP-1","nodes":[{"type":"workspace","name":"1","id":2,"focused":%s,"nodes":[],"floating_nodes":[%s]},{"type":"workspace","name":"2","id":3,"nodes":[],"floating_nodes":[%s]}]}]}\n' \
        "$2" "$4" "$1" "$3" > "$TREE"
}
# sway: the floating_con is the window. i3: a floating_con around it.
sw() { printf '{"type":"floating_con","id":%s,"app_id":"%s","scratchpad_state":"fresh","focused":%s,"nodes":[],"floating_nodes":[]}' "$1" "$2" "${3:-false}"; }
xw() { printf '{"type":"floating_con","id":%s,"scratchpad_state":"changed","focused":false,"nodes":[{"type":"con","id":%s,"window_properties":{"class":"%s"},"scratchpad_state":"none","focused":%s,"nodes":[],"floating_nodes":[]}],"floating_nodes":[]}' "$1" "$(($1 + 1))" "$2" "${3:-false}"; }

# Runs scratchpad ARGS in sway (sway) or X (x); prints its exit status and
# output. The watcher that toggle starts is replaced by a recorder.
run() {
    local session="$1" rc=0 out
    shift
    : > "$CALLS"
    local -a env=(HOME="$FAKE_HOME" XDG_RUNTIME_DIR="$RUN" SCRATCHPAD_WATCH="echo watch >> $CALLS")
    if [[ "$session" == sway ]]; then
        env+=(SWAYSOCK=/run/sway.sock WAYLAND_DISPLAY=wayland-1 DISPLAY=:1)
    else
        env+=(DISPLAY=:0)
    fi
    out="$(env -u SWAYSOCK -u WAYLAND_DISPLAY -u DISPLAY "${env[@]}" "$SCRIPT" "$@" 2>&1)" || rc=$?
    echo "$rc${out:+ $out}"
}

calls() { cat "$CALLS"; }

readonly LEAVE='<mode default>'

toggle_tests() {
    rm -f "$RUN"/scratchpad-*
    tree "" "$(sw 10 dropdown),$(sw 30 foot),$(sw 20 bar)" "" true
    expect "toggle: exit 0, quiet" "0" "$(run sway toggle)"
    expect "toggle: the first by id, not the dropdown; enters the mode, starts the watcher" \
        "wm-msg <-q> <[con_id=20] scratchpad show; mode \"scratchpad\">
watch" "$(calls)"

    tree "$(sw 20 bar true)" "$(sw 30 foot)" "" false
    run sway toggle > /dev/null
    expect "toggle: the shown one hidden, mode left" "wm-msg <-q> <[con_id=20] move scratchpad; mode default>" "$(calls)"

    tree "$(sw 30 foot true)" "$(sw 20 bar)" "" false
    run sway next > /dev/null
    expect "next: shows the next, then hides the shown (focus stays on a scratchpad window)" \
        "wm-msg <-q> <[con_id=20] scratchpad show; [con_id=30] move scratchpad>" "$(calls)"

    tree "" "$(sw 30 foot),$(sw 20 bar)" "" true
    run sway toggle > /dev/null
    expect "toggle: the last shown one again" "wm-msg <-q> <[con_id=20] scratchpad show; mode \"scratchpad\">
watch" "$(calls)"

    tree "$(sw 20 bar true)" "$(sw 30 foot),$(sw 40 baz),$(sw 10 dropdown)" "" false
    run sway prev > /dev/null
    expect "prev: wraps to the last id, skipping the dropdown" \
        "wm-msg <-q> <[con_id=40] scratchpad show; [con_id=20] move scratchpad>" "$(calls)"

    tree "$(sw 20 bar true)" "$(sw 10 dropdown)" "" false
    run sway next > /dev/null
    expect "next: one window only: nothing" "" "$(calls)"

    rm -f "$RUN"/scratchpad-*
    tree "" "$(sw 30 foot)" "$(sw 40 baz)" true
    run sway toggle > /dev/null
    expect "toggle: none here: the first, also from another workspace" \
        "wm-msg <-q> <[con_id=30] scratchpad show; mode \"scratchpad\">
watch" "$(calls)"

    tree "" "$(sw 10 dropdown)" "" true
    run sway toggle > /dev/null
    expect "toggle: only the dropdown: nothing" "" "$(calls)"

    tree "$(sw 10 dropdown true)" "$(sw 30 foot)" "" false
    run sway toggle > /dev/null
    expect "toggle: a shown dropdown is not hidden" "wm-msg <-q> <[con_id=30] scratchpad show; mode \"scratchpad\">
watch" "$(calls)"

    tree "" "$(xw 10 dropdown),$(xw 20 URxvt)" "" true
    run x toggle > /dev/null
    expect "X toggle: the window's con, not the dropdown" "wm-msg <-q> <[con_id=21] scratchpad show; mode \"scratchpad\">
watch" "$(calls)"

    tree "$(xw 20 URxvt true)" "$(xw 30 XTerm)" "" false
    run x next > /dev/null
    expect "X next" "wm-msg <-q> <[con_id=31] scratchpad show; [con_id=21] move scratchpad>" "$(calls)"
}

# watch reads EVENTS (one JSON per line; swaymsg pretty-prints, jq reads
# both) and records what it sends.
watch_tests() {
    local mode='{"change":"scratchpad","pango_markup":false}'
    local sp_focus click ws default
    sp_focus="{\"change\":\"focus\",\"container\":$(sw 30 foot true)}"
    click='{"change":"focus","container":{"type":"con","id":5,"app_id":"Alacritty","scratchpad_state":"none","focused":true,"nodes":[]}}'
    ws='{"change":"focus","current":{"type":"workspace","name":"2"}}'
    default='{"change":"default","pango_markup":false}'

    printf '%s\n' "$mode" "$sp_focus" "$click" "$sp_focus" > "$EVENTS"
    : > "$CALLS"
    expect "watch: exit 0" "0" "$(run sway watch)"
    expect "watch: another window focused: mode left" "wm-msg <-q> $LEAVE" "$(calls)"

    printf '%s\n' "$sp_focus" "$ws" > "$EVENTS"
    run sway watch > /dev/null
    expect "watch: another workspace: mode left" "wm-msg <-q> $LEAVE" "$(calls)"

    printf '%s\n' "$sp_focus" "$default" "$click" > "$EVENTS"
    run sway watch > /dev/null
    expect "watch: ends with the mode" "" "$(calls)"

    printf '%s\n' "{\"change\":\"focus\",\"container\":$(sw 10 dropdown true)}" > "$EVENTS"
    run sway watch > /dev/null
    expect "watch: the dropdown is another window" "wm-msg <-q> $LEAVE" "$(calls)"

    printf '%s\n' "{\"change\":\"title\",\"container\":$(sw 30 foot true | sed 's/"fresh"/"none"/')}" > "$EVENTS"
    run sway watch > /dev/null
    expect "watch: other window events ignored" "" "$(calls)"
}

# floating toggle tiles the shown window, which takes it out of the
# scratchpad (i3 and sway); the mode ends with it.
config_tests() {
    # shellcheck disable=SC2016 # the config line as written
    local config body want='bindsym $mod+Shift+space floating toggle; mode default'
    for config in .config/i3/config .config/sway/config; do
        # Captured first: grep -q ends a pipe early (SIGPIPE under pipefail).
        body="$(sed -n '/^mode "scratchpad" {/,/^}/p' "$HERE/../../$config")"
        if grep -qxF "    $want" <<< "$body"; then
            ok "$config: \$mod+Shift+space takes the window out (scratchpad mode)"
        else
            fail "$config: scratchpad mode has no '$want'"
        fi
    done
}

main() {
    config_tests
    write_stubs
    toggle_tests
    watch_tests
    exit "$FAILED"
}

main "$@"
