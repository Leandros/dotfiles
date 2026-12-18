#!/usr/bin/env bash
#
# Inlay hints are requested once per buffer when its changes stop, not at
# every change. nvim requests the hints of the whole buffer at each change,
# and at each refresh from the server once per window on the buffer:
# rust-analyzer refreshes after each change, so with a file in two windows
# four requests went out per key. In a 2000-line Rust file each answer is
# 460 KiB to decode and draw: about 35 ms of work per key, and typing lagged.
#
# Runs the repo's .vim.init.lua headless with an in-process LSP server that
# counts textDocument/inlayHint requests and asks for a refresh after each
# change, as rust-analyzer does. Shows the buffer in two windows, makes five
# changes 200 ms apart (typing speed) and counts the requests once they stop.
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-inlay-hint-delay/test.sh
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

local CHANGES = 5
-- Above nvim's didChange batching (150 ms): each change reaches the server.
local CHANGE_GAP_MS = 200
local QUIET_MS = 1000
local ns = vim.api.nvim_create_namespace("lspEndhints")

-- Hint requests per file; a refresh request after each change.
local requests = {}
local function server(dispatchers)
  local closing, id = false, 0
  return {
    request = function(method, params, callback)
      id = id + 1
      local result = nil
      if method == "initialize" then
        result = { capabilities = { inlayHintProvider = true, textDocumentSync = { openClose = true, change = 1 } } }
      elseif method == "textDocument/inlayHint" then
        local file = vim.fn.fnamemodify(vim.uri_to_fname(params.textDocument.uri), ":t")
        requests[file] = (requests[file] or 0) + 1
        result = { { position = { line = 0, character = 0 }, label = "n:", kind = 2 } }
      end
      vim.schedule(function() callback(nil, result) end)
      return true, id
    end,
    notify = function(method)
      if method == "textDocument/didChange" then
        vim.schedule(function() dispatchers.server_request("workspace/inlayHint/refresh", nil) end)
      end
      return true
    end,
    is_closing = function() return closing end,
    terminate = function() closing = true end,
  }
end

local dir = vim.fn.tempname()
vim.fn.mkdir(dir, "p")
vim.fn.writefile({ "first line", "second line" }, dir .. "/a.txt")
vim.fn.writefile({ "other file" }, dir .. "/b.txt")
vim.cmd("edit " .. dir .. "/a.txt")
local a = vim.api.nvim_get_current_buf()
vim.cmd("vsplit")
vim.cmd("vsplit " .. dir .. "/b.txt")
local b = vim.api.nvim_get_current_buf()
local client_id = vim.lsp.start({ name = "fakehints", cmd = server, root_dir = dir }, { bufnr = a })
vim.lsp.buf_attach_client(b, client_id)

local function marks(buf) return #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}) end
local function wait(pred, cb, tries)
  tries = tries or 0
  if pred() or tries > 200 then return cb() end
  vim.defer_fn(function() wait(pred, cb, tries + 1) end, 20)
end

wait(function() return marks(a) > 0 and marks(b) > 0 end, function()
  put("first_hints", marks(a) .. "," .. marks(b))
  vim.defer_fn(function()
    requests = {}
    local n = 0
    local function change()
      n = n + 1
      vim.api.nvim_buf_set_lines(a, 1, 2, false, { "second line " .. n })
      if n < CHANGES then return vim.defer_fn(change, CHANGE_GAP_MS) end

      vim.defer_fn(function()
        put("after_a", requests["a.txt"] or 0)
        put("after_b", requests["b.txt"] or 0)
        put("hints_after", marks(a))
        vim.cmd("qa!")
      end, QUIET_MS)
    end
    change()
  end, QUIET_MS)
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
check "hints shown at attach in both files" "1,1" "$(value first_hints)"
check "five changes: one request for the file when they stop" 1 "$(value after_a)"
check "five refreshes: one request for the other file" 1 "$(value after_b)"
check "hints still shown after the changes" 1 "$(value hints_after)"

# The timer fires while the main loop is busy: its scheduled callback has
# not run when the next request restarts the same timer, and the timer
# fires again before either callback runs. The callbacks closed the timer
# twice ("handle ... is already closing") and sent the first request's
# params. One request with the latest params must go out, without error.
cat > "$TMP/race.lua" <<'EOF'
local OUT = os.getenv("OUT")
local res = {}
local function put(k, v) table.insert(res, k .. "=" .. tostring(v)); vim.fn.writefile(res, OUT) end
vim.defer_fn(function() put("error", "timeout"); vim.cmd("qa!") end, 20000)

-- The end line of each hint request's range.
local sent = {}
local function server()
  local closing, id = false, 0
  return {
    request = function(method, params, callback)
      id = id + 1
      local result = nil
      if method == "initialize" then
        result = { capabilities = { inlayHintProvider = true, textDocumentSync = { openClose = true, change = 1 } } }
      elseif method == "textDocument/inlayHint" then
        table.insert(sent, params.range["end"].line)
        result = {}
      end
      vim.schedule(function() callback(nil, result) end)
      return true, id
    end,
    notify = function() return true end,
    is_closing = function() return closing end,
    terminate = function() closing = true end,
  }
end

local dir = vim.fn.tempname()
vim.fn.mkdir(dir, "p")
vim.fn.writefile({ "first line", "second line", "third line" }, dir .. "/a.txt")
vim.cmd("edit " .. dir .. "/a.txt")
local buf = vim.api.nvim_get_current_buf()
local client = assert(vim.lsp.get_client_by_id(vim.lsp.start({ name = "fakehints", cmd = server, root_dir = dir })))

local DELAY_MS = 300
local function params(last)
  return { textDocument = { uri = vim.uri_from_bufnr(buf) }, range = { start = { line = 0, character = 0 }, ["end"] = { line = last, character = 0 } } }
end
-- Lets the due timer fire; its scheduled callback waits.
local function fire()
  vim.uv.sleep(DELAY_MS + 100)
  vim.wait(50, function() return false end, 10, true)
end

vim.defer_fn(function()
  sent = {}
  client:request("textDocument/inlayHint", params(1), nil, buf)
  fire()
  client:request("textDocument/inlayHint", params(2), nil, buf)
  fire()
  vim.defer_fn(function()
    put("sent", table.concat(sent, ","))
    put("errmsg", vim.v.errmsg:find("already closing") and "already closing" or "none")
    vim.cmd("qa!")
  end, 1000)
end, 1000)
EOF
: > "$OUT"
timeout 40 env OUT="$OUT" nvim --headless -u "$INIT" \
    --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$TMP/race.lua') end, 500)" \
    > /dev/null 2>&1 || true
[[ -z "$(value error)" ]] || fail "race: $(value error)"
check "timer fired twice before its callbacks: no error" none "$(value errmsg)"
check "timer fired twice before its callbacks: one request, latest params" 2 "$(value sent)"
exit "$FAILED"
