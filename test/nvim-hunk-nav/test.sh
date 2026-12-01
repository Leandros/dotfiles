#!/usr/bin/env bash
#
# <leader>sn / <leader>sr (gitsigns nav_hunk) must jump to staged hunks too:
# gitsigns' default target is 'unstaged', so a file with only staged changes
# had no hunks to jump to, though its staged signs showed.
#
# Throwaway repo with a 20-line file; line 15 changed and staged, line 5
# changed and not staged. From line 1, next goes to 5, then 15; previous
# from 20 goes to 15. Runs the repo's .vim.init.lua.
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-hunk-nav/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly REPO="$TMP/repo" OUT="$TMP/out" CHECK="$TMP/check.lua"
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

make_repo() {
    git init -q "$REPO"
    local g=(git -C "$REPO" -c user.name=t -c user.email=t@t)
    seq 1 20 > "$REPO/f.txt"
    "${g[@]}" add f.txt
    "${g[@]}" commit -qm init
    sed -i 's/^15$/staged/' "$REPO/f.txt"
    "${g[@]}" add f.txt
    sed -i 's/^5$/unstaged/' "$REPO/f.txt"
}

# Writes "<next from 1> <next again> <prev from 20>" (cursor lines).
write_check() {
    cat > "$CHECK" <<EOF
local function key(lhs) vim.fn.maparg(lhs, "n", false, true).callback() end
local function done(s) local f = io.open("$OUT", "w") f:write(s) f:close() vim.cmd("qa!") end
vim.cmd("edit $REPO/f.txt")
local ok = vim.wait(10000, function() return vim.b.gitsigns_status_dict ~= nil and vim.fn.maparg(" sn", "n") ~= "" end)
if not ok then return done("not attached") end
-- Staged hunks come from a second diff, after the first status.
vim.wait(2000, function() return false end)
local res = {}
vim.api.nvim_win_set_cursor(0, { 1, 0 })
key(" sn") vim.wait(200, function() return false end)
res[#res + 1] = vim.fn.line(".")
key(" sn") vim.wait(200, function() return false end)
res[#res + 1] = vim.fn.line(".")
vim.api.nvim_win_set_cursor(0, { 20, 0 })
key(" sr") vim.wait(200, function() return false end)
res[#res + 1] = vim.fn.line(".")
done(table.concat(res, " "))
EOF
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    make_repo
    write_check

    : > "$OUT"
    timeout 30 nvim --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1 || true
    expect "hunk navigation visits unstaged (5) and staged (15) hunks" "5 15 15" "$(cat "$OUT")"

    exit "$FAILED"
}

main "$@"
