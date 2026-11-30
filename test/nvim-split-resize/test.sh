#!/usr/bin/env bash
#
# Runs nvim with the repo's .vim.init.lua in a private tmux server, makes a
# top row of two splits (10 rows) above a third window, then resizes the
# tmux window as a sway fullscreen toggle resizes the terminal. Without the
# config's "Keep split proportions" block nvim gives every added or removed
# row and column to the last window, and a shrink past its size takes rows
# from the top splits for good.
#
# Needs the plugins installed (lazy.nvim data dir). Never touches the
# caller's tmux server.
#
# Usage: test/nvim-split-resize/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
readonly SOCK="nvim-split-resize-$$" OUT="$TMP/sizes" PROBE="$TMP/probe.lua"
FAILED=0

t() { tmux -L "$SOCK" -f /dev/null "$@"; }
trap 't kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT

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

# Appends "<columns>x<lines>: <width>x<height> ..." of the tab's windows in
# layout order (floats left out).
cat > "$PROBE" <<EOF
local out = {}
for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
  if vim.api.nvim_win_get_config(win).relative == "" then
    table.insert(out, vim.api.nvim_win_get_width(win) .. "x" .. vim.api.nvim_win_get_height(win))
  end
end
vim.fn.writefile({ vim.o.columns .. "x" .. vim.o.lines .. ": " .. table.concat(out, " ") }, "$OUT", "a")
EOF

# Prints the window sizes after the next probe.
probe() {
    local n=0 _try
    [[ -f "$OUT" ]] && n="$(wc -l < "$OUT")"
    t send-keys ":luafile $PROBE" Enter
    for _try in $(seq 50); do
        [[ -f "$OUT" && "$(wc -l < "$OUT")" -gt "$n" ]] && break
        sleep 0.1
    done
    tail -n 1 "$OUT" | sed 's/^[^:]*: //'
}

# Resizes the terminal and prints the window sizes.
resize() {
    t resize-window -x "$1" -y "$2"
    sleep 0.5
    probe
}

t new-session -d -x 200 -y 50 "nvim -u '$INIT'"
# The full config loads plugins; wait until nvim answers a probe.
for _try in $(seq 100); do
    t send-keys Escape ":luafile $PROBE" Enter
    [[ -s "$OUT" ]] && break
    sleep 0.2
done
[[ -s "$OUT" ]] || { fail "nvim did not start"; exit 1; }
# Let probes typed while nvim started finish.
sleep 1

t send-keys Escape ':split' Enter ':vsplit' Enter ':resize 10' Enter
sleep 0.3
start="$(probe)"
expect "layout" "100x10 99x10 200x35" "$start"

# Fullscreen: every split grows, not only the bottom one.
expect "taller: scaled" "100x16 99x16 200x59" "$(resize 200 80)"
expect "back: same layout" "$start" "$(resize 200 50)"

# A brief shrink below the bottom split's size: the top splits come back.
resize 200 12 >/dev/null
expect "after a deep shrink" "$start" "$(resize 200 50)"

# Wider and taller, then back.
expect "wider: scaled" "150x16 149x16 300x59" "$(resize 300 80)"
expect "back from wider" "$start" "$(resize 200 50)"

# A resize by the user at another terminal size sets the proportions.
resize 200 80 >/dev/null
t send-keys ':resize 32' Enter
sleep 0.3
probe >/dev/null
expect "user resize kept" "100x20 99x20 200x25" "$(resize 200 50)"

exit "$FAILED"
