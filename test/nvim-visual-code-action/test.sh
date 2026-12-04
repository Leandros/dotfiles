#!/usr/bin/env bash
#
# Visual `<leader>ca` must ask for code actions of the selection. The
# mapping read the '< and '> marks, which nvim sets only when Visual mode
# ends; a <cmd> mapping does not end it, so the range was the previous
# selection (or none). rust-analyzer's "Remove all unused imports" acts on
# the `use` items in the range: selecting them removes all at once.
#
# Opens a throwaway crate with the repo's .vim.init.lua, selects both `use`
# lines (Visual Line mode) after another selection, runs the mapping's command and checks the
# offered titles.
#
# Needs the plugins installed (lazy.nvim data dir) and rust-analyzer.
#
# Usage: test/nvim-visual-code-action/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CHECK="$TMP/check.lua" CRATE="$TMP/crate"
readonly WANT_TITLE="Remove all unused imports"
readonly TIMEOUT_S=240
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

write_crate() {
    mkdir -p "$CRATE/src"
    printf '[package]\nname = "t"\nversion = "0.1.0"\nedition = "2021"\n' > "$CRATE/Cargo.toml"
    cat > "$CRATE/src/main.rs" <<'EOF'
use std::collections::HashMap;
use std::fmt::Write;

fn main() {}
EOF
}

# Writes the offered titles, one per line, or "no client".
write_check() {
    cat > "$CHECK" <<EOF
local RETRY_MS = 3000
local function finish(lines) vim.fn.writefile(lines, "$OUT"); vim.cmd("qa!") end
vim.cmd("edit $CRATE/src/main.rs")
if not vim.wait(60000, function() return #vim.lsp.get_clients({ bufnr = 0, name = "rust-analyzer" }) > 0 end, 200) then
  return finish({ "no client" })
end
local rhs = vim.fn.maparg("<leader>ca", "x", false, true).rhs:gsub("^<[Cc][Mm][Dd]>", ""):gsub("<[Cc][Rr]>$", "")
local titles
vim.ui.select = function(items, opts)
  titles = {}
  for _, item in ipairs(items) do table.insert(titles, opts.format_item(item)) end
end
-- rust-analyzer knows what is unused once it has loaded std: retry.
for _ = 1, 40 do
  titles = nil
  -- An earlier selection on the fn line first: the old mapping used it.
  vim.api.nvim_feedkeys(vim.keycode("<Esc>4GV<Esc>ggVj"), "nx", false)
  pcall(vim.cmd, rhs)
  vim.wait(3000, function() return titles ~= nil end, 100)
  if titles and vim.tbl_contains(titles, "$WANT_TITLE") then break end
  vim.wait(RETRY_MS)
end
finish(titles or {})
EOF
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v rust-analyzer >/dev/null || { echo "SKIP: rust-analyzer not installed"; exit 0; }
    write_crate
    write_check

    : > "$OUT"
    (cd "$CRATE" && timeout "$TIMEOUT_S" nvim --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1) || true
    if grep -q "$WANT_TITLE" "$OUT"; then
        ok "visual <leader>ca on the use lines offers '$WANT_TITLE'"
    else
        fail "visual <leader>ca on the use lines: want '$WANT_TITLE', got: $(tr '\n' '|' < "$OUT")"
    fi
    exit "$FAILED"
}

main "$@"
