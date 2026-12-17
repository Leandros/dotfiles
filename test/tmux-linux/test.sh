#!/usr/bin/env bash
#
# The Linux tmux config (TMUX_VERSION_LINUX in bootstrap.sh), in a private
# server whose client is a pane of a second private server (never the
# caller's server). The config must load in the tmux under test without
# errors; copies reach the client as OSC 52 in the form mosh forwards
# ("ESC]52;c;<base64>"); prefix q then a number selects that pane; prefix y
# moves a floating pane; prefix m toggles the mark, prefix M swaps the
# marked pane with the active one; colours
# are the terminal's (Solarized): no RGB defaults from tmux's built-in themes
# (3.8 and later).
#
# Usage: test/tmux-linux/test.sh [tmux binary]
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(sed -n 's/^readonly TMUX_VERSION_LINUX="\(.*\)"$/\1/p' "$HERE/../../bootstrap.sh")"
CONF="$HERE/../../tmux/tmux_linux_$VERSION/.tmux.conf"
TMUX_BIN="$(command -v "${1:-tmux}")"
TMP="$(mktemp -d /tmp/tmux-linux.XXXXXX)"
readonly VERSION CONF TMUX_BIN TMP WIDTH=100
readonly RAW="$TMP/client-output" WORD="/tmp/some/file.txt"
FAILED=0

unset TMUX TMUX_PANE TMUX_PLUGIN_MANAGER_PATH LC_COLOR_SCHEME
export TMUX_TMPDIR="$TMP" HOME="$TMP/home"
inner() { "$TMUX_BIN" -L inner "$@"; }
outer() { "$TMUX_BIN" -L outer "$@"; }
# shellcheck disable=SC2329 # Run by the trap.
cleanup() {
    inner kill-server 2>/dev/null || true
    outer kill-server 2>/dev/null || true
    "$TMUX_BIN" -L check kill-server 2>/dev/null || true
    rm -rf "$TMP"
}
trap cleanup EXIT

check() { # description, expected, actual
    if [[ "$2" == "$3" ]]; then
        printf 'ok:   %s\n' "$1"
    else
        printf "FAIL: %s: want '%s', got '%s'\n" "$1" "$2" "$3"
        FAILED=1
    fi
}

mkdir -p "$HOME/.tmux"
ln -s "$HERE/../../.tmux/custom" "$HOME/.tmux/custom"
ln -s "$CONF" "$HOME/.tmux.conf"

check "tmux under test" "tmux $VERSION" "$("$TMUX_BIN" -V)"

# In a server of its own: errors come back on stderr. Without tpm, whose
# plugins are not installed here.
grep -v 'tpm/tpm' "$CONF" > "$TMP/no-tpm.conf"
"$TMUX_BIN" -L check -f /dev/null new-session -d
check "config loads without errors" "" "$("$TMUX_BIN" -L check source-file "$TMP/no-tpm.conf" 2>&1)"
"$TMUX_BIN" -L check kill-server

# The client gets a 256-colour TERM matching the Ms override (xterm*), as
# under mosh: tmux's built-in themes use RGB colours only there.
outer -f /dev/null new-session -d -x "$WIDTH" -y 30 \
    "TERM=xterm-256color '$TMUX_BIN' -L inner -f '$CONF' new-session 'echo $WORD; exec sleep 120'"
sleep 3
outer pipe-pane -o "cat >> '$RAW'"

# The last OSC 52 the client wrote, decoded; "(none)" without one.
osc52() {
    local i seq
    for ((i = 0; i < 30; i++)); do
        seq="$(LC_ALL=C grep --color=never -a -o $'\e]52;[^\a]*\a' "$RAW" 2>/dev/null | tail -n 1 || true)"
        [[ -z "$seq" ]] || break
        sleep 0.1
    done
    [[ -n "$seq" ]] || { echo "(none)"; return; }
    seq="${seq#$'\e]52;'}"
    seq="${seq%$'\a'}"
    printf '%s;' "${seq%%;*}"
    base64 -d <<< "${seq#*;}"
}

for key in y Y; do
    : > "$RAW"
    inner copy-mode
    inner send-keys -X history-top
    inner send-keys -X start-of-line
    outer send-keys v
    inner send-keys -X end-of-line
    outer send-keys "$key"
    check "copy mode $key: OSC 52 with selection c" "c;$WORD" "$(osc52)"
    check "copy mode $key: tmux buffer" "$WORD" "$(inner show-buffer 2>&1)"
    inner send-keys -X cancel 2>/dev/null || true
