#!/usr/bin/env bash
#
# Language servers must keep working while a diffview is open. The config
# ran `LspStop` whenever a view opened or was entered (and turned
# diagnostics off for good), so rust-analyzer was gone until a restart.
# diffview's own buffers (`diffview://...`: other revisions, the index)
# must get no client: the index buffer has buftype "", and a server would
# get a didOpen for a URI it cannot read.
#
# Opens a throwaway crate (with a Lua file) with the repo's .vim.init.lua,
# changes both files, runs :DiffviewOpen and checks the clients.
#
# Needs the plugins installed (lazy.nvim data dir), rust-analyzer and
# lua-language-server (Mason).
#
# Usage: test/nvim-diffview-lsp/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CHECK="$TMP/check.lua" REPO="$TMP/repo"
readonly TIMEOUT_S=240
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then ok "$name"; else fail "$name: want '$want', got '$got'"; fi
}

write_repo() {
    mkdir -p "$REPO/src"
    printf '[package]\nname = "t"\nversion = "0.1.0"\nedition = "2021"\n' > "$REPO/Cargo.toml"
    printf 'fn main() {\n    println!("a");\n}\n' > "$REPO/src/main.rs"
    printf 'local M = {}\nreturn M\n' > "$REPO/m.lua"
    git -C "$REPO" init -q
    git -C "$REPO" add -A
    git -C "$REPO" -c user.name=t -c user.email=t@t commit -qm init
    printf 'fn main() {\n    let x = 1;\n    println!("b {x}");\n}\n' > "$REPO/src/main.rs"
    printf 'local M = {}\nM.x = 1\nreturn M\n' > "$REPO/m.lua"
}

# Writes key=value lines to $OUT.
write_check() {
    cat > "$CHECK" <<EOF
local res = {}
local function put(k, v) table.insert(res, k .. "=" .. tostring(v)); vim.fn.writefile(res, "$OUT") end
vim.defer_fn(function() put("error", "timeout"); vim.cmd("qa!") end, ($TIMEOUT_S - 10) * 1000)
local function clients(name) return #vim.lsp.get_clients({ name = name }) end

vim.cmd("edit $REPO/src/main.rs")
vim.cmd("edit $REPO/m.lua")
local ready = vim.wait(90000, function() return clients("rust-analyzer") > 0 and clients("lua_ls") > 0 end, 200)
put("servers_before", ready)

vim.cmd("DiffviewOpen")
-- diffview opens the first entry's buffers asynchronously.
vim.wait(10000, function()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_get_name(b):match("^diffview://.*:0:/") then return true end
  end
  return false
end, 100)
-- Both files' diffs, so both index buffers exist.
for _ = 1, 2 do
  pcall(require("diffview.actions").select_next_entry)
  vim.wait(3000)
end
vim.wait(5000)

-- Back to the diffview tab with the cursor in the Rust file, as after a
-- look at another tab: diffview's view_enter hook runs.
local rs_win
for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
  if vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(w)) == "$REPO/src/main.rs" then rs_win = w end
end
if not rs_win then
  pcall(require("diffview.actions").select_prev_entry)
  vim.wait(3000)
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(w)) == "$REPO/src/main.rs" then rs_win = w end
  end
end
put("rust_window_found", rs_win ~= nil)
if rs_win then vim.api.nvim_set_current_win(rs_win) end
vim.cmd("tabprevious")
vim.cmd("tabnext")
vim.wait(3000)

put("rust_analyzer_running", clients("rust-analyzer") > 0)
put("lua_ls_running", clients("lua_ls") > 0)
local on_diffview = {}
for _, b in ipairs(vim.api.nvim_list_bufs()) do
  if vim.api.nvim_buf_get_name(b):match("^diffview://") then
    for _, c in ipairs(vim.lsp.get_clients({ bufnr = b })) do table.insert(on_diffview, c.name) end
  end
end
put("clients_on_diffview_buffers", table.concat(on_diffview, ","))
local rs = vim.fn.bufnr("$REPO/src/main.rs")
put("working_tree_rust_attached", #vim.lsp.get_clients({ bufnr = rs, name = "rust-analyzer" }) > 0)
put("diagnostics_enabled", vim.diagnostic.is_enabled() and vim.g.diagnostics_active ~= false)

vim.cmd("DiffviewClose")
vim.wait(2000)
put("rust_analyzer_after_close", clients("rust-analyzer") > 0)
vim.cmd("qa!")
EOF
}

value() { sed -n "s/^$1=//p" "$OUT"; }

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v rust-analyzer >/dev/null || { echo "SKIP: rust-analyzer not installed"; exit 0; }
    write_repo
    write_check

    : > "$OUT"
    (cd "$REPO" && timeout "$TIMEOUT_S" nvim --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1) || true

    expect "no error" "" "$(value error)"
    expect "rust-analyzer and lua_ls started" "true" "$(value servers_before)"
    expect "the diff shows the working-tree main.rs" "true" "$(value rust_window_found)"
    expect "rust-analyzer still running with diffview open" "true" "$(value rust_analyzer_running)"
    expect "lua_ls still running with diffview open" "true" "$(value lua_ls_running)"
    expect "working-tree buffer in the diff keeps rust-analyzer" "true" "$(value working_tree_rust_attached)"
    expect "no client on diffview:// buffers" "" "$(value clients_on_diffview_buffers)"
    expect "diagnostics stay enabled" "true" "$(value diagnostics_enabled)"
    expect "rust-analyzer running after DiffviewClose" "true" "$(value rust_analyzer_after_close)"
    exit "$FAILED"
}

main "$@"
