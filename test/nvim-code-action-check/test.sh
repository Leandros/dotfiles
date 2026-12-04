#!/usr/bin/env bash
#
# `<leader>ca` in a Rust buffer after an edit above a cargo check warning.
# rust-analyzer keeps cargo check fixes at the positions of the last check
# and does not move them on edits; only a save re-runs the check. So the
# mapping saves, waits for the check without blocking nvim (a status in the
# statusline meanwhile), then opens the list: the fix must be offered at the
# warning's new position. The old code waited in vim.wait (nvim froze up to
# 10 s), or did not save (no fix).
#
# Also: no Normal-mode `ca` mapping in Rust buffers (it took `caw`, `ca(`).
#
# Needs the plugins installed (lazy.nvim data dir), rust-analyzer, cargo.
#
# Usage: test/nvim-code-action-check/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CHECK="$TMP/check.lua" CRATE="$TMP/crate"
# rustc's while_true fix ("use `loop`: `loop`"); rust-analyzer's own
# "Convert while to loop" assist does not count.
# shellcheck disable=SC2016 # Backticks are the title's, not a command.
readonly WANT_TITLE='use `loop`'
# The mapping must return at once; the old code froze in vim.wait.
readonly MAX_CALL_MS=200
readonly TIMEOUT_S=300
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then ok "$name"; else fail "$name: want '$want', got '$got'"; fi
}

write_crate() {
    mkdir -p "$CRATE/src"
    printf '[package]\nname = "t"\nversion = "0.1.0"\nedition = "2021"\n' > "$CRATE/Cargo.toml"
    cat > "$CRATE/src/main.rs" <<'EOF'
fn main() {
    while true {
        break;
    }
}
EOF
}

# Writes key=value lines to $OUT.
write_check() {
    cat > "$CHECK" <<EOF
local res = {}
local function put(k, v) table.insert(res, k .. "=" .. tostring(v)); vim.fn.writefile(res, "$OUT") end
local function finish() vim.cmd("qa!") end
vim.defer_fn(function() put("error", "timeout"); finish() end, ($TIMEOUT_S - 10) * 1000)

vim.cmd("edit $CRATE/src/main.rs")
if not vim.wait(60000, function() return #vim.lsp.get_clients({ bufnr = 0, name = "rust-analyzer" }) > 0 end, 200) then
  put("error", "no client"); return finish()
end
local client = vim.lsp.get_clients({ bufnr = 0, name = "rust-analyzer" })[1]
put("ca_map", vim.fn.maparg("ca", "n") == "" and "none" or vim.fn.maparg("ca", "n"))

-- The first check's warning, at line 2 (0-based 1).
local push_ns = vim.lsp.diagnostic.get_namespace(client.id, false)
local function warned()
  for _, d in ipairs(vim.diagnostic.get(0, { namespace = push_ns })) do
    if d.message:find("loop") then return d end
  end
end
vim.cmd("silent write")
if not vim.wait(180000, function() return warned() ~= nil end, 200) then
  put("error", "no cargo check warning"); return finish()
end

-- Two lines above the warning, unsaved: it moves to line 4.
vim.api.nvim_buf_set_lines(0, 1, 1, false, { "    let _a = 1;", "    let _b = 2;" })
vim.api.nvim_win_set_cursor(0, { 4, 4 })

local titles
vim.ui.select = function(items, opts)
  titles = {}
  for _, item in ipairs(items) do table.insert(titles, opts.format_item(item)) end
end
local rhs = vim.fn.maparg("<leader>ca", "n", false, true).rhs:gsub("^<[Cc][Mm][Dd]>", ""):gsub("<[Cc][Rr]>$", "")
local t0 = vim.uv.hrtime()
vim.cmd(rhs)
put("call_ms_ok", (vim.uv.hrtime() - t0) / 1e6 < $MAX_CALL_MS)
put("status_while_waiting", _G.code_action_status and _G.code_action_status() ~= "")

if not vim.wait(180000, function() return titles ~= nil end, 100) then
  put("error", "no list"); return finish()
end
put("saved", not vim.bo.modified)
local offered = false
for _, t in ipairs(titles) do
  if vim.startswith(t, "$WANT_TITLE") then offered = true end
end
put("fix_offered", offered)
put("status_after", _G.code_action_status and _G.code_action_status() or "missing")
finish()
EOF
}

value() { sed -n "s/^$1=//p" "$OUT"; }

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v rust-analyzer >/dev/null || { echo "SKIP: rust-analyzer not installed"; exit 0; }
    write_crate
    write_check

    : > "$OUT"
    (cd "$CRATE" && timeout "$TIMEOUT_S" nvim --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1) || true

    expect "no error" "" "$(value error)"
    expect "no Normal-mode ca mapping in a Rust buffer" "none" "$(value ca_map)"
    expect "<leader>ca returns at once (< ${MAX_CALL_MS} ms)" "true" "$(value call_ms_ok)"
    expect "status shown while cargo check runs" "true" "$(value status_while_waiting)"
    expect "buffer saved before the list" "true" "$(value saved)"
    expect "fix '$WANT_TITLE' offered at the new position" "true" "$(value fix_offered)"
    expect "status cleared when the list opens" "" "$(value status_after)"
    exit "$FAILED"
}

main "$@"
