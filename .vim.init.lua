-- Start LSP with :LspStart lua_ls
vim.cmd([[ set nocompatible ]])
vim.cmd([[ filetype on ]])

-- Docs:
-- * https://github.com/nanotee/nvim-lua-guide
-- * https://neovim.io/doc/user/lua-guide.html
-- * https://www.notonlycode.org/neovim-lua-config/

-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
---@diagnostic disable-next-line: undefined-field
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Make sure to setup `mapleader` and `maplocalleader` before plugins load
vim.keymap.set("n", "<SPACE>", "<Nop>", { noremap = true })
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Python paths
if vim.fn.has("win32") == 1 or vim.fn.has("win16") == 1 then
  vim.g.python3_host_prog = vim.env.LOCALAPPDATA .. '\\Python\\bin\\python3'
else
  local venv_path = vim.fn.stdpath("data") .. "/python3-venv"
  if vim.fn.filereadable(venv_path .. "/bin/python3") == 0 then
    print("Python3 VENV not created, run: python3 -m venv " .. venv_path)
    print("source the venv: . " .. venv_path .. "/bin/activate")
    print("install pynvim: pip install pynvim")
    print("falling back to system python")
    vim.g.python3_host_prog = "python3"
  else
    vim.g.python3_host_prog = venv_path .. "/bin/python3"
  end
end

-- Ugly workaround until vim fixes
if vim.fn.has("python3") == 1 then vim.cmd("silent! python3 1") end

-- Check whether we're running on a remote session/linux box.
vim.g["isRemoteSession"] = vim.env.STY == ""
vim.g["isDevDsk"] = vim.startswith(vim.fn.hostname(), "dev-dsk")

-- Exception for AL2 - prefer the manually installed rust-analyzer
if vim.g["isDevDsk"] then vim.env.PATH = os.getenv("HOME") .. "/.cargo/bin:" .. vim.env.PATH end

-- Configuration
vim.g["has_navigator"] = 0

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                    Language / Shell                     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.o.langmenu = "en_US.UTF-8"
-- equivalent to: let $LANG='en_US'
vim.env.LANG = "en_US"

-- Set the default shell
if vim.fn.has("win32") == 1 or vim.fn.has("win16") == 1 then
  vim.cmd([[
    source $VIMRUNTIME/delmenu.vim
    source $VIMRUNTIME/menu.vim
  ]])
  vim.o.shell = "cmd.exe"
  vim.o.shellcmdflag = "/C"
else
  vim.o.shell = vim.env.SHELL
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                         General                         ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.o.fileencoding = "utf-8"
vim.o.encoding = "utf-8"
vim.o.cursorline = true
vim.o.ttyfast = true
vim.o.emoji = true
-- On Linux, yank to both PRIMARY (middle-click) and CLIPBOARD (Ctrl+V); `p`
-- reads CLIPBOARD. Elsewhere both registers are the same system clipboard.
if vim.uv.os_uname().sysname == "Linux" then
  vim.opt.clipboard:append({ "unnamed", "unnamedplus" })
else
  vim.opt.clipboard:append("unnamed")
end

-- In tmux without a display (ssh), nvim's tmux provider ran `tmux
-- refresh-client -l` before each paste (and yankstack reads `+` on each
-- yank): tmux asks the terminal for its clipboard (OSC 52). WezTerm and
-- Alacritty (osc52 "OnlyCopy") never answer, and tmux 3.8 then holds each
-- Escape for 500 ms for 5 s, so Escape + key became Alt+key. Only ghostty
-- (`clipboard-read = allow`) answers: ask only a ghostty client.
local function env_set(name) return (vim.env[name] or "") ~= "" end
local tmux_only = env_set("TMUX") and not env_set("DISPLAY") and not env_set("WAYLAND_DISPLAY")
-- A g:clipboard set before this file (`--cmd`, tests) stays.
if vim.g.clipboard == nil and tmux_only and vim.fn.has("mac") == 0 then
  local copy = { "tmux", "load-buffer", "-w", "-" }
  -- The 50 ms wait for the terminal's answer is from nvim's own provider.
  local paste = {
    "sh",
    "-c",
    'case "$(tmux display -p "#{client_termtype}")" in ghostty*) tmux refresh-client -l && sleep 0.05 ;; esac; tmux save-buffer -',
  }
  vim.g.clipboard = {
    name = "tmux",
    copy = { ["+"] = copy, ["*"] = copy },
    paste = { ["+"] = paste, ["*"] = paste },
    cache_enabled = 1,
  }
end

-- Over ssh without tmux or a display no tool takes a yank, and 'clipboard'
-- turns off nvim's own OSC 52. Send it with OSC 52 to the terminal at the
-- other end; a tmux there stores it and passes it on. Paste reads nvim's
-- own register: WezTerm and Alacritty do not answer OSC 52 reads (nvim
-- waits 10 s). `*` sends nothing: a yank writes `+` and `*`, and each
-- sequence would make a tmux buffer.
local ssh_only = env_set("SSH_TTY") and not env_set("TMUX") and not env_set("DISPLAY") and not env_set("WAYLAND_DISPLAY")
if vim.g.clipboard == nil and ssh_only then
  local osc52 = require("vim.ui.clipboard.osc52")
  local function paste() return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") } end
  vim.g.clipboard = {
    name = "OSC 52",
    copy = { ["+"] = osc52.copy("+"), ["*"] = function() end },
    paste = { ["+"] = paste, ["*"] = paste },
  }
end

-- Synchronized output (DEC 2026) made tmux 3.8 send about 2.5 times the
-- bytes per redraw to the terminal: scrolling a large file in splits was
-- slow. tmux before 3.8 does not pass it on.
if env_set("TMUX") then vim.o.termsync = false end

-- Typing in Select mode (snippet placeholders) deletes the selection into
-- the unnamed register, which 'clipboard' makes the system clipboard. Off
-- in Select mode, the deleted placeholder stays in nvim's own register.
local clipboard_outside_select = nil
vim.api.nvim_create_autocmd("ModeChanged", {
  group = vim.api.nvim_create_augroup("select_keeps_clipboard", {}),
  callback = function()
    local is_select = vim.v.event.new_mode:sub(1, 1) == "s"
    if is_select and clipboard_outside_select == nil then
      clipboard_outside_select = vim.o.clipboard
      vim.o.clipboard = ""
      return
    end
    if is_select or clipboard_outside_select == nil then return end
    vim.o.clipboard = clipboard_outside_select
    clipboard_outside_select = nil
  end,
})
-- Recently vim (nvim > 0.5.0) can merge signcolumn and number column into one
vim.o.signcolumn = "number"

-- kmscon (the console, TERM=kmscon) draws a beam cursor in place of the
-- character under it: underline instead of the beam in insert mode. Inside
-- tmux, tmux's override for kmscon clients does the same.
if vim.env.TERM == "kmscon" then vim.o.guicursor = vim.o.guicursor:gsub("ver25", "hor20") end

vim.cmd("syntax enable")
vim.o.hidden = true -- Hide buffer, instead of closing it.
vim.o.hlsearch = true -- Hightlight found searches.
vim.o.incsearch = true -- Show matched searches as you type.
vim.o.ignorecase = true -- Ignore case when searching.
vim.o.smartcase = true -- Ignore case if search pattern is all lowercase, case-sensitive otherwise.
vim.o.wrapscan = false -- Do not wrap when searching

-- Enable relative line numbers
vim.o.number = true -- Always show line numbers.
vim.o.relativenumber = true

vim.o.history = 1000 -- Larger command history.
vim.o.undolevels = 1000 -- Undo ALL the changes.
vim.o.visualbell = true -- Don't beep.
vim.o.errorbells = false -- Don't beep.

vim.o.backup = false -- Disable backup. set noswapfile can disable the .swp file.
vim.o.writebackup = false
vim.o.swapfile = false

-- Indentation is 4 spaces, and not a tab
vim.o.tabstop = 4 -- A tab is 4 spaces.
vim.o.softtabstop = 0 -- How tabs behave when editing
vim.o.autoindent = true -- Autoindent.
vim.o.copyindent = true -- Copy the previous indent on autoindenting.
vim.o.shiftwidth = 4 -- Number of spaces used for autoindent.
vim.o.expandtab = true -- Expand <Tab> into spaces
vim.o.smarttab = true -- Insert 'tabs' on start of line, according to shiftwidth instead of tabstop.
vim.o.scrolloff = 3 -- 3 lines of buffer above and below the cursor

-- Don't automatically insert line breaks
vim.o.textwidth = 0

-- Set mapping and key timeouts
vim.o.timeout = true
vim.o.timeoutlen = 500 -- timeout for leader key
vim.o.ttimeoutlen = 10 -- timeout for esc key
vim.o.updatetime = 300 -- 300ms of no cursor movement to trigger CursorHold

-- Show if leader key is pressed
vim.o.showcmd = true
vim.o.cmdheight = 2 -- Give more space for displaying messages.
vim.o.laststatus = 2

-- Correct backspace
vim.o.backspace = "indent,eol,start"

-- Improve breaks
vim.o.showbreak = ">>>"
vim.o.breakindent = true

-- Disable mouse
vim.o.mouse = "c"
vim.opt.sessionoptions:append("tabpages,globals") -- store tabpages and globals in session

-- Disable ZZ to close vim
vim.keymap.set("n", "Z", "<Nop>", { noremap = true })
vim.keymap.set("n", "ZZ", "<Nop>", { noremap = true })

-- Disable netrw
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- Runtime path
vim.opt.rtp:append("/opt/homebrew/opt/fzf")

-- ━━ Completion ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
-- Set completeopt to have a better completion experience
-- :help completeopt
-- menuone: popup even when there's only one match
-- noinsert: Do not insert text until a selection is made
-- noselect: Do not select, force user to select one from the menu
vim.o.completeopt = "menuone,noinsert,noselect"

-- Avoid showing extra messages when using completion
vim.opt.shortmess:append("c")

-- Show tabs / newlines (enable with `set list!`)
vim.o.listchars = 'tab:▸ ,eol:¬'


-- ━━ Undo ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
-- Write undo tree to a file to resume from next time the file is opened.
if vim.fn.has("persistent_undo") == 1 then
  vim.o.undolevels = 2000 -- The number of undo items to remember
  vim.o.undofile = true -- Save undo history to files locally
  vim.o.undodir = vim.env.HOME .. "/.vimundo" -- Set the directory of the undofile
  if not vim.fn.isdirectory(vim.fn.expand(vim.o.undodir)) then vim.fn.mkdir(vim.fn.expand(vim.o.undodir), "p") end
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                       Performance                       ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.g.loaded_matchparen = 1 -- Don't show matching parens.
vim.o.showmatch = false -- Don't show matching braces.
vim.g.matchparen_timeout = 2
vim.g.matchparen_insert_timeout = 2

-- Syntax highlighting for lua in .vimrc
vim.g.vimsyn_embed = "l"

-- Not required anymore.
vim.o.lazyredraw = false

-- Disable syntax highlighting long lines
vim.o.synmaxcol = 300

-- Disable syntax highlighting in large files
vim.api.nvim_create_autocmd({ "BufReadPre" }, {
  pattern = "*",
  command = 'if getfsize(expand("%")) > 10000000 | set syntax=OFF | endif',
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                    Buffer switching                     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- Improve :b switch menu
-- vim.o.wildchar = vim.api.nvim_replace_termcodes("<Tab>", true, true, true)
-- vim.o.wildchar = vim.fn.char2nr("<Tab>")
vim.cmd("set wildchar=<Tab>")
vim.o.wildmenu = true
vim.o.wildmode = "full"

-- Jump to buffers with Ngb
-- let c = 1
-- while c <= 99
--   execute "nnoremap " . c . "gb :" . c . "b\<CR>"
--   let c += 1
-- endwhile

-- Cygwin cursor fix.
vim.cmd([[
  let &t_ti.="\e[1 q"
  let &t_SI.="\e[5 q"
  let &t_EI.="\e[1 q"
  let &t_te.="\e[0 q"
]])

-- When running as diff.
if vim.api.nvim_get_option_value("diff", { scope = "global" }) then
  vim.o.modifiable = true
  vim.o.readonly = false
  --   if tabpagenr('$') == 1
  --     nnoremap ZZ :wqall<cr>
  --   endif
end

-- C-I acting as Tab replacement
if vim.env.TERM == "screen-256color" then
  vim.cmd([[
    autocmd UIEnter * if v:event.chan ==# 0 | call chansend(v:stderr, "\x1b[>1u") | endif
    autocmd UILeave * if v:event.chan ==# 0 | call chansend(v:stderr, "\x1b[<1u") | endif
  ]])
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                    Custom filetypes                     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
--- Set a custom file type based on a pattern.
---@param pattern string File name pattern (e.g., `*.c`)
---@param filetype string Which file type to apply.
local function setft(pattern, filetype)
  vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
    pattern = pattern,
    callback = function() vim.o.ft = filetype end,
  })
end

setft("*.ds", "rgbds") -- GameBoy Assembly
setft("*.fl,*.flex,*.l,*.lm", "lex") -- Flex
setft("*.y,*.ypp,*.ym", "yacc") -- Bison
setft("*.man", "groff") -- Groff/Troff
setft("*.mm", "objcpp") -- Objective-C++
setft("*.m", "objc") -- Objective-C
setft("*.jsx", "javascript.jsx") -- Javascript
setft("*.tsx", "typescript.tsx") -- TypescriptX
setft("*.ts", "typescript") -- Typescript
setft("*.nomad", "hcl") -- HCL
setft("*.tf", "hcl") -- HCL
setft("*.hcl", "hcl") -- HCL
setft("*.tfvars", "hcl") -- HCL
setft("*.ex,*.exs", "elixir") -- elixir
setft("*.eex,*.leex,*.sface,*.lexs", "eelixir") -- elixir
setft("mix.lock", "elixir") -- elixir
setft("*.heex", "heex") -- elixir
setft("Config", "conf") -- Brazil config
setft("*.proto", "proto") -- Protobuf

-- ━━ Indent ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
--- Create a new autocmd for some events
---@param group integer|nil Autocmd group
---@param events table Which event to listen to
---@param pattern string Pattern for triggering
---@param callback function Called when triggered
local function autocmd(group, events, pattern, callback)
  vim.api.nvim_create_autocmd(events, {
    pattern = pattern,
    group = group,
    callback = callback,
  })
end

--- Create a new autocmd for the filetype.
---@param filetype string File type used for triggering.
---@param callback function Called when triggered.
local function auft(filetype, callback)
  vim.api.nvim_create_autocmd("FileType", {
    pattern = filetype,
    callback = callback,
  })
end

--- Change how many spaces are used for indents
---@param filetype string Which file type to apply to
---@param indent integer How many spaces to indent with
local function setindent(filetype, indent)
  auft(filetype, function()
    vim.opt_local.ts = indent
    vim.opt_local.sts = indent
    vim.opt_local.sw = indent
    vim.opt_local.expandtab = true
  end)
end

-- Setup `:Make`
auft("typescript", function() vim.o.makeprg = "tsc $*" end)
auft("typescript.tsx", function() vim.o.makeprg = "tsc $*" end)

-- Setup comment string
auft("javascript", function() vim.opt_local.commentstring = "/* %s */" end)
auft("javascript.jsx", function() vim.opt_local.commentstring = "/* %s */" end)
auft("typescript", function() vim.opt_local.commentstring = "/* %s */" end)
auft("typescript.tsx", function() vim.opt_local.commentstring = "/* %s */" end)
auft("lalrpop", function() vim.opt_local.commentstring = "// %s" end)
auft("hcl", function() vim.opt_local.commentstring = "# %s" end)
auft("hcl", function() vim.opt_local.comments = ":#" end)

-- Use Dashes in identifiers
auft("hcl", function() vim.opt_local.iskeyword:append("-") end)

-- Use Tabs in Makefiles
auft("make", function() vim.opt_local.expandtab = false end)

-- Setup indents
setindent("json", 2)
setindent("lua", 2)
setindent("gn", 2)
setindent("yaml", 2)
setindent("hcl", 2)
setindent("vim", 2)
setindent("helm", 2)
setindent("gn", 2)
setindent("json", 2)
setindent("javascript", 2)
setindent("javascript", 2)
setindent("typescript", 2)
setindent("typescript", 2)
setindent("haskell", 2)
setindent("proto", 2)
setindent("html", 2)
setindent("htmldjango", 2)

-- Disable automatic line breaking
auft("helm", function() vim.opt_local.tw = 0 end)

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                   Set syntax options                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- Highlight trailing whitespace in c files
vim.g["c_space_errors"] = 1
-- Custom no-fold in my c.vim
vim.g["c_no_block_fold"] = 1
-- Don't fold comments
vim.g["c_no_comment_fold"] = 1
-- Don't fold #if 0 blocks
vim.g["c_no_if0_fold"] = 1

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                       Keybindings                       ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
--- Create a new mapping for all modes.
---@param lhs string Keybind
---@param rhs string|function Action
---@param opts vim.api.keyset.keymap|nil Options
local function noremap(lhs, rhs, opts)
  local opts_ = vim.tbl_deep_extend("keep", { noremap = true }, opts or {})
  vim.keymap.set("", lhs, rhs, opts_)
end
--- Create a new mapping for normal mode.
---@param lhs string Keybind
---@param rhs string Action
---@param opts vim.api.keyset.keymap|nil Options
local function nnoremap(lhs, rhs, opts)
  local opts_ = vim.tbl_deep_extend("keep", { noremap = true }, opts or {})
  vim.keymap.set("n", lhs, rhs, opts_)
end
--- Create a new mapping for insert mode.
---@param lhs string Keybind
---@param rhs string Action
---@param opts vim.api.keyset.keymap|nil Options
local function inoremap(lhs, rhs, opts)
  local opts_ = vim.tbl_deep_extend("keep", { noremap = true }, opts or {})
  vim.keymap.set("i", lhs, rhs, opts_)
end
--- Create a new mapping for visual mode.
---@param lhs string Keybind
---@param rhs string Action
---@param opts vim.api.keyset.keymap|nil Options
local function vnoremap(lhs, rhs, opts)
  local opts_ = vim.tbl_deep_extend("keep", { noremap = true }, opts or {})
  vim.keymap.set("v", lhs, rhs, opts_)
end
--- like ":map" but for Insert mode
---@param lhs string Keybind
---@param rhs string Action
---@param opts vim.api.keyset.keymap|nil Options
local function imap(lhs, rhs, opts)
  local opts_ = vim.tbl_deep_extend("keep", { noremap = false }, opts or {})
  vim.keymap.set("i", lhs, rhs, opts_)
end
--- like ":map" but for select mode
---@param lhs string Keybind
---@param rhs string Action
---@param opts vim.api.keyset.keymap|nil Options
local function smap(lhs, rhs, opts)
  local opts_ = vim.tbl_deep_extend("keep", { noremap = false }, opts or {})
  vim.keymap.set("s", lhs, rhs, opts_)
end
--- Give which-key labels to maps that a plugin set without a `desc`; else
--- which-key shows the rhs (`<Plug>Csurround`). Call it after the plugin
--- set them (lazy.nvim `config`).
---@param labels { [1]: string, [2]: string, [3]: string }[] Mode, lhs, label
local function label_maps(labels)
  for _, label in ipairs(labels) do
    local map = vim.fn.maparg(label[2], label[1], false, true)
    -- Another version of the plugin may not set the map.
    if map.lhs then
      map.desc = label[3]
      -- The dict form keeps a map of several modes (`v`) as one map.
      vim.fn.mapset(map)
    end
  end
end

-- Keybindings are set below the lazy.nvim invocation

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                     Folding config                      ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
local augrp_vim = vim.api.nvim_create_augroup("config.vimrc", { clear = true })
-- Set foldmethod indent AND manual
autocmd(augrp_vim, { "BufReadPre" }, "*", function() vim.opt_local.foldmethod = "indent" end)
autocmd(augrp_vim, { "BufWinEnter" }, "*", function()
  if vim.o.fdm == "indent" then vim.opt_local.foldmethod = "manual" end
end)
-- Open all folds at startup
autocmd(augrp_vim, { "BufRead" }, "*", function() vim.cmd("normal zR") end)

local augrp_ftcs = vim.api.nvim_create_augroup("config.filetype_cs", { clear = true })
-- Set folding by syntax for C# (Unity) files
autocmd(augrp_ftcs, { "FileType" }, "cs", function() vim.opt_local.foldmethod = "syntax" end)
autocmd(augrp_ftcs, { "FileType" }, "cs", function() vim.api.nvim_buf_set_var(0, "match_words", "s*#s*region.*$:s*#s*endregion") end)
-- Close all folds
autocmd(augrp_ftcs, { "BufRead" }, "*.cs", function() vim.cmd("normal zM") end)

local augrp_ftcxx = vim.api.nvim_create_augroup("config.filetype_cpp", { clear = true })
-- Create custom doxygen comment style
autocmd(augrp_ftcxx, { "FileType" }, "cpp", function() vim.cmd("syn region doxygenComment start='/*!' end='*/' fold") end)
autocmd(augrp_ftcxx, { "FileType" }, "cpp", function() vim.cmd("hi link doxygenComment cError") end)
-- Fold based on our custom syntax.
autocmd(augrp_ftcxx, { "FileType" }, "cpp", function() vim.opt_local.foldmethod = "syntax" end)
-- Close all folds.
autocmd(augrp_ftcxx, { "BufRead" }, "*.cxx,*.hxx,*.cpp,*.hpp", function() vim.cmd("normal zM") end)

-- C++ reference (cppman: cppreference.com) of the symbol under the cursor,
-- in a split. The query is clangd's qualified name (textDocument/symbolInfo:
-- std::vector::push_back); cppman shows the first match, so the bare word
-- gave std::list's push_back. Without clangd: the word. Piped, cppman
-- prints the page as plain text.
local function cppman_show(query)
  local function show(res)
    local lines = vim.split(vim.trim(res.stdout or ""), "\n")
    if res.code ~= 0 or #lines < 2 then
      vim.notify(("cppman %s: %s"):format(query, vim.trim((res.stdout or "") .. (res.stderr or ""))), vim.log.levels.WARN)
      return
    end
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].filetype = "man"
    vim.api.nvim_open_win(buf, true, { split = "below" })
    vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = buf, desc = "Close" })
  end
  local width = math.min(vim.o.columns - 2, 120)
  vim.system({ "cppman", "--force-columns", tostring(width), query }, { text = true }, vim.schedule_wrap(show))
end

local function cppman_lookup()
  if vim.fn.executable("cppman") == 0 then return vim.notify("cppman is not installed", vim.log.levels.WARN) end
  local word = vim.fn.expand("<cword>")
  local client = vim.lsp.get_clients({ bufnr = 0, name = "clangd" })[1]
  if not client then return cppman_show(word) end
  local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
  client:request("textDocument/symbolInfo", params, function(_, result)
    local sym = result and result[1]
    if not (sym and sym.name) then return cppman_show(word) end
    cppman_show((sym.containerName ~= vim.NIL and sym.containerName or "") .. sym.name)
  end, 0)
end

local function map_cppman() vim.keymap.set("n", "<leader>K", cppman_lookup, { buffer = true, desc = "C++ reference (cppman)" }) end
autocmd(augrp_ftcxx, { "FileType" }, "c,cpp,objcpp", map_cppman)

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃           Keep split proportions on resize              ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- On a terminal resize (sway fullscreen toggle) nvim gives every added or
-- removed row and column to the last window, and a shrink past its size
-- takes rows from the others for good. Instead, scale each split from the
-- layout the user last made. Test: test/nvim-split-resize/test.sh.
do
  local snaps = {} -- tabpage -> { lines, columns, sizes = { [win] = { width, height } } }
  local terminal_resized = false

  local function take(tab)
    local sizes = {}
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
      if vim.api.nvim_win_get_config(win).relative == "" then
        sizes[win] = { vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win) }
      end
    end
    snaps[tab] = { lines = vim.o.lines, columns = vim.o.columns, sizes = sizes }
  end

  local function first_leaf(node)
    while node[1] ~= "leaf" do
      node = node[2][1]
    end
    return node[2]
  end

  local function restore(tab)
    local snap = snaps[tab]
    if not snap then return end
    local scale = {
      vim.o.columns / snap.columns,
      (vim.o.lines - vim.o.cmdheight) / (snap.lines - vim.o.cmdheight),
    }
    -- axis 1: width, 2: height. Fixed windows (nvim-tree) keep their size.
    local function size(win, axis)
      local old = snap.sizes[win]
      if not old or not vim.api.nvim_win_is_valid(win) then return end
      local fixed = axis == 1 and vim.wo[win].winfixwidth or axis == 2 and vim.wo[win].winfixheight
      if fixed then return old[axis] end
      return math.max(1, math.floor(old[axis] * scale[axis] + 0.5))
    end
    local function walk(node)
      if node[1] == "leaf" then return end
      local axis = node[1] == "col" and 2 or 1
      -- Size every child but the last, which takes the remainder.
      for i = 1, #node[2] - 1 do
        local win = first_leaf(node[2][i])
        local n = size(win, axis)
        if n and axis == 2 then
          vim.api.nvim_win_set_height(win, n)
        elseif n then
          vim.api.nvim_win_set_width(win, n)
        end
      end
      for _, child in ipairs(node[2]) do
        walk(child)
      end
    end
    walk(vim.fn.winlayout(vim.api.nvim_tabpage_get_number(tab)))
  end

  local augrp_split = vim.api.nvim_create_augroup("config.keep_split_proportions", { clear = true })
  vim.api.nvim_create_autocmd("VimResized", {
    group = augrp_split,
    callback = function()
      terminal_resized = true
      restore(vim.api.nvim_get_current_tabpage())
    end,
  })
  -- A split, close or resize by the user sets the proportions. The WinResized
  -- after a terminal resize (nvim's and our adjustment) does not: the next
  -- resize scales from the user's layout again, without rounding drift.
  vim.api.nvim_create_autocmd("WinResized", {
    group = augrp_split,
    callback = function()
      if terminal_resized then
        terminal_resized = false
        return
      end
      take(vim.api.nvim_get_current_tabpage())
    end,
  })
  -- nvim resized the other tabs too, the last window way.
  vim.api.nvim_create_autocmd("TabEnter", {
    group = augrp_split,
    callback = function()
      local tab = vim.api.nvim_get_current_tabpage()
      if snaps[tab] then
        restore(tab)
      else
        take(tab)
      end
    end,
  })
  vim.api.nvim_create_autocmd("TabClosed", {
    group = augrp_split,
    callback = function()
      for tab in pairs(snaps) do
        if not vim.api.nvim_tabpage_is_valid(tab) then snaps[tab] = nil end
      end
    end,
  })
  take(vim.api.nvim_get_current_tabpage())
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃           Reload buffers changed outside nvim           ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- On focus nvim checks the timestamps of visible buffers only, so a file
-- another program changed (an agent in another tmux pane) stayed stale in a
-- hidden buffer until it was entered. A language server takes an open
-- buffer's text, not the disk's: rust-analyzer missed a `mod` line added to
-- a hidden buffer's file. On focus, check every loaded file buffer; skip
-- those with unsaved changes (checktime would prompt) and deleted files
-- (E211). Needs focus events (tmux: focus-events on).
autocmd(nil, { "FocusGained" }, "*", function()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "" and not vim.bo[buf].modified then
      local name = vim.api.nvim_buf_get_name(buf)
      if name ~= "" and vim.uv.fs_stat(name) then vim.cmd.checktime(buf) end
    end
  end
end)

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                   Set 80 column limit                   ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- Set 80 column limit
vim.o.colorcolumn = "80"
-- except for mail
autocmd(nil, { "FileType" }, "mail", function() vim.o.colorcolumn = "72" end)

-- Duplicated in `auto-dark-mode`
if vim.o.background == "dark" then
  vim.api.nvim_set_hl(0, "ColorColumn", { bg = "#004653" })
else
  vim.api.nvim_set_hl(0, "ColorColumn", { bg = "#eee8d5" })
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                    Neovide Settings                     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
if vim.g.neovide then
  vim.g.neovide_position_animation_length = 0
  vim.g.neovide_cursor_animation_length = 0.00
  vim.g.neovide_cursor_trail_size = 0
  vim.g.neovide_cursor_animate_in_insert_mode = false
  vim.g.neovide_cursor_animate_command_line = false
  vim.g.neovide_scroll_animation_far_lines = 0
  vim.g.neovide_scroll_animation_length = 0.00

  vim.o.guifont = "PragmataPro Mono Liga:h11"

  vim.g.neovide_title_background_color = "#002b36"
end

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                        Commands                         ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- Invoke P4
vim.api.nvim_create_user_command("P4", ":cexpr system('p4.py <args> '.expand('%:p')) | e! | copen", {
  nargs = "+",
})

-- Change current working directory
nnoremap(",cd", ":cd %:p:h<CR>:pwd<CR>", { desc = "Change directory to the file's directory" })

-- Never mess when file opened without sudo.
-- Previous: cmap w!! w !sudo tee % >/dev/null
vim.cmd([[cnoreabbrev w!! w ! sudo tee % > /dev/null]])

-- ━━ Profiling ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
-- :profile covers Vimscript only; jit.p covers Lua (profile.lua.log).
vim.api.nvim_create_user_command(
  "ProfileStart",
  function()
    vim.cmd([[
    :profile start profile.log
    :profile func *
    :profile file *
  ]])
    require("jit.p").start("Fl", "profile.lua.log")
  end,
  { bang = true }
)

vim.api.nvim_create_user_command("ProfileEnd", function()
  require("jit.p").stop()
  vim.cmd([[
    :profile pause
    :noautocmd qall!
  ]])
end, { bang = true })

-- ━━ Strip trailing whitespace ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
vim.api.nvim_create_user_command("StripWhitespace", function()
  local l = vim.fn.line(".")
  local c = vim.fn.col(".")
  vim.cmd([[:%s/\s\+$//e]])
  vim.fn.cursor(l, c)
end, { bang = true })

-- ━━ Strip ANSI escapes ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
vim.api.nvim_create_user_command("StripAnsi", function()
  local l = vim.fn.line(".")
  local c = vim.fn.col(".")
  vim.cmd([[:%s/\%x1b\[[0-9;]*m//g]])
  vim.fn.cursor(l, c)
end, { bang = true })

-- ━━ Minify JSON ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
vim.api.nvim_create_user_command("JsonMinify", function()
  vim.cmd([[
    %s/\ //g
    %s/\n//g
  ]])
end, { bang = true })

-- ━━ Shell command ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
vim.cmd([[
  command! -complete=shellcmd -nargs=+ Shell call s:RunShellCommand(<q-args>)
  function! s:RunShellCommand(cmdline)
    let expanded_cmdline = a:cmdline
    for part in split(a:cmdline, ' ')
       if part[0] =~ '\v[%#<]'
          let expanded_part = fnameescape(expand(part))
          let expanded_cmdline = substitute(expanded_cmdline, part, expanded_part, '')
       endif
    endfor
    botright new
    setlocal buftype=nofile bufhidden=wipe nobuflisted noswapfile nowrap
    execute '$read !'. expanded_cmdline
    execute 1 'delete _'
    setlocal nomodifiable
    1
  endfunction
]])

-- ━━ Make ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
vim.cmd([[
  function! RunMake(...)
     write
     echo 'make ' . join(a:000, ' ')
     call s:RunShellCommand('make '.join(a:000, ' '))
  endfunction
  command! -nargs=* Make :call RunMake(<f-args>)
]])

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃               Increment numbers in a row                ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
_G.Incr = function()
  local a = vim.fn.line(".") - vim.fn.line("'<")
  local c = vim.fn.virtcol("'<")
  if a < 0 then vim.cmd("normal! " .. c .. "|" .. a .. "\\<C-a>") end
  vim.cmd([[normal `<]])
