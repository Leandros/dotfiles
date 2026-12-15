#!/usr/bin/env bash
#
# The completion item whose text is in the buffer must be the one <CR>
# confirms. With SelectBehavior.Insert, nvim-cmp writes the selected item
# into the buffer through feedkeys, and while one write is pending it skips
# the next (custom_entries_view.lua, _insert: `if this.pending`): after two
# quick Tabs the buffer showed one item and another was selected, which
# Enter then put in.
#
# Opens a buffer with the repo's .vim.init.lua, registers a source with
# alpha/beta/gamma, presses Tab twice in one typeahead, then Enter, and
# checks that the buffer shows what Enter inserts. Then presses <C-n> three
# times in one typeahead and checks that the menu keeps all items: a queued
# write that ran while cmp was not suspended filtered the menu to one item.
# Then goes past the end of the list with quick <C-n>s and checks that the
# typed text is back: cmp reads it from the buffer at the next select, and a
# pending write left the last item there.
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-cmp-select/test.sh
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

cat > "$CHECK" <<EOF
local res = {}
local function put(k, v) table.insert(res, k .. "=" .. tostring(v)); vim.fn.writefile(res, "$OUT") end
vim.defer_fn(function() put("error", "timeout"); vim.cmd("qa!") end, 20000)
local cmp = require("cmp")
cmp.register_source("testwords", {
  complete = function(_, _, callback)
    callback({ { label = "alpha" }, { label = "beta" }, { label = "gamma" } })
  end,
})
vim.cmd("enew")
cmp.setup.buffer({ sources = { { name = "testwords" } } })
vim.cmd("startinsert")
vim.defer_fn(function()
  cmp.complete()
  vim.wait(2000, function() return cmp.visible() end, 20)
  -- Two Tabs in one typeahead, as from fast typing or key repeat.
  vim.api.nvim_feedkeys(vim.keycode("<Tab><Tab>"), "m", false)
  vim.defer_fn(function()
    local entry = cmp.get_selected_entry()
    put("before_enter_line", vim.api.nvim_get_current_line())
    put("before_enter_selected", entry and entry.completion_item.label or "none")
    vim.api.nvim_feedkeys(vim.keycode("<CR>"), "m", false)
    vim.defer_fn(function()
      put("after_enter_line", vim.api.nvim_buf_get_lines(0, 0, 1, false)[1])
      -- Tab, Tab and Enter in one typeahead: Enter confirms while a write
      -- is still pending. The line must be one item and stay so.
      vim.cmd("enew")
      cmp.setup.buffer({ sources = { { name = "testwords" } } })
      vim.cmd("startinsert")
      vim.defer_fn(function()
        cmp.complete()
        vim.wait(2000, function() return cmp.visible() end, 20)
        vim.api.nvim_feedkeys(vim.keycode("<Tab><Tab><CR>"), "m", false)
        vim.defer_fn(function()
          put("fast_enter_line", vim.api.nvim_buf_get_lines(0, 0, -1, false)[1])
          put("fast_enter_lines", #vim.api.nvim_buf_get_lines(0, 0, -1, false))
          -- Three <C-n> at once: a write must not run outside cmp's suspend.
          -- The queued write of the old workaround ran between the two
          -- schedule steps of cmp's release, cmp took the text as typed and
          -- filtered the menu to that one item. Its retry timer fired there
          -- only now and then; with 0 ms it fires there at every write.
          vim.cmd("enew")
          cmp.setup.buffer({ sources = { { name = "testwords" } } })
          vim.cmd("startinsert")
          local defer_fn = vim.defer_fn
          defer_fn(function()
            cmp.complete()
            vim.wait(2000, function() return cmp.visible() end, 20)
            vim.defer_fn = function(fn) return defer_fn(fn, 0) end
            vim.api.nvim_feedkeys(vim.keycode("<C-n><C-n><C-n>"), "m", false)
            defer_fn(function()
              vim.defer_fn = defer_fn
              local entry = cmp.get_selected_entry()
              put("cn_entries", #cmp.get_entries())
              put("cn_selected", entry and entry.completion_item.label or "none")
              put("cn_line", vim.api.nvim_get_current_line())
              -- Past the end of the list: cmp shows the typed text again,
              -- which it reads from the buffer at the next select. Two <C-n>
              -- at once from the last item read it while the write of the
              -- typed text was still pending, took "gamma" as typed, and
              -- the next pass to the end wrote "gamma" there.
              vim.cmd("enew")
              cmp.setup.buffer({ sources = { { name = "testwords" } } })
              vim.cmd("startinsert")
              defer_fn(function()
                cmp.complete()
                vim.wait(2000, function() return cmp.visible() end, 20)
                vim.api.nvim_feedkeys(vim.keycode("<C-n><C-n><C-n>"), "m", false)
                defer_fn(function()
                  vim.api.nvim_feedkeys(vim.keycode("<C-n><C-n>"), "m", false)
                  defer_fn(function()
                    vim.api.nvim_feedkeys(vim.keycode("<C-n><C-n><C-n>"), "m", false)
                    defer_fn(function()
                      local e = cmp.get_selected_entry()
                      put("end_selected", e and e.completion_item.label or "none")
                      put("end_line", vim.api.nvim_get_current_line())
                      vim.cmd("qa!")
                    end, 400)
                  end, 400)
                end, 400)
              end, 200)
            end, 600)
          end, 200)
        end, 800)
      end, 200)
    end, 500)
  end, 500)
end, 200)
EOF

command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
: > "$OUT"
timeout 30 nvim --headless -u "$INIT" \
    --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 500)" \
    > /dev/null 2>&1 || true

value() { sed -n "s/^$1=//p" "$OUT"; }
before="$(value before_enter_line)"
selected="$(value before_enter_selected)"
after="$(value after_enter_line)"
[[ -z "$(value error)" ]] || fail "check: $(value error)"
echo "      buffer before Enter: '$before', selected: '$selected', after Enter: '$after'"
# cmp sorts the items itself: compare with what is selected, not with a label.
if [[ "$selected" == alpha || "$selected" == beta || "$selected" == gamma ]]; then
    ok "two Tabs select an item ($selected)"
else
    fail "two Tabs selected '$selected'"
fi
if [[ "$after" == "$selected" ]]; then ok "Enter inserts the selected item"; else fail "Enter inserted '$after', selected was '$selected'"; fi
if [[ -z "$before" || "$before" == "$selected" ]]; then
    ok "the buffer shows no other item than the selected one"
else
    fail "buffer showed '$before' while '$selected' was selected"
fi
fast="$(value fast_enter_line)"
if [[ "$fast" =~ ^(alpha|beta|gamma)$ && "$(value fast_enter_lines)" == 1 ]]; then
    ok "Tab Tab Enter at once: one item ($fast), no later write"
else
    fail "Tab Tab Enter at once: line '$fast', $(value fast_enter_lines) lines"
fi
cn_selected="$(value cn_selected)"
if [[ "$(value cn_entries)" == 3 && "$cn_selected" =~ ^(alpha|beta|gamma)$ && "$(value cn_line)" == "$cn_selected" ]]; then
    ok "three <C-n> at once: menu keeps all items, $cn_selected selected and in the buffer"
else
    fail "three <C-n> at once: $(value cn_entries) items, selected '$cn_selected', line '$(value cn_line)'"
fi
if [[ "$(value end_selected)" == none && -z "$(value end_line)" ]]; then
    ok "past the end of the list: the typed text (empty) is back"
else
    fail "past the end of the list: selected '$(value end_selected)', line '$(value end_line)', want none and ''"
fi
exit "$FAILED"