done

# prefix q shows the pane numbers until a key, with no timeout (-d 0). With
# display-panes-time at 0.1 s, a binding that used it would end long before
# the 3 s here. 2 then selects the right pane.
right="$(inner split-window -h -d -P -F '#{pane_id}' 'exec sleep 120')"
inner set -g display-panes-time 100
sleep 0.5
outer send-keys C-e q
sleep 3
check "prefix q: numbers still shown after 3 s" panes-mode "$(inner display-message -p '#{pane_mode}')"
outer send-keys 2
sleep 0.5
check "prefix q 2 selects pane 2" "$right" "$(inner display-message -p '#{pane_id}')"

# prefix y: the table that moves and resizes floating panes (3.8 binds it to
# prefix g, which is tmux-flash here). 4 moves the pane to the bottom right,
# 1 to the top left.
float="$(inner new-pane -P -F '#{pane_id}' 'exec sleep 120')"
sleep 0.3
outer send-keys C-e y
sleep 0.3
outer send-keys 4
sleep 0.3
read -r left4 top4 <<< "$(inner display-message -p -t "$float" '#{pane_left} #{pane_top}')"
outer send-keys C-e y
sleep 0.3
outer send-keys 1
sleep 0.3
read -r left1 top1 <<< "$(inner display-message -p -t "$float" '#{pane_left} #{pane_top}')"
check "prefix y 4 / 1 move the floating pane bottom right / top left" yes \
    "$( ((left1 < left4 && top1 < top4 && left1 <= 2)) && echo yes || echo "no: 4 at $left4,$top4, 1 at $left1,$top1")"
inner kill-pane -t "$float"

# prefix m marks the active pane and a second prefix m clears the mark;
# prefix M swaps the marked pane with the active one, and does nothing
# without a marked pane.
marked="$(inner display-message -p '#{pane_id}')"
outer send-keys C-e m
sleep 0.3
check "prefix m marks the active pane" 1 "$(inner display-message -p -t "$marked" '#{pane_marked}')"
outer send-keys C-e m
sleep 0.3
check "prefix m again clears the mark" 0 "$(inner display-message -p '#{pane_marked_set}')"
outer send-keys C-e m
sleep 0.3
inner select-pane -L
other="$(inner display-message -p '#{pane_id}')"
marked_left="$(inner display-message -p -t "$marked" '#{pane_left}')"
other_left="$(inner display-message -p -t "$other" '#{pane_left}')"
outer send-keys C-e M
sleep 0.3
swapped="$(inner display-message -p -t "$marked" '#{pane_left}') $(inner display-message -p -t "$other" '#{pane_left}')"
check "prefix M swaps the marked pane with the active one" "$other_left $marked_left" "$swapped"
inner select-pane -M
outer send-keys C-e M
sleep 0.3
check "prefix M without a marked pane: no swap" "$swapped" \
    "$(inner display-message -p -t "$marked" '#{pane_left}') $(inner display-message -p -t "$other" '#{pane_left}')"

# Colours: the terminal's palette (Solarized), never RGB from tmux's themes.
# Line 1 is the status bar, line 2 the pane borders (status top).
inner display-message -d 3000 "message"
sleep 0.5
screen="$(outer capture-pane -p -e)"
status="$(sed -n 1p <<< "$screen")"
borders="$(sed -n 2p <<< "$screen")"
esc=$'\e'
check "message: ANSI yellow" yes "$([[ "$status" == *"${esc}[43m"*message* ]] && echo yes || echo "no: $(cat -v <<< "$status")")"
check "pane borders: no RGB or 256 colours" yes \
    "$([[ "$borders" != *"${esc}[38;2;"* && "$borders" != *"${esc}[38;5;"* ]] && echo yes || echo "no: $(cat -v <<< "$borders")")"
# tmux 3.8 options: defaults that use the built-in themes' greys.
check "theme" terminal "$(inner show -sv theme 2>&1)"
for option in pane-border-style popup-style popup-border-style menu-style menu-border-style \
    tree-mode-border-style display-panes-border-style; do
    check "$option" default "$(inner show -gwv "$option" 2>&1)"
done
check "fill-character" "" "$(inner show -gwv fill-character 2>&1)"

exit "$FAILED"
