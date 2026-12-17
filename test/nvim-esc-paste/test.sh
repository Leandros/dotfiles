#!/usr/bin/env bash
#
# Types o, Escape, p into nvim (the repo's .vim.init.lua) in a private tmux
# server, with Escape and p in one write: so nvim reads them when it was
# busy or the keys came fast. nvim reads ESC + p in one read as Alt+p, and
# vim-yankstack mapped <M-p> in Insert mode too: it inserted the older yank
# at the cursor and stayed in Insert mode. Unmapped, nvim leaves Insert mode
# and runs Normal-mode <M-p>, which outside a paste is yankstack's `p`: the
# last yank after the cursor on the new line, Normal mode.
#
# Escape is never sent right before another key here (only that one case):
# it would merge into Alt+key the same way.
#
# Needs tmux and the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-esc-paste/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
readonly FILE="$TMP/a.txt" OUT="$TMP/out" MODE="$TMP/mode"
export TMUX_TMPDIR="$TMP"
unset TMUX
t() { tmux -L esc-paste -f /dev/null "$@"; }
trap 't kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

wait_for() {
    local file="$1"
    for _ in $(seq 50); do
        [[ -s "$file" ]] && return 0
        sleep 0.1
    done
    return 1
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v tmux >/dev/null || { echo "SKIP: tmux not installed"; exit 0; }
    printf 'first older\nsecond yank\nthird line\n' > "$FILE"
    local step_s=0.3

    t new-session -d -s s -x 120 -y 20 "nvim -u $INIT $FILE"
    sleep 4
    # Two yanks: yankstack's older entry is "first", the register "second".
    t send-keys -t s gg0yiw 2G0yiw
    sleep "$step_s"
    # A new line 3, then ESC and p in one write.
    t send-keys -t s o
    sleep "$step_s"
    t send-keys -t s -H 1b 70
    sleep 1
    # The mode the keys left; in Insert mode this line is typed as text.
    t send-keys -t s -l ':lua vim.fn.writefile({ vim.fn.mode() }, "'"$MODE"'")'
    t send-keys -t s Enter
    sleep "$step_s"
    t send-keys -t s Escape
    sleep "$step_s"
    t send-keys -t s -l ":w! $OUT"
    t send-keys -t s Enter
    wait_for "$OUT" || { fail "nvim wrote no result"; exit 1; }
    wait_for "$MODE" || true

    # In Insert mode the `:` is typed as text; the mode file then stays empty.
    local mode line3
    mode="$(cat "$MODE" 2>/dev/null || echo insert)"
    line3="$(sed -n 3p "$OUT")"
    if [[ "$mode" == n ]]; then
        ok "Normal mode after o, Escape+p"
    else
        fail "mode after o, Escape+p: '$mode'"
    fi
    if [[ "$line3" == second ]]; then
        ok "the last yank pasted on the new line"
    else
        fail "new line: '$line3' (file: $(tr '\n' '|' < "$OUT"))"
    fi

    exit "$FAILED"
}

main "$@"
