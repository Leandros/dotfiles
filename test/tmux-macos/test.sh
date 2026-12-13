#!/usr/bin/env bash
#
# The macOS tmux config, in a private server whose client is a pane of a
# second private server (never the caller's server or clipboard: pbcopy is a
# stub). Copies must reach pbcopy: Homebrew's tmux 3.4 sends no OSC 52 at all.
# The status bar shows only the window list, centered.
#
# Usage: test/tmux-macos/test.sh [tmux binary]
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF="$HERE/../../tmux/tmux_macOS_3.4/.tmux.conf"
TMUX_BIN="$(command -v "${1:-tmux}")"
TMP="$(mktemp -d /tmp/tmux-macos.XXXXXX)"
readonly CONF TMUX_BIN TMP WIDTH=120
readonly COPIED="$TMP/copied" WORD="/tmp/some/file.txt"
PLUGINS="$HOME/.tmux/plugins"
readonly PLUGINS
FAILED=0

unset TMUX TMUX_PANE TMUX_PLUGIN_MANAGER_PATH
export TMUX_TMPDIR="$TMP" HOME="$TMP/home" PATH="$TMP/stubs:$PATH"
inner() { "$TMUX_BIN" -L inner "$@"; }
outer() { "$TMUX_BIN" -L outer "$@"; }
cleanup() {
    inner kill-server 2>/dev/null || true
    outer kill-server 2>/dev/null || true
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

outer -f /dev/null new-session -d -x "$WIDTH" -y 30 \
    "'$TMUX_BIN' -L inner -f '$CONF' new-session 'echo $WORD; exec sleep 120'"
sleep 4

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

exit "$FAILED"
