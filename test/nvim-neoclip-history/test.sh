#!/usr/bin/env bash
#
# Starts nvim headless with the repo's .vim.init.lua, yanks a word without
# opening Neoclip (Space p) first, and checks Neoclip's history has it.
# Neoclip records yanks with a TextYankPost autocmd it creates when it loads;
# loaded only on Space p (lazy.nvim `keys`), it missed every yank before the
# first use.
#
# No TMUX/DISPLAY: the yank must not reach the caller's tmux buffers or
# clipboard (clipboard=unnamedplus).
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-neoclip-history/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CHECK="$TMP/check.lua"
readonly WORD="neocliptestword"

cat > "$CHECK" <<EOF
vim.api.nvim_buf_set_lines(0, 0, -1, false, { "$WORD other" })
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.cmd("normal yiw")
local found = "not loaded"
local ok, storage = pcall(require, "neoclip.storage")
if ok then
  found = "missing"
  for _, entry in ipairs(storage.get().yanks) do
    if table.concat(entry.contents, "\n") == "$WORD" then found = "found" end
  end
end
vim.fn.writefile({ found }, "$OUT")
vim.cmd("qa!")
EOF

command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
env -u TMUX -u DISPLAY -u WAYLAND_DISPLAY timeout 60 nvim --headless -u "$INIT" \
    --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 2000)" \
    > /dev/null 2>&1 || true

result="$(cat "$OUT" 2>/dev/null || echo "no result")"
if [[ "$result" == found ]]; then
    echo "ok:   a yank before the first Space p is in Neoclip's history"
else
    echo "FAIL: yank before the first Space p: $result"
    exit 1
fi
