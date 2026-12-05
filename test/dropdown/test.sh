#!/usr/bin/env bash
#
# Runs bin/dropdown with stubs for wm-msg (in a fake HOME) and alacritty
# and checks what it does: without a dropdown window it starts one, a
# focused one goes to the scratchpad, any other (hidden, or shown on
# another workspace) comes to this workspace at the top of the output.
# sway matches the app_id, i3 the X class. --scratchpad ($mod+k) is
# scratchpad show without the dropdown.
#
# Usage: test/dropdown/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT="$HERE/../../bin/dropdown"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" FAKE_HOME="$TMP/home" CALLS="$TMP/calls" TREE="$TMP/tree"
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

# wm-msg answers get_tree with TREE and records commands; alacritty
# records its arguments.
write_stubs() {
    mkdir -p "$STUBS" "$FAKE_HOME/bin"
    cat > "$FAKE_HOME/bin/wm-msg" <<EOF
#!/bin/sh
if [ "\$1" = "-t" ] && [ "\$2" = "get_tree" ]; then
    cat "$TREE"
    exit 0
fi
printf 'wm-msg' >> "$CALLS"
for a in "\$@"; do printf ' <%s>' "\$a" >> "$CALLS"; done
echo >> "$CALLS"
EOF
    cat > "$STUBS/alacritty" <<EOF
#!/bin/sh
echo "alacritty \$*" >> "$CALLS"
EOF
    chmod +x "$STUBS"/* "$FAKE_HOME/bin/wm-msg"
}

# A tree (sway 1.12's shape, trimmed): an output with a workspace holding
# a terminal, and the scratchpad workspace. WINDOW is a JSON node or "".
tree() {
    local window="$1" in_scratch="$2"
    local term='{"type":"con","app_id":"Alacritty","focused":false,"nodes":[],"floating_nodes":[]}'
    local ws_nodes="$term" scratch_nodes=""
    if [[ -n "$window" ]]; then
        if [[ "$in_scratch" == 1 ]]; then scratch_nodes="$window"; else ws_nodes="$term,$window"; fi
    fi
    printf '{"type":"root","nodes":[{"type":"output","name":"__i3","nodes":[{"type":"workspace","name":"__i3_scratch","nodes":[],"floating_nodes":[%s]}]},{"type":"output","name":"eDP-1","nodes":[{"type":"workspace","name":"1","nodes":[%s],"floating_nodes":[]}]}]}\n' \
        "$scratch_nodes" "$ws_nodes" > "$TREE"
}

# Runs dropdown in sway (sway) or X (x) with ARGS; prints its exit status
# and output.
run() {
    local session="$1" rc=0 out
    shift
    : > "$CALLS"
    local -a env=(HOME="$FAKE_HOME" PATH="$STUBS:$PATH")
    if [[ "$session" == sway ]]; then
        env+=(SWAYSOCK=/run/sway.sock DISPLAY=:1)
    else
        env+=(DISPLAY=:0)
    fi
    out="$(env -u SWAYSOCK -u DISPLAY "${env[@]}" "$SCRIPT" "$@" 2>&1)" || rc=$?
    # The terminal starts detached: give it a moment to record its call.
    local _try
    for _try in 1 2 3 4 5 6 7 8 9 10; do
        [[ -s "$CALLS" ]] && break
        sleep 0.1
    done
    echo "$rc${out:+ $out}"
}

calls() { cat "$CALLS"; }

# --scratchpad. Windows: sway's floating_con (the window itself) and i3's
# (a floating_con around the window's con). WS holds the focused
# workspace's nodes, SCRATCH the hidden ones, OTHER another workspace's.
sp_tree() {
    printf '{"type":"root","nodes":[{"type":"output","name":"__i3","nodes":[{"type":"workspace","name":"__i3_scratch","id":1,"nodes":[],"floating_nodes":[%s]}]},{"type":"output","name":"eDP-1","nodes":[{"type":"workspace","name":"1","id":2,"focused":%s,"nodes":[],"floating_nodes":[%s]},{"type":"workspace","name":"2","id":3,"nodes":[],"floating_nodes":[%s]}]}]}\n' \
        "$2" "$4" "$1" "$3" > "$TREE"
}
sway_sp() { printf '{"type":"floating_con","id":%s,"app_id":"%s","scratchpad_state":"fresh","focused":%s,"nodes":[],"floating_nodes":[]}' "$1" "$2" "$3"; }
x_sp() { printf '{"type":"floating_con","id":%s,"scratchpad_state":"changed","focused":false,"nodes":[{"type":"con","id":%s,"window_properties":{"class":"%s"},"scratchpad_state":"none","focused":%s,"nodes":[],"floating_nodes":[]}],"floating_nodes":[]}' "$1" "$(($1 + 1))" "$2" "$3"; }

scratchpad_tests() {
    # The dropdown first in the scratchpad: plain scratchpad show took it.
    sp_tree "" "$(sway_sp 10 dropdown false),$(sway_sp 20 foot false)" "" false
    expect "scratchpad: exit 0, quiet" "0" "$(run sway --scratchpad)"
    expect "scratchpad: skips the dropdown" 'wm-msg <-q> <[con_id=20] scratchpad show>' "$(calls)"

    sp_tree "" "$(sway_sp 10 dropdown false)" "" true
    run sway --scratchpad > /dev/null
    expect "scratchpad: only the dropdown: nothing" "" "$(calls)"

    sp_tree "$(sway_sp 20 foot true)" "$(sway_sp 30 bar false)" "" false
    run sway --scratchpad > /dev/null
    expect "scratchpad: focused one hidden" 'wm-msg <-q> <[con_id=20] move scratchpad>' "$(calls)"

    sp_tree "$(sway_sp 20 foot false)" "$(sway_sp 30 bar false)" "" true
    run sway --scratchpad > /dev/null
    expect "scratchpad: unfocused one here focused" 'wm-msg <-q> <[con_id=20] focus>' "$(calls)"

    sp_tree "$(sway_sp 10 dropdown true)" "$(sway_sp 30 bar false)" "" false
    run sway --scratchpad > /dev/null
    expect "scratchpad: focused dropdown stays" 'wm-msg <-q> <[con_id=30] scratchpad show>' "$(calls)"

    sp_tree "" "$(sway_sp 30 bar false)" "$(sway_sp 40 baz false)" true
    run sway --scratchpad > /dev/null
    expect "scratchpad: one shown elsewhere comes first" 'wm-msg <-q> <[con_id=40] scratchpad show>' "$(calls)"

    sp_tree "" "$(x_sp 10 dropdown false),$(x_sp 20 URxvt false)" "" true
    run x --scratchpad > /dev/null
    expect "X scratchpad: skips the dropdown, shows the window" 'wm-msg <-q> <[con_id=21] scratchpad show>' "$(calls)"

    sp_tree "$(x_sp 20 URxvt true)" "" "" false
    run x --scratchpad > /dev/null
    expect "X scratchpad: focused one hidden" 'wm-msg <-q> <[con_id=21] move scratchpad>' "$(calls)"
}

readonly SHOW='move scratchpad, scratchpad show, resize set width 100 ppt height 50 ppt, move position 0 0'

main() {
    write_stubs
    local sway_win='{"type":"floating_con","app_id":"dropdown","focused":%s,"nodes":[],"floating_nodes":[]}'
    local x_win='{"type":"floating_con","window_properties":{"class":"dropdown","instance":"dropdown"},"focused":%s,"nodes":[],"floating_nodes":[]}'

    tree "" 0
    expect "none: exit 0, quiet" "0" "$(run sway)"
    expect "none: starts the terminal" "alacritty --class dropdown -o window.opacity=0.85" "$(calls)"
    run x > /dev/null
    expect "X none: the same terminal" "alacritty --class dropdown -o window.opacity=0.85" "$(calls)"

    # shellcheck disable=SC2059 # the window templates are formats
    {
        tree "$(printf "$sway_win" true)" 0
        expect "focused: exit 0, quiet" "0" "$(run sway)"
        expect "focused: hidden" 'wm-msg <-q> <[app_id="^dropdown$"] move scratchpad>' "$(calls)"

        tree "$(printf "$sway_win" false)" 1
        run sway > /dev/null
        expect "hidden: shown at the top" "wm-msg <-q> <[app_id=\"^dropdown\$\"] $SHOW>" "$(calls)"

        tree "$(printf "$sway_win" false)" 0
        run sway > /dev/null
        expect "shown, not focused: brought here" "wm-msg <-q> <[app_id=\"^dropdown\$\"] $SHOW>" "$(calls)"

        tree "$(printf "$x_win" true)" 0
        run x > /dev/null
        expect "X focused: hidden by class" 'wm-msg <-q> <[class="^dropdown$"] move scratchpad>' "$(calls)"

        tree "$(printf "$x_win" false)" 1
        run x > /dev/null
        expect "X hidden: shown by class" "wm-msg <-q> <[class=\"^dropdown\$\"] $SHOW>" "$(calls)"
    }

    scratchpad_tests
    exit "$FAILED"
}

main "$@"
