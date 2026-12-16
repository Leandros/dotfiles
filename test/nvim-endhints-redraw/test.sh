#!/usr/bin/env bash
#
# Inlay hints at the line ends (nvim-lsp-endhints) must redraw only the lines
# whose hints changed. endhints clears all its marks and sets them again for
# every textDocument/inlayHint response, and nvim answers each edit and each
# refresh with the hints of the whole buffer: every line of every window on
# the buffer was redrawn (with tree-sitter highlighting) twice per key, about
# 15 ms each in a 2000-line Rust file.
#
# Runs the repo's .vim.init.lua headless with an in-process LSP server that
# sends inlay hints for lines "h<n> ..." (parameter hint "p<n>:"), and one
# line with two parameters and a type. Counts the redrawn lines with a
# decoration provider (on_line).
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-endhints-redraw/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CHECK="$TMP/check.lua"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

cat > "$CHECK" <<'EOF'
local OUT = os.getenv("OUT")
local res = {}
local function put(k, v) table.insert(res, k .. "=" .. tostring(v)); vim.fn.writefile(res, OUT) end
vim.defer_fn(function() put("error", "timeout"); vim.cmd("qa!") end, 20000)

local HINT_LINES = 15
local ns = vim.api.nvim_create_namespace("lspEndhints")

-- The server: hints from the document text, with label overrides and
-- removals by line number.
local text = {}
local labels, removed = {}, {}
local dispatch
local function hints()
  local list = {}
  for row, line in ipairs(text) do
    local n = line:match("^h(%d+)")
    if n and line:match("two") then
      table.insert(list, { position = { line = row - 1, character = 2 }, label = "a:", kind = 2 })
      table.insert(list, { position = { line = row - 1, character = 5 }, label = "b:", kind = 2 })
      table.insert(list, { position = { line = row - 1, character = 9 }, label = ": u32", kind = 1 })
    elseif n and not removed[n] then
      table.insert(list, { position = { line = row - 1, character = 0 }, label = labels[n] or ("p" .. n .. ":"), kind = 2 })
    end
  end
  return list
end
local function server(dispatchers)
  dispatch = dispatchers
  local closing, id = false, 0
  return {
    request = function(method, params, callback)
      id = id + 1
      local result = nil
      if method == "initialize" then
        result = { capabilities = { inlayHintProvider = true, textDocumentSync = { openClose = true, change = 1 } } }
      elseif method == "textDocument/inlayHint" then
        result = hints()
      end
      vim.schedule(function() callback(nil, result) end)
      return true, id
    end,
    notify = function(method, params)
      if method == "textDocument/didOpen" then text = vim.split(params.textDocument.text, "\n") end
      if method == "textDocument/didChange" then text = vim.split(params.contentChanges[1].text, "\n") end
      return true
    end,
    is_closing = function() return closing end,
    terminate = function() closing = true end,
  }
end

