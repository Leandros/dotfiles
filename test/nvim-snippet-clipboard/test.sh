#!/usr/bin/env bash
#
# Typing over a snippet placeholder must not change the clipboard. vsnip
# selects each placeholder in Select mode, and typing there deletes the
# selection into the unnamed register, which 'clipboard'
# (unnamed,unnamedplus) makes the system clipboard: the clipboard then held
# "name" instead of what was copied before.
#
# Runs the repo's .vim.init.lua with a fake clipboard provider (g:clipboard
# with Lua functions), expands the Rust `test` snippet body with vsnip,
# types over both placeholders and checks the clipboard and the text. Also
# checks that p pastes the clipboard and a yank still reaches it.
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-snippet-clipboard/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO="$HERE/../.."
readonly INIT="$REPO/.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" PROVIDER="$TMP/provider.lua" CHECK="$TMP/check.lua"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then ok "$name"; else fail "$name: want '$want', got '$got'"; fi
}

# Before the config: the provider is read when the clipboard is first used.
cat > "$PROVIDER" <<'EOF'
_G.fake_clipboard = { ["+"] = { { "KEEP" }, "v" }, ["*"] = { { "KEEP" }, "v" } }
local function copy(reg) return function(lines, regtype) _G.fake_clipboard[reg] = { lines, regtype } end end
local function paste(reg) return function() return _G.fake_clipboard[reg] end end
vim.g.clipboard = {
  name = "fake",
  copy = { ["+"] = copy("+"), ["*"] = copy("*") },
  paste = { ["+"] = paste("+"), ["*"] = paste("*") },
}
EOF

cat > "$CHECK" <<EOF
local res = {}
local function put(k, v) table.insert(res, k .. "=" .. tostring(v)); vim.fn.writefile(res, "$OUT") end
vim.defer_fn(function() put("error", "timeout"); vim.cmd("qa!") end, 20000)
local function clip() return table.concat(_G.fake_clipboard["+"][1], "\\\\n") end
local body = vim.json.decode(table.concat(vim.fn.readfile("$REPO/.vsnip/rust.json"), "\n")).test.body
vim.cmd("enew")
vim.bo.filetype = "rust"
_G.expand_test = function() vim.fn["vsnip#anonymous"](table.concat(body, "\n")) end
-- Each step after the keys before it have run (vsnip selects through feedkeys).
local steps = {
  function() vim.api.nvim_feedkeys(vim.keycode("i<Cmd>lua _G.expand_test()<CR>"), "t", false) end,
  function()
    put("mode_at_placeholder", vim.api.nvim_get_mode().mode)
    vim.api.nvim_feedkeys("abc", "t", false)
  end,
  function()
    put("clipboard_after_first", clip())
    vim.api.nvim_feedkeys(vim.keycode("<Plug>(vsnip-jump-next)"), "", false)
  end,
  function() vim.api.nvim_feedkeys("x", "t", false) end,
  function()
    put("clipboard_after_second", clip())
    put("lines", table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "|"))
    vim.api.nvim_feedkeys(vim.keycode("<Esc>Gp"), "t", false)
  end,
  function()
    put("pasted", vim.api.nvim_buf_get_lines(0, -2, -1, false)[1])
    vim.api.nvim_feedkeys(vim.keycode("ggyy"), "t", false)
  end,
  function()
    put("clipboard_after_yank", _G.fake_clipboard["+"][1][1])
    vim.cmd("qa!")
  end,
}
local function run(i)
  if not steps[i] then return end
  steps[i]()
  vim.defer_fn(function() run(i + 1) end, 400)
end
run(1)
EOF

command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
: > "$OUT"
timeout 30 nvim --headless --cmd "luafile $PROVIDER" -u "$INIT" \
    --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 300)" \
    > /dev/null 2>&1 || true

value() { sed -n "s/^$1=//p" "$OUT"; }
expect "no error" "" "$(value error)"
expect "vsnip selects the placeholder in Select mode" "s" "$(value mode_at_placeholder)"
expect "text" "#[test]|fn abc() {|    x|}" "$(value lines)"
expect "clipboard kept after the first placeholder" "KEEP" "$(value clipboard_after_first)"
expect "clipboard kept after the second placeholder" "KEEP" "$(value clipboard_after_second)"
# Characterwise, after the cursor on the closing brace.
expect "p pastes the clipboard, not the placeholder" "}KEEP" "$(value pasted)"
expect "a yank still reaches the clipboard" "#[test]" "$(value clipboard_after_yank)"
exit "$FAILED"
