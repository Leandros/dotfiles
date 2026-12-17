#!/usr/bin/env bash
#
# The macOS tmux config, in a private server whose client is a pane of a
# second private server (never the caller's server or clipboard: pbcopy is a
# stub). Copies must reach pbcopy: Homebrew's tmux 3.4 sends no OSC 52 at all.
# The status bar shows only the window list, centered. prefix q shows the
# pane numbers until a number is typed. prefix y moves a floating pane;
# prefix m toggles the mark, prefix M swaps the marked pane with the active
# one. No DECSLRM (left/right margins) for
# WezTerm's TERM: its stable release mishandles them. The config is the one
# of TMUX_VERSION_MACOS in bootstrap.sh and must load in the tmux under test
# without errors; its colours are the terminal's (Solarized), as before 3.8:
# no RGB defaults from tmux's built-in themes.
#
# Usage: test/tmux-macos/test.sh [tmux binary]
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(sed -n 's/^readonly TMUX_VERSION_MACOS="\(.*\)"$/\1/p' "$HERE/../../bootstrap.sh")"
CONF="$HERE/../../tmux/tmux_macOS_$VERSION/.tmux.conf"
TMUX_BIN="$(command -v "${1:-tmux}")"
TMP="$(mktemp -d /tmp/tmux-macos.XXXXXX)"
readonly VERSION CONF TMUX_BIN TMP WIDTH=120
readonly COPIED="$TMP/copied" WORD="/tmp/some/file.txt"
PLUGINS="$HOME/.tmux/plugins"
readonly PLUGINS
FAILED=0

unset TMUX TMUX_PANE TMUX_PLUGIN_MANAGER_PATH
export TMUX_TMPDIR="$TMP" HOME="$TMP/home" PATH="$TMP/stubs:$PATH"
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

mkdir -p "$TMP/stubs" "$HOME/.tmux"
ln -s "$HERE/../../.tmux/custom" "$HOME/.tmux/custom"
# tpm reads the plugin list from here.
ln -s "$CONF" "$HOME/.tmux.conf"
[[ ! -d "$PLUGINS" ]] || ln -s "$PLUGINS" "$HOME/.tmux/plugins"
printf '#!/bin/sh\ncat > %q.new && mv %q.new %q\n' "$COPIED" "$COPIED" "$COPIED" > "$TMP/stubs/pbcopy"
ln -s "$TMUX_BIN" "$TMP/stubs/tmux"
chmod +x "$TMP/stubs/pbcopy"

copied() { # waits up to 3 s for pbcopy, prints what it got
    local i
    for ((i = 0; i < 30; i++)); do
        [[ ! -e "$COPIED" ]] || { cat "$COPIED"; return; }
        sleep 0.1
    done
    echo "(nothing)"
}

check "tmux under test" "tmux $VERSION" "$("$TMUX_BIN" -V)"

# The client gets a 256-colour TERM, as in WezTerm: tmux's built-in themes
# use RGB colours only there. -T margins: the feature tmux 3.8 enables for
# WezTerm (from its XTVERSION reply).
outer -f /dev/null new-session -d -x "$WIDTH" -y 30 \
    "TERM=xterm-256color '$TMUX_BIN' -T margins -L inner -f '$CONF' new-session 'echo $WORD; exec sleep 120'"
sleep 4

# In a server of its own (the config unbinds prefix f; tpm binds it again):
# errors come back on stderr. Without tpm, whose plugins may be missing here.
grep -v 'tpm/tpm' "$CONF" > "$TMP/no-tpm.conf"
"$TMUX_BIN" -L check -f /dev/null new-session -d
check "config loads without errors" "" "$("$TMUX_BIN" -L check source-file "$TMP/no-tpm.conf" 2>&1)"
"$TMUX_BIN" -L check kill-server

for key in y Y Enter; do
    rm -f "$COPIED"
    inner copy-mode
    inner send-keys -X history-top
    inner send-keys -X start-of-line
    outer send-keys v
    inner send-keys -X end-of-line
    outer send-keys "$key"
    check "copy mode $key: pbcopy" "$WORD" "$(copied)"
    check "copy mode $key: tmux buffer" "$WORD" "$(inner show-buffer 2>&1)"
    inner send-keys -X cancel 2>/dev/null || true
done

if [[ -d "$PLUGINS/tmux-fastcopy" ]]; then
    rm -f "$COPIED"
    while inner delete-buffer 2>/dev/null; do :; done
    outer send-keys C-e f
    sleep 1.5
    outer send-keys a # the only match has the first label
    check "prefix f: pbcopy" "$WORD" "$(copied)"
    sleep 0.3
    check "prefix f: tmux buffer" "$WORD" "$(inner show-buffer 2>&1)"
else
    echo "skip: prefix f (tmux-fastcopy plugin not installed)"
fi

inner rename-window abcd
inner new-window -d -n efgh 'exec sleep 120'
sleep 1
line="$(outer capture-pane -p | head -n 1)"
trimmed="${line#"${line%%[![:space:]]*}"}"
left=$((${#line} - ${#trimmed}))
right=$((WIDTH - ${#line}))
diff=$((left - right))
check "status bar: only the windows" yes \
    "$([[ "$trimmed" == *"1: abcd"*"2: efgh" ]] && [[ "$trimmed" != *"$(hostname)"* ]] && ((${#trimmed} < 30)) && echo yes || echo "no: $line")"
check "status bar: centered" yes "$( ((diff >= -2 && diff <= 2)) && echo yes || echo "no: $left left, $right right")"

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

# tmux 3.8 scrolls and clears a pane that is not full width with DECSLRM
# margins on WezTerm. WezTerm 20240203 (the stable release) clamps the left
# margin to the row count (wezterm#5750, fixed 2024-07): a clear in the right
# pane of a 334x102 window wiped the border and the left pane's columns
# from 101 on. The client here is xterm-256color, as in WezTerm.
check "no margins for xterm-256color clients" yes \
    "$([[ ",$(inner list-clients -F '#{client_termfeatures}')," != *,margins,* ]] && echo yes || echo "no: $(inner list-clients -F '#{client_termfeatures}')")"

# Colours: the terminal's palette (Solarized), never RGB from tmux's themes.
# Line 1 is the status bar, line 2 the pane borders (status top), with the
# two panes from above.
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