local function marks_by_row(buf)
  local rows = {}
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
    local t = {}
    for _, c in ipairs(m[4].virt_text or {}) do t[#t + 1] = c[1] end
    rows[m[2]] = rows[m[2]] or {}
    table.insert(rows[m[2]], { id = m[1], text = table.concat(t) })
  end
  return rows
end

-- Lines redrawn, by row.
local drawn = {}
local probe = vim.api.nvim_create_namespace("endhints_redraw_probe")
vim.api.nvim_set_decoration_provider(probe, {
  on_win = function() return true end,
  on_line = function(_, _, _, row) drawn[row] = true end,
})
-- Hint lines (0 .. HINT_LINES-1) a refresh redraws, as "3,7".
local function refresh_and_count(buf, want_row, want_text, cb)
  vim.cmd("redraw")
  drawn = {}
  vim.schedule(function() dispatch.server_request("workspace/inlayHint/refresh", nil) end)
  local function check(tries)
    local m = marks_by_row(buf)[want_row]
    local done = want_text == nil and m == nil or (m and m[1].text == want_text)
    if not done and tries < 100 then return vim.defer_fn(function() check(tries + 1) end, 20) end
    -- The unchanged case has nothing to wait for: give the response time.
    vim.defer_fn(function()
      vim.cmd("redraw")
      local rows = {}
      for row = 0, HINT_LINES - 1 do if drawn[row] then rows[#rows + 1] = row end end
      cb(table.concat(rows, ","))
    end, 200)
  end
  check(0)
end

local lines = {}
for n = 0, HINT_LINES - 1 do lines[#lines + 1] = n == 3 and "h3 two" or ("h" .. n .. " = value") end
for _ = 1, 5 do lines[#lines + 1] = "plain" end
vim.cmd("enew")
local buf = vim.api.nvim_get_current_buf()
vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
-- No line with hints under the cursor (CursorHold redraws there).
vim.api.nvim_win_set_cursor(0, { #lines, 0 })
vim.lsp.start({ name = "fakehints", cmd = server, root_dir = vim.fn.getcwd() }, { bufnr = buf })

local function wait(pred, cb, tries)
  tries = tries or 0
  if pred() or tries > 200 then return cb() end
  vim.defer_fn(function() wait(pred, cb, tries + 1) end, 20)
end

wait(function() return marks_by_row(buf)[HINT_LINES - 1] ~= nil end, function()
  local m = marks_by_row(buf)
  put("text_1", m[1] and m[1][1].text)
  put("text_3", m[3] and m[3][1].text)
  put("marks", #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}))

  -- One hint changes: only its line.
  labels["7"] = "q:"
  refresh_and_count(buf, 7, "↳ q", function(changed)
    put("changed_rows", changed)
    put("text_7", marks_by_row(buf)[7] and marks_by_row(buf)[7][1].text)

    -- Nothing changes: no line, the same marks.
    local ids = vim.tbl_map(function(x) return x[1] end, vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}))
    refresh_and_count(buf, 7, "↳ q", function(same)
      put("same_rows", same)
      local now = vim.tbl_map(function(x) return x[1] end, vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}))
      put("same_ids", vim.deep_equal(ids, now))

      -- A hint goes away: only its line, and its mark is gone.
      removed["10"] = true
      refresh_and_count(buf, 10, nil, function(gone)
        put("removed_rows", gone)
        put("mark_10", marks_by_row(buf)[10] and marks_by_row(buf)[10][1].text or "none")
        do

          -- A deleted line moves its mark onto the next line: one mark per
          -- line, with that line's hint.
          vim.api.nvim_buf_set_lines(buf, 5, 6, false, {})
          wait(function() local r = marks_by_row(buf)[5]; return r and #r == 1 and r[1].text == "↳ p6" end, function()
            local bad = {}
            for row, ms in pairs(marks_by_row(buf)) do
              local n = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]:match("^h(%d+)")
              local want = n == "3" and "↳ a, b ⮜ u32" or n == "7" and "↳ q" or n and ("↳ p" .. n)
              if #ms ~= 1 or ms[1].text ~= want then bad[#bad + 1] = row .. ":" .. #ms .. ":" .. ms[1].text end
            end
            put("after_delete_bad", #bad == 0 and "none" or table.concat(bad, " "))
            vim.cmd("qa!")
          end)
        end
      end)
    end)
  end)
end)
EOF

command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
: > "$OUT"
timeout 40 env OUT="$OUT" nvim --headless -u "$INIT" \
    --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 500)" \
    > /dev/null 2>&1 || true

value() { sed -n "s/^$1=//p" "$OUT"; }
check() { # description, expected, actual
    if [[ "$2" == "$3" ]]; then ok "$1"; else fail "$1: want '$2', got '$3'"; fi
}
[[ -z "$(value error)" ]] || fail "check: $(value error)"
check "parameter hint" "↳ p1" "$(value text_1)"
check "parameters and a type on one line" "↳ a, b ⮜ u32" "$(value text_3)"
check "one mark per hint line" 15 "$(value marks)"
check "one changed hint: its new text" "↳ q" "$(value text_7)"
check "one changed hint: hint lines redrawn" 7 "$(value changed_rows)"
check "no change: hint lines redrawn" "" "$(value same_rows)"
check "no change: same marks" true "$(value same_ids)"
check "hint removed: its mark is gone" none "$(value mark_10)"
check "hint removed: hint lines redrawn" 10 "$(value removed_rows)"
check "line deleted: one mark per line, with its hint" none "$(value after_delete_bad)"
exit "$FAILED"