end

vnoremap("<C-a>", ":call v:lua.Incr()<CR>")

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                      Buffer moving                      ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_user_command("MarkWindowSwap", function() vim.g.markedWinNum = vim.fn.winnr() end, { bang = true })

vim.api.nvim_create_user_command("DoWindowSwap", function()
  -- Mark destination
  local curnum = vim.fn.winnr()
  local curbuf = vim.fn.bufnr("%")
  vim.cmd(vim.g.markedWinNum .. "wincmd w")
  -- Switch to source and shuffle dest->source
  local markedbuf = vim.fn.bufnr("%")
  -- Hide and open so that we aren't prompted and keep history
  vim.cmd("hide buf" .. curbuf)
  -- Switch to dest and shuffle source->dest
  vim.cmd(curnum .. "wincmd w")
  -- Hide and open so that we aren't prompted and keep history
  vim.cmd("hide buf" .. markedbuf)
end, { bang = true })

nnoremap("<Leader>m", ":MarkWindowSwap<CR>", { silent = true, desc = "Mark window to swap" })
nnoremap("<Leader>u", ":DoWindowSwap<CR>", { silent = true, desc = "Swap with the marked window" })

-- Zoom the current window like tmux prefix+z: maximise it, and restore the
-- previous layout on the next press. The layout is kept per tab page and is
-- dropped when windows were opened or closed meanwhile.
local ZOOM_VAR = "zoom_layout"

local function toggle_zoom()
  local tab = vim.api.nvim_get_current_tabpage()
  local windows = #vim.api.nvim_tabpage_list_wins(tab)
  local ok, saved = pcall(vim.api.nvim_tabpage_get_var, tab, ZOOM_VAR)
  if ok and saved.windows == windows then
    vim.api.nvim_tabpage_del_var(tab, ZOOM_VAR)
    vim.cmd(saved.restore)
    return
  end
  if windows == 1 then return end

  vim.api.nvim_tabpage_set_var(tab, ZOOM_VAR, { windows = windows, restore = vim.fn.winrestcmd() })
  vim.cmd("wincmd _ | wincmd |")
end

