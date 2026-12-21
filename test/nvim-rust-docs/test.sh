#!/usr/bin/env bash
#
# <leader>K in a Rust buffer opens the docs of the item under the cursor
# (:RustLsp openDocs) through vim.ui.open: the desktop's default browser
# (xdg-open, macOS open). rustaceanvim's own opener tried sensible-browser
# first, which on Debian/Ubuntu follows $BROWSER or x-www-browser instead.
#
# Opens a throwaway crate with the repo's .vim.init.lua, records the URL
# given to vim.ui.open. Stub xdg-open and sensible-browser come first on
# PATH, so no browser opens.
#
# Needs the plugins installed (lazy.nvim data dir) and rust-analyzer.
#
# Usage: test/nvim-rust-docs/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CHECK="$TMP/check.lua" CRATE="$TMP/crate" STUBS="$TMP/stubs"
readonly TIMEOUT_S=240
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

write_files() {
    mkdir -p "$CRATE/src" "$STUBS"
    printf '[package]\nname = "t"\nversion = "0.1.0"\nedition = "2021"\n' > "$CRATE/Cargo.toml"
    cat > "$CRATE/src/main.rs" <<'EOF'
fn main() {
    let v: Vec<u8> = Vec::new();
    drop(v);
}
EOF
    local name
    for name in xdg-open sensible-browser; do
        printf '#!/bin/sh\necho "%s $1" >> "%s/opened"\n' "$name" "$TMP" > "$STUBS/$name"
        chmod +x "$STUBS/$name"
    done
    # Writes "ui.open <url>", "no map" or "no client".
    cat > "$CHECK" <<EOF
local function finish(text) vim.fn.writefile({ text }, "$OUT"); vim.cmd("qa!") end
vim.cmd("edit $CRATE/src/main.rs")
if not vim.wait(60000, function() return #vim.lsp.get_clients({ bufnr = 0, name = "rust-analyzer" }) > 0 end, 200) then
  return finish("no client")
end
local map = vim.fn.maparg("<leader>K", "n", false, true)
if not map.callback and (map.rhs or "") == "" then return finish("no map") end
local url
vim.ui.open = function(u) url = u end
vim.api.nvim_win_set_cursor(0, { 2, 21 }) -- on Vec in Vec::new()
-- rust-analyzer answers externalDocs once it has loaded std: retry.
for _ = 1, 40 do
  vim.api.nvim_feedkeys(vim.keycode("<leader>K"), "x", false)
  if vim.wait(3000, function() return url ~= nil end, 100) then break end
end
finish(url and ("ui.open " .. url) or "nothing opened")
EOF
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v rust-analyzer >/dev/null || { echo "SKIP: rust-analyzer not installed"; exit 0; }
    write_files

    : > "$OUT"
    (cd "$CRATE" && PATH="$STUBS:$PATH" timeout "$TIMEOUT_S" nvim --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1) || true
    local got
    got="$(cat "$OUT")"
    if [[ "$got" == "ui.open "*"struct.Vec.html"* ]]; then
        ok "<leader>K on Vec: vim.ui.open with Vec's docs"
    else
        fail "<leader>K on Vec: want vim.ui.open with struct.Vec.html, got '$got'"
    fi
    if [[ -s "$TMP/opened" ]]; then
        fail "rustaceanvim's opener ran: $(cat "$TMP/opened")"
    else
        ok "no other opener ran"
    fi
    exit "$FAILED"
}

main "$@"
