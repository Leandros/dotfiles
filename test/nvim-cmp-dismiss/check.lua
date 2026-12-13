-- Run by test.sh inside nvim; writes name=value lines to $CMP_DISMISS_OUT.
local out = vim.env.CMP_DISMISS_OUT
local STEP_MS = 500
local res = {}
local function put(k, v)
  table.insert(res, k .. "=" .. tostring(v))
  vim.fn.writefile(res, out)
end
vim.defer_fn(function()
  put("error", "timeout")
  vim.cmd("qa!")
end, 20000)

local cmp = require("cmp")
cmp.register_source("testwords", {
  -- As tombi and lua_ls: the inserted tab (or spaces) asks for completion by itself.
  get_trigger_characters = function() return { "\t", " " } end,
  complete = function(_, _, callback) callback({ { label = "alpha" }, { label = "alpine" } }) end,
})
vim.cmd("enew")
vim.bo.expandtab = false
cmp.setup.buffer({ sources = { { name = "testwords" } } })

-- Each step: keys, then a name to record the menu and the line under.
local steps = {
  { "al", "word" },
  { "<C-j>", "dismissed" },
  { "<Tab>", "tab" },
  { "<Tab>", "second_tab" },
  { "<BS>" },
  { "<C-j>" },
  { "al" },
  { "<C-j>" },
  { "p", "typed" },
  { "<C-j>" },
  { "<Esc>a", "reentered" },
  { "<Tab>", "reentered_tab" },
  { "<C-j>" },
  { "<Esc>:set expandtab<CR>o" },
  { "al" },
  { "<C-j>" },
  { "<Tab>", "spaces" },
  { " ", "space_key" },
}

local function run(i)
  local step = steps[i]
  if not step then return vim.cmd("qa!") end
  vim.api.nvim_feedkeys(vim.keycode(step[1]), "t", false)
  vim.defer_fn(function()
    if step[2] then
      put(step[2] .. "_menu", cmp.visible())
      put(step[2] .. "_line", (vim.api.nvim_get_current_line():gsub("\t", "<T>")))
    end
    run(i + 1)
  end, STEP_MS)
end

vim.cmd("startinsert")
vim.defer_fn(function() run(1) end, 200)
