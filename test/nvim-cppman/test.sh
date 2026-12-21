#!/usr/bin/env bash
#
# <leader>K in a C++ buffer: cppman's page for the symbol under the cursor
# in a split (filetype man). With clangd the query is the qualified name
# from clangd's textDocument/symbolInfo (std::vector::push_back); the bare
# word made cppman show the first match, std::list's push_back. Without
# clangd the word. A stub cppman prints its arguments as the page.
#
# Needs the plugins installed (lazy.nvim data dir); the clangd case needs
# clangd.
#
# Usage: test/nvim-cppman/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly CHECK="$TMP/check.lua" OUT="$TMP/out" SRC="$TMP/proj/a.cpp" STUBS="$TMP/stubs"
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

write_files() {
    mkdir -p "$TMP/proj" "$STUBS"
    cat > "$SRC" <<'EOF'
#include <vector>
int main() {
    std::vector<int> v;
    v.push_back(1);
}
EOF
    # The page: the query (the last argument), and a second line (a page
    # has more than one).
    cat > "$STUBS/cppman" <<'EOF'
#!/bin/sh
for q; do :; done
echo "PAGE $q"
echo "NAME"
EOF
    chmod +x "$STUBS/cppman"
    # Writes "<filetype> <first line>" of the window the map opened, or
    # "none". $WAIT_CLANGD: wait for clangd to attach and index first.
    cat > "$CHECK" <<'EOF'
local out = vim.env.CPPMAN_OUT
local function finish(text)
  vim.fn.writefile({ text }, out)
  vim.cmd("qa!")
end
vim.cmd("edit " .. vim.fn.fnameescape(vim.env.CPPMAN_SRC))
if vim.env.WAIT_CLANGD == "1" then
  if not vim.wait(15000, function() return #vim.lsp.get_clients({ bufnr = 0, name = "clangd" }) > 0 end, 50) then
    return finish("no clangd")
  end
  vim.wait(3000)
end
vim.api.nvim_win_set_cursor(0, { 4, 8 }) -- on push_back
local src_win = vim.api.nvim_get_current_win()
local map = vim.fn.maparg("<leader>K", "n", false, true)
if not map.callback then return finish("no map") end
map.callback()
local win
vim.wait(10000, function()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if w ~= src_win and vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "man" then
      win = w
      return true
    end
  end
end, 50)
if not win then return finish("none") end
local buf = vim.api.nvim_win_get_buf(win)
finish(vim.bo[buf].filetype .. " " .. vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1])
EOF
}

# $1: PATH for nvim; $2: wait for clangd (1/0). Prints the check's result.
run() {
    : > "$OUT"
    (cd "$TMP/proj" && PATH="$1" CPPMAN_SRC="$SRC" CPPMAN_OUT="$OUT" WAIT_CLANGD="$2" \
        "$TIMEOUT" 60 "$NVIM" --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1) || true
    cat "$OUT"
}

main() {
    NVIM="$(command -v nvim)" || { echo "SKIP: nvim not installed"; exit 0; }
    TIMEOUT="$(command -v timeout)"
    readonly NVIM TIMEOUT
    write_files

    expect "no clangd: the word under the cursor" "man PAGE push_back" "$(run "$STUBS" 0)"

    local clangd
    if clangd="$(command -v clangd)"; then
        expect "clangd: the qualified name" "man PAGE std::vector::push_back" \
            "$(run "$STUBS:$(dirname "$clangd"):/usr/bin:/bin" 1)"
    else
        echo "SKIP: clangd not installed"
    fi

    exit "$FAILED"
}

main "$@"
