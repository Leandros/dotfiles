#!/usr/bin/env bash
#
# Starts nvim headless with the repo's .vim.init.lua, adds a cursor on each
# of four lines with vim-visual-multi (Ctrl+h) and types the number keys.
# Ctrl+a / Ctrl+x number the cursors (first unchanged, then +1, +2, ...);
# g Ctrl+a / g Ctrl+x add the same delta at every cursor. After Ctrl+c
# (exit), Ctrl+a is Vim's own increment again.
#
# The VM leader is `,`, also floaterm's prefix: while VM runs, floaterm's
# `,` maps are gone and which-key's popup on `,` shows VM's commands, with
# a "case conversion" group (`,C` + letter); after the exit, floaterm's
# maps and popup are back. `, C S` with a pause after `,` (longer than
# 'timeoutlen') converts to SNAKE_UPPERCASE: which-key waits.
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-visual-multi/test.sh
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

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then
        ok "$name"
    else
        fail "$name: want '$want', got '$got'"
    fi
}

# Writes one line per case: "<name>=<buffer lines joined by ,>".
write_check() {
    cat > "$CHECK" <<EOF
local results = {}
local cursors = { "<C-h>", "<C-h>", "<C-h>" }

-- One feed per key: visual-multi starts and updates with timers.
local function run(name, start, keys)
  vim.cmd("enew!")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { start, start, start, start })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  for _, k in ipairs(keys) do
    vim.api.nvim_feedkeys(vim.keycode(k), "mx", false)
    vim.wait(150)
  end
  local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), ",")
  results[#results + 1] = name .. "=" .. text
  if vim.b.visual_multi then
    vim.api.nvim_feedkeys(vim.keycode("<C-c>"), "mx", false)
    vim.wait(150)
  end
  vim.bo.modified = false
end

run("inc", "0", vim.list_extend(vim.deepcopy(cursors), { "<C-a>" }))
run("inc2", "0", vim.list_extend(vim.deepcopy(cursors), { "2<C-a>" }))
run("dec", "3", vim.list_extend(vim.deepcopy(cursors), { "<C-x>" }))
run("ginc", "0", vim.list_extend(vim.deepcopy(cursors), { "g<C-a>" }))
run("gdec", "3", vim.list_extend(vim.deepcopy(cursors), { "g<C-x>" }))
run("after", "0", vim.list_extend(vim.deepcopy(cursors), { "<C-c>", "<C-a>" }))

local function feed(keys, mode) vim.api.nvim_feedkeys(vim.keycode(keys), mode or "m", false) end
local function yes(value) return value and "yes" or "no" end

-- Text of the which-key popup windows.
local function popup()
  local text = {}
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].filetype == "wk" then vim.list_extend(text, vim.api.nvim_buf_get_lines(buf, 0, -1, false)) end
  end
  return table.concat(text, "\n")
end

-- Global Normal-mode maps under the leader, without which-key's triggers.
local function global_leader_maps()
  local count = 0
  for _, m in ipairs(vim.api.nvim_get_keymap("n")) do
    if m.lhs:sub(1, 1) == "," and not (m.desc or ""):find("which-key-trigger", 1, true) then count = count + 1 end
  end
  return count
end

local function start(lines)
  -- A failed step can leave Insert mode or VM on.
  feed("<Esc>", "nx")
  if vim.b.visual_multi then feed("<C-c>", "mx") end
  vim.cmd("enew!")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  feed("<C-h>", "mx")
end

-- which-key popups wait for keys, so each step runs from a timer: the keys
-- fed by a step are typed after it returns. { delay in ms, step }.
local steps = {
  { 0, function() start({ "FooBar = 1", "BazQux = 2" }) end },
  { 300, function() feed(",") end },
  -- A pause longer than 'timeoutlen' after the leader.
  { 1500, function() feed("CS") end },
  { 500, function()
    results[#results + 1] = "slow=" .. table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), ",")
    feed("<C-c>")
  end },
  { 300, function()
    start({ "FooBar = 1", "BazQux = 2" })
    results[#results + 1] = "global_in_vm=" .. global_leader_maps()
    feed(",")
  end },
  { 800, function()
    local text = popup()
    results[#results + 1] = "vm_popup_group=" .. yes(text:find("case conversion", 1, true))
    results[#results + 1] = "vm_popup_term=" .. yes(text:find("Terminal", 1, true))
    feed("C")
  end },
  { 800, function()
    results[#results + 1] = "case_popup=" .. yes(popup():find("SNAKE_UPPERCASE", 1, true))
    feed("<Esc>")
  end },
  { 300, function() feed("<C-c>") end },
  { 300, function()
    local m = vim.fn.maparg(",a", "n", false, true)
    results[#results + 1] = "after_rhs=" .. yes((m.rhs or ""):find("FloatermNew", 1, true))
    results[#results + 1] = "case_map_after=" .. yes(vim.fn.maparg(",CS", "n") ~= "")
    feed(",")
  end },
  { 800, function()
    local text = popup()
    results[#results + 1] = "term_popup_term=" .. yes(text:find("New Terminal", 1, true))
    results[#results + 1] = "term_popup_group=" .. yes(text:find("case conversion", 1, true))
    feed("<Esc>")
  end },
}

local function finish()
  local f = io.open("$OUT", "w")
  f:write(table.concat(results, "\n"), "\n")
  f:close()
  vim.cmd("qa!")
end

local function step(i)
  if i > #steps then return vim.defer_fn(finish, 300) end
  vim.defer_fn(function()
    steps[i][2]()
    step(i + 1)
  end, steps[i][1])
end

step(1)
EOF
}

result() { sed -n "s/^$1=//p" "$OUT"; }

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    write_check

    : > "$OUT"
    timeout 60 nvim --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 2000)" \
        > /dev/null 2>&1 || true

    expect "Ctrl+a numbers the cursors" "0,1,2,3" "$(result inc)"
    expect "2 Ctrl+a numbers in steps of 2" "0,2,4,6" "$(result inc2)"
    expect "Ctrl+x numbers down" "3,2,1,0" "$(result dec)"
    expect "g Ctrl+a adds 1 at every cursor" "1,1,1,1" "$(result ginc)"
    expect "g Ctrl+x subtracts 1 at every cursor" "2,2,2,2" "$(result gdec)"
    expect "after exit, Ctrl+a is Vim's increment (cursor on the last line)" "0,0,0,1" "$(result after)"

    expect "leader , then C S after a pause converts to SNAKE_UPPERCASE" "FOO_BAR = 1,BAZ_QUX = 2" "$(result slow)"
    expect "no global , maps while VM runs" "0" "$(result global_in_vm)"
    expect "VM popup on , shows the case conversion group" "yes" "$(result vm_popup_group)"
    expect "VM popup on , shows no floaterm entries" "no" "$(result vm_popup_term)"
    expect "popup on , C lists the case targets" "yes" "$(result case_popup)"
    expect "after exit, ,a is floaterm's again" "yes" "$(result after_rhs)"
    expect "after exit, the case maps are gone" "no" "$(result case_map_after)"
    expect "after exit, popup on , shows floaterm entries" "yes" "$(result term_popup_term)"
    expect "after exit, popup on , shows no case conversion group" "no" "$(result term_popup_group)"

    exit "$FAILED"
}

main "$@"