nnoremap("<Leader>,", toggle_zoom, { silent = true, desc = "Zoom window (toggle)" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                    Close all buffers                    ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
vim.api.nvim_create_user_command("CloseBuffers", function()
  local curr = vim.fn.bufnr("%")
  local last = vim.fn.bufnr("$")
  if curr > 1 then vim.cmd('silent! execute "1,"' .. (curr - 1) .. "bd") end
  if curr < last then vim.cmd("silent! execute " .. (curr + 1) .. "," .. last .. "bd") end
end, { bang = true })

nnoremap("<Leader>w", ":CloseBuffers<CR>", { silent = true, desc = "Close all other buffers" })

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃               Close all floating windows                ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
_G.CloseAllFloatingWindows = function()
  local closed_windows = {}
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local config = vim.api.nvim_win_get_config(win)
    if config.relative ~= "" then -- is_floating_window?
      vim.api.nvim_win_close(win, false) -- do not force
      table.insert(closed_windows, win)
    end
  end
  print(string.format("Closed %d windows: %s", #closed_windows, vim.inspect(closed_windows)))
end

vim.api.nvim_create_user_command("CloseAllFloatingWindows", _G.CloseAllFloatingWindows, {
  bang = true,
  nargs = "*",
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                       Colorscheme                       ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- SOLARIZED HEX     16/8 TERMCOL  XTERM/HEX   L*A*B      RGB         HSB
-- --------- ------- ---- -------  ----------- ---------- ----------- -----------
-- base03    #002b36  8/4 brblack  234 #1c1c1c 15 -12 -12   0  43  54 193 100  21
-- base02    #073642  0/4 black    235 #262626 20 -12 -12   7  54  66 192  90  26
-- base01    #586e75 10/7 brgreen  240 #585858 45 -07 -07  88 110 117 194  25  46
-- base00    #657b83 11/7 bryellow 241 #626262 50 -07 -07 101 123 131 195  23  51
-- base0     #839496 12/6 brblue   244 #808080 60 -06 -03 131 148 150 186  13  59
-- base1     #93a1a1 14/4 brcyan   245 #8a8a8a 65 -05 -02 147 161 161 180   9  63
-- base2     #eee8d5  7/7 white    254 #e4e4e4 92 -00  10 238 232 213  44  11  93
-- base3     #fdf6e3 15/7 brwhite  230 #ffffd7 97  00  10 253 246 227  44  10  99
-- yellow    #b58900  3/3 yellow   136 #af8700 60  10  65 181 137   0  45 100  71
-- orange    #cb4b16  9/3 brred    166 #d75f00 50  50  55 203  75  22  18  89  80
-- red       #dc322f  1/1 red      160 #d70000 50  65  45 220  50  47   1  79  86
-- magenta   #d33682  5/5 magenta  125 #af005f 50  65 -05 211  54 130 331  74  83
-- violet    #6c71c4 13/5 brmagenta 61 #5f5faf 50  15 -45 108 113 196 237  45  77
-- blue      #268bd2  4/4 blue      33 #0087ff 55 -10 -45  38 139 210 205  82  82
-- cyan      #2aa198  6/6 cyan      37 #00afaf 60 -35 -05  42 161 152 175  74  63
-- green     #859900  2/2 green     64 #5f8700 60 -20  65 133 153   0  68 100  60--
--
-- == DARK ==
-- - base3
-- - base2
-- - base1   -> optional emphasized content
-- - base0   -> body text/default code/primary content
-- - base00  ->
-- - base01  -> comments/secondary content
-- - base02  -> background highlights
-- - base03  -> background
--
-- == LIGHT ==
-- - base03
-- - base02
-- - base01  -> optional emphasized content
-- - base00  -> body text/default code/primary content
-- - base0   ->
-- - base1   -> comments/secondary content
-- - base2   -> background highlights
-- - base3   -> background

local function clear_bufferline_highlights()
  local highlights = {
    "BufferLineHint",
    "BufferLineWarningVisible",
    "BufferLineModifiedSelected",
    "BufferLineErrorDiagnosticSelected",
    "BufferLineBackground",
    "BufferLineModified",
    "BufferLineInfo",
    "BufferLineDuplicateVisible",
    "BufferLineBuffer",
    "BufferLineTruncMarker",
    "BufferLineGroupSeparator",
    "BufferLineGroupLabel",
    "BufferLineTabSelected",
    "BufferLineTabClose",
    "BufferLineCloseButton",
    "BufferLineCloseButtonVisible",
    "BufferLineCloseButtonSelected",
    "BufferLineBufferVisible",
    "BufferLineBufferSelected",
    "BufferLineNumbers",
    "BufferLineNumbersSelected",
    "BufferLineNumbersVisible",
    "BufferLineDiagnosticVisible",
    "BufferLineDiagnosticSelected",
    "BufferLineHintVisible",
    "BufferLineHintSelected",
    "BufferLineHintDiagnostic",
    "BufferLineHintDiagnosticVisible",
    "BufferLineHintDiagnosticSelected",
    "BufferLineInfoVisible",
    "BufferLineInfoSelected",
    "BufferLineInfoDiagnostic",
    "BufferLineInfoDiagnosticVisible",
    "BufferLineInfoDiagnosticSelected",
    "BufferLineDiagnostic",
    "BufferLineWarningSelected",
    "BufferLineWarningDiagnostic",
    "BufferLineWarningDiagnosticVisible",
    "BufferLineWarningDiagnosticSelected",
    "BufferLineErrorVisible",
    "BufferLineErrorSelected",
    "BufferLineErrorDiagnostic",
    "BufferLineErrorDiagnosticVisible",
    "BufferLineError",
    "BufferLineModifiedVisible",
    "BufferLineSeparator",
    "BufferLineIndicatorVisible",
    "BufferLinePickSelected",
    "BufferLinePickVisible",
    "BufferLineOffsetSeparator",
    "BufferLineSeparatorVisible",
    "BufferLineTabSeparator",
    "BufferLineTabSeparatorSelected",
    "BufferLineIndicatorSelected",
    "BufferLineSeparatorSelected",
    "BufferLineDuplicate",
    "BufferLineDuplicateSelected",
    "BufferLineWarning",
    "BufferLinePick",
    "BufferLineDevIconDefaultSelected",
  }
  for _, name in ipairs(highlights) do
    vim.api.nvim_set_hl(0, name, {})
  end
end

---
---@param name string highlight namen
---@param opts vim.api.keyset.highlight Options
local function hi(name, opts) vim.api.nvim_set_hl(0, name, opts) end

local function setup_highlights_dark()
  -- Reset bufferline.
  clear_bufferline_highlights()

  -- Set correct colors. The autodetected colors are not ideal.
  hi("BufferLineFill", { bg = "#002b36" })
  hi("BufferLineTab", { fg = "#586e75", bg = "#002028" })
  hi("BufferLineIndicatorSelected", { fg = "#2aa198", bg = "#002b36" })
  hi("BufferLineSeparator", { fg = "#002028", bg = "#002028" })

  -- Color was previously: #073642
  -- hi("IblScope", { fg="#073642", bg="none", gui="nocombine", })
  hi("@ibl.scope.char.1", { bg = "#073642" })
  hi("IblScope", { nocombine = true, fg = "#657b83", bg = "#073642" })
  hi("IblIndent", { fg = "#234854", bg = "none", nocombine = true })
  hi("IblWhitespace", { fg = "#234854", bg = "none", nocombine = true })
  hi("Comment", { ctermfg = 92, fg = "#586e75", bg = "NONE", sp = "NONE" })
  hi("Visual", { ctermbg = 92, ctermfg = 7, bg = "#586e75", fg = "#002b36", nocombine = true, sp = "none" })
  hi("ColorColumn", { bg = "#004653" })

  -- --- RUST ---
  -- Pmenu:
  -- PmenuSel: selection
  -- GHListHl: Guihua List Highlight
  -- GHListDark: Guihui List
  hi("Pmenu", { ctermfg = 12, ctermbg = 0, fg = "#839496", bg = "#073642", sp = "NONE" })
  hi("FloatBorder", { ctermfg = 1, fg = "#ffffff", bg = "NONE", sp = "NONE" })
  hi("GHTextViewDark", { ctermfg = 12, ctermbg = 0, fg = "#93a1a1", bg = "#002b36", sp = "NONE" })
  hi("NormalFloat", { ctermfg = 12, ctermbg = 7, fg = "#93a1a1", bg = "#002b36", sp = "NONE" })
  hi("FloatShadow", { blend = 80, bg = "#073642" })
  hi("FloatShadowThrough", { blend = 100, bg = "#073642" })
  --hi("LocalHighlight", { fg="#dcd7ba", bg="#2d4f67", })

  -- - LSP ---
  hi("LspInlayHint", { ctermfg = 92, fg = "#586e75", bg = "NONE", sp = "NONE" })

  -- - TreeSitter ---
  hi("TSDefinitionUsage", { fg = "none", bg = "#073642", underline = true, sp = "none" })
  hi("TreesitterContextSeparator", { fg = "#2aa198" })

  -- - Fish ---
  hi("fishParameter", { bg = "none", ctermbg = 0 })
  hi("fishOption", { bg = "none", ctermbg = 0 })

  -- -- - Rainbow --
  -- hi("RainbowDelimiterRed", { fg = "firebrick" });
  -- hi("RainbowDelimiterYellow", { fg = "yellow" });
  -- hi("RainbowDelimiterBlue", { fg = "royalblue3" });
  -- hi("RainbowDelimiterOrange", { fg = "darkorange3" });
  -- hi("RainbowDelimiterGreen", { fg = "seagreen3" });
  -- hi("RainbowDelimiterViolet", { fg = "magenta1" });
  -- hi("RainbowDelimiterCyan", { fg = "darkorchid3" });
end

local function setup_highlights_light()
  -- Reset bufferline.
  clear_bufferline_highlights()

  -- Set correct colors. The autodetected colors are not ideal.
  hi("BufferLineFill", { bg = "#fdf6e3" })
  hi("BufferLineTab", { fg = "#93a1a1", bg = "#fdf6e3" })
  hi("BufferLineTabSelected", { fg = "#93a1a1", bg = "#fdf6e3" })
  hi("BufferLineBufferSelected", { fg = "#93a1a1", bg = "#fdf6e3" })
  hi("BufferLineIndicatorSelected", { fg = "#268bd2" })
  hi("BufferLineSeparator", { fg = "#fdf6e3", bg = "#fdf6e3" })

  -- Reset some special rules.
  hi("@ibl.scope.char.1", { bg = "#eee8d5" })
  hi("IblScope", { nocombine = true, fg = "#839496", bg = "#eee8d5" })
  hi("IblIndent", { fg = "#eee8d5", bg = "none", nocombine = true })
  hi("IblWhitespace", { fg = "#eee8d5", bg = "none", nocombine = true })
  hi("Comment", { ctermfg = 92, fg = "#93a1a1", bg = "NONE", sp = "NONE" })
  hi("Visual", { ctermbg = 92, ctermfg = 7, bg = "#93a1a1", fg = "#fdf6e3", nocombine = true, sp = "none" })
  hi("ColorColumn", { bg = "#eee8d5" })

  hi("Pmenu", { ctermfg = 11, ctermbg = 0, fg = "#657b83", bg = "#eee8d5", sp = "NONE" })
  hi("FloatBorder", { ctermfg = 0, fg = "#000000", bg = "NONE", sp = "NONE" })
  hi("GHTextViewDark", { ctermfg = 10, ctermbg = 15, fg = "#586e75", bg = "#fdf6e3", sp = "NONE" })
  hi("NormalFloat", { ctermfg = 10, ctermbg = 15, fg = "#586e75", bg = "#fdf6e3", sp = "NONE" })
  hi("FloatShadow", { blend = 80, bg = "#eee8d5" })
  hi("FloatShadowThrough", { blend = 100, bg = "#eee8d5" })

  -- - LSP ---
  -- Same as comment.
  hi("LspInlayHint", { ctermfg = 92, fg = "#93a1a1", bg = "NONE", sp = "NONE" })

  -- - TreeSitter ---
  hi("TSDefinitionUsage", { fg = "none", bg = "#eee8d5", underline = true, sp = "none" })
  hi("TreesitterContextSeparator", { fg = "#268bd2" })

  -- - Fish ---
  hi("fishParameter", { bg = "none", ctermbg = 0 })
  hi("fishOption", { bg = "none", ctermbg = 0 })
end

local function init_solarized_scheme()
  require("solarized").setup({
    variant = "autumn",
    on_highlights = function(colors)
      local yellow = colors.yellow
      local green = colors.green
      local cyan = colors.cyan
      local orange = colors.orange
      local blue = colors.blue
      local violet = colors.violet
      -- The palette is not swapped for light mode: base03 stays the dark
      -- background. Pick the editor background and body text per mode.
      local is_dark = vim.o.background == "dark"
      local base03 = is_dark and colors.base03 or colors.base3
      local base0 = is_dark and colors.base0 or colors.base00
      -- White vanishes on the light background; invert to white on magenta there.
      local label_fg = is_dark and colors.base04 or colors.base3
      local label_bg = is_dark and "#ffffff" or colors.magenta

      ---@type solarized.highlights
      local groups = {
        Constant = { fg = cyan },
        Special = { fg = orange },
        IncSearch = { fg = base03, bg = yellow, bold = true },
        Search = { fg = base03, bg = yellow, bold = false },
        ["@constant.builtin"] = { fg = yellow },
        ["@punctuation.delimiter"] = { fg = green },
        ["@punctuation.special"] = { fg = orange },
        ["@function.macro"] = { fg = orange },
        ["@variable.builtin"] = { fg = orange },
        ["@variable.parameter"] = { fg = base0 },
        ["@type.builtin"] = { fg = yellow },
        ["@number"] = { fg = cyan },
        ["@attribute.builtin"] = { fg = orange },
        ["@module"] = { fg = blue },
        ["@markup.link"] = { fg = violet, underline = false },
        ["@markup.link.url"] = { fg = violet, underline = false },
        ["@markup.heading.1"] = { fg = colors.red },
        ["@markup.heading.2"] = { fg = colors.orange },
        ["@markup.heading.3"] = { fg = colors.violet },
        ["@markup.heading.4"] = { fg = colors.blue },
        ["@markup.heading.5"] = { fg = colors.cyan },
        ["@markup.heading.6"] = { fg = colors.green },
        NvimTreeNormal = { bg = base03 },
        NvimTreeFolderName = { fg = blue },
        NvimTreeExecFile = { fg = cyan, bold = true },
        MasonNormal = { bg = base03 },
        NormalFloat = { bg = base03 },
        WhichKeyNormal = { bg = base03 },
        TelescopeNormal = { bg = base03 },
        FlashLabel = { fg = label_fg, bg = label_bg, bold = true },
        -- Here, not in the flash.nvim config: a mode change loads the
        -- colorscheme again, which drops links set once.
        FlashBackdrop = { link = "Comment" },
        FlashMatch = { link = "Search" },
        FlashCurrent = { link = "IncSearch" },
        FloatTitle = { fg = base0, bg = "NONE" },
      }

      -- Staged hunks: one color for every sign, green like `git status` on
      -- dark. Violet on light, where green is too faint and marks additions.
      -- Without these, gitsigns darkens the unstaged colors to near the
      -- background. Cul is the variant on the cursor line.
      local staged = is_dark and green or violet
      for _, kind in ipairs({ "Add", "Change", "Delete", "Changedelete", "Topdelete" }) do
        groups["GitSignsStaged" .. kind] = { fg = staged }
        groups["GitSignsStaged" .. kind .. "Cul"] = { fg = staged }
      end

      return groups
    end,
  })
end

-- Apply custom highlights.
local setup_augroup = vim.api.nvim_create_augroup("config.SetupColorscheme", { clear = true })
vim.api.nvim_create_autocmd({ "ColorScheme" }, {
  pattern = "*",
  group = setup_augroup,
  callback = function()
    if vim.o.background == "dark" then
      setup_highlights_dark()
    else
      setup_highlights_light()
    end
    -- LeaderF's palette for this colorscheme (autoload/leaderf/colorscheme/
    -- <name>.vim) picks its colors by &background once, when first loaded,
    -- and LeaderF's own ColorScheme autocmd (registered later, so it runs
    -- after this one) reapplies it: the selected line kept the old mode's
    -- color. Load it again for the new background.
    -- exists(), not vim.g: reading an autoload variable sources its script,
    -- and at startup (before LeaderF is on the runtimepath) Vim would
    -- remember the miss and never load it.
    local name = vim.g.colors_name
    if name and vim.fn.exists("g:leaderf#colorscheme#" .. name .. "#palette") == 1 then
      vim.cmd("runtime autoload/leaderf/colorscheme/" .. name .. ".vim")
    end
  end,
})

-- Toggling between dark and light mode.
vim.g["custom#isdarkmode"] = 1

-- Linux: the desktop light/dark setting, which ~/bin/theme sets (gsettings
-- color-scheme). Read at startup; `gsettings monitor` reports changes.
-- Without a desktop preference (a server reached over ssh), LC_COLOR_SCHEME
-- decides, which the ssh wrapper in .zshrc sends along.
local DESKTOP_SCHEMA, DESKTOP_KEY = "org.gnome.desktop.interface", "color-scheme"

local function follows_desktop() return vim.fn.has("linux") == 1 and vim.fn.executable("gsettings") == 1 end

---@param value string gsettings output, e.g. "'prefer-light'"
---@return "dark"|"light"
local function desktop_mode_of(value) return value:find("prefer%-light") and "light" or "dark" end

---@return "dark"|"light"
local function desktop_color_mode()
  if follows_desktop() then
    local res = vim.system({ "gsettings", "get", DESKTOP_SCHEMA, DESKTOP_KEY }, { text = true }):wait(1000)
    local out = res.code == 0 and res.stdout or ""
    if out:find("prefer%-light") then return "light" end
    if out:find("prefer%-dark") then return "dark" end
  end
  return os.getenv("LC_COLOR_SCHEME") == "light" and "light" or "dark"
end

---@param mode "dark"|"light"
local function set_color_mode(mode)
  local is_dark = mode == "dark"
  vim.g["custom#isdarkmode"] = is_dark and 1 or 0
  vim.o.background = mode

  -- Fires ColorScheme, which applies setup_highlights_<mode>.
  init_solarized_scheme()
  vim.cmd("colorscheme solarized")

  -- These plugins bake colors in at setup() and must be re-run.
  for _, setup in ipairs({ _G.lualine_setup, _G.ibl_setup, _G.bufferline_setup }) do
    if setup then setup() end
  end

  -- bufferline_setup() redefines BufferLine* groups; ours go last.
  if is_dark then
    setup_highlights_dark()
  else
    setup_highlights_light()
  end
end

function EnableDarkMode() set_color_mode("dark") end

function EnableLightMode() set_color_mode("light") end

vim.api.nvim_create_user_command("EnableLightMode", EnableLightMode, {})
vim.api.nvim_create_user_command("EnableDarkMode", EnableDarkMode, {})

-- Follow desktop changes. After VimEnter, when the colorscheme is loaded.
if follows_desktop() then
  vim.api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
      vim.fn.jobstart({ "gsettings", "monitor", DESKTOP_SCHEMA, DESKTOP_KEY }, {
        on_stdout = function(_, lines)
          for _, line in ipairs(lines) do
            if line:find(DESKTOP_KEY, 1, true) then
              local mode = desktop_mode_of(line)
              if mode ~= vim.o.background then vim.schedule(function() set_color_mode(mode) end) end
            end
          end
        end,
      })
    end,
  })
end

-- ============================================================================
--                       ____  _             _
--                      |  _ \| |_   _  __ _(_)_ __  ___
--                      | |_) | | | | |/ _` | | '_ \/ __|
--                      |  __/| | |_| | (_| | | | | \__ \
--                      |_|   |_|\__,_|\__, |_|_| |_|___/
--                                     |___/
-- ============================================================================
-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                         Plugins                         ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛

local _Logger = nil
---@diagnostic disable-next-line: unused-function,unused-local
local function get_logger()
  if _Logger == nil then _Logger = require("logger"):new({ log_level = "debug", prefix = "init.lua", echo_messages = true }) end
  return _Logger
end

local _border = {
  -- Second argument is the highlight group name.
  { "┌", "FloatBorder" },
  { "─", "FloatBorder" },
  { "┐", "FloatBorder" },
  { "│", "FloatBorder" },
  { "┘", "FloatBorder" },
  { "─", "FloatBorder" },
  { "└", "FloatBorder" },
  { "│", "FloatBorder" },
}

local function make_lsp_defaults()
  local lspconfig = require("lspconfig")
  local lsp_defaults = lspconfig.util.default_config

  lsp_defaults.capabilities = vim.tbl_deep_extend("force", lsp_defaults.capabilities, require("cmp_nvim_lsp").default_capabilities())
  lsp_defaults.capabilities["semanticTokensProvider"] = nil
  -- https://github.com/neovim/neovim/issues/23291
  lsp_defaults.capabilities.workspace.didChangeWatchedFiles.dynamicRegistration = false

  return lsp_defaults
end

-- Global `on_attach`
local function on_attach(client, bufnr)
  -- This produces errors due to lspconfig bug: https://github.com/neovim/nvim-lspconfig/issues/2542
  --if client.server_capabilities then
  --  client.server_capabilities.semanticTokensProvider = nil
  --end

  if vim.g["has_navigator"] ~= 0 then
    require("navigator.lspclient.mapping").setup({ client = client, bufnr = bufnr }) -- setup navigator keymaps here,
    require("navigator.dochighlight").documentHighlight(bufnr)
    if client:supports_method("textDocument/codeAction", bufnr) then
      require("navigator.codeAction").code_action_prompt(client, bufnr, {})
    end

    -- stylua: ignore start
    local navigator_bindings = {
      { "n", "<c-]>", "<cmd>lua require('navigator.definition').definition()<CR>", "" },
      { "n", "gd", "<cmd>lua require('navigator.definition').definition_preview()<CR>", "LSP: Preview Definition" },
      { "n", "<leader>rn", "<cmd>lua require('navigator.rename').rename()<CR>", "LSP: Rename Symbol" },
      { "n", "<leader>k", "<cmd>lua require('navigator.diagnostics').show_diagnostics()<CR>", "LSP: Show Diagnostic Under Cursor" },
    }
    -- stylua: ignore end
    for _, kb in ipairs(navigator_bindings) do
      vim.keymap.set(kb[1], kb[2], kb[3], { noremap = false, silent = true, desc = kb[4], buffer = bufnr })
    end
  else
    local alt_lsp_bindings = {
      {
        "n",
        "<leader>k",
        "<cmd>lua vim.diagnostic.open_float({ scope = 'line' })<CR>",
        "LSP: Show Diagnostic Under Cursor",
      },
    }

    for _, kb in ipairs(alt_lsp_bindings) do
      vim.keymap.set(kb[1], kb[2], kb[3], { noremap = false, silent = true, desc = kb[4] })
    end
  end

  -- stylua: ignore start
  local lsp_bindings = {
    { "i", "<c-k>", "<cmd>lua vim.lsp.buf.signature_help({ border = 'single', max_width = 120 })<CR>", "LSP: Signature Help" },

    { "n", "<c-k>", "<cmd>lua vim.lsp.buf.signature_help({ border = 'single', max_width = 120 })<CR>", "LSP: Signature Help" },
    { "n", "K", "<cmd>lua vim.lsp.buf.hover({ border = 'single', max_width = 120 })<CR>", "LSP: Hover Docs" },
    { "n", "<leader>re", "<cmd>lua vim.lsp.buf.rename()<CR>", "LSP: Rename" },
    { "n", "[e", "<cmd>lua vim.diagnostic.goto_next({ border = 'rounded', max_width = 80 })<CR>", "LSP: Next Diagnostic" },
    { "n", "]e", "<cmd>lua vim.diagnostic.goto_prev({ border = 'rounded', max_width = 80 })<CR>", "LSP: Prev Diagnostic" },
  }
  -- stylua: ignore end

  for _, kb in ipairs(lsp_bindings) do
    vim.keymap.set(kb[1], kb[2], kb[3], { noremap = false, silent = true, desc = kb[4] })
  end

  -- setup buffer keymaps etc.
  if client:supports_method("textDocument/documentSymbol", bufnr) and client.server_capabilities.documentSymbolProvider then
    require("nvim-navbuddy").attach(client, bufnr)
  end

  -- Turn on inlay hints
  vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })

  -- clangd switch between source and header
  if client:supports_method("textDocument/switchSourceHeader") then
    vim.keymap.set("n", "<leader>gs", function()
      local params = vim.lsp.util.make_text_document_params(bufnr)
      -- https://neovim.io/doc/user/lsp/#Client%3Arequest()
      client:request("textDocument/switchSourceHeader", params, function(err, result)
        if err then
          error(err.tostring())
          return
        end
        if not result then
          vim.notify("file could not be determined: "..vim.inspect(params))
          return
        end
        vim.cmd.edit(vim.uri_to_fname(result))
      end, bufnr)
    end, { noremap = false, silent = true, desc = "Switch Source/Header" })
  end
end

-- ━━ Live diagnostic positions ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
-- vim.diagnostic.get() reports server positions, which go stale when text
-- above a diagnostic is edited until the server republishes. Neovim keeps a
-- tracking extmark per diagnostic; resolve positions from it.
---@param d vim.Diagnostic
---@return vim.Diagnostic
local function with_live_position(d)
  if not d._extmark_id or not d.bufnr then return d end
  local ok, ns = pcall(vim.diagnostic.get_namespace, d.namespace)
  if not ok or not ns.user_data or not ns.user_data.location_ns then return d end
  local m = vim.api.nvim_buf_get_extmark_by_id(d.bufnr, ns.user_data.location_ns, d._extmark_id, { details = true })
  if next(m) == nil or m[3].invalid then return d end
  local live = vim.deepcopy(d)
  live.lnum, live.col = m[1], m[2]
  live.end_lnum = m[3].end_row or m[1]
  live.end_col = m[3].end_col or m[2]
  return live
end

---@param bufnr integer
---@param lnum integer 0-based line
---@param col integer 0-based byte column
---@return vim.Diagnostic[] diagnostics covering the position, with live coordinates
local function live_diagnostics_at(bufnr, lnum, col)
  local result = {}
  for _, d in ipairs(vim.diagnostic.get(bufnr)) do
    local live = with_live_position(d)
    local after_start = lnum > live.lnum or (lnum == live.lnum and col >= live.col)
    local before_end = lnum < live.end_lnum or (lnum == live.end_lnum and col <= live.end_col)
    if after_start and before_end then result[#result + 1] = live end
  end
  return result
end

-- Rewrite the LSP range of each diagnostic to its live position so the server
-- looks for fixes where the diagnostic actually is now.
---@param diagnostics vim.Diagnostic[]
---@param offset_encoding string
---@return lsp.Diagnostic[]
local function to_lsp_diagnostics(diagnostics, offset_encoding)
  return vim.tbl_map(function(d)
    local lsp_d = vim.deepcopy(d.user_data and d.user_data.lsp or vim.lsp.diagnostic.from({ d })[1])
    lsp_d.range = {
      start = { line = d.lnum, character = vim.lsp.util.character_offset(d.bufnr, d.lnum, d.col, offset_encoding) },
      ["end"] = {
        line = d.end_lnum,
        character = vim.lsp.util.character_offset(d.bufnr, d.end_lnum, d.end_col, offset_encoding),
      },
    }
    return lsp_d
  end, diagnostics)
end

-- vim.lsp.codelens.run() with the list also for a single lens: run() starts
-- it at once (e.g. a test), without a chance to cancel.
function _G.codelens_select()
  local bufnr = vim.api.nvim_get_current_buf()
  local lnum = vim.api.nvim_win_get_cursor(0)[1] - 1
  local params = { textDocument = vim.lsp.util.make_text_document_params(bufnr) }
  vim.lsp.buf_request_all(bufnr, "textDocument/codeLens", params, function(results)
    local candidates = {}
    local pending = 1
    local function on_resolved()
      pending = pending - 1
      if pending > 0 then return end
      if #candidates == 0 then return vim.notify("No code lens on the current line") end
      vim.ui.select(candidates, {
        prompt = "Code lenses: ",
        kind = "codelens",
        format_item = function(c) return string.format("%s [%s]", c.lens.command.title, c.client.name) end,
      }, function(c)
        if not c then return end
        c.client:exec_cmd(c.lens.command, { bufnr = bufnr })
      end)
    end

    for client_id, result in pairs(results) do
      local client = vim.lsp.get_client_by_id(client_id)
      for _, lens in ipairs(client and result.result or {}) do
        if lens.range.start.line ~= lnum then goto continue end
        if lens.command then
          table.insert(candidates, { client = client, lens = lens })
          goto continue
        end
        -- Lenses without a command need codeLens/resolve first.
        pending = pending + 1
        client:request("codeLens/resolve", lens, function(_, resolved)
          if resolved then table.insert(candidates, { client = client, lens = resolved }) end
          on_resolved()
        end, bufnr)
        ::continue::
      end
    end
    on_resolved()
  end)
end

---@param d vim.Diagnostic
---@return boolean true when the position reported by the server differs from the live one
local function has_moved(d)
  local live = with_live_position(d)
  return live.lnum ~= d.lnum or live.col ~= d.col
end

-- rust-analyzer keeps cargo check fixes at the positions of the last check
-- and does not move them on edits (it ignores the request's
-- context.diagnostics); only a save re-runs the check.
local FLYCHECK_TOKEN_PREFIX = "rust-analyzer/flycheck/"
-- Without checkOnSave no check starts: open the list anyway.
local FLYCHECK_START_TIMEOUT_MS = 5000

---@class CheckWait
---@field timer uv.uv_timer_t
---@field group integer
local check_wait = nil
local check_wait_status = ""

-- Statusline text while <leader>ca waits for cargo check.
function _G.code_action_status() return check_wait_status end

---@param text string
local function set_check_status(text)
  check_wait_status = text
  local ok, lualine = pcall(require, "lualine")
  if ok then lualine.refresh() end
end

local function stop_check_wait()
  if not check_wait then return end
  if not check_wait.timer:is_closing() then check_wait.timer:close() end
  pcall(vim.api.nvim_del_augroup_by_id, check_wait.group)
  check_wait = nil
  set_check_status("")
end

---@param bufnr integer
---@return boolean true when a cargo check fix can sit at an old position
local function flycheck_stale(bufnr)
  if not vim.bo[bufnr].modified then return false end
  local client = vim.lsp.get_clients({ bufnr = bufnr, name = "rust-analyzer" })[1]
  if not client then return false end
  local push_ns = vim.lsp.diagnostic.get_namespace(client.id, false)
  for _, d in ipairs(vim.diagnostic.get(bufnr, { namespace = push_ns })) do
    if has_moved(d) then return true end
  end
  return false
end

-- Saves and calls on_done when the cargo check that the save starts has
-- ended. Does not block: the check reports through LspProgress events.
---@param bufnr integer
---@param on_done fun()
local function save_then_await_check(bufnr, on_done)
  local started = false
  local wait = {
    timer = assert(vim.uv.new_timer()),
    group = vim.api.nvim_create_augroup("code_action_check_wait", {}),
  }
  check_wait = wait

  local function done()
    if check_wait ~= wait then return end
    stop_check_wait()
    on_done()
  end

  -- An `end` of a check that ran before the save comes without our `begin`.
  vim.api.nvim_create_autocmd("LspProgress", {
    group = wait.group,
    callback = function(ev)
      if not vim.startswith(tostring(ev.data.params.token), FLYCHECK_TOKEN_PREFIX) then return end
      local kind = ev.data.params.value.kind
      if kind == "begin" then started = true end
      if kind == "end" and started then vim.schedule(done) end
    end,
  })
  wait.timer:start(
    FLYCHECK_START_TIMEOUT_MS,
    0,
    vim.schedule_wrap(function()
      if not started then done() end
    end)
  )

  set_check_status("Code actions: waiting for cargo check")
  vim.api.nvim_buf_call(bufnr, function() vim.cmd("silent write") end)
end

---@param opts vim.lsp.buf.code_action.Opts
local function code_action_at_live(opts)
  local bufnr = vim.api.nvim_get_current_buf()
  local client = vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/codeAction" })[1]
  if not client then return vim.lsp.buf.code_action(opts) end

  -- For servers that read context.diagnostics (rust-analyzer does not):
  -- the live positions, else no fix is offered once a diagnostic moved.
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local diagnostics = live_diagnostics_at(bufnr, row - 1, col)
  opts.context = vim.tbl_extend("force", opts.context or {}, {
    diagnostics = to_lsp_diagnostics(diagnostics, client.offset_encoding),
  })
  vim.lsp.buf.code_action(opts)
end

-- <leader>ca. With stale cargo check fixes (rust-analyzer, unsaved edits
-- moved a check diagnostic): save, wait for the check, then the list. A
-- second press while it waits opens the list at once.
---@param opts? vim.lsp.buf.code_action.Opts
function _G.code_action_live(opts)
  opts = opts or {}
  if check_wait then
    stop_check_wait()
    return code_action_at_live(opts)
  end

  local bufnr = vim.api.nvim_get_current_buf()
  if not flycheck_stale(bufnr) then return code_action_at_live(opts) end

  local win = vim.api.nvim_get_current_win()
  save_then_await_check(bufnr, function()
    -- Another window, or new edits since the save: the list would not be
    -- for what the user asked.
    if vim.api.nvim_get_current_win() ~= win or vim.bo[bufnr].modified then
      return vim.notify("cargo check finished: press <leader>ca again")
    end
    code_action_at_live(opts)
  end)
end

-- Shared with the nvim-tree picker below, which builds its own window-picker
-- instance to draw the window letters.
local window_picker_opts = {
  hint = "floating-big-letter",
  autoselect_one = true,
  include_current_win = false,
  selection_chars = "ENCTIRSGOB",
  use_winbar = "never", -- "always" | "never" | "smart"

  -- the foreground (text) color of the picker
  fg_color = "#ededed",

  -- if you have include_current_win == true, then current_win_hl_color will
  -- be highlighted using this background color
  current_win_hl_color = "#e35e4f",

  -- all the windows except the current window will be highlighted using this
  -- color
  other_win_hl_color = "#44cc41",
}

-- Letters for the split hints on window borders; none of the window letters
-- above and none of the b/n/r/s motions. Digits take over when they run out.
local SPLIT_HINT_CHARS = "ADUXPHLMWFVYZ123456789"
local SPLIT_HINT_HL = "NvimTreeSplitHint"
-- Split-hint letter colors per background: solarized blue on dark, the
-- picker accent on light.
local SPLIT_HINT_FG = { dark = "#268bd2", light = "#e35e4f" }
local ESC = "\27"

---@alias SplitSide "left"|"right"|"above"|"below"

---@class SplitHint
---@field win integer window to split
---@field side SplitSide
---@field row integer 1-based screen row of the hint
---@field col integer 1-based screen column of the hint

-- One hint per border of each window: the separator to its right, the status
-- line below it, and the outer edge for windows on the left or top margin.
---@param windows integer[]
---@return SplitHint[]
local function split_hints(windows)
  local geometry = {}
  local min_col, min_row = math.huge, math.huge
  for _, win in ipairs(windows) do
    local pos = vim.fn.win_screenpos(win)
    local g = { row = pos[1], col = pos[2], width = vim.api.nvim_win_get_width(win), height = vim.api.nvim_win_get_height(win) }
    geometry[win] = g
    min_col = math.min(min_col, g.col)
    min_row = math.min(min_row, g.row)
  end

  local hints = {}
  for _, win in ipairs(windows) do
    local g = geometry[win]
    local mid_row = g.row + math.floor(g.height / 2)
    local mid_col = g.col + math.floor(g.width / 2)
    -- The separator column; on the screen edge the hint sits inside the window.
    table.insert(hints, { win = win, side = "right", row = mid_row, col = math.min(g.col + g.width, vim.o.columns) })
    table.insert(hints, { win = win, side = "below", row = g.row + g.height, col = mid_col })
    if g.col == min_col then
      table.insert(hints, { win = win, side = "left", row = mid_row, col = math.max(g.col - 1, 1) })
    end
    if g.row == min_row then
      table.insert(hints, { win = win, side = "above", row = math.max(g.row - 1, 1), col = mid_col })
    end
  end
  return hints
end

---@param hint SplitHint
---@param char string
---@return integer float window
local function draw_split_hint(hint, char)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { char })
  local win = vim.api.nvim_open_win(buf, false, {
    relative = "editor",
    row = hint.row - 1,
    col = hint.col - 1,
    width = 1,
    height = 1,
    style = "minimal",
    focusable = false,
    zindex = 300,
  })
  vim.wo[win].winhighlight = "Normal:" .. SPLIT_HINT_HL
  return win
end

---@param hint SplitHint
---@return integer new window
local function split_at(hint)
  local command = ({ left = "leftabove vsplit", right = "rightbelow vsplit", above = "leftabove split", below = "rightbelow split" })[hint.side]
  local new_win
  -- win_call restores the current window (the tree) afterwards; nvim-tree
  -- switches to the returned window itself.
  vim.api.nvim_win_call(hint.win, function()
    vim.cmd(command)
    new_win = vim.api.nvim_get_current_win()
  end)
  return new_win
end

-- nvim-tree window picker: the window letters from window-picker plus a
-- letter on every border; a border letter opens the file in a new split there.
---@return integer? target window, nil when cancelled
local function pick_window_or_split()
  local config = vim.tbl_deep_extend("force", require("window-picker.config"), window_picker_opts)
  local hint = require("window-picker.hints." .. config.hint .. "-hint"):new()
  local picker = require("window-picker.builder"):new():set_config(config):set_hint(hint):build()

  local windows = picker:_get_windows()
  if #windows == 0 then return nil end
  if config.autoselect_one and #windows == 1 then return windows[1] end

  -- Resolved at pick time so it follows light/dark mode.
  local normal_bg = vim.api.nvim_get_hl(0, { name = "Normal", link = false }).bg
  vim.api.nvim_set_hl(0, SPLIT_HINT_HL, { fg = SPLIT_HINT_FG[vim.o.background], bg = normal_bg, bold = true })
  local hints = split_hints(windows)
  local floats = {}
  picker.hint:draw(windows)
  for i, h in ipairs(hints) do
    if i > #SPLIT_HINT_CHARS then break end
    floats[#floats + 1] = draw_split_hint(h, SPLIT_HINT_CHARS:sub(i, i))
  end
  vim.cmd.redraw()

  local ok, char = pcall(vim.fn.getcharstr)
  picker.hint:clear()
  for _, f in ipairs(floats) do
    if vim.api.nvim_win_is_valid(f) then vim.api.nvim_win_close(f, true) end
  end
  vim.cmd.redraw()
  if not ok or char == ESC then return nil end

  for i, c in ipairs(picker.chars) do
    if char:lower() == c:lower() and windows[i] then return windows[i] end
  end
  local index = SPLIT_HINT_CHARS:find(char:upper(), 1, true)
  if index and hints[index] then return split_at(hints[index]) end
  return nil
end

local function on_init(client)
  -- disable highlighting from lsp
  if client.server_capabilities then
    client.server_capabilities.documentFormattingProvider = false
    client.server_capabilities.semanticTokensProvider = false -- turn off semantic tokens
  end
end

-- https://lazy.folke.io/spec
---@type LazySpec
local spec = {
  {
    "maxmx03/solarized.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      vim.o.termguicolors = true
      vim.o.background = desktop_color_mode()
      vim.g["custom#isdarkmode"] = vim.o.background == "dark" and 1 or 0
      vim.cmd([[
        let &t_8f = "\<Esc>[38;2;%lu;%lu;%lum"
        let &t_8b = "\<Esc>[48;2;%lu;%lu;%lum"
      ]])
      init_solarized_scheme()
      -- The ColorScheme autocmd sets ColorColumn for dark and light.
      vim.cmd("colorscheme solarized")
    end,
  },
  {
    "Joakker/lua-json5",
    priority = 999,
    build = "./install.sh",
  }, -- end json5

  -- ━━ Vimscript Plugins ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  { "rmagatti/logger.nvim" },
  { "AndrewRadev/bufferize.vim" },
  { "nvim-lua/plenary.nvim" },
  { "rcarriga/nvim-notify" },
  {
    "tpope/vim-commentary",
    config = function()
      label_maps({
        { "n", "gc", "Comment on/off (motion)" },
        { "x", "gc", "Comment on/off" },
        { "o", "gc", "A comment" },
        { "n", "gcc", "Comment line on/off" },
        { "n", "gcu", "Uncomment adjacent lines" },
      })
    end,
  },
  -- { "tpope/vim-repeat" " remaps <c-r> },
  {
    "tpope/vim-surround",
    config = function()
      label_maps({
        { "n", "ys", "Add surround (motion)" },
        { "n", "yss", "Surround the line" },
        { "n", "yS", "Add surround on own lines (motion)" },
        { "n", "ySs", "Surround the line on own lines" },
        { "n", "ySS", "Surround the line on own lines" },
        { "n", "cs", "Change surround" },
        { "n", "cS", "Change surround, text on own lines" },
        { "n", "ds", "Delete surround" },
        { "x", "gS", "Surround the selection" },
        { "i", "<C-g>s", "Insert surround" },
        { "i", "<C-g>S", "Insert surround on own lines" },
      })
    end,
  },
  {
    "tpope/vim-speeddating",
    config = function()
      label_maps({
        { "n", "d<C-a>", "Time under cursor to now (UTC)" },
        { "n", "d<C-x>", "Time under cursor to now (local)" },
      })
    end,
  },
  { "will133/vim-dirdiff" },
  {
    "Konfekt/FastFold",
    init = function() vim.g.fastfold_fold_command_suffixes = {} end,
    config = function()
      -- FastFold's FileType and BufWritePost hooks run `windo` and `wincmd
      -- w`. For a hidden buffer nvim runs autocommands in its autocmd
      -- window, which `wincmd w` cannot return to: after a reload of a
      -- hidden buffer (checktime) the current buffer was another one, and
      -- nvim then skipped the buffer's reload callbacks, so language
      -- servers kept the old text. Skip the hooks in the autocmd window.
      -- FastFold creates its hooks at VimEnter.
      vim.api.nvim_create_autocmd("VimEnter", {
        once = true,
        callback = function()
          vim.api.nvim_clear_autocmds({ group = "FastFoldEnter", event = { "FileType", "BufWritePost" } })
          vim.api.nvim_create_autocmd({ "FileType", "BufWritePost" }, {
            group = "FastFoldEnter",
            callback = function()
              if vim.fn.win_gettype() ~= "autocmd" then vim.cmd("FastFoldUpdate") end
            end,
          })
        end,
      })

      local labels = { { "n", "zuz", "Update folds" } }
      for _, mode in ipairs({ "n", "x", "o" }) do
        vim.list_extend(labels, {
          { mode, "zj", "Start of next fold" },
          { mode, "zk", "End of previous fold" },
          { mode, "[z", "Start of open fold" },
          { mode, "]z", "End of open fold" },
        })
      end
      label_maps(labels)
    end,
  },
  { "mhinz/vim-grepper" },
  {
    "maxbrunsfeld/vim-yankstack",
    init = function()
      -- nvim reads Escape and a key that arrive together (it was busy, or
      -- fast typing) as Alt+key: with yankstack's Insert-mode <M-p>, "o
      -- Escape p" inserted a yank and stayed in Insert mode (Visual mode:
      -- replaced the selection). Unmapped there, <M-p> leaves the mode and
      -- runs Normal-mode <M-p>, which outside a paste is `p`.
      vim.g.yankstack_map_keys = 0
    end,
    config = function()
      vim.keymap.set("n", "<M-p>", "<Plug>yankstack_substitute_older_paste", { desc = "Older yank instead of the paste" })
      vim.keymap.set("n", "<M-P>", "<Plug>yankstack_substitute_newer_paste", { desc = "Newer yank instead of the paste" })

      label_maps({
        { "n", "gp", "Paste after, cursor after it" },
        { "n", "gP", "Paste before, cursor after it" },
        { "x", "gp", "Paste over, cursor after it" },
        { "x", "gP", "Paste over, cursor after it" },
      })
    end,
  },
  {
    "mg979/vim-visual-multi",
    branch = "master",
    init = function()
      -- TODO?: Add 'custom motions':
      -- <https://github.com/mg979/vim-visual-multi/blob/a6975e7c1ee157615bbc80fc25e4392f71c344d4/doc/vm-settings.txt#L124>

      -- Find default mappings here:
      -- <https://github.com/mg979/vim-visual-multi/blob/a6975e7c1ee157615bbc80fc25e4392f71c344d4/autoload/vm/maps/all.vim#L80>

      vim.g.VM_default_mappings = 0
      vim.g.VM_mouse_mappings = 0
      -- `\\` (twice Mod3 + c on Bone 2) timed out between its keys; which-key
      -- waits after `,`. `,` is also floaterm's prefix: see vm_leader_start.
      local VM_LEADER = ","
      vim.g.VM_leader = VM_LEADER
      -- See: https://github.com/mg979/vim-visual-multi/issues/241
      vim.g.VM_maps = {
        ["Exit"] = "<C-C>", -- quit VM
        ["Find Under"] = "<C-g>", -- replace C-n
        ["Find Subword Under"] = "<C-g>", -- replace visual C-n
        ["Toggle Mappings"] = "<CR>", -- toggle VM buffer mappings
        ["Undo"] = "u",
        ["Redo"] = "j",
        -- The which-key group `,C` (VM_CASES) shows the targets; VM's menu
        -- only prompted for a letter.
        ["Case Conversion Menu"] = "",
        -- `,` is the leader: as VM's repeat-find motion it would be a full
        -- map, and which-key would not wait after it.
        ["Motion ,"] = "",

        ["Add Cursor Down"] = "<C-h>",
        ["Add Cursor Up"] = "<C-l>",
        ["Goto Next"] = "]",
        ["Goto Prev"] = "[",
        ["Find Next"] = "h",
        ["Find Prev"] = "l",
        ["Skip Region"] = "q",
        ["Remove Region"] = "Q",
        ["Replace"] = "", -- previously 'R'
        ["Replace Characters"] = "", -- previously 'r'
        ["Replace Pattern"] = "",
        ["Motion h"] = "b",
        ["Motion j"] = "n",
        ["Motion k"] = "r",
        ["Motion l"] = "s",
        -- Same delta at every cursor (4 4 4 -> 5 5 5).
        ["Increase"] = "g<C-a>",
        ["Decrease"] = "g<C-x>",
        -- Plugin's progressive mode starts at +1 (4 4 4 -> 5 6 7); the
        -- sequence maps on <C-a>/<C-x> below keep the first cursor
        -- (4 4 4 -> 4 5 6).
        ["gIncrease"] = "",
        ["gDecrease"] = "",
      }

      vim.cmd([[
        " Increment by count*index per cursor, first cursor unchanged.
        " Plugin's progressive mode starts at +count, so step back once.
        function! VM_SequenceNumbers(increase, count)
          call vm#commands#increase_or_decrease(a:increase, 0, a:count, v:true)
          call vm#commands#increase_or_decrease(!a:increase, 0, a:count, v:false)
        endfunction

        function! VM_Start()
          let g:yankring_record_enabled = 0
          if exists("AutoPairsToggle")
            call AutoPairsToggle()
          endif

          nnoremap <buffer> <silent> <C-a> :<C-u>call VM_SequenceNumbers(1, v:count1)<CR>
          nnoremap <buffer> <silent> <C-x> :<C-u>call VM_SequenceNumbers(0, v:count1)<CR>
        endfunction
      ]])

      vim.cmd([[
        function! VM_Exit()
          let g:yankring_record_enabled = 1
          if exists("AutoPairsToggle")
            call AutoPairsToggle()
          endif

          silent! nunmap <buffer> <C-a>
          silent! nunmap <buffer> <C-x>
        endfunction
      ]])

      -- Targets of the which-key group `,C`: key, VM's case name, label.
      local VM_CASES = {
        { "S", "snake_upper", "SNAKE_UPPERCASE" },
        { "s", "snake", "snake_case" },
        { "c", "camel", "camelCase" },
        { "P", "pascal", "PascalCase" },
        { "-", "dash", "dash-case" },
        { ".", "dot", "dot.case" },
        { "<Space>", "space", "space case" },
        { "t", "title", "Title Case" },
        { "C", "capitalize", "Capitalized" },
        { "U", "upper", "UPPERCASE" },
        { "u", "lower", "lowercase" },
      }

      -- which-key labels of VM's leader maps, by <Plug>(VM-<name>). VM's
      -- maps have none; other names show in lower case.
      local VM_LABELS = {
        ["Align"] = "align cursors",
        ["Align-Char"] = "align by character",
        ["Align-Regex"] = "align by pattern",
        ["Numbers"] = "prepend numbers",
        ["Numbers-Append"] = "append numbers",
        ["Zero-Numbers"] = "prepend numbers from 0",
        ["Zero-Numbers-Append"] = "append numbers from 0",
        ["Alpha-Increase"] = "increase, letters too",
        ["Alpha-Decrease"] = "decrease, letters too",
        ["Transpose"] = "rotate selection texts",
        ["Split-Regions"] = "split at pattern",
        ["Filter-Regions"] = "keep matches of pattern",
        ["Transform-Regions"] = "change with expression",
        ["Remove-Every-n-Regions"] = "remove every n-th cursor",
        ["Run-Dot"] = "repeat last change",
        ["Goto-Regex"] = "move cursors to typed text",
        ["Goto-Regex!"] = "same, remove cursors without match",
        ["Case-Setting"] = "cycle case sensitivity",
        ["Rewrite-Last-Search"] = "search current selection",
        ["Toggle-Single-Region"] = "one selection only on/off",
        ["Visual-Reduce"] = "remove cursors outside",
        ["Visual-Subtract"] = "remove cursors inside",
      }

      local vm_buf = nil
      local vm_hidden = {} -- global leader maps, put back at exit
      local vm_groups_added = false

      local function vm_leader_start()
        vm_buf = vim.api.nvim_get_current_buf()

        -- floaterm's `,` maps would run where VM has no map and show in
        -- which-key's popup.
        for _, m in ipairs(vim.api.nvim_get_keymap("n")) do
          if vim.startswith(m.lhs, VM_LEADER) and not (m.desc or ""):find("which-key-trigger", 1, true) then
            table.insert(vm_hidden, vim.fn.maparg(m.lhs, "n", false, true))
            vim.keymap.del("n", m.lhs)
          end
        end

        -- Once: each add appends to which-key's specs.
        if not vm_groups_added then
          require("which-key").add({
            { VM_LEADER .. "C", group = "case conversion" },
            { VM_LEADER .. "0", group = "numbers from 0" },
          })
          vm_groups_added = true
        end

        -- VM maps its keys after this hook.
        local buf = vm_buf
        vim.schedule(function()
          if not vim.api.nvim_buf_is_valid(buf) or not vim.b[buf].visual_multi then return end

          vim.api.nvim_buf_call(buf, function()
            for _, mode in ipairs({ "n", "x" }) do
              for _, m in ipairs(vim.api.nvim_buf_get_keymap(buf, mode)) do
                local name = (m.rhs or ""):match("^<Plug>%(VM%-(.+)%)$")
                if name and vim.startswith(m.lhs, VM_LEADER) then
                  local map = vim.fn.maparg(m.lhs, mode, false, true)
                  map.desc = VM_LABELS[name] or name:gsub("%-", " "):lower()
                  vim.fn.mapset(mode, false, map)
                end
              end
            end
          end)

          for _, case in ipairs(VM_CASES) do
            vim.keymap.set(
              "n",
              VM_LEADER .. "C" .. case[1],
              function() vim.cmd(("call b:VM_Selection.Case.convert('%s')"):format(case[2])) end,
              { buffer = buf, desc = case[3] }
            )
          end
        end)
      end

      local function vm_leader_exit()
        for _, case in ipairs(VM_CASES) do
          -- Missing when VM exited before vm_leader_start's schedule.
          pcall(vim.keymap.del, "n", VM_LEADER .. "C" .. case[1], { buffer = vm_buf })
        end

        for _, map in ipairs(vm_hidden) do
          vim.fn.mapset("n", false, map)
        end
        vm_hidden = {}
      end

      local group = vim.api.nvim_create_augroup("vm_leader", {})
      vim.api.nvim_create_autocmd("User", { group = group, pattern = "visual_multi_start", callback = vm_leader_start })
      vim.api.nvim_create_autocmd("User", { group = group, pattern = "visual_multi_exit", callback = vm_leader_exit })
    end,
  },

  -- General plugins
  {
    "junegunn/vim-easy-align",
    config = function()
      vim.keymap.set("x", "ga", "<Plug>(EasyAlign)", { noremap = false, desc = "Align (EasyAlign)" })
      vim.keymap.set("n", "ga", "<Plug>(EasyAlign)", { noremap = false, desc = "Align (EasyAlign)" })
    end,
  },
  { "junegunn/vim-peekaboo" },
  {
    "MattesGroeger/vim-bookmarks",
    config = function()
      vim.g.bookmark_no_default_key_mappings = 1
      -- The plugin was sourced before this setting: its defaults are set.
      label_maps({
        { "n", "mc", "Clear" },
        { "n", "mp", "Prev" },
        { "n", "mkk", "Move Up" },
        { "n", "mjj", "Move Down" },
      })
      ---@diagnostic disable-next-line: redefined-local
      local autocmd = vim.api.nvim_create_autocmd -- Create autocommand
      local mark_bindings = {
        { "mm", ":BookmarkToggle<CR>", mode = "n", desc = "Toggle" },
        { "mi", ":BookmarkAnnotate<CR>", mode = "n", desc = "Annotate" },
        { "mn", ":BookmarkNext<CR>", mode = "n", desc = "Next" },
        { "mr", ":BookmarkPrev<CR>", mode = "n", desc = "Prev" },
        { "ma", ":BookmarkShowAll<CR>", mode = "n", desc = "Show All" },
        { "md", ":BookmarkClear<CR>", mode = "n", desc = "Clear" },
        { "mx", ":BookmarkClearAll<CR>", mode = "n", desc = "Clear All" },
        { "mh", ":BookmarkMoveUp<CR>", mode = "n", desc = "Move Up" },
        { "ml", ":BookmarkMoveDown<CR>", mode = "n", desc = "Move Down" },
        { "mg", ":BookmarkMoveToLine<CR>", mode = "n", desc = "Move To Line" },
        {
          "mA",
          "<cmd>lua require('telescope.builtin').marks()<cr>",
          mode = "n",
          desc = "Show All (Telescope)",
        },
      }

      autocmd("BufEnter", {
        pattern = "*",
        callback = function()
          -- Don't set mappings in nerdtree
          if vim.bo.filetype == "nerdtree" then return end

          for _, kb in ipairs(mark_bindings) do
            vim.keymap.set(kb["mode"], kb[1], kb[2], { noremap = false, desc = kb["desc"], buffer = true })
          end
        end,
      })

      autocmd("FileType", {
        pattern = "nerdtree",
        callback = function()
          for _, kb in ipairs(mark_bindings) do
            vim.keymap.del(kb[1], kb[2], { buffer = true })
          end
        end,
      })
    end,
  },
  {
    "vim-scripts/EnhancedJumps",
    lazy = false,
    dependencies = { "vim-scripts/ingo-library" },
    config = function()
      local ej_bindings = {
        { "n", "<Leader>h", "<Plug>EnhancedJumpsOlder", "EJ: Jump Older" },
        { "n", "<Leader>l", "<Plug>EnhancedJumpsNewer", "EJ: Jump Newer" },
        { "n", "<Leader>gh", "<Plug>EnhancedJumpsLocalOlder", "EJ: Jump Older (Local)" },
        { "n", "<Leader>gl", "<Plug>EnhancedJumpsLocalNewer", "EJ: Jump Newer (Local)" },
      }

      for _, kb in ipairs(ej_bindings) do
        vim.keymap.set(kb[1], kb[2], kb[3], { noremap = false, silent = true, desc = kb[4] })
      end

      -- The plugin maps <C-i>: a <Tab> label would make a second map.
      label_maps({
        { "n", "g<C-o>", "EJ: Jump Older (Local)" },
        { "n", "g<C-i>", "EJ: Jump Newer (Local)" },
        { "n", "<Leader><C-o>", "EJ: Jump Older (Other Buffer)" },
        { "n", "<Leader><C-i>", "EJ: Jump Newer (Other Buffer)" },
      })
    end,
  },

  -- My own plugins/forks
  { "leandros/vim-misc" },
  { "leandros/QFEnter" },
  { "leandros/vim-bufkill" },

  -- ━━ Syntax plugins ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  { "dummyunit/vim-fastbuild", ft = { "fastbuild" } },
  { "wlangstroth/vim-racket", ft = { "racket" } },
  { "leandros/hlsl.vim", ft = { "hlsl" } },
  { "leandros/vim-gn", ft = { "gn" } },
  { "aexpl/vim-aexpl", ft = { "aexpl" } },
  { "jparise/vim-graphql", ft = { "graphql" } },
  { "qnighy/lalrpop.vim", ft = { "lalrpop" } },
  { "rust-lang/rust.vim", ft = { "rust" } },
  { "cespare/vim-toml", ft = { "toml" }, branch = "main" },
  { "NoahTheDuke/vim-just" },
  { "jvirtanen/vim-hcl" },
  { "towolf/vim-helm" },
  {
    "fatih/vim-go",
    build = function() vim.cmd(":GoUpdateBinaries") end,
  },
  { "alx741/vim-hindent" },
  {
    "LnL7/vim-nix",
    ft = { "nix" },
    build = function() vim.cmd([[shellescape("nix profile install nixpkgs#nixpkgs-fmt")]]) end,
  },
  { "elixir-editors/vim-elixir" },
  { "Vimjas/vim-python-pep8-indent", ft = { "python" } },
  { "nickeb96/fish.vim", ft = { "fish" } },
  { "pearofducks/ansible-vim" },
  { "imsnif/kdl.vim" },
  { "maxbane/vim-asm_ca65" },
  { "leafgarland/typescript-vim" },
  { "pangloss/vim-javascript" },
  { "elzr/vim-json" },
  { "jasdel/vim-smithy" },
  { "jubnzv/IEC.vim" },
  {
    "ziglang/zig.vim",
    config = function()
      vim.g.zig_fmt_autosave = 0
      -- don't show parse errors in a separate window
      vim.g.zig_fmt_parse_errors = 0
    end,
  },

  -- ━━ autotag (autoclose html) ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  {
    "windwp/nvim-ts-autotag",
    ft = { "html", "htmldjango" },
    opts = {
      opts = {
        -- Defaults
        enable_close = true, -- Auto close tags
        enable_rename = true, -- Auto rename pairs of tags
        enable_close_on_slash = true, -- Auto close on trailing </
      },
      aliases = {
        ["htmldjango"] = "html",
      },
      -- Also override individual filetype configs, these take priority.
      -- Empty by default, useful if one of the "opts" global settings
      -- doesn't work well in a specific filetype
      per_filetype = {
        ["html"] = {
          --enable_close = false
        },
        ["htmldjango"] = {
          enable_close = true, -- Auto close tags
          enable_rename = true, -- Auto rename pairs of tags
          enable_close_on_slash = true, -- Auto close on trailing </
        },
      },
    },
  },

  -- ━━ Completion ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  -- Snippet syntax described here:
  -- <https://github.com/Microsoft/language-server-protocol/blob/master/snippetSyntax.md>
  --
  -- Press <c-j> to close autocomplete menu and navigate between locations in
  -- the snippet.
  --
  -- Add a new snippet with :VsnipOpen when in a file of the correct file type.
  -- It opens ~/.vsnip-internal, which is not in the public dotfiles repo. Put
  -- a snippet in the repo's .vsnip only when it has no internal code.
  {
    "hrsh7th/vim-vsnip",
    init = function()
      -- :VsnipOpen and :VsnipYank write to vsnip_snippet_dir, so new
      -- snippets stay private by default. ~/.vsnip links to the repo.
      vim.g.vsnip_snippet_dir = vim.fs.joinpath(vim.env.HOME, ".vsnip-internal")
      vim.g.vsnip_snippet_dirs = { vim.fs.joinpath(vim.env.HOME, ".vsnip") }

      -- Expand
      imap("<C-n>", "vsnip#expandable()  ? '<Plug>(vsnip-expand)'         : '<C-n>'", { expr = true })
      smap("<C-n>", "vsnip#expandable()  ? '<Plug>(vsnip-expand)'         : '<C-n>'", { expr = true })

      -- Expand or jump
      imap("<C-s>", "vsnip#available(1)  ? '<Plug>(vsnip-expand-or-jump)' : '<C-s>'", { expr = true })
      smap("<C-s>", "vsnip#available(1)  ? '<Plug>(vsnip-expand-or-jump)' : '<C-s>'", { expr = true })

      -- Jump forward or backward
      imap("<Tab>", "vsnip#jumpable(1)   ? '<Plug>(vsnip-jump-next)'      : '<Tab>'", { expr = true })
      smap("<Tab>", "vsnip#jumpable(1)   ? '<Plug>(vsnip-jump-next)'      : '<Tab>'", { expr = true })
      -- Issues: <https://github.com/hrsh7th/nvim-cmp/issues/770>
      imap("<S-Tab>", "vsnip#jumpable(-1)  ? '<Plug>(vsnip-jump-prev)'      : '<S-Tab>'", { expr = true })
      smap("<S-Tab>", "vsnip#jumpable(-1)  ? '<Plug>(vsnip-jump-prev)'      : '<S-Tab>'", { expr = true })

      -- If you want to use snippet for multiple filetypes, you can `g:vsnip_filetypes` for it.
      vim.g.vsnip_filetypes = {
        javascriptreact = { "javascript" },
        typescriptreact = { "javascript" },
      }

      -- Cache completion items once when loading the buffer.
      vim.api.nvim_exec([[
	      autocmd FileType * call vsnip#get_complete_items(bufnr())
      ]], false)
    end,
  }, -- end vim-vsnip

  {
    "hrsh7th/nvim-cmp",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp", -- LSP completion source for nvim-cmp
      "hrsh7th/cmp-vsnip", -- Snippet completion source for nvim-cmp
      "hrsh7th/cmp-path", -- Completion for paths
      "hrsh7th/cmp-buffer", -- Completion from buffer
      "hrsh7th/cmp-cmdline", -- Completion for :... commands
    },
    config = function()
      local cmp = require("cmp")

      -- With SelectBehavior.Insert, nvim-cmp writes the selected item through
      -- feedkeys and drops a write that comes while one is pending
      -- (custom_entries_view._insert): after quick <C-n>s the buffer showed
      -- one item and another was selected. cmp's write waits for all queued
      -- keys first, so each <C-n> of a burst found one pending. Type the
      -- same keys at the front of the queue: each write is done before the
      -- next key, and undo and "." stay as with cmp's write.
      local cmp_keymap = require("cmp.utils.keymap")
      local cmp_feedkeys = require("cmp.utils.feedkeys")
      local cmp_insert_mt = getmetatable(require("cmp.view.custom_entries_view")._insert)
      local cmp_insert = cmp_insert_mt.__call
      cmp_insert_mt.__call = function(this, view, word)
        -- The command line and other modes keep cmp's own write.
        if vim.api.nvim_get_mode().mode ~= "i" then return cmp_insert(this, view, word) end

        local col = vim.api.nvim_win_get_cursor(0)[2]
        local keys = cmp_keymap.indentkeys()
          .. cmp_keymap.backspace(vim.api.nvim_get_current_line():sub(view.offset, col))
          .. (word or "")
          .. cmp_keymap.indentkeys(vim.bo.indentkeys)
        local release = cmp.suspend()
        cmp_feedkeys.call(keys, "int", vim.schedule_wrap(release))
      end
      -- local function vsnip_complete()
      --   cmp.complete({
      --     config = {
      --       sources = {
      --         { name = 'vsnip' }
      --       }
      --     }
      --   })
      -- end

      local has_words_before = function()
        unpack = unpack or table.unpack
        local line, col = unpack(vim.api.nvim_win_get_cursor(0))
        return col ~= 0 and vim.api.nvim_buf_get_lines(0, line - 1, line, true)[1]:sub(col, col):match("%s") == nil
      end

      local feedkey = function(key, mode) vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(key, true, true, true), mode, true) end

      -- Where <C-j> closed the menu. A <Tab> there inserts a tab instead of
      -- opening the menu again; any edit, move or InsertLeave ends that.
      local dismissed_at = nil
      local edit_position = function()
        return { vim.api.nvim_get_current_buf(), vim.api.nvim_buf_get_changedtick(0), vim.api.nvim_win_get_cursor(0) }
      end
      vim.api.nvim_create_autocmd("InsertLeave", {
        group = vim.api.nvim_create_augroup("cmp_dismissed", {}),
        callback = function() dismissed_at = nil end,
      })

      --local selectopts = { behavior = cmp.SelectBehavior.Select }
      local selectopts = { behavior = cmp.SelectBehavior.Insert }

      cmp.setup({
        window = {
          completion = cmp.config.window.bordered(),
          documentation = cmp.config.window.bordered(),
        },

        completion = {
          completeopt = vim.o.completeopt,
        },

        preselect = cmp.PreselectMode.None,

        -- Enable LSP snippets
        snippet = {
          expand = function(args) vim.fn["vsnip#anonymous"](args.body) end,
        },

        --formatting = {
        --  format = function (entry, vim_item)
        --    vim_item.dup = { buffer = 1, path = 1, nvim_lsp = 0 }
        --  end
        --},

        mapping = {
          ["<C-r>"] = cmp.mapping.select_prev_item(selectopts),
          ["<C-n>"] = cmp.mapping({
            i = function()
              if cmp.visible() then
                cmp.select_next_item(selectopts)
              else
                cmp.complete()
              end
            end,
            c = cmp.mapping.select_next_item(selectopts),
            s = cmp.mapping.select_next_item(selectopts),
          }),
          --['<C-s>'] = cmp.mapping(vsnip_complete, { 'i' }),
          -- Add tab support
          ["<S-Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_prev_item(selectopts)
            elseif vim.fn["vsnip#jumpable"](-1) == 1 then
              feedkey("<Plug>(vsnip-jump-prev)", "")
            else
              fallback()
            end
          end, { "i", "s" }),

          ["<Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_next_item(selectopts)
            elseif vim.fn["vsnip#available"](1) == 1 then
              feedkey("<Plug>(vsnip-expand-or-jump)", "")
            elseif has_words_before() and not vim.deep_equal(dismissed_at, edit_position()) then
              cmp.complete()
            else
              -- Some servers (tombi, lua_ls) have tab or space as trigger character:
              -- without the suspend, the inserted tab opens the menu.
              local release = cmp.core:suspend()
              fallback() -- The fallback function sends a already mapped key. In this case, it's probably `<Tab>`.
              vim.schedule(release)
            end
          end, { "i", "s" }),

          ["<C-,>"] = cmp.mapping.scroll_docs(-4),
          ["<C-.>"] = cmp.mapping.scroll_docs(4),
          ["<C-j>"] = cmp.mapping(function(fallback)
            if cmp.close() then
              dismissed_at = edit_position()
            else
              fallback()
            end
          end, { "i" }),
          ["<CR>"] = function(fallback)
            if cmp.visible() and cmp.get_selected_entry() ~= nil then
              cmp.confirm({
                behavior = cmp.ConfirmBehavior.Insert,
                select = false,
              })
            else
              fallback()
            end
          end,
        },

        -- Installed sources
        sources = cmp.config.sources({
          { name = "lazydev" },
          { name = "nvim_lsp" },
          { name = "vsnip" },
        }, {
          { name = "buffer" },
          { name = "path" },
        }),
      })

      -- Set configuration for specific filetype.
      cmp.setup.filetype("gitcommit", {
        sources = cmp.config.sources({
          -- { name = 'cmp_git' }, -- You can specify the `cmp_git` source if you were installed it.
        }, {
          { name = "buffer" },
        }),
      })

      -- Use buffer source for `/` and `?` (if you enabled `native_menu`, this won't work anymore).
      cmp.setup.cmdline({ "/", "?" }, {
        mapping = cmp.mapping.preset.cmdline(),
        sources = {
          { name = "buffer" },
        },
      })

      -- Use cmdline & path source for ':' (if you enabled `native_menu`, this won't work anymore).
      cmp.setup.cmdline(":", {
        mapping = cmp.mapping.preset.cmdline(),
        sources = cmp.config.sources({
          { name = "path" },
        }, {
          { name = "cmdline" },
        }),
      })
    end,
  }, -- end cmp

  -- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
  -- ┃                           LSP                           ┃
  -- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
  -- ━━ Mason ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  {
    "mason-org/mason.nvim",
    opts = {
      ui = {
        border = "rounded",
        icons = {
          package_installed = "✓",
          package_pending = "➜",
          package_uninstalled = "✗",
        },
      },
    },
  }, -- end mason

  -- ━━ codesettings.nvim ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  {
    "mrjones2014/codesettings.nvim",
    tag = "v1.6.3",
    -- commit = "161731f802c742b48ee3f6850ff47638ca351f82",
    -- dir = vim.fs.joinpath(os.getenv("HOME"), "github/codesettings.nvim"),
    opts = {
      config_file_paths = {
        ".vscode/settings.json",
        ".vscode/settings.jsonc",
        "codesettings.json",
        "lspsettings.json",
      },
      jsonls_integration = true,
      lua_ls_integration = true,
      jsonc_filetype = true,
      live_reload = true,
      ---Provide your own root dir; can be a string or function returning a string.
      ---It should be/return the full absolute path to the root directory.
      ---If not set, defaults to `require('codesettings.util').get_root()`
      root_dir = function()
        local filename = vim.api.nvim_buf_get_name(0)
        local dirs = vim.fs.find({ ".vscode" }, { upward = true, path = vim.fs.dirname(filename), type = "directory" })
        if #dirs == 0 then
          local root = vim.fs.root(0, { "Cargo.toml", ".git", ".jj" })
          return root
        end
        local root_dir = vim.fs.dirname(dirs[1])
        return root_dir
      end,
      --- How to merge lists; 'append' (default), 'prepend' or 'replace'
      merge_lists = "append",
    },
    ft = { "json", "jsonc", "lua" },
  }, -- end codesettings.nvim

  -- ━━ Mason LSP Config ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  -- Mostly Supported Servers:
  --  "tsserver",
  --  "eslint",
  --  "gopls",
  --  "bashls",
  --  "lua_ls",
  --  "vimls",
  --  "jedi_language_server", -- python
  --  "pylsp", -- depends on the above
  --  "rnix",
  --  "elixirls",
  --  "erlangls",
  --  "clangd",
  --  "cmake",
  --  "zls", -- zig
  {
    "mason-org/mason-lspconfig.nvim",
    opts = {
      automatic_installation = false,
      automatic_enable = false,
      ensure_installed = {
        "yamlls",
        "bashls",
        "lua_ls",
        "vimls",
        "tombi",
        "tinymist", -- typst; typst-preview.nvim uses the same binary
      },
    },
  }, -- end mason_lspconfig

  -- ━━ LSP Config ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  {
    "neovim/nvim-lspconfig",
    config = function()
      -- Starting from v0.11 nvim has builtin borders.
      if vim.fn.has("nvim-0.11") == 1 then vim.o.winborder = "rounded" end

      -- Add border to the diagnostic popup window
      vim.diagnostic.config({
        -- Enabled
        --virtual_text = {
        --    prefix = '■ ', -- Could be '●', '▎', 'x', '■', , 
        --},
        -- Disabled
        virtual_text = false,
        signs = true,
        float = { border = "rounded" },
        -- Inline diagnostics/errors/warnings. Available from v0.11:
        virtual_lines = false, -- disabled
        -- virtual_lines = { current_line = true }, -- enabled
      })

      require("lspconfig.ui.windows").default_options = {
        border = _border,
      }

      local lsp_defaults = make_lsp_defaults()
      vim.lsp.config("*", {
        capabilities = lsp_defaults.capabilities,
        on_attach = on_attach,
        on_init = on_init,
      })

      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("my.lsp", {}),
        callback = function(args)
          local client = vim.lsp.get_client_by_id(args.data.client_id)
          if not client then return end
          on_init(client)
        end,
      })

      vim.lsp.handlers["client/registerCapability"] = (function(overridden)
        return function(err, res, ctx)
          local result = overridden(err, res, ctx)
          local client = vim.lsp.get_client_by_id(ctx.client_id)
          if not client then return end
          for bufnr, _ in pairs(client.attached_buffers) do
            -- Call your custom on_attach logic...
            on_attach(client, bufnr)
          end
          return result
        end
      end)(vim.lsp.handlers["client/registerCapability"])

      -- ━━ YAML LS ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      local prev_yamlls = vim.lsp.config["yamlls"]
      vim.lsp.config(
        "yamlls",
        vim.tbl_deep_extend("force", prev_yamlls, {
          capabilities = lsp_defaults.capabilities,
          on_attach = on_attach,
          on_init = on_init,
          settings = {
            yaml = {
              keyOrdering = false,
            },
          },
        })
      )

      -- ━━ sourcekit-lsp ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      -- To enable this for Xcode/iOS projects, install `xcode-build-server` (homebrew)
      -- and run it in the root directory to generate the `buildServer.json`:
      -- $ xcode-build-server config -scheme <XXX> -workspace *.xcworkspace
      -- or
      -- $ xcode-build-server config -scheme <XXX> -project *.xcodeproj
      local prev_sourcekit = vim.lsp.config["sourcekit"]
      vim.lsp.config(
        "sourcekit",
        vim.tbl_deep_extend("force", prev_sourcekit, {
          filetypes = { "swift" },
          capabilities = lsp_defaults.capabilities,
          on_attach = on_attach,
          on_init = on_init,
          cmd = { "xcrun", "--toolchain", "swift", "sourcekit-lsp" },
        })
      )
      -- xcrun exists only on macOS; elsewhere every Swift buffer logs an error.
      if vim.fn.executable("xcrun") == 1 then vim.lsp.enable("sourcekit") end

      -- ━━ Basedpyright ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      local prev_pyright = vim.lsp.config["basedpyright"]
      -- print(vim.inspect(prev_pyright))
      vim.lsp.config(
        "basedpyright",
        vim.tbl_deep_extend("force", prev_pyright, {
          capabilities = lsp_defaults.capabilities,
          on_attach = on_attach,
          on_init = on_init,
          settings = {
            -- python = {
            --   pythonPath = ".venv/bin/python",
            -- },
            basedpyright = {
              analysis = {
                diagnosticMode = "openFilesOnly", -- or "workspace"
                typeCheckingMode = "recommended",
                inlayHints = {
                  genericTypes = true,
                },
              },
            },
          },
        })
      )

      -- ━━ Ty (Python) ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      local prev_ty = vim.lsp.config["ty"]
      vim.lsp.config("ty", vim.tbl_deep_extend("force", prev_ty, {
        settings = {
          ty = {
            diagnosticMode = "workspace",
          },
        },
      }))

      -- ━━ Bacon LSP ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      -- find location with: `:lua =require('vim.lsp.log').get_filename()`
      --vim.lsp.set_log_level('debug')
      --if vim.fn.has 'nvim-0.5.1' == 1 then
      --  require('vim.lsp.log').set_format_func(vim.inspect)
      --end
      local prev_bacon_config = vim.lsp.config["bacon_ls"]
      vim.lsp.config(
        "bacon_ls",
        vim.tbl_deep_extend("force", prev_bacon_config, {
          -- cmd = { 'bacon-ls' },
          -- cmd = { "/local/home/gerstarv/github/bacon-ls/target/release/bacon-ls" },
          single_file_support = false,
          on_attach = on_attach,
          on_init = on_init,
          capabilities = lsp_defaults.capabilities,
          init_options = {
            updateOnSave = true,
            updateOnSaveWaitMillis = 200,
            runBaconInBackground = false,
            synchronizeAllOpenFilesWaitMillis = 1000,
            -- BETA:
            useCargoBackend = true,
            cargoEnv = "CARGO_TARGET_DIR=.checkTarget",
            --cargoCommandArguments = "check --tests --all-targets --message-format json-diagnostic-rendered-ansi",
            -- Clippy takes longer.
            -- add `--all-features` if it works for your project:
            cargoCommandArguments = "clippy --workspace --tests --all-targets --message-format json-diagnostic-rendered-ansi --keep-going",

            -- This copies the entire source tree to a temporary directory, and will
            -- therefore not work for most cases.
            updateOnChange = false,
            updateOnChangeCooldownMillis = 5000,
          },
        })
      )
      -- if vim.fn.executable("bacon-ls") ~= 0 then
      --   -- enable bacon_ls if not installed by mason, and skip by mason.
      --   -- vim.lsp.enable("bacon_ls")
      -- end

      -- ━━ ZLS ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      vim.lsp.config("zls", {
        on_attach = on_attach,
        on_init = on_init,
        capabilities = lsp_defaults.capabilities,
        settings = {
          zls = {
            --     -- Further information about build-on save:
            --     -- https://zigtools.org/zls/guides/build-on-save/
            --     -- enable_build_on_save = true,
            semantic_tokens = "full",
            completion_label_details = true,
            enable_argument_placeholders = false,
            inlay_hints_show_variable_type_hints = true,
            warn_style = true,
          },
        },
      })

      -- ━━ Harper LS ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      vim.lsp.config("harper_ls", {
        on_attach = on_attach,
        on_init = on_init,
        capabilities = lsp_defaults.capabilities,
        settings = {
        },
      })

      -- ━━ Fish LSP ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      vim.lsp.config("fish_lsp", {
        on_attach = on_attach,
        on_init = on_init,
        capabilities = lsp_defaults.capabilities,
      })

      -- ━━ clangd ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      vim.lsp.config("clangd", {
        capabilities = lsp_defaults.capabilities,
        on_attach = on_attach,
        on_init = on_init,
        -- Neovim logs all server stderr as errors; clangd's default info
        -- level filled lsp.log with request traces and compile commands.
        cmd = { "clangd", "--clang-tidy", "--background-index", "--enable-config", "--log=error" },
        settings = {
          -- must exist, otherwise it won't work.
          clangd = {},
        },
        init_options = {
          fallbackFlags = { "-std=c++17" },
        },
      })
      -- The Mason loop below enables only Mason's servers; clangd comes from
      -- the distro (Fedora: clang-tools-extra) or Xcode.
      if vim.fn.executable("clangd") == 1 then vim.lsp.enable("clangd") end

      -- ━━ rust-analyzer ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      -- rust-analyzer >= 2026-09-24 sends the display label ("derive(…)") as
      -- the edit text for attribute completions when the client has no
      -- snippet support. Drop the "…" placeholders: a trailing "(…)" is cut
      -- entirely so the cursor stays before the parenthesis; inner ones leave
      -- the surrounding syntax ("doc = include_str!(\"\")").
      local function strip_attr_placeholder(items)
        for _, item in ipairs(items) do
          local text = item.textEdit and item.textEdit.newText or item.insertText
          if text ~= nil and text == item.label and text:find("…", 1, true) then
            local stripped = text:gsub("%(…%)$", ""):gsub("…", "")
            if item.textEdit then item.textEdit.newText = stripped end
            if item.insertText then item.insertText = stripped end
          end
        end
      end

      -- Wraps client.request: completion sources (nvim-cmp) pass their own
      -- callback, which bypasses client.handlers.
      local function ra_on_init(client, init_result)
        local request = client.request
        client.request = function(self, method, params, handler, bufnr)
          if method ~= "textDocument/completion" or handler == nil then
            return request(self, method, params, handler, bufnr)
          end
          return request(self, method, params, function(err, result, ctx)
            if result then strip_attr_placeholder(result.items or result) end
            return handler(err, result, ctx)
          end, bufnr)
        end
        return on_init(client, init_result)
      end

      vim.lsp.config("rust-analyzer", {
        capabilities = vim.tbl_deep_extend(
          "force",
          lsp_defaults.capabilities,
          -- https://github.com/rust-lang/rust-analyzer/issues/12613
          {
            workspace = { didChangeWatchedFiles = { dynamicRegistration = true } },
            -- This disables snippets, which also means no expansion of function parameters/arguments
            -- when a completion is triggered.
            textDocument = { completion = { completionItem = { snippetSupport = false } } },
          }
        ),
        on_attach = function(client, bufnr)
          vim.keymap.set(
            "n",
            "K",
            "<cmd>lua vim.cmd.RustLsp({ 'hover', 'actions' })<CR>",
            { silent = true, buffer = bufnr, desc = "LSP: Hover" }
          )
          -- The docs of the item under the cursor. Local: the browser
          -- (local docs if built, else the web page). Over ssh or mosh (no
          -- local browser): the web URL (local docs are files on this host)
          -- into the + register, which the OSC 52 or tmux provider carries
          -- to the local terminal. Not :RustLsp openDocs: it takes a null
          -- local URL (vim.NIL, truthy) for a URI and errors.
          local function rust_docs()
            local remote = env_set("SSH_TTY")
              or env_set("SSH_CONNECTION")
              or (vim.fn.has("mac") == 0 and not env_set("DISPLAY") and not env_set("WAYLAND_DISPLAY"))
            local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
            client:request("experimental/externalDocs", params, function(_, res)
              -- Older rust-analyzer: the web URL alone. A URL it does not
              -- know (no target dir, workspace not loaded yet) is null.
              local web = type(res) == "string" and res or (type(res) == "table" and res.web or nil)
              local file = type(res) == "table" and res["local"] or nil
              if type(web) ~= "string" then web = nil end
              if type(file) ~= "string" or remote or not vim.uv.fs_stat(vim.uri_to_fname(file)) then file = nil end
              local url = file or web
              if not url then return vim.notify("No docs for the item under the cursor", vim.log.levels.WARN) end
              if not remote then return vim.ui.open(url) end
              vim.fn.setreg("+", url)
              vim.notify("Docs URL copied: " .. url)
            end, bufnr)
          end
          vim.keymap.set("n", "<leader>do", rust_docs, { silent = true, buffer = bufnr, desc = "LSP: Open docs in browser" })
          -- As in C++ buffers (cppman).
          vim.keymap.set("n", "<leader>K", rust_docs, { silent = true, buffer = bufnr, desc = "Rust docs in the browser" })
          -- Refresh rust-analyzer after Cargo.toml or proc-macro changes.
          -- Buffer-local like :RustLsp, which it calls.
          vim.api.nvim_buf_create_user_command(bufnr, "RebuildRustWorkspace", function()
            vim.cmd.RustLsp("reloadWorkspace")
            vim.cmd.RustLsp("rebuildProcMacros")
          end, { desc = "Reload the Cargo workspace and rebuild proc macros" })

          -- Make sure to call the global/default on_attach!
          on_attach(client, bufnr)
        end,
        on_init = ra_on_init,
        flags = { allow_incremental_sync = false },
        commands = {
          CargoReload = {
            function()
              local util = require("lspconfig.util")
              local bufnr = 0 -- current buffer
              bufnr = util.validate_bufnr(bufnr)
              local clients = util.get_lsp_clients({ bufnr = bufnr, name = "rust-analyzer" })
              for _, client in ipairs(clients) do
                vim.notify("Reloading Cargo Workspace")
                client:request("rust-analyzer/reloadWorkspace", nil, function(err)
                  if err then
                    print("error:" .. tostring(err))
                    error(tostring(err))
                  end
                  vim.notify("Cargo workspace reloaded")
                end, 0)
              end
            end,
            description = "Reload current cargo workspace",
          },
        },
      })
      -- Removed. Enabled via rustaceanvim.
      -- vim.lsp.enable("rust-analyzer")

      -- ━━ Mason LSP ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      local mason_servers = require("mason-lspconfig").get_installed_servers()
      for _, server in ipairs(mason_servers) do
        if not (server == "rust_analyzer" or server == "bacon_ls" or server == "rust-analyzer" or server == "elixirls") then
          -- only enable servers which are not otherwise enabled.
          vim.lsp.enable(server)
        end
      end

      -- lspconfig sets no cmd for elixirls, and elixir-ls also needs Elixir.
      local elixir_ls = vim.fn.exepath("elixir-ls")
      if elixir_ls ~= "" and vim.fn.executable("elixir") == 1 then
        vim.lsp.config("elixirls", { cmd = { elixir_ls } })
        vim.lsp.enable("elixirls")
      end

      -- ━━ Custom CargoReload ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      local function cargo_reload()
        for _, client in ipairs(vim.lsp.get_clients()) do
          if client.name == "rust-analyzer" then client.commands["CargoReload"][1]() end
        end
      end

      vim.api.nvim_create_user_command("CargoReload", cargo_reload, {})

      -- ━━ Toggle LSP Diagnostics ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      vim.g.diagnostics_active = true
      vim.g.diagnostics_config = {}
      function _G.toggle_diagnostics()
        if vim.g.diagnostics_active then
          vim.g.diagnostics_active = false
          vim.diagnostic.reset()
          vim.g.diagnostics_config = vim.diagnostic.config(nil)
          vim.diagnostic.config({
            virtual_text = false,
            signs = false,
            underline = false,
            update_in_insert = false,
          })
        else
          vim.diagnostic.config(vim.g.diagnostics_config)
          vim.g.diagnostics_active = true
        end
      end

      vim.keymap.set("n", "<leader>dt", ":call v:lua.toggle_diagnostics()<CR>", {
        noremap = true,
        silent = true,
        desc = "Toggle LSP Diagnostics",
      })

      -- ━━ Refresh LSP ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      function _G.refresh_lsp()
        vim.lsp.stop_client(vim.lsp.get_clients())
        vim.defer_fn(function() vim.cmd("edit") end, 500)
      end
      function _G.stop_lsp()
        -- stops all lsp clients
        vim.lsp.stop_client(vim.lsp.get_clients())
      end

      vim.api.nvim_create_user_command("RefreshLSP", _G.refresh_lsp, { bang = true })
      vim.api.nvim_create_user_command("LspStopAll", _G.stop_lsp, { bang = true })
    end,
  }, -- end lspconfig

  {
    "rachartier/tiny-inline-diagnostic.nvim",
    event = "VeryLazy",
    priority = 1000,
    -- Upstream renders at the server-reported line, which goes stale when
    -- lines are inserted above a diagnostic until the server republishes.
    -- The patch resolves the live position from Neovim's tracking extmarks.
    build = function(plugin)
      -- init.lua is a symlink into the dotfiles repo; patches/ sits next to it.
      local dotfiles = vim.fs.dirname(vim.uv.fs_realpath(vim.fn.stdpath("config") .. "/init.lua"))
      local patch = dotfiles .. "/patches/tiny-inline-diagnostic-live-position.patch"
      local applied = vim.system({ "git", "apply", "--check", "--reverse", patch }, { cwd = plugin.dir }):wait()
      if applied.code == 0 then return end
      local res = vim.system({ "git", "apply", patch }, { cwd = plugin.dir }):wait()
      if res.code ~= 0 then error("tiny-inline-diagnostic patch failed: " .. res.stderr) end
    end,
    config = function()
      require("tiny-inline-diagnostic").setup({
        -- Choose a preset style for diagnostic appearance
        -- Available: "modern", "classic", "minimal", "powerline", "ghost", "simple", "nonerdfont", "amongus"
        preset = "simple",

        -- Make diagnostic background transparent
        transparent_bg = false,

        -- Make cursorline background transparent for diagnostics
        transparent_cursorline = true,

        options = {
          -- Display the source of diagnostics (e.g., "lua_ls", "pyright")
          show_source = {
            enabled = true, -- Enable showing source names
            if_many = true, -- Only show source if multiple sources exist for the same diagnostic
          },

          -- Control how diagnostic messages are displayed
          -- NOTE: When using display_count = true, you need to enable multiline diagnostics with multilines.enabled = true
          --       If you want them to always be displayed, you can also set multilines.always_show = true.
          add_messages = {
            messages = true, -- Show full diagnostic messages
            display_count = true, -- Show diagnostic count instead of messages when cursor not on line
            use_max_severity = false, -- When counting, only show the most severe diagnostic
            show_multiple_glyphs = true, -- Show multiple icons for multiple diagnostics of same severity
          },

          -- Settings for multiline diagnostics
          multilines = {
            enabled = true, -- Enable support for multiline diagnostic messages
            always_show = false, -- Always show messages on all lines of multiline diagnostics
            trim_whitespaces = false, -- Remove leading/trailing whitespace from each line
            tabstop = 4, -- Number of spaces per tab when expanding tabs
          },
        },
      })

      -- Already done in lspconfig
      -- vim.diagnostic.config({ virtual_text = false }) -- Disable Neovim's default virtual text diagnostics
      vim.diagnostic.open_float = require("tiny-inline-diagnostic.override").open_float
    end,
  }, -- end tiny-inline-diagnostic

  {
    -- "mrcjkb/rustaceanvim",
    -- version = "^8",
    "leandros/rustaceanvim",
    branch = "reuse_client_v9.2.2",
    -- For development:
    -- dir = vim.fs.joinpath(os.getenv("HOME"), "/github/rustaceanvim"),
    lazy = false, -- This plugin is already lazy
    init = function()
      -- bootstrap.sh runs lspmux as a user service on this socket. lspmux has
      -- no authentication and spawns any server a client names, so it does
      -- not listen on TCP, where all local users can connect.
      local lspmux_socket = vim.fs.joinpath(vim.env.HOME, ".local/state/lspmux/lspmux.sock")

      -- Share one rust-analyzer per workspace through lspmux when it runs.
      local function rust_analyzer_cmd()
        local uid = tostring(vim.uv.getuid())
        local running = vim.system({ "pgrep", "-u", uid, "-x", "lspmux" }):wait().code == 0
        if running and vim.uv.fs_stat(lspmux_socket) then return vim.lsp.rpc.connect(lspmux_socket) end
        return { "rust-analyzer", "--log-file", require("rustaceanvim.config.internal").server.logfile }
      end

      vim.g.rustaceanvim = function()
        local extension_path = ""
        local codelldb_path = ""
        local liblldb_path = ""

        -- Installing debugging capabilities:
        -- 1. Download the CodeLLDB vscode extension.
        -- 2. Find out where its installed. On linux, it's usually in $HOME/.vscode/extensions/...
        -- 3. Update your configuration:
        -- 4. Create a .vimspector.json

        if vim.fn.has("win32") == 1 then
          extension_path = vim.env.HOME .. "/bin/codelldb-x86_64-windows/extension/"
          codelldb_path = extension_path .. "adapter/codelldb.exe"
          liblldb_path = extension_path .. "lldb/lib/liblldb.lib"
        ---@diagnostic disable-next-line: undefined-field
        elseif vim.loop.os_uname().sysname == "Darwin" then
          local vs_codelldb = vim.fn.stdpath("data") .. "/lazy/vimspector/gadgets/macos/CodeLLDB"
          codelldb_path = vs_codelldb .. "/adapter/codelldb"
          liblldb_path = vs_codelldb .. "/lldb/lib/liblldb.dylib"
        ---@diagnostic disable-next-line: undefined-field
        elseif vim.loop.os_uname().sysname == "Linux" then
          -- CodeLLDB is installed with:
          -- :VimspectorInstall! --no-check-certificate --verbose CodeLLDB
          local vs_codelldb = vim.fn.stdpath("data") .. "/lazy/vimspector/gadgets/linux/CodeLLDB"
          codelldb_path = vs_codelldb .. "/adapter/codelldb"
          liblldb_path = vs_codelldb .. "/lldb/lib/liblldb.so"
        end

        local function is_valid_file_path(path)
          local normalized_path = vim.fs.normalize(path, { expand_env = false })
          ---@diagnostic disable-next-line: undefined-field
          local sysname = vim.uv.os_uname().sysname
          if sysname == "Windows" or sysname == "Windows_NT" then return normalized_path:match("^%a:") ~= nil end
          return vim.startswith(normalized_path, "/")
        end

        local cfg = require("rustaceanvim.config")
        return {
          -- Plugin configuration
          ---@type rustaceanvim.tools.Opts
          tools = {
            reload_workspace_from_cargo_toml = false,
            float_win_config = {
              border = "rounded",
            },
            enable_nextest = false,
            -- The default browser (xdg-open, macOS open). rustaceanvim's
            -- opener tries sensible-browser first: $BROWSER or
            -- x-www-browser on Debian/Ubuntu.
            open_url = function(url) vim.ui.open(url) end,
          },

          -- DAP configuration
          ---@type rustaceanvim.dap.Opts
          dap = {
            adapter = cfg.get_codelldb_adapter(codelldb_path, liblldb_path),
          },

          -- LSP configuration
          ---@type rustaceanvim.lsp.ClientOpts
          server = {
            -- rustaceanvim finds lspmux only on TCP.
            lspmux = { enable = false },
            cmd = rust_analyzer_cmd,

            -- replaces the `before_init` hook in `vim.lsp.config(...)`.
            settings = function(_, default_settings)
              local c = require("codesettings")
              local env_ext = require("codesettings.extensions.env")
              local config = c
                .loader()
                :loader_extensions({ env_ext })
                -- :root_dir(config.root_dir)
                :merge_lists("prepend")
                :config_file_paths({ ".vscode/settings.json", ".myprojectsettings.json" })
                :with_local_settings("rust-analyzer", { settings = default_settings })

              -- Return value should have the following format:
              -- {
              --   ["rust-analyzer"] = settings,
              -- }
              if vim.tbl_isempty(config.settings) then return default_settings end
              return config.settings
            end,

            -- the following settings are now set on `vim.lsp.config`:
            -- * on_init
            -- * on_attach
            -- * flags
            -- * commands
            -- * capabilities
            auto_attach = function(bufnr)
              if #vim.bo[bufnr].buftype > 0 then return false end
              local path = vim.api.nvim_buf_get_name(bufnr)
              if not is_valid_file_path(path) then return false end
              -- we don't want to attach if we already have an instance of rust-analyzer
              local clients = vim.lsp.get_clients({ bufnr = bufnr, name = "rust-analyzer" })
              ---@diagnostic disable-next-line: unused-local
              for _k, v in pairs(clients) do
                if v.name == "rust-analyzer" then
                  print("trying to attach rust-analyzer to buffer with RA attached!!!")
                  -- return false
                end
              end
              return true
            end,
            -- If rust-analyzer isn't working, try the following:
            -- 1. `cargo clean`
            -- 2. `rm -rf target`
            -- 3. `rm Cargo.lock && cargo build`
            default_settings = {
              -- Options documented here: https://rust-analyzer.github.io/book/configuration.html
              ["rust-analyzer"] = {
                -- Enables ra-multiplex
                lspMux = {
                  version = "1",
                  method = "connect",
                  -- rust-analyzer needs to be in PATH, or specify full path
                  server = "rust-analyzer",
                  -- lspmux starts rust-analyzer with this PATH, not the
                  -- service's: cargo wrappers need tools from the PATH
                  env = { PATH = vim.env.PATH },
                },
                cargo = {
                  features = "all",
                  --cfgs = {"debug_assertions", "miri", "unix"},
                  --features = {},
                  --noDefaultFeatures = true,

                  -- Optional enable:
                  -- targets = nil,
                  -- allTargets = true,
                  targetDir = true,
                  -- extraEnv = { CARGO_TARGET_DIR = '.ra_target' },
                  -- target = "x86_64-unknown-linux-gnu",

                  autoreload = true,
                  buildScripts = {
                    enable = true,
                  },
                },

                -- Disable `cargo check` on save. Use `bacon-ls` instead.
                checkOnSave = true,
                check = {
                  -- command = "check",
                  -- Clippy eats more resources and takes longer.
                  command = "clippy",

                  -- Use command or overrideCommand:
                  -- overrideCommand = "clippy --tests --all-features --all-targets --message-format json-diagnostic-rendered-ansi",
                },

                diagnostics = {
                  enable = false,
                  experimental = {
                    enable = false,
                  },
                },

                hover = {
                  memoryLayout = {
                    niches = true,
                  },
                  show = {
                    enumVariants = 20,
                    fields = 20,
                  },
                },

                completion = {
                  -- With `::`, nvim-cmp's insert on select (selectopts)
                  -- writes `foo::` before the resolve. rust-analyzer then
                  -- finds no matching item and drops the `use` edit
                  -- (rust-analyzer#22564).
                  addColonsToModule = false,
                  fullFunctionSignatures = {
                    enable = false,
                  },
                },

                imports = {
                  -- Enable for `no_std` projects.
                  preferNoStd = false,
                  granularity = {
                    group = "module",
                  },
                  prefix = "self",
                },

                inlayHints = {
                  -- Whether to show inlay hints for closure captures
                  closureCaptureHints = { enable = true },
                  -- Whether to show inlay type hints for return types of closures.
                  closureReturnTypeHints = { enable = true },
                  -- Whether to show implicit drop hints
                  implicitDrops = { enable = true },
                  -- Whether to show generic type parameter name inlay hints
                  genericParameterHints = { type = { enable = true } },
                },

                lru = {
                  -- defaults to 128
                  capacity = 512,
                },
                -- nil means pick automatically
                -- numThreads = nil,

                procMacro = {
                  enable = true,
                  attributes = {
                    enable = true,
                  },
                },

                --rustfmt = {
                --  -- Only available on nightly.
                --  rangeFormatting = { enable = false },
                --},

                workspace = {
                  symbol = {
                    search = {
                      -- The default (only_types) skips functions unless
                      -- the query ends in "#".
                      kind = "all_symbols",
                      limit = 128,
                    },
                  },
                },
              },
            },
          },
        }
      end
    end,
  }, -- end rustaceanvim

  {
    "cordx56/rustowl",
    version = "*", -- Latest stable version
    build = {
      "cargo binstall rustowl --bin rustowl",
      "rustowl toolchain install",
    },
    lazy = false, -- This plugin is already lazy
    opts = {
      auto_attach = false,
      auto_enable = false,
    },
  }, -- end rustowl

  {
    "saecki/crates.nvim",
    tag = "stable",
    opts = {
      lsp = {
        enabled = true,
        ---@diagnostic disable-next-line: unused-local
        on_attach = function(_client, bufnr)
          -- the same on_attach function as for your other lsp's
          local crates = require("crates")
          local opts = { silent = true, buffer = bufnr, noremap = false }
          local show_versions_popup = function()
            crates.show_versions_popup()
            crates.focus_popup()
          end
          local show_features_popup = function()
            crates.show_features_popup()
            crates.focus_popup()
          end
          local show_dependencies_popup = function()
            crates.show_dependencies_popup()
            crates.focus_popup()
          end
          vim.keymap.set("n", "<leader>cv", show_versions_popup, vim.tbl_extend("force", opts, { desc = "view crate versions" }))
          vim.keymap.set("n", "<leader>cf", show_features_popup, vim.tbl_extend("force", opts, { desc = "view crate features" }))
          vim.keymap.set("n", "<leader>cd", show_dependencies_popup, vim.tbl_extend("force", opts, { desc = "view crate dependencies" }))

          local wk = require("which-key")
          wk.add({ { "<Leader>c", group = "crates.io", icon = "" } })
        end,
        actions = true,
        completion = true,
        hover = true,
      },
      popup = {
        border = _border,
        keys = {
          hide = { "q", "<esc>" },
          open_url = { "<cr>" },
          select = { "<cr>" },
          select_alt = { "s" },
          toggle_feature = { "<cr>" },
          copy_value = { "yy" },
          goto_item = { "gd", "K", "<C-LeftMouse>" },
          jump_forward = { "<c-n>" },
          jump_back = { "<c-r>", "<C-RightMouse>" },
        },
      },
      completion = {
        crates = {
          enabled = true, -- disabled by default
          max_results = 8, -- The maximum number of search results to display
          min_chars = 3, -- The minimum number of charaters to type before completions begin appearing
        },
      },
    },
  }, -- end crates.nvim

  {
    "SmiteshP/nvim-navbuddy",
    dependencies = {
      "neovim/nvim-lspconfig",
      "SmiteshP/nvim-navic",
      "MunifTanjim/nui.nvim",
      "numToStr/Comment.nvim", -- Optional
      "nvim-telescope/telescope.nvim", -- Optional
    },
    opts = function()
      local actions = require("nvim-navbuddy.actions")
      return {
        window = {
          border = "single", -- "rounded", "double", "solid", "none"
        },
        use_default_mappings = false,
        mappings = {
          ["<esc>"] = actions.close(), -- Close and cursor to original location
          ["q"] = actions.close(),

          ["n"] = actions.next_sibling(), -- down
          ["r"] = actions.previous_sibling(), -- up

          ["b"] = actions.parent(), -- Move to left panel
          ["s"] = actions.children(), -- Move to right panel
          ["0"] = actions.root(), -- Move to first panel

          ["v"] = actions.visual_name(), -- Visual selection of name
          ["V"] = actions.visual_scope(), -- Visual selection of scope

          ["y"] = actions.yank_name(), -- Yank the name to system clipboard "+
          ["Y"] = actions.yank_scope(), -- Yank the scope to system clipboard "+

          ["i"] = actions.insert_name(), -- Insert at start of name
          ["I"] = actions.insert_scope(), -- Insert at start of scope

          ["a"] = actions.append_name(), -- Insert at end of name
          ["A"] = actions.append_scope(), -- Insert at end of scope

          ["x"] = actions.rename(), -- Rename currently focused symbol

          ["d"] = actions.delete(), -- Delete scope

          ["f"] = actions.fold_create(), -- Create fold of current scope
          ["F"] = actions.fold_delete(), -- Delete fold of current scope

          ["c"] = actions.comment(), -- Comment out current scope

          ["<enter>"] = actions.select(), -- Goto selected symbol
          ["o"] = actions.select(),

          ["N"] = actions.move_down(), -- Move focused node down
          ["R"] = actions.move_up(), -- Move focused node up

          ["<C-i>"] = actions.vsplit(), -- Open selected node in a vertical split
          ["<C-t>"] = actions.hsplit(), -- Open selected node in a horizontal split

          ["t"] = actions.telescope({ -- Fuzzy finder at current level.
            layout_config = { -- All options that can be
              height = 0.60, -- passed to telescope.nvim's
              width = 0.60, -- default can be passed here.
              prompt_position = "top",
              preview_width = 0.50,
            },
            layout_strategy = "horizontal",
          }),

          ["g?"] = actions.help(), -- Open mappings help window
        },
        lsp = {
          preference = { "pylsp" }, -- list of lsp server names in order of preference
        },
      }
    end,
    config = function(_, opts)
      require("nvim-navbuddy").setup(opts)

      vim.keymap.set("n", "<leader>t", ":Navbuddy<CR>", { noremap = true, silent = true, desc = "Navbuddy" })
    end,
  }, -- end nvim-navbuddy

  -- Install CodeLLDB with:
  -- :VimspectorInstall! --no-check-certificate --verbose CodeLLDB
  {
    "puremourning/vimspector",
    dependencies = {
      "mfussenegger/nvim-dap", -- debug adapter for debugging
      "theHamsta/nvim-dap-virtual-text", -- virtual text during debugging
      "rcarriga/nvim-dap-ui", -- for nvim-dap
    },
    init = function()
      vim.g.vimspector_enable_mappings = "HUMAN"
      vim.g.vimspector_install_gadgets = { "CodeLLDB" }
      vim.g.vimspector_base_dir = vim.fn.stdpath("data") .. "/lazy/vimspector"
    end,
    config = function()
      local vimspector_bindings = {
        { "n", "<leader>bl", ":call vimspector#Launch()<CR>", "Launch Debugger" },
        { "n", "<leader>bq", ":VimspectorReset<CR>", "Reset Debugger" },
        { "n", "<leader>bz", "<Plug>VimspectorRestart", "Restart Debugger" },
        { "n", "<leader>bc", "<Plug>VimspectorContinue", "Continue" },
        { "n", "<leader>bd", "<Plug>VimspectorStop", "Stop Debugging" },
        { "n", "<leader>bt", "<Plug>VimspectorRunToCursor", "Run To Cursor" },
        { "n", "<leader>bn", "<Plug>VimspectorStepOver", "Step Over" },
        { "n", "<leader>bsi", "<Plug>VimspectorStepInto", "Step Into" },
        { "n", "<leader>bso", "<Plug>VimspectorStepOut", "Step Out" },
        { "n", "<leader>br", "<Plug>VimspectorToggleBreakpoint", "Toggle Breakpoint" },
        { "n", "<leader>be", ":VimspectorEval", "Eval" },
        { "n", "<leader>bw", ":VimspectorWatch", "Watch Value" },
        { "n", "<leader>bo", ":VimspectorShowOutput", "Show Output" },
        { "n", "<leader>bi", "<Plug>VimspectorBalloonEval", "Balloon Eval" },
        { "x", "<leader>bi", "<Plug>VimspectorBalloonEval", "Balloon Eval" },
      }

      for _, kb in ipairs(vimspector_bindings) do
        vim.keymap.set(kb[1], kb[2], kb[3], { noremap = false, silent = true, desc = kb[4] })
      end

      -- Set by vimspector_enable_mappings = "HUMAN".
      label_maps({
        { "n", "<Leader><F5>", "Launch Debugger" },
        { "n", "<Leader><F8>", "Run To Cursor" },
        { "n", "<Leader><F9>", "Toggle Conditional Breakpoint" },
      })

      -- Create custom telescope picker with all vimspector commands.
      local pickers = require("telescope.pickers")
      local finders = require("telescope.finders")
      local conf = require("telescope.config").values
      local actions = require("telescope.actions")
      local action_state = require("telescope.actions.state")

      function _G.dap_actions_picker(opts)
        opts = opts or {}
        pickers
          .new(opts, {
            prompt_title = "debugger",
            finder = finders.new_table({
              results = {
                "LAUNCH",
                "Toggle Breakpoint",
                "■ Stop",
                "▶ Continue",
                "▷ Pause",
                "↷ Step Over",
                "→ Step In",
                "← Step Out",
                "⟲ Restart",
                "✕ Reset",
                "List Breakpoints",
                "Quit Debugger",
              },
            }),
            sorter = conf.generic_sorter(opts),
            attach_mappings = function(prompt_bufnr, _)
              actions.select_default:replace(function()
                actions.close(prompt_bufnr)
                local selection = action_state.get_selected_entry()
                local index = selection.index
                local binds = {
                  [1] = function() vim.cmd("call vimspector#Launch()") end,
                  [2] = function() vim.cmd("call vimspector#ToggleBreakpoint()") end,
                  [3] = function() vim.cmd("call vimspector#Stop( { 'interactive': v:false } )") end,
                  [4] = function() vim.cmd("call vimspector#Continue()") end,
                  [5] = function() vim.cmd("call vimspector#Pause()") end,
                  [6] = function() vim.cmd("call vimspector#StepOver()") end,
                  [7] = function() vim.cmd("call vimspector#StepInto()") end,
                  [8] = function() vim.cmd("call vimspector#StepOut()") end,
                  [9] = function() vim.cmd("call vimspector#Restart()") end,
                  [10] = function() vim.cmd("call vimspector#Reset( { 'interactive': v:false } )") end,
                  [11] = function() vim.cmd("call vimspector#ListBreakpoints()") end,
                  [12] = function() vim.cmd("call vimspector#Reset()") end,
                }
                local bind = binds[index]
                bind()
                --print(vim.inspect(selection))
                --print('index:' .. vim.inspect(index))
                --print('bind:' .. vim.inspect(bind))
                --print(vim.inspect(binds))
                --vim.api.nvim_put({ selection[1] }, "", false, true)
              end)
              return true
            end,
          })
          :find()
      end

      vim.keymap.set("n", "<Leader>ab", ":call v:lua.dap_actions_picker()<CR>", { desc = "All debugger actions" })
    end,
  }, -- end vimspector

  -- Pretty diagnostics
  {
    "folke/trouble.nvim",
    opts = {
      -- n and r are down and up in Bone 2, so refresh moves from r to A.
      -- <C-i> and <C-t> split as they do for normal windows.
      keys = {
        n = "next",
        r = "prev",
        A = "refresh",
        ["<c-i>"] = "jump_vsplit",
        ["<c-t>"] = "jump_split",
      },
    },
    config = function(_, opts)
      require("trouble").setup(opts)

      nnoremap("<Leader>xd", "<cmd>Trouble diagnostics toggle<CR>", { desc = "Diagnostics list on/off (Trouble)" })
    end,
  }, -- end trouble

  -- Highlight groups for trouble.nvim
  {
    "folke/lsp-colors.nvim",
    opts = {
      Error = "#db4b4b",
      Warning = "#e0af68",
      Information = "#0db9d7",
      Hint = "#10B981",
    },
  }, -- end lsp-colors

  -- Statusline (bottom)
  {
    "nvim-lualine/lualine.nvim",
    dependencies = {
      "kyazdani42/nvim-web-devicons",
    },
    config = function()
      local colors = {
        base03 = "#002b36",
        base02 = "#073642",
        base01 = "#586e75",
        base00 = "#657b83",
        base0 = "#839496",
        base1 = "#93a1a1",
        base2 = "#eee8d5",
        base3 = "#fdf6e3",
        yellow = "#b58900",
        orange = "#cb4b16",
        red = "#dc322f",
        magenta = "#d33682",
        violet = "#6c71c4",
        blue = "#268bd2",
        cyan = "#2aa198",
        green = "#859900",
      }
      local custom_solarized_dark = {
        normal = {
          a = { fg = colors.base03, bg = colors.blue, gui = "bold" },
          b = { fg = colors.base0, bg = colors.base03 },
          c = { fg = colors.base0, bg = colors.base02 },
        },
        insert = { a = { fg = colors.base03, bg = colors.green, gui = "bold" } },
        visual = { a = { fg = colors.base03, bg = colors.magenta, gui = "bold" } },
        replace = { a = { fg = colors.base03, bg = colors.red, gui = "bold" } },
        inactive = {
          a = { fg = colors.base0, bg = colors.base02, gui = "bold" },
          b = { fg = colors.base03, bg = colors.base00 },
          c = { fg = colors.base01, bg = colors.base02 },
        },
      }

      -- Title and percentage of the LSP task that reported last, from nvim's
      -- LspProgress event (lualine's lsp_status shows only a spinner).
      -- Tasks without a percentage are not shown.
      local lsp_tasks = {}
      local lsp_progress_group = vim.api.nvim_create_augroup("lualine_lsp_percentage", {})
      vim.api.nvim_create_autocmd("LspProgress", {
        group = lsp_progress_group,
        callback = function(ev)
          local key = ev.data.client_id .. ":" .. tostring(ev.data.params.token)
          local value = ev.data.params.value
          if value.kind == "end" then
            lsp_tasks[key] = nil
            return
          end
          local task = lsp_tasks[key] or { client_id = ev.data.client_id }
          task.title = value.title or task.title
          task.percentage = value.percentage or task.percentage
          task.at = vim.uv.hrtime()
          lsp_tasks[key] = task
        end,
      })
      -- A server that exits mid-task sends no `end`.
      vim.api.nvim_create_autocmd("LspDetach", {
        group = lsp_progress_group,
        callback = function(ev)
          for key, task in pairs(lsp_tasks) do
            if task.client_id == ev.data.client_id then lsp_tasks[key] = nil end
          end
        end,
      })
      local function lsp_percentage()
        local latest
        for _, task in pairs(lsp_tasks) do
          if task.percentage and (not latest or task.at > latest.at) then latest = task end
        end
        if not latest then return "" end
        return string.format("%s %d%%%%", latest.title or "", latest.percentage)
      end

      function _G.lualine_setup()
        require("lualine").setup({
          options = {
            icons_enabled = false,
            theme = (vim.opt.background:get() == "dark" and custom_solarized_dark or "solarized_light"),
            component_separators = "│",
            section_separators = "",
            disabled_filetypes = {},
            always_divide_middle = true,
          },
          sections = {
            lualine_b = { "branch", { "diagnostics", sources = { "nvim_diagnostic", "coc" } } },
            lualine_c = { { "filename", file_status = true, path = 1 } },
            --lualine_x = {"vim.fn['zoom#statusline']()", "require'lsp-status'.status()"},
            -- LSP progress from nvim's LspProgress event: server names, spinner
            -- while busy. Diagnostics are in lualine_b. lsp-status.nvim (2022,
            -- unmaintained) failed on a progress `report` without its `begin`.
            lualine_x = { function() return code_action_status() end, lsp_percentage, "lsp_status" },
            lualine_y = {},
          },
        })
      end

      lualine_setup()
    end,
  }, -- end lualine

  {
    "akinsho/bufferline.nvim",
    version = "*",
    dependencies = "nvim-tree/nvim-web-devicons",
    config = function()
      function _G.bufferline_setup()
        require("bufferline").setup({
          options = {
            mode = "tabs", -- only show tab pages, not buffers
            show_tab_indicators = false, -- don't need them with mode=tabs
            --style_preset = bufferline.style_preset.minimal,
            -- disable mouse
            right_mouse_command = nil,
            left_mouse_command = nil,
            middle_mouse_command = nil,
            diagnostics = "nvim_lsp",
            separator_style = { "|", "|" }, -- or "slant" | "slope" | "thick" | "thin"
            hover = {
              enabled = false,
            },
            --indicator = {
            --    style = 'underline',
            --},
            show_close_icon = false,
            show_buffer_close_icons = false,
            buffer_close_icon = "󰅖",
            close_icon = "",
            offsets = {
              {
                filetype = "NvimTree",
                text = "File Explorer",
                text_align = "center",
                separator = true,
              },
            },
            diagnostics_indicator = function(count, level)
              local icon = level:match("error") and " " or " "
              return " " .. icon .. count
            end,
          },
        })
      end

      bufferline_setup()
    end,
  }, -- end bufferline

  {
    "ray-x/navigator.lua",
    commit = "17ed4fafd213c5dc821dc6a7051b2b7f156410e4",
    enabled = vim.g["has_navigator"] ~= 0,
    dependencies = {
      {
        "ray-x/guihua.lua",
        build = function() vim.fn.system("cd lua/fzy && make") end,
      },
    },
    config = function()
      require("guihua.maps").setup({
        maps = {
          close_view = "<C-x>",
          prev = "<C-r>",
          next = "<C-n>",
        },
      })

      require("navigator").setup({
        -- lsp servers are installed via `mason`.
        mason = true,
        -- disable all lsp server integration, requires manual setup via `on_attach`.
        lsp = {
          disable_lsp = "all",
          format_on_save = false,
          diagnostic = {
            underline = true,
            virtual_text = true, -- show virtual for diagnostic message
            update_in_insert = false, -- don't update diagnostic message in insert mode
            float = {
              focusable = true,
              sytle = "minimal",
              border = "rounded",
              source = "always",
              header = "",
              prefix = "",
            },
          },
        },

        border = "single",
        --border = {"╭", "─", "╮", "│", "╯", "─", "╰", "│"},
        transparency = nil,

        default_mapping = false,
        -- Keymaps defined below.
        keymaps = {},

        icons = {
          icons = true, -- set to false to use system default (if you using a terminal does not have nerd/icon)
          -- Code action
          code_action_icon = "⚐ ",
          -- code lens
          code_lens_action_icon = "",

          -- Diagnostics
          diagnostic_head = " ⚠ ",
          diagnostic_err = "E",
          diagnostic_warn = "W",
          diagnostic_info = "I",
          diagnostic_hint = "H",

          diagnostic_head_severity_1 = " ⚠ ",
          diagnostic_head_severity_2 = " ⚠ ",
          diagnostic_head_severity_3 = " ⚠ ",
          diagnostic_head_description = " ⚠ ",
          diagnostic_virtual_text = "▷",
          diagnostic_file = " ⚠ ",

          -- Values
          value_changed = "",
          value_definition = "",

          -- Treesitter
          match_kinds = {
            ["function"] = "f",
            var = "v",
            method = "m",
            parameter = "p",
            associated = "",
            namespace = "n",
            type = "t",
            field = "",
          },
          treesitter_defult = "",
        },
      })
    end,
  }, -- end navigator.lua

  {
    "lewis6991/gitsigns.nvim",
    lazy = false,
    config = function()
      local function gitsigns_keymap_attach(bufnr)
        local function opts(desc) return { desc = "git: " .. desc, buffer = bufnr, noremap = true, silent = true, nowait = true } end

        --vim.keymap.set('n', 'a', api.fs.create, opts('Create'))
        --vim.api.nvim_buf_set_keymap(bufnr, 'n', 'hs', '<cmd>lua require"gitsigns".stage_hunk()<CR>', {})

        vim.keymap.set("n", "<leader>ss", "<cmd>Gitsigns stage_hunk<CR>", opts("Stage Hunk"))
        vim.keymap.set("n", "<leader>su", "<cmd>Gitsigns undo_stage_hunk<CR>", opts("Undo Staging Hunk"))
        vim.keymap.set("n", "<leader>sa", "<cmd>Gitsigns reset_hunk<CR>", opts("Reset Hunk"))
        vim.keymap.set("n", "<leader>sA", "<cmd>Gitsigns reset_buffer<CR>", opts("Reset Buffer"))
        -- Hunk/diff navigation fallback for diff mode and normal mode.
        -- Staged hunks too: gitsigns' default target is "unstaged".
        local function nav_hunk(direction, diff_fallback)
          return function()
            if vim.wo.diff then return vim.cmd.normal({ diff_fallback, bang = true }) end
            require("gitsigns").nav_hunk(direction, { target = "all" })
          end
        end
        vim.keymap.set("n", "<leader>sn", nav_hunk("next", "]c"), opts("Next Hunk"))
        vim.keymap.set("n", "<leader>sr", nav_hunk("prev", "[c"), opts("Previous Hunk"))
        vim.keymap.set("n", "<leader>sp", "<cmd>Gitsigns preview_hunk<CR>", opts("Preview Hunk"))
        vim.keymap.set(
          "n",
          "<leader>sb",
          '<cmd>lua require"gitsigns".blame_line{full=true, ignore_whitespace=true}<CR>',
          opts("Blame Line")
        )
        vim.keymap.set("n", "<leader>sB", require("gitsigns").blame, opts("Blame File"))
        -- Blame runs on the buffer text, so edited lines are "Not Committed
        -- Yet". Blame the HEAD version instead to see their last authors.
        vim.keymap.set("n", "<leader>sH", function()
          require("gitsigns").show("HEAD:%", nil, function(err)
            if err then return vim.notify(err, vim.log.levels.ERROR) end
            require("gitsigns").blame()
          end)
        end, opts("Blame File at HEAD"))
        vim.keymap.set("n", "<leader>sS", "<cmd>Gitsigns stage_buffer<CR>", opts("Stage Buffer"))
        vim.keymap.set("n", "<leader>sU", "<cmd>Gitsigns reset_buffer_index<CR>", opts("Reset Buffer Index"))
        vim.keymap.set("n", "<leader>sg", "<cmd>Gitsigns<CR>", opts("Picker"))

        vim.keymap.set("v", "<leader>sa", ":Gitsigns reset_hunk<CR>", opts("ResetHunk (Visual)"))
        vim.keymap.set("v", "<leader>ss", ":Gitsigns stage_hunk<CR>", opts("StageHunk (Visual)"))
        vim.keymap.set("v", "<leader>sg", ":Gitsigns<CR>", opts("Picker (Visual)"))
      end

      -- gitsigns maps `r` to "reblame at commit" in its blame buffer, which
      -- shadows the Colemak `r` = up mapping. Move reblame to <C-r>.
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "gitsigns-blame",
        group = vim.api.nvim_create_augroup("config.gitsigns_blame", { clear = true }),
        callback = function(ev)
          -- gitsigns defines its mappings after setting 'filetype'; run after it.
          vim.schedule(function()
            if not vim.api.nvim_buf_is_valid(ev.buf) then return end
            vim.api.nvim_buf_call(ev.buf, function()
              local reblame = vim.fn.maparg("r", "n", false, true)
              if reblame.buffer == 1 and reblame.callback then
                vim.keymap.set("n", "<C-r>", reblame.callback, { buffer = ev.buf, expr = true, desc = reblame.desc })
                -- The <CR> popup menu entry replays the key `r`; point it at <C-r>.
                vim.cmd([[nmenu <silent> ]GitsignsBlame.Reblame\ at\ commit\ \ \ \ \ \ \ \ (r) <C-r>]])
              end
              vim.keymap.set("n", "r", "<Up>", { buffer = ev.buf, desc = "up" })
            end)
          end)
        end,
      })

      -- gitsigns maps <Space> in its diff panel, which delays <leader>.
      -- Move the staging toggle to "-", the key fugitive uses.
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "gitsigns-diff",
        group = vim.api.nvim_create_augroup("config.gitsigns_diff", { clear = true }),
        callback = function(ev)
          -- gitsigns sets the panel mappings after 'filetype'; run after it.
          vim.schedule(function()
            if not vim.api.nvim_buf_is_valid(ev.buf) then return end
            vim.api.nvim_buf_call(ev.buf, function()
              local toggle = vim.fn.maparg("<Space>", "n", false, true)
              if toggle.buffer ~= 1 or not toggle.callback then return end
              vim.keymap.del("n", "<Space>", { buffer = ev.buf })
              vim.keymap.set("n", "-", toggle.callback, { buffer = ev.buf, desc = toggle.desc })
            end)
          end)
        end,
      })

      require("gitsigns").setup({
        on_attach = gitsigns_keymap_attach,
        signcolumn = true, -- Toggle with `:Gitsigns toggle_signs`
        numhl = false, -- Toggle with `:Gitsigns toggle_numhl`
        linehl = false, -- Toggle with `:Gitsigns toggle_linehl`
        word_diff = false, -- Toggle with `:Gitsigns toggle_word_diff`

        current_line_blame = false, -- Toggle with `:Gitsigns toggle_current_line_blame`
        current_line_blame_opts = {
          virt_text = true,
          virt_text_pos = "eol", -- 'eol' | 'overlay' | 'right_align'
          delay = 1000,
          ignore_whitespace = false,
          virt_text_priority = 100,
          use_focus = true,
        },
        current_line_blame_formatter = "<author>, <author_time:%R> - <summary>",

        signs = {
          add = { text = "│" },
          change = { text = "│" },
          delete = { text = "_" },
          topdelete = { text = "‾" },
          changedelete = { text = "~" },
          untracked = { text = "┆" },
        },
        signs_staged = {
          add = { text = "▌" },
          change = { text = "▌" },
          delete = { text = "_" },
          topdelete = { text = "‾" },
          changedelete = { text = "~" },
          untracked = { text = "┆" },
        },
        signs_staged_enable = true,
      })

      -- Global, so that it also opens from buffers outside Git. "none" shows
      -- each file with its signs, which mark staged and unstaged hunks.
      vim.keymap.set("n", "<leader>sd", function() require("gitsigns").diff(nil, nil, { diff = "none" }) end, { desc = "git: Diff Panel" })
    end,
  }, -- end gitsigns.nvim

  -- {
  --   "tpope/vim-fugitive",
  -- }, -- end vim-fugitive

  {
    "NeogitOrg/neogit",
    dependencies = {
      "nvim-lua/plenary.nvim", -- required
      "sindrets/diffview.nvim", -- optional - Diff integration
      "nvim-telescope/telescope.nvim", -- optional
    },
    config = function()
      require("neogit").setup({
        mappings = {
          rebase_editor = {
            ["r"] = "Reword",
            ["gr"] = "MoveUp",
            ["gn"] = "MoveDown",
          },
          popup = {
            ["r"] = false,
            ["R"] = "RebasePopup",
          },
          status = {
            ["n"] = "MoveDown",
            ["r"] = "MoveUp",
          },
        },
      })
    end,
  }, -- end neogit

  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      local parsers = {
        "c",
        "cpp",
        "cmake",
        "rust",
        "json",
        "json5",
        "javascript",
        "typescript",
        "tsx",
        "vim",
        "lua",
        "go",
        "haskell",
        "bash",
        "markdown",
        "markdown_inline",
        "python",
        "html",
        "regex",
        "yaml",
        "zig",
      }
      local highlight_disabled = { typescript = true }
      -- rust.vim's indent finds comments through syntax items. Without them
      -- it counts "(" in comments as code and indents too far.
      local regex_syntax = { rust = true }
      local headless_install_timeout_ms = 10 * 60 * 1000

      -- No jsonc grammar exists; the json one handles it.
      vim.treesitter.language.register("json", "jsonc")

      local task = require("nvim-treesitter").install(parsers)
      -- Headless runs (bootstrap.sh) must not exit before parsers are built.
      if #vim.api.nvim_list_uis() == 0 then task:wait(headless_install_timeout_ms) end

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("treesitter_highlight", {}),
        callback = function(ev)
          if highlight_disabled[ev.match] then return end
          -- Fails for filetypes without a parser.
          local started = pcall(vim.treesitter.start, ev.buf)
          if started and regex_syntax[ev.match] then vim.bo[ev.buf].syntax = "ON" end
        end,
      })
    end,
  }, -- end treesitter

  {
    "nvim-treesitter/nvim-treesitter-context",
    opts = {
      enable = true,
      separator = "―",
      min_window_height = 20,
      max_lines = 10,
    },
  }, -- end treesitter-context

  {
    "folke/flash.nvim",
    config = function()
      require("flash").setup({
        labels = "ctieobnrsgjduaxphlmwfvyz",
        char = {
          enabled = false,
          keys = {},
        },
        modes = {
          treesitter = {
            labels = "ctieobnrsgjduaxphlmwfvyz",
          },
          char = {
            label = { exclude = "bnrsiadc" },
          },
          search = {
            enabled = false,
          },
        },
      })

      -- Highlights are in the solarized settings (on_highlights).

      -- This mimics leap.nvim:
      --vim.api.nvim_set_hl(0, 'FlashLabel', { cterm = { underline = true, nocombine = true }, ctermfg=9, underline = true, nocombine = true, fg='#ccff88' })

      -- Remove default flash.nvim mapping for comma (,)
      vim.keymap.del({ "n", "o", "x" }, ",")

      -- Keymaps
      vim.keymap.set({ "n", "x", "o" }, "t", "<cmd>lua require('flash').jump()<CR>", { silent = true, desc = "Jump" })
      vim.keymap.set(
        { "n", "x", "o" },
        "T",
        "<cmd>lua require('flash').treesitter_search()<CR>",
        { silent = true, desc = "Treesitter Jump" }
      )
    end,
  }, -- end flash.nvim

  {
    "folke/which-key.nvim",
    config = function()
      local wk = require("which-key")
      ---@class wk.Opts
      wk.setup({
        preset = "classic",
        triggers = {
          { "<auto>", mode = "nixsotc" },
          { "m", mode = { "n", "v" } },
        },
        ---@type wk.Win.opts
        win = {
          border = "single",
        },
      })
      wk.add({
        { "<C-W>", group = "window" },
        { "<C-W>H", desc = "move current window to the far left" },
        { "<C-W>J", desc = "move current window to the very bottom" },
        { "<C-W>K", desc = "move current window to the very top" },
        { "<C-W>L", desc = "move current window to the far right" },
      })

      wk.add({
        { "<leader>a", group = "picker" },
        { "<leader>b", group = "debugger" },
        { "<leader>c", group = "codeaction", mode = { "n", "v" } },
        { "<leader>d", group = "lsp" },
        { "<leader>f", group = "findfiles" },
        { "<leader>g", group = "diagnostics/+jump" },
        { "<leader>n", group = "neogen" },
        { "<leader>q", group = "quickfix" },
        { "<leader>r", group = "rename" },
        { "<leader>s", group = "git", mode = { "n", "v" } },
        { "<leader>x", group = "trouble" },
        { "m", group = "bookmarks" },
      })
    end,
  }, -- end whichkey

  {
    "rmagatti/goto-preview",
    config = function()
      require("goto-preview").setup({
        width = 120,
        height = 15,
        default_mappings = false,
        stack_floating_preview_windows = false, -- Whether to nest floating windows
        --debug = true,
      })

      -- stylua: ignore start
      local gotopreview_bindings = {
        { "n", "<leader>dd", "<cmd>lua require('goto-preview').goto_preview_definition()<CR>", "Goto Definition" },
        { "n", "<leader>dy", "<cmd>lua require('goto-preview').goto_preview_type_definition()<CR>", "Goto Type Definition" },
        { "n", "<leader>di", "<cmd>lua require('goto-preview').goto_preview_implementation()<CR>", "Goto Implementation" },
        { "n", "<leader>dg", "<cmd>lua require('goto-preview').goto_preview_declaration()<CR>", "Goto Declaration" },
        { "n", "<leader>dq", "<cmd>lua require('goto-preview').close_all_win()<CR>", "Close all Floating Windows" },
        { "n", "<leader>dr", "<cmd>lua require('goto-preview').goto_preview_references()<CR>", "Goto References" },
      }
      -- stylua: ignore end

      for _, kb in ipairs(gotopreview_bindings) do
        vim.keymap.set(kb[1], kb[2], kb[3], { noremap = false, silent = true, desc = kb[4] })
      end
    end,
  }, -- end goto-preview

  {
    "lukas-reineke/indent-blankline.nvim",
    dependencies = { "HiPhish/rainbow-delimiters.nvim" },
    config = function()
      local highlight = {
        "RainbowRed",
        "RainbowYellow",
        "RainbowBlue",
        "RainbowOrange",
        "RainbowGreen",
        "RainbowViolet",
        "RainbowCyan",
      }
      local hooks = require("ibl.hooks")
      -- create the highlight groups in the highlight setup hook, so they are reset
      -- every time the colorscheme changes
      hooks.register(hooks.type.HIGHLIGHT_SETUP, function()
          vim.api.nvim_set_hl(0, "RainbowRed", { fg = "#E06C75" })
          vim.api.nvim_set_hl(0, "RainbowYellow", { fg = "#E5C07B" })
          vim.api.nvim_set_hl(0, "RainbowBlue", { fg = "#61AFEF" })
          vim.api.nvim_set_hl(0, "RainbowOrange", { fg = "#D19A66" })
          vim.api.nvim_set_hl(0, "RainbowGreen", { fg = "#98C379" })
          vim.api.nvim_set_hl(0, "RainbowViolet", { fg = "#C678DD" })
          vim.api.nvim_set_hl(0, "RainbowCyan", { fg = "#56B6C2" })
      end)

      ---@type rainbow_delimiters.config
        vim.g.rainbow_delimiters = {
          highlight = highlight,
          query = {
            -- Use parentheses by default
            [''] = 'rainbow-delimiters',
            -- Use blocks for Lua
            lua = 'rainbow-blocks',
          },
        }

      hooks.register(hooks.type.WHITESPACE, hooks.builtin.hide_first_space_indent_level)
      hooks.register(hooks.type.SCOPE_HIGHLIGHT, hooks.builtin.scope_highlight_from_extmark)

      function _G.ibl_setup()
        ---@module "ibl"
        ---@type ibl.config
        require("ibl").setup({
          -- clashes with rainbow-delimiters
          -- see: <https://github.com/lukas-reineke/indent-blankline.nvim/issues/555>
          -- and: <https://github.com/HiPhish/rainbow-delimiters.nvim/issues/2#issuecomment-2461235126>
          -- use_treesitter = false,

          scope = {
            highlight = highlight,
          },
          indent = {
            char = "",
            -- char = "│",
          },
          exclude = {
            filetypes = {
              "lspinfo",
              "packer",
              "checkhealth",
              "help",
              "man",
              "gitcommit",
              "TelescopePrompt",
              "TelescopeResults",
              "",
            },
          },
          whitespace = {
            remove_blankline_trail = true,
          },
        })
      end

      ibl_setup()
    end,
  }, -- end indent-blankline

  {
    "danymat/neogen",
    config = function()
      require("neogen").setup({
        enabled = true,
      })

      nnoremap("<Leader>ng", "<cmd>lua require('neogen').generate()<cr>", { desc = "Doc comment here" })
      nnoremap("<Leader>nf", "<cmd>lua require('neogen').generate({ type = 'file' })<cr>", { desc = "Doc comment for the file" })
      nnoremap("<Leader>nc", "<cmd>lua require('neogen').generate({ type = 'class' })<cr>", { desc = "Doc comment for the class" })
    end,
  }, -- end neogen

  {
    "johnfrankmorgan/whitespace.nvim",
    opts = {
      -- configuration options and their defaults

      -- `highlight` configures which highlight is used to display
      -- trailing whitespace
      highlight = "errorMsg",

      -- `ignored_filetypes` configures which filetypes to ignore when
      -- displaying trailing whitespace
      ignored_filetypes = {
        "TelescopePrompt",
        "Trouble",
        "help",
        "mason",
        "floaterm",
        "Terminal",
        "gitcommit",
        "vim-plug",
        "lspinfo",
        "crates.nvim",
      },
    },
  }, -- end whitespace.nvim

  {
    "tzachar/local-highlight.nvim",
    opts = {
      animate = false,
      file_types = { "rust", "typescript", "typescript.tsx", "javascript", "javascript.jsx", "vim", "bash" },
      hlgroup = "TSDefinitionUsage",
    },
  }, -- end local-highlight

  {
    "s1n7ax/nvim-window-picker",
    name = "window-picker",
    version = "2.*",
    opts = window_picker_opts,
  }, -- end window-picker

  {
    "nvim-tree/nvim-tree.lua",
    -- The custom picker builds a window-picker instance at pick time.
    dependencies = { "window-picker" },
    config = function()
      local prev_bufnr = nil
      local function nvim_tree_attach(bufnr)
        local api = require("nvim-tree.api")

        local function opts(desc) return { desc = "nvim-tree: " .. desc, buffer = bufnr, noremap = true, silent = true, nowait = true } end

        -- use all default mappings
        api.config.mappings.default_on_attach(bufnr)

        -- remove mappings
        vim.keymap.del("n", "r", { buffer = bufnr })
        vim.keymap.del("n", "e", { buffer = bufnr })
        vim.keymap.del("n", "-", { buffer = bufnr })

        -- add mappings
        vim.keymap.set("n", "C", api.tree.change_root_to_node, opts("CD"))
        vim.keymap.set("n", "<C-a>", api.tree.reload, opts("Refresh"))
        vim.keymap.set("n", "R", api.fs.rename, opts("Rename"))
        vim.keymap.set("n", "u", api.tree.change_root_to_parent, opts("Up"))
        vim.keymap.set("n", "a", api.fs.create, opts("Create"))

        vim.keymap.set("n", "e", function()
          api.tree.find_file({ buf = prev_bufnr, open = true, focus = true })
        end, opts("Find Current File"))
      end

      require("nvim-tree").setup({
        sort_by = "case_sensitive",
        sync_root_with_cwd = true, -- Changes the tree root directory on `DirChanged` and refreshes the tree.
        reload_on_bufenter = true, -- Automatically reloads the tree on `BufEnter` nvim-tree.
        hijack_cursor = true, -- keep cursor on first letter of filename
        on_attach = nvim_tree_attach,
        view = {
          adaptive_size = true,
          preserve_window_proportions = true,
          relativenumber = true,
          signcolumn = "auto",
          width = {
            max = 40,
          },
        },
        renderer = {
          group_empty = false,
          add_trailing = true,
          root_folder_label = ":~:s?$?/..?",
          indent_width = 2,
        },
        filters = {
          dotfiles = false, -- toggle via 'H'.
        },
        actions = {
          open_file = {
            quit_on_open = true,
            window_picker = {
              enable = true,
              picker = pick_window_or_split,
            },
          },
          change_dir = {
            global = true,
          },
        },
        git = {
          ignore = false, -- show files ignored by Git. Toggle via 'I'.
        },
      })

      local function is_tree_win(win) return vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "NvimTree" end

      -- Width of the text area next to the tree (all non-tree columns).
      local function text_columns()
        local left, right = math.huge, 0
        for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          if not is_tree_win(w) then
            local col = vim.fn.win_screenpos(w)[2]
            left = math.min(left, col)
            right = math.max(right, col + vim.api.nvim_win_get_width(w))
          end
        end
        return right - left
      end

      -- Layout before the tree opened, per tab page. Close restores it. The
      -- tree can change width while open (adaptive_size redraws on async git
      -- status) and takes that space from the next split, so scaling the
      -- widths at close time makes that split smaller on each toggle.
      local saved_layouts = {}
      local keep_layout_on = true

      local function save_layout()
        local sizes = {}
        for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          if not is_tree_win(w) then sizes[w] = { vim.api.nvim_win_get_width(w), vim.api.nvim_win_get_height(w) } end
        end
        return { sizes = sizes, span = text_columns() }
      end

      -- A saved layout is stale when splits were opened or closed meanwhile.
      local function same_wins(a, b)
        for w in pairs(a.sizes) do
          if not b.sizes[w] then return false end
        end
        return vim.tbl_count(a.sizes) == vim.tbl_count(b.sizes)
      end

      -- Restore heights and scale widths to the space next to the tree.
      local function apply_layout(layout)
        if layout.span == 0 then return end
        local scale = text_columns() / layout.span
        for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          local size = layout.sizes[w]
          if size and vim.api.nvim_win_is_valid(w) then
            vim.api.nvim_win_set_width(w, math.floor(size[1] * scale + 0.5))
            vim.api.nvim_win_set_height(w, size[2])
          end
        end
      end

      -- Opening the tree re-splits the whole layout (vsp + wincmd H), which
      -- discards the split sizes; preserve_window_proportions only skips the
      -- final `wincmd =`. The WinClosed autocmd below restores on close.
      local function keep_layout(fn)
        if not keep_layout_on then return fn() end

        local tab = vim.api.nvim_get_current_tabpage()
        local opening = not require("nvim-tree.api").tree.is_visible()
        local layout, saved = save_layout(), saved_layouts[tab]
        -- A close with a stale layout restores the current one instead.
        if opening or not (saved and same_wins(saved, layout)) then saved_layouts[tab] = layout end

        fn()
        if not opening then return end

        -- After the tree has drawn; adaptive_size settles its width on render.
        vim.schedule(function() apply_layout(layout) end)
      end

      -- Every close path: toggle, `q`, `:q` and quit_on_open.
      vim.api.nvim_create_autocmd("WinClosed", {
        group = vim.api.nvim_create_augroup("nvim_tree_keep_layout", {}),
        callback = function(ev)
          local win = tonumber(ev.match)
          if not keep_layout_on or not vim.api.nvim_win_is_valid(win) or not is_tree_win(win) then return end

          local tab = vim.api.nvim_win_get_tabpage(win)
          local saved = saved_layouts[tab]
          saved_layouts[tab] = nil
          if not saved then return end

          -- WinClosed runs while the tree is still in the layout.
          vim.schedule(function()
            if vim.api.nvim_get_current_tabpage() ~= tab or not same_wins(saved, save_layout()) then return end
            apply_layout(saved)
          end)
        end,
      })

      vim.api.nvim_create_user_command("NvimTreeKeepLayoutToggle", function()
        keep_layout_on = not keep_layout_on
        saved_layouts = {}
        vim.notify("NvimTree keep layout: " .. (keep_layout_on and "on" or "off"))
      end, { desc = "Toggle restoring the split layout around NvimTree" })

      noremap("<Leader>e", function()
        prev_bufnr = vim.api.nvim_get_current_buf()
        keep_layout(function() require("nvim-tree.api").tree.toggle() end)
      end, { desc = "Open NvimTree" })
    end,
  }, -- end nvim-tree

  {
    "mhartington/formatter.nvim",
    config = function()
      ---@diagnostic disable-next-line: redefined-local
      local autocmd = vim.api.nvim_create_autocmd
      local util = require("formatter.util")

      -- C family: uncrustify, or clang-format where uncrustify is not
      -- installed. The nearest project config below $HOME picks the
      -- formatter; without one, each reads its default in $HOME
      -- (~/.uncrustify.cfg, ~/.clang-format: links into the dotfiles).
      -- The job runs in nvim's cwd: clang-format gets the full path (it
      -- looks for its config from the file's directory), uncrustify always
      -- -c (its own search starts in the cwd; in ~/.dotfiles it took the
      -- .uncrustify directory and used its built-in defaults).
      local function c_family_formatter(lang)
        return function()
          local file = vim.api.nvim_buf_get_name(0)
          local config = vim.fs.find({ ".uncrustify.cfg", ".clang-format", "_clang-format" }, {
            upward = true,
            path = vim.fs.dirname(file),
            stop = vim.env.HOME,
            type = "file",
          })[1]
          local name = config and vim.fs.basename(config)
          if vim.fn.executable("uncrustify") == 1 and name ~= ".clang-format" and name ~= "_clang-format" then
            local default = vim.fs.joinpath(vim.env.HOME, ".uncrustify.cfg")
            if not config and vim.uv.fs_stat(default) then config = default end
            local args = { "-q", "-l", lang }
            if config then vim.list_extend(args, { "-c", util.escape_path(config) }) end
            return { exe = "uncrustify", args = args, stdin = true }
          end
          return { exe = "clang-format", args = { "-assume-filename", util.escape_path(file) }, stdin = true }
        end
      end

      local filetypes = {
        sh = {
          require("formatter.filetypes.sh").shfmt,
        },
        python = {
          function()
            if vim.fn.executable("ruff") ~= 0 then
              return require("formatter.filetypes.python").ruff()
            elseif vim.fn.executable("black") == 1 then
              return require("formatter.filetypes.python").black()
            end
          end,
          --require("formatter.filetypes.python").isort,
        },
        rust = {
          function()
            return {
              exe = "rustfmt",
              args = { "--edition 2024" },
              stdin = true,
            }
          end,
        },
        c = { c_family_formatter("C") },
        cpp = { c_family_formatter("CPP") },
        cs = { c_family_formatter("CS") },
        objc = { c_family_formatter("OC") },
        objcpp = { c_family_formatter("OC+") },
        lua = {
          require("formatter.filetypes.lua").stylua,
        },
        javascript = {
          require("formatter.filetypes.javascript").prettier,
        },
        ["javascript.tsx"] = {
          require("formatter.filetypes.javascriptreact").prettier,
        },
        typescript = {
          require("formatter.filetypes.typescript").prettier,
        },
        ["typescript.tsx"] = {
          require("formatter.filetypes.typescriptreact").prettier,
        },
        css = {
          require("formatter.filetypes.css").prettier,
        },
        json = {
          require("formatter.filetypes.json").prettier,
        },
        yaml = {
          require("formatter.filetypes.yaml").prettier,
        },
        html = {
          require("formatter.filetypes.html").prettier,
        },
        htmldjango = {
          require("formatter.filetypes.html").prettier,
        },
        vue = {
          require("formatter.filetypes.vue").prettier,
        },
        swift = {
          function()
            return {
              exe = "xcrun",
              args = { "--toolchain", "swift", "swift-format", "format", "-" },
              stdin = true,
            }
          end,
        },
        hcl = {
          function()
            return {
              exe = "tofu",
              args = {
                "fmt",
              },
              stdin = false,
            }
          end,
        },
        zig = {
          function()
            return {
              exe = "zig",
              args = { "fmt", "--stdin" },
              stdin = true,
            }
          end,
        },
      }

      -- Provides the Format, FormatWrite, FormatLock, and FormatWriteLock commands
      require("formatter").setup({
        -- Enable or disable logging
        logging = true,
        -- Set the log level
        log_level = vim.log.levels.WARN,
        -- All formatter configurations are opt-in
        filetype = vim.tbl_deep_extend("force", filetypes, {
          -- Use the special "*" filetype for defining formatter configurations on
          -- any filetype
          ["*"] = {
            -- "formatter.filetypes.any" defines default configurations for any filetype
            --require("formatter.filetypes.any").remove_trailing_whitespace,
            -- Remove trailing whitespace without 'sed'
            require("formatter.filetypes.any").substitute_trailing_whitespace,
          },
        }),
      })

      for k, _ in pairs(filetypes) do
        -- equivalent: autocmd FileType gn nnoremap <buffer> <C-f> :Autoformat<CR>
        if k == "javascriptreact" then
          k = "javascript.tsx"
        elseif k == "typescriptreact" then
          k = "typescript.tsx"
        end
        autocmd("FileType", {
          pattern = k,
          callback = function(opts)
            vim.keymap.set("n", "<C-f>", ":FormatWriteLock<CR>", { noremap = false, silent = true, buffer = opts.buf })
          end,
        })
      end
    end,
  }, -- end formatter.nvim

  {
    "nvim-telescope/telescope.nvim",
    dependencies = {
      "nvim-telescope/telescope-live-grep-args.nvim",
      "nvim-telescope/telescope-ui-select.nvim", -- Use telescope as native vim select popup, required from NVIM v0.7.0
      "nvim-telescope/telescope-fzy-native.nvim",
    },
    config = function()
      local actions = require("telescope.actions")
      local lga_actions = require("telescope-live-grep-args.actions")

      require("telescope").setup({
        defaults = {
          -- Default configuration for telescope goes here:
          --disable_devicons = true,
          mappings = {
            i = {
              ["<esc>"] = actions.close,
              ["<C-n>"] = actions.move_selection_next,
              ["<C-r>"] = actions.move_selection_previous,
              -- Default <C-r><C-x> chords make <C-r> wait for 'timeoutlen'.
              ["<C-r><C-w>"] = false,
              ["<C-r><C-a>"] = false,
              ["<C-r><C-f>"] = false,
              ["<C-r><C-l>"] = false,
            },

            n = {
              ["<Tab>"] = actions.toggle_selection + actions.move_selection_worse,
              ["<S-Tab>"] = actions.toggle_selection + actions.move_selection_better,
              ["n"] = actions.move_selection_next,
              ["r"] = actions.move_selection_previous,
              ["gg"] = actions.move_to_top,
              ["G"] = actions.move_to_bottom,
            },
          },
        },
        pickers = {
          find_files = {
            --theme = "dropdown",
            --disable_devicons = true,
          },
          live_grep = {
            --theme = "dropdown",
            --disable_devicons = true,
          },
          buffers = {
            --theme = "dropdown",
            --disable_devicons = true,
          },
          file_browser = {
            --disable_devicons = true,
          },
        },
        extensions = {
          --[[
          fzf = {
            fuzzy = true,                    -- false will only do exact matching
            override_generic_sorter = true,  -- override the generic sorter
            override_file_sorter = true,     -- override the file sorter
            case_mode = "smart_case",        -- or "ignore_case" or "respect_case"
                                             -- the default case_mode is "smart_case"
          },
          ]]
          --
          fzy_native = {
            override_generic_sorter = true,
            override_file_sorter = true,
          },
          live_grep_args = {
            auto_quoting = true, -- enable/disable auto-quoting
            mappings = { -- extend mappings
              i = {
                ["<C-k>"] = lga_actions.quote_prompt(),
                ["<C-i>"] = lga_actions.quote_prompt({ postfix = " --iglob " }),
              },
            },
          },
          ["ui-select"] = {
            require("telescope.themes").get_dropdown({
              -- vim.ui.select dialogs (code actions) are transient; keep them
              -- out of the resume (<leader>fn) history.
              cache_picker = false,
            }),
          },
        },
      })

      -- To get fzf loaded and working with telescope, you need to call
      -- load_extension, somewhere after setup function:
      --require('telescope').load_extension('fzf')
      require("telescope").load_extension("fzy_native")
      require("telescope").load_extension("ui-select")
      require("telescope").load_extension("live_grep_args")

      ---@param node TSNode name of a function_item
      local function is_rust_method(node)
        local params = node:parent():field("parameters")[1]
        for child in params:iter_children() do
          if child:type() == "self_parameter" then return true end
        end
        return false
      end

      -- The Rust locals query captures the name of a method as function and
      -- as method. Keep only the method entry.
      local function treesitter_symbols()
        local opts = { bufnr = vim.api.nvim_get_current_buf(), show_line = true }
        if vim.bo.filetype == "rust" then
          local make_entry = require("telescope.make_entry").gen_from_treesitter(opts)
          opts.entry_maker = function(entry)
            if entry.kind == "function" and is_rust_method(entry.node) then return nil end
            return make_entry(entry)
          end
        end
        require("telescope.builtin").treesitter(opts)
      end

      -- stylua: ignore start
      local telescope_bindings = {
        { "n", "<leader>fn", "<cmd>lua require('telescope.builtin').resume()<cr>", "Telescope: Resume" },
        { "n", "<leader>gr", "<cmd>lua require('telescope.builtin').lsp_references()<cr>", "LSP: Find References" },
        { "n", "<leader>gd", "<cmd>lua require('telescope.builtin').diagnostics()<cr>", "LSP: Show Diagnostics" },
        { "n", "<leader>gn", "<cmd>lua require('telescope.builtin').diagnostics({ bufnr = 0 })<cr>", "LSP: Show Current File Diagnostics" },
        { "n", "<leader>ca", "<cmd>lua code_action_live()<cr>", "LSP: Code Actions" },
        { "n", "<leader>cr", "<cmd>lua codelens_select()<cr>", "LSP: Run Code Lens" },
        -- No range: nvim takes the live selection. The '< and '> marks are
        -- set only when Visual mode ends, which <cmd> does not do.
        { "v", "<leader>ca", "<cmd>lua vim.lsp.buf.code_action()<cr>", "LSP: Code Actions" },
        { "n", "<leader>gi", "<cmd>lua require('telescope.builtin').lsp_implementations()<cr>", "LSP: Show Implementations" },
        { "n", "<leader>gg", "<cmd>lua require('telescope.builtin').lsp_document_symbols()<cr>", "LSP: Show Document Symbols" },
        { "n", "<leader>ge", "<cmd>lua require('telescope.builtin').lsp_dynamic_workspace_symbols()<cr>", "LSP: Show Workspace Symbols" },
        { "n", "<leader>gt", "<cmd>lua require('telescope.builtin').lsp_type_definitions()<cr>", "LSP: Show Type Definitions" },
        { "n", "<leader>ff", "<cmd>lua require('telescope.builtin').find_files()<cr>", "Find Files" },
        { "n", "<leader>fg", "<cmd>lua require('telescope').extensions.live_grep_args.live_grep_args()<cr>", "Live GREP" },
        { "n", "<leader>fb", "<cmd>lua require('telescope.builtin').buffers()<cr>", "Show Open Buffers" },
        { "n", "<leader>fh", "<cmd>lua require('telescope.builtin').help_tags()<cr>", "Show Help Tags" },
        { "n", "<leader>fm", "<cmd>lua require('telescope.builtin').marks()<cr>", "Show Marks" },
        { "n", "<leader>fs", "<cmd>lua require('telescope.builtin').current_buffer_fuzzy_find()<cr>", "Fuzzy Find (Current Buf)" },
        { "n", "<leader>v", treesitter_symbols, "Show Treesitter Symbols" },
      }
      -- stylua: ignore end

      for _, kb in ipairs(telescope_bindings) do
        vim.keymap.set(kb[1], kb[2], kb[3], { noremap = false, silent = true, desc = kb[4] })
      end
    end,
  }, -- end telescope.nvim

  {
    "Yggdroot/LeaderF",
    lazy = false,
    enabled = true,
    -- must load **before** which-key
    priority = 800,
    build = function() vim.cmd(":LeaderfInstallCExtension") end,
    config = function()
      -- Unmap <leader>b to have it trigger which-key
      autocmd(nil, { "BufReadPost", "BufWinEnter" }, "*", function()
        vim.cmd("silent! unmap <leader>b")
        vim.cmd("silent! unmap <leader>f")
      end)
      vim.g.Lf_ShortcutF = "<Leader>o"
      vim.g.Lf_UseVersionControlTool = 0
      vim.g.Lf_ShowRelativePath = 1
      vim.g.Lf_PreviewCode = 0
      vim.g.Lf_WindowHeight = 0.2
      vim.g.Lf_ShowDevIcons = 1
      vim.g.Lf_ShowHidden = 1
      vim.g.Lf_UseCache = 0

      vim.g.Lf_StlSeparator = { left = "", right = "" }
      vim.g.Lf_JumpToExistingWindow = 0

      vim.g.Lf_WildIgnore = {
        dir = {
          ".svn",
          ".git",
          ".p4",
          ".perforce",
          ".plastic",
          "node_modules",
          "temp",
          "Temp",
          "out",
          "_out",
          "_build",
          "extern",
          "build",
          "env",
        },
        file = {
          "*.sw?",
          "~$*",
          "*.bak",
          "*.exe",
          "*.o",
          "*.so",
          "*.pyco",
          "*.dll",
          "*.meta",
          "AssemblyU2DCSharp*",
          "*.a",
          "*.lib",
        },
      }
      vim.g.Lf_CommandMap = {
        ["<C-R>"] = { "<C-E>" },
        ["<C-J>"] = { "<C-N>" },
        ["<C-K>"] = { "<C-R>" },
        ["<C-C>"] = { "<ESC>" },
        ["<C-X>"] = { "<C-T>" },
        ["<C-]>"] = { "<C-I>" },
        ["<C-T>"] = { "<C-X>" },
        ["<C-L>"] = { "<C-D>" },
        ["<F5>"] = { "<C-Z>" },
      }
      vim.g.Lf_PreviewResult = {
        File = 0,
        Buffer = 0,
        Mru = 0,
        Tag = 0,
        BufTag = 0,
        Function = 0,
        Line = 0,
        Colorscheme = 0,
        Rg = 0,
        Gtags = 0,
      }

      local lf_bindings = {
        { "n", "<Leader>o", ":LeaderfFile<CR>", "Open File" },
        { "n", "<Leader>bb", ":LeaderfBuffer<CR>", "Find Buffer" },
        { "n", "<Leader>z", ":LeaderfMruCwd<CR>", "Open Recently Used" },
      }

      for _, kb in ipairs(lf_bindings) do
        vim.keymap.set(kb[1], kb[2], kb[3], { noremap = false, silent = true, desc = kb[4] })
      end
    end,
  }, -- end leaderf

  {
    "voldikss/vim-floaterm",
    init = function()
      if vim.fn.has("win32") then
        vim.g.floaterm_shell = '"C:\\Program Files\\Git\\bin\\bash.exe" --login -i'
      end
      vim.g.floaterm_keymap_new = ",a"
      vim.g.floaterm_keymap_toggle = ",n"
      vim.g.floaterm_keymap_prev = ",b"
      vim.g.floaterm_keymap_next = ",s"
      vim.g.floaterm_keymap_kill = ",Q"
      vim.g.floaterm_keymap_hide = ",q"
      vim.g.floaterm_width = 0.8
      vim.g.floaterm_height = 0.8
    end,
    config = function()
      -- This will insert a `,` into the terminal.
      vim.keymap.set("t", ",,", "<C-\\><C-n>i,", { silent = true })
      -- Go back to **VIM** normal-mode.
      -- Described here: <https://github.com/voldikss/vim-floaterm/issues/140>
      vim.keymap.set("t", ",d", "<C-\\><C-n>", { silent = true })
      -- Go back to prev buffer
      vim.keymap.set("t", ",e", "<C-\\><C-n><C-w>w", { silent = true })
      vim.keymap.set("n", ",e", "<C-\\><C-n><C-w>w", { silent = true })
      -- V-Split/H-Split terminals.
      vim.keymap.set("n", ",t", ":FloatermNew --wintype=split --height=20<CR>", { silent = true })
      vim.keymap.set("n", ",i", ":FloatermNew --wintype=vsplit --width=90<CR>", { silent = true })

      -- Labels on the maps, not as which-key specs: visual-multi (leader `,`)
      -- removes these maps while it runs, and a spec's label would stay in
      -- its popup.
      local labels = {
        n = {
          [",b"] = "Previous Terminal",
          [",a"] = "New Terminal",
          [",s"] = "Next Terminal",
          [",n"] = "Toggle Terminal",
          [",Q"] = "Kill Terminal",
          [",q"] = "Hide Terminal",
          [",i"] = "Split Vertical",
          [",t"] = "Split Horizontal",
          [",e"] = "Go to last terminal",
        },
        t = {
          [",b"] = "Previous Terminal",
          [",a"] = "New Terminal",
          [",s"] = "Next Terminal",
          [",n"] = "Toggle Terminal",
          [",Q"] = "Kill Terminal",
          [",q"] = "Hide Terminal",
          [",,"] = "Insert `,`",
          [",d"] = "Normal Mode",
          [",e"] = "Back to last buffer",
        },
      }
      for mode, maps in pairs(labels) do
        for lhs, desc in pairs(maps) do
          local map = vim.fn.maparg(lhs, mode, false, true)
          map.desc = desc
          vim.fn.mapset(mode, false, map)
        end
      end

      require("which-key").add({ { ",", group = "floaterm", mode = { "n", "t" } } })
    end,
  }, -- end floaterm

  {
    "amrbashir/nvim-docs-view",
    name = "docs-view",
    build = function() vim.cmd(":DocsViewToggle") end,
    dependencies = {
      "nvim-telescope/telescope.nvim",
    },
    opts = {
      position = "bottom",
      height = 10,
      --width = 60,
      update_mode = "auto",
    },
    keys = {
      -- flash.nvim maps f as its character motion.
      { "<leader>dv", ":DocsViewToggle<CR>", mode = "n", desc = "toggle docs-view" },
    },
  }, -- end docs-view

  {
    "sindrets/diffview.nvim",
    config = function()
      -- Keybinds:
      -- [c -> jump to next
      -- ]c -> jump to prev
      local actions = require("diffview.actions")
      -- diffview:// buffers (other revisions, the index) are no files a
      -- server can read, and the index buffer has buftype "", so
      -- vim.lsp.enable attaches to it. The working-tree side is the real
      -- buffer and keeps its servers.
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("diffview_no_lsp", {}),
        callback = function(args)
          if not vim.api.nvim_buf_get_name(args.buf):match("^diffview://") then return end
          vim.schedule(function() vim.lsp.buf_detach_client(args.buf, args.data.client_id) end)
        end,
      })
      require("diffview").setup({
        view = {
          merge_tool = {
            layout = "diff4_mixed",
            disable_diagnostics = true,
          },
        },
        keymaps = {
          disable_defaults = false,
          diff4 = {
            -- Mappings in 4-way diff layouts
            -- stylua: ignore start
            { { "n", "x" }, "1do", actions.diffget("base"), { desc = "Obtain the diff hunk from the BASE version of the file" } },
            { { "n", "x" }, "2do", actions.diffget("ours"), { desc = "Obtain the diff hunk from the OURS version of the file" } },
            { { "n", "x" }, "3do", actions.diffget("theirs"), { desc = "Obtain the diff hunk from the THEIRS version of the file" } },
            { "n", "g?", actions.help({ "view", "diff4" }), { desc = "Open the help panel" } },
            -- stylua: ignore end
          },
        },
      })
    end,
  }, -- end diffview.nvim

  {
    "LudoPinelli/comment-box.nvim",
    config = function()
      require("comment-box").setup({
        comment_style = "line",
        doc_width = 80, -- width of the document
        box_width = 60, -- width of the boxes
      })

      local wk = require("which-key")
      wk.add({
        { "<Leader>c", group = "Boxes", icon = "" },
        { "<Leader>cb", "<Cmd>CBlcbox3<CR>", desc = "Box Title Heavy" },
        { "<Leader>cbl", "<Cmd>CBllbox3<CR>", desc = "Box Title Left" },
        { "<Leader>cbs", "<Cmd>CBlcbox2<CR>", desc = "Box Title Light" },
        { "<Leader>ct", "<Cmd>CBccline11<CR>", desc = "Line Title (Center)" },
        { "<Leader>ctl", "<Cmd>CBllline9<CR>", desc = "Line Title (Left)" },
        { "<Leader>cl", "<Cmd>CBline0<CR>", desc = "Line" },
        { "<Leader>cm", "<Cmd>CBllbox18<CR>", desc = "Box Enclosed" },
        { "<Leader>cx", "<Cmd>CBd<CR>", desc = "Remove a box" },
      })
    end,
  }, -- end comment-box

  {
    "nvim-neotest/neotest",
    dependencies = {
      "nvim-neotest/nvim-nio",
    },
    config = function()
      require("neotest").setup({
        adapters = {
          require("rustaceanvim.neotest"),
        },
      })

      local wk = require("which-key")
      wk.add({
        { "<Leader>x", group = "Test", icon = "" },
        {
          "<leader>xx",
          function() require("neotest").run.run() end,
          desc = "Test Nearest",
        },
        {
          "<leader>xa",
          function() require("neotest").run.run(vim.fn.expand("%")) end,
          desc = "Test File",
        },
        {
          "<leader>xo",
          function() require("neotest").output.open({ enter = true }) end,
          desc = "Open Output",
        },
        {
          "<leader>xp",
          function() require("neotest").output_panel.toggle() end,
          desc = "Open Output Panel",
        },
        {
          "<leader>xq",
          function() require("neotest").output_panel.clear() end,
          desc = "Clear Output Panel",
        },
        {
          "<leader>xw",
          function() require("neotest").run.attach() end,
          desc = "Test Watch",
        },
      })
    end,
  }, -- end neotest

  {
    "chrisgrieser/nvim-lsp-endhints",
    opts = {
      icons = {
        type = "⮜ ",
        parameter = "↳ ",
        offspec = "⮜ ", -- hint kind not defined in official LSP spec
        unknown = "⮾ ", -- hint kind is nil
      },
      label = {
        truncateAtChars = 80,
        padding = 0,
        marginLeft = 0,
        sameKindSeparator = ", ",
      },
      autoEnableHints = true,
    },
    config = function(_, opts)
      require("lsp-endhints").setup(opts)

      -- endhints clears all its marks and sets them again for each inlay
      -- hint response, and nvim requests the hints of the whole buffer at
      -- each edit and refresh. That redrew every line of every window on the
      -- buffer: in a 2000-line Rust file about 20 ms per response, two
      -- responses per key. Catch its two calls, then change only the lines
      -- whose hints are different.
      local ns = vim.api.nvim_create_namespace("lspEndhints")
      local endhints_handler = vim.lsp.handlers["textDocument/inlayHint"]

      local function chunks_key(chunks)
        local parts = {}
        for _, c in ipairs(chunks or {}) do
          parts[#parts + 1] = c[1] .. "\0" .. tostring(c[2])
        end
        return table.concat(parts, "\1")
      end

      ---@param bufnr integer
      ---@param wanted table<integer, vim.api.keyset.set_extmark> mark options by row
      local function update_endhints(bufnr, wanted)
        -- Marks move with edits: compare them at their rows now. A deleted
        -- line moves its marks onto the next line, so a row can have more.
        local have = {}
        for _, m in ipairs(vim.api.nvim_buf_get_extmarks(bufnr, ns, 0, -1, { details = true })) do
          have[m[2]] = have[m[2]] or {}
          table.insert(have[m[2]], { id = m[1], key = chunks_key(m[4].virt_text) })
        end

        for row, mark_opts in pairs(wanted) do
          local marks = have[row] or {}
          have[row] = nil
          local key = chunks_key(mark_opts.virt_text)
          local same = nil
          for i, m in ipairs(marks) do
            if m.key == key then
              same = table.remove(marks, i)
              break
            end
          end

          if not same then
            local reuse = table.remove(marks, 1)
            mark_opts.id = reuse and reuse.id
            vim.api.nvim_buf_set_extmark(bufnr, ns, row, 0, mark_opts)
          end
          for _, m in ipairs(marks) do
            vim.api.nvim_buf_del_extmark(bufnr, ns, m.id)
          end
        end

        for _, marks in pairs(have) do
          for _, m in ipairs(marks) do
            vim.api.nvim_buf_del_extmark(bufnr, ns, m.id)
          end
        end
      end

      vim.lsp.handlers["textDocument/inlayHint"] = function(err, result, ctx, config)
        local api = vim.api
        local clear_namespace, set_extmark = api.nvim_buf_clear_namespace, api.nvim_buf_set_extmark
        local cleared, wanted = false, {}
        api.nvim_buf_clear_namespace = function(bufnr, id, ...)
          if bufnr ~= ctx.bufnr or id ~= ns then return clear_namespace(bufnr, id, ...) end
          cleared = true
        end
        api.nvim_buf_set_extmark = function(bufnr, id, row, col, mark_opts)
          if bufnr ~= ctx.bufnr or id ~= ns then return set_extmark(bufnr, id, row, col, mark_opts) end
          wanted[row] = mark_opts
          return 0
        end

        local ok, msg = pcall(endhints_handler, err, result, ctx, config)
        api.nvim_buf_clear_namespace, api.nvim_buf_set_extmark = clear_namespace, set_extmark
        if not ok then error(msg, 0) end

        -- No clear: endhints stopped early (no result, an error) and keeps
        -- the marks it has.
        if cleared then update_endhints(ctx.bufnr, wanted) end
      end

      -- nvim requests the hints of the whole buffer at each change, and at
      -- each refresh from the server once per window on the buffer.
      -- rust-analyzer refreshes after each change: four requests per key in
      -- a file in two windows, each answer 460 KiB to decode and draw in a
      -- 2000-line file. Send one request per buffer when its changes stop;
      -- the marks move with the text meanwhile.
      local INLAY_HINT_DELAY_MS = 300
      local delayed_clients = setmetatable({}, { __mode = "k" })

      ---@param client vim.lsp.Client
      local function delay_inlay_hints(client)
        if delayed_clients[client] then return end
        delayed_clients[client] = true

        local request = client.request
        -- Per buffer: the timer and the latest params.
        local pending = {}
        client.request = function(self, method, params, handler, bufnr)
          -- Only nvim's own requests: other callers give a handler and wait for it.
          if method ~= "textDocument/inlayHint" or handler or not bufnr then return request(self, method, params, handler, bufnr) end

          if bufnr == 0 then bufnr = vim.api.nvim_get_current_buf() end
          local entry = pending[bufnr]
          if not entry then
            entry = { timer = assert(vim.uv.new_timer()) }
            pending[bufnr] = entry
          end
          entry.params = params
          entry.timer:start(
            INLAY_HINT_DELAY_MS,
            0,
            vim.schedule_wrap(function()
              -- A busy main loop: a restart can fire the timer again before
              -- this runs. The first callback sends and closes; later ones
              -- find the entry gone.
              if pending[bufnr] ~= entry then return end
              pending[bufnr] = nil
              entry.timer:close()
              if self:is_stopped() or not vim.lsp.buf_is_attached(bufnr, self.id) then return end
              request(self, method, entry.params, nil, bufnr)
            end)
          )
          return true
        end
      end

      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("inlay_hint_delay", {}),
        callback = function(ev)
          local client = vim.lsp.get_client_by_id(ev.data.client_id)
          if client then delay_inlay_hints(client) end
        end,
      })
    end,
  }, -- end lsp-endhints

  { "tmccombs/ansify.nvim" },

  {
    "johmsalas/text-case.nvim",
    dependencies = { "nvim-telescope/telescope.nvim" },
    config = function()
      require("textcase").setup({
        default_keymappings_enabled = true,
        prefix = "ge",
      })
      require("telescope").load_extension("textcase")
    end,
    keys = {
      "ge", -- Default invocation prefix
      { "ge.", "<cmd>TextCaseOpenTelescope<CR>", mode = { "n", "x", "v" }, desc = "Telescope" },
    },
    cmd = {
      -- NOTE: The Subs command name can be customized via the option "substitude_command_name"
      "Subs",
      "TextCaseOpenTelescope",
      "TextCaseOpenTelescopeQuickChange",
      "TextCaseOpenTelescopeLSPChange",
      "TextCaseStartReplacingCommand",
    },
    -- If you want to use the interactive feature of the `Subs` command right away, text-case.nvim
    -- has to be loaded on startup. Otherwise, the interactive feature of the `Subs` will only be
    -- available after the first executing of it or after a keymap of text-case.nvim has been used.
    lazy = false,
  },

  {
    "HiPhish/rainbow-delimiters.nvim",
    config = function()
      ---@type rainbow_delimiters.config
        vim.g.rainbow_delimiters = {
          query = {
            -- Use parentheses by default
            [''] = 'rainbow-delimiters',
            -- Use blocks for Lua
            lua = 'rainbow-blocks',
          },
        }
    end,
  }, -- end rainbow-delimiters

  {
    'stevearc/quicker.nvim',
    ft = "qf",
    ---@module "quicker"
    ---@type quicker.SetupOptions
    opts = {
      keys = {
        {
          ">",
          function()
            require("quicker").expand({ before = 2, after = 2, add_to_existing = true })
          end,
          desc = "Expand quickfix context",
        },
        {
          "<",
          function()
            require("quicker").collapse()
          end,
          desc = "Collapse quickfix context",
        },
      },
    },
    keys = {
      { "<leader>q", function() require("quicker").toggle() end, desc = "toggle quickfix" },
    },
  }, -- end quicker.nvim

  {
    'chomosuke/typst-preview.nvim',
    lazy = false, -- or ft = 'typst'
    version = '1.*',
    opts = {
      -- Mason's tinymist (the LSP), not a second download.
      dependencies_bin = { tinymist = "tinymist" },
    },
  }, -- end typst-preview.nvim

  {
    "AckslD/nvim-neoclip.lua",
    dependencies = {
      -- you'll need at least one of these
      {'nvim-telescope/telescope.nvim'},
      -- {'ibhagwan/fzf-lua'},
    },
    config = function()
      require('neoclip').setup({
        enable_persistent_history = false,
        continuous_sync = true,
        db_path = vim.fn.stdpath("data") .. "/databases/neoclip.sqlite3",

        on_select = { move_to_front = true },
        on_paste = { move_to_front = true },
        on_replay = { move_to_front = true },
      })
    end,
    -- Its TextYankPost autocmd exists only once it is loaded: loaded by the
    -- key alone, it missed every yank before the first Space p. lazy.nvim
    -- repeats the event for the loaded plugin, so the first yank counts.
    event = "TextYankPost",
    keys = {
      { "<leader>p", "<cmd>Telescope neoclip<CR>", mode = "n", desc = "Neoclip" },
    },
  }, -- end neoclip

  {
    'MeanderingProgrammer/render-markdown.nvim',
    -- dependencies = { 'nvim-treesitter/nvim-treesitter', 'nvim-mini/mini.nvim' },            -- if you use the mini.nvim suite
    -- dependencies = { 'nvim-treesitter/nvim-treesitter', 'nvim-mini/mini.icons' },        -- if you use standalone mini plugins
    dependencies = { 'nvim-treesitter/nvim-treesitter', 'nvim-tree/nvim-web-devicons' }, -- if you prefer nvim-web-devicons
    ---@module 'render-markdown'
    ---@type render.md.UserConfig
    opts = {
      -- Glyphs PragmataPro Mono draws itself. It has no Material Design icons,
      -- the plugin's defaults; wezterm drew those from a fallback font, too low.
      heading = {
        -- PragmataPro Mono draws the circle of the circled digits (①) open on
        -- the left. The negative circled digits are closed.
        icons = { "➊ ", "➋ ", "➌ ", "➍ ", "➎ ", "➏ " },
        signs = { " " },
      },
      checkbox = {
        unchecked = { icon = " " },
        checked = { icon = " " },
        custom = { todo = { rendered = " " } },
      },
      callout = {
        note = { rendered = " Note" },
        tip = { rendered = " Tip" },
        important = { rendered = " Important" },
        warning = { rendered = " Warning" },
        caution = { rendered = " Caution" },
        abstract = { rendered = " Abstract" },
        summary = { rendered = " Summary" },
        tldr = { rendered = " Tldr" },
        info = { rendered = " Info" },
        todo = { rendered = " Todo" },
        hint = { rendered = " Hint" },
        success = { rendered = " Success" },
        check = { rendered = " Check" },
        done = { rendered = " Done" },
        question = { rendered = " Question" },
        help = { rendered = " Help" },
        faq = { rendered = " Faq" },
        attention = { rendered = " Attention" },
        failure = { rendered = " Failure" },
        fail = { rendered = " Fail" },
        missing = { rendered = " Missing" },
        danger = { rendered = " Danger" },
        error = { rendered = " Error" },
        bug = { rendered = " Bug" },
        example = { rendered = " Example" },
        quote = { rendered = " Quote" },
        cite = { rendered = " Cite" },
      },
      link = {
        footnote = { icon = " " },
        image = " ",
        email = " ",
        hyperlink = " ",
        wiki = { icon = " " },
        custom = {
          web = { icon = " " },
          discord = { icon = " " },
          github = { icon = " " },
          gitlab = { icon = " " },
          google = { icon = " " },
          linkedin = { icon = " " },
          reddit = { icon = " " },
          slack = { icon = " " },
          stackoverflow = { icon = " " },
          wikipedia = { icon = " " },
          youtube = { icon = " " },
          youtube_short = { icon = " " },
        },
      },
      overrides = {
        buftype = {
          -- LSP hover floats: keep the NormalFloat background.
          nofile = {
            code = { disable_background = true, highlight_border = false, inline = false },
            heading = { backgrounds = {} },
          },
        },
      },
    },
  }, -- end render-markdown.nvim

  {
    "folke/lazydev.nvim",
    ft = "lua",
    opts = {
      library = {
        vim.fs.joinpath(tostring(vim.fn.stdpath("data")), "lazy"),
        -- resolved relative to plugin dir
        "lazy.nvim",
      },
      enabled = function() return true end,
    },
  }, -- end lazydev
} -- end spec

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                     Install plugins                     ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- By folke at: https://github.com/folke/lazy.nvim/issues/120#issuecomment-1364482723
local LazyViewConfig = require("lazy.view.config")
-- see ~/.local/share/nvim/lazy/lazy.nvim/lua/lazy/view/config.lua
LazyViewConfig.commands.restore.key_plugin = "gr"

require("lazy").setup({
  spec = spec,
  -- Configure any other settings here. See the documentation for more details.
  -- colorscheme that will be used when installing plugins.
  install = {
    missing = true,
    colorscheme = { "solarized" },
  },
  -- do not automatically check for plugin updates
  checker = { enabled = false },
})

-- ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
-- ┃                       Keybindings                       ┃
-- ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
-- Warn about doing the wrong undo (U instead of u).
nnoremap("U", ":echo ' < < ===== C H E C K C A P S L O C K ===== > > '<CR>")

-- Map redo to r instead of C-r
nnoremap("j", "<C-r>")

-- Map Vim Expression valuation
inoremap("<c-a>", "<c-r>")

-- Removed due to blocking super awesome multiline edit mode.
-- Convenient copy to clipboard.
-- vnoremap <C-c> :w !pbcopy<CR><CR>
-- noremap <C-v> :r !pbpaste<CR><CR>

-- Unhighlight searches
-- using <esc> for this, behaves weird
nnoremap("<C-d>", ":noh<return>")

-- Deleting or changing with d/D/c/C never touches registers or the clipboard.
-- Use xx (lines), X (to end of line), x (visual) or y to keep text.
vim.keymap.set({ "n", "x" }, "d", '"_d', { noremap = true, desc = "Delete (black hole)" })
vim.keymap.set({ "n", "x" }, "D", '"_D', { noremap = true, desc = "Delete to EOL (black hole)" })
vim.keymap.set({ "n", "x" }, "c", '"_c', { noremap = true, desc = "Change (black hole)" })
vim.keymap.set({ "n", "x" }, "C", '"_C', { noremap = true, desc = "Change to EOL (black hole)" })
-- A cut that yanks: yankstack's y map saves the old register on its stack
-- (Alt+p) first, as its d map did for dd.
local function cut(keys)
  return function()
    local yank = vim.fn.maparg("y", "n", false, true)
    if yank.expr == 1 then vim.fn.eval((yank.rhs:gsub("<SID>", "<SNR>" .. yank.sid .. "_"))) end
    return keys
  end
end
vim.keymap.set("n", "xx", cut("dd"), { expr = true, desc = "Delete line (yank)" })
vim.keymap.set("n", "X", cut("D"), { expr = true, desc = "Delete to EOL (yank)" })

-- Reselect visual blocks after movement
vnoremap("<", "<gv")
vnoremap(">", ">gv")

-- Keep search matches in the middle of the window.
nnoremap("?", "nzzzv")
nnoremap("-", "Nzzzv")

-- Move by words
-- nnoremap("B", "B")
-- nnoremap("S", "W")
nnoremap("<S-b>", "b")
nnoremap("<S-s>", "w")
vnoremap("<S-b>", "b")
vnoremap("<S-s>", "w")
-- Go to end of word
nnoremap("w", "e")
vnoremap("w", "e")

-- Key map optimizations for Bone 2 Layout
-- Normal Mode remaps.
nnoremap("b", "<Left>")
nnoremap("r", "<Up>")
nnoremap("n", "<Down>")
nnoremap("s", "<Right>")
nnoremap("gn", "gj", { desc = "Down by screen line" })
nnoremap("gr", "gk", { desc = "Up by screen line" })

-- Visual and Select Mode remaps.
vnoremap("b", "<Left>")
vnoremap("r", "<Up>")
vnoremap("n", "<Down>")
vnoremap("s", "<Right>")
vnoremap("gn", "gj", { desc = "Down by screen line" })
vnoremap("gr", "gk", { desc = "Up by screen line" })

-- Move half page up / down
nnoremap("(", "<C-D>")
nnoremap(")", "<C-U>")
vnoremap("(", "<C-D>")
vnoremap(")", "<C-U>")

-- Move line up down
nnoremap("<S-n>", "<C-e>")
nnoremap("<S-r>", "<C-y>")
vnoremap("<S-n>", "<C-e>")
vnoremap("<S-r>", "<C-y>")

-- Insert newline
-- nnoremap("<CR>", "o<Esc>")
-- inoremap("<C-O>", "<Esc>o")

-- Split switching
nnoremap("<C-p>", "<C-W>w")
nnoremap("<C-n>", "<C-W>j")
nnoremap("<C-r>", "<C-W>k")
nnoremap("<C-b>", "<C-W>h")
nnoremap("<C-s>", "<C-W>l")

-- Split moving
nnoremap("<C-W>B", "<C-W>H", { desc = "Move window to the far left" })
nnoremap("<C-W>N", "<C-W>J", { desc = "Move window to the bottom" })
nnoremap("<C-W>R", "<C-W>K", { desc = "Move window to the top" })
nnoremap("<C-W>S", "<C-W>L", { desc = "Move window to the far right" })

-- Split resizing
nnoremap("!", ":vertical resize -5<CR>")
nnoremap("=", ":vertical resize +5<CR>")
nnoremap("<", ":resize +5<CR>")
nnoremap(">", ":resize -5<CR>")

-- Even out splits
nnoremap("<C-y>w", "<C-W>=", { desc = "All windows equal size" })
nnoremap("<C-y>m", "<C-W>_", { desc = "Maximum height" })
nnoremap("<C-y>t", "<C-W>T", { desc = "Move window to a new tab" })
nnoremap("<C-y>l", toggle_zoom, { silent = true, desc = "Zoom window (toggle)" })

-- Split Creating
nnoremap("<C-i>", ":vsplit<CR>")
nnoremap("<C-t>", ":split<CR>")

-- Split killing
-- command! Bd bp\|bd \#
vim.api.nvim_create_user_command("Bd", "bp|bd #", { bang = true })
nnoremap("<C-q>", ":BD<CR>")
-- nnoremap("<C-w>", ":bd<CR>")

-- Map Y to y$, to behave like D and C
nnoremap("Y", "y$")

-- Jump back in time
nnoremap("<Leader>.", "<C-t>", { desc = "Back in the tag stack" })

-- =============================================================================
-- Tab navigation
-- =============================================================================
nnoremap("<C-u>", ":echo 'nothing happened ...'<CR>")
nnoremap("<C-u>b", ":tabprevious<CR>", { desc = "Previous tab" })
nnoremap("<C-u>s", ":tabnext<CR>", { desc = "Next tab" })
nnoremap("<C-u>n", ":tabedit<CR>", { desc = "New tab" })
nnoremap("<C-u>c", ":tabclose<CR>", { desc = "Close tab" })
nnoremap("<C-u>1", "1gt", { desc = "Tab 1" })
nnoremap("<C-u>2", "2gt", { desc = "Tab 2" })
nnoremap("<C-u>3", "3gt", { desc = "Tab 3" })
nnoremap("<C-u>4", "4gt", { desc = "Tab 4" })
nnoremap("<C-u>5", "5gt", { desc = "Tab 5" })
nnoremap("<C-u>6", "6gt", { desc = "Tab 6" })

-- Tab switching.
nnoremap("<Leader>1", "1gt", { desc = "Tab 1" })
nnoremap("<Leader>2", "2gt", { desc = "Tab 2" })
nnoremap("<Leader>3", "3gt", { desc = "Tab 3" })
nnoremap("<Leader>4", "4gt", { desc = "Tab 4" })
nnoremap("<Leader>5", "5gt", { desc = "Tab 5" })
nnoremap("<Leader>6", "6gt", { desc = "Tab 6" })
nnoremap("<Leader>7", "7gt", { desc = "Tab 7" })
nnoremap("<Leader>8", "8gt", { desc = "Tab 8" })
nnoremap("<Leader>9", "9gt", { desc = "Tab 9" })

vim.cmd("cabbrev tabv tab sview +setlocal nomodifiable")

-- Profiling
nnoremap("<leader>sP", ":Inspect<CR>", { desc = "Highlight groups under the cursor" })

-- Folding
nnoremap("z(", "zj", { desc = "Next fold" })
nnoremap("z)", "zk", { desc = "Previous fold" })

-- matchit comes with nvim and loads after this file. Normal mode has
-- which-key's labels for the built-in keys.
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    local labels = { { "x", "a%", "Around matching group" } }
    for _, mode in ipairs({ "x", "o" }) do
      vim.list_extend(labels, {
        { mode, "g%", "Previous match" },
        { mode, "[%", "Previous unmatched group" },
        { mode, "]%", "Next unmatched group" },
      })
    end
    label_maps(labels)
  end,
})
