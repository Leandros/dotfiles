#!/usr/bin/env bash
#
# nvim over ssh without tmux or a display: no clipboard tool takes a yank,
# and 'clipboard' (unnamed, unnamedplus) turns off nvim's own OSC 52. The
# config then copies with OSC 52 to the terminal at the other end; a tmux
# there stores it as a buffer and passes it on. Paste reads nvim's own
# register (WezTerm and Alacritty do not answer OSC 52 reads).
#
# A private tmux server (set-clipboard on) is the terminal at the other end;
# nvim with the repo's .vim.init.lua runs in its pane with SSH_TTY set, TMUX
# and DISPLAY unset. yy must make one tmux buffer, p must paste the line.
#
# Needs tmux and the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-ssh-clipboard/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
readonly SOCK="$TMP/sock" FILE="$TMP/file.txt" LINE="hello from remote"
FAILED=0

t() { tmux -S "$SOCK" -f /dev/null "$@"; }
trap 't kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

# Waits up to 20 s until the pane shows $1.
wait_pane() {
    local _
    for _ in $(seq 200); do
        t capture-pane -p 2>/dev/null | grep -qF "$1" && return 0
        sleep 0.1
    done
    return 1
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v tmux >/dev/null || { echo "SKIP: tmux not installed"; exit 0; }

    echo "$LINE" > "$FILE"
    t new-session -d -x 100 -y 20 \
        "env -u TMUX -u DISPLAY -u WAYLAND_DISPLAY SSH_TTY=/dev/pts/99 nvim -i NONE -u '$INIT' '$FILE'"
    t set -g set-clipboard on
    if ! wait_pane "$LINE"; then
        fail "nvim did not show the file"
        exit 1
    fi
    sleep 2

    t send-keys y y
    sleep 1
    local buffers
    buffers="$(t list-buffers -F '#{buffer_name}' 2>/dev/null | wc -l | tr -d ' ')"
    if [[ "$buffers" == 1 && "$(t show-buffer 2>/dev/null)" == "$LINE" ]]; then
        ok "yy: one OSC 52 copy, a tmux buffer with the line"
    else
        fail "yy: $buffers tmux buffers, newest '$(t show-buffer 2>/dev/null || true)'"
    fi

    # An OSC 52 read would wait 10 s for an answer; the write would come late.
    t send-keys p ':w' Enter
    local _ lines=""
    for _ in $(seq 30); do
        lines="$(wc -l < "$FILE" | tr -d ' ')"
        [[ "$lines" == 2 ]] && break
        sleep 0.1
    done
    if [[ "$lines" == 2 && "$(sed -n 2p "$FILE")" == "$LINE" ]]; then
        ok "p: pastes the yanked line at once"
    else
        fail "p: file has $lines lines after 3 s: $(tr '\n' '|' < "$FILE")"
    fi

    t send-keys Escape ':qa!' Enter
    exit "$FAILED"
}

main "$@"
