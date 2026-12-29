---
inclusion: fileMatch
fileMatchPattern: [".vim.init.lua", "lazy-lock.json", ".vsnip/**", ".stylua.toml", "patches/tiny-inline-diagnostic-*", "test/nvim-*/**"]
paths: [".vim.init.lua", "lazy-lock.json", ".vsnip/**", ".stylua.toml", "patches/tiny-inline-diagnostic-*", "test/nvim-*/**"]
---

# Neovim (`.vim.init.lua`)

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

- Format with stylua (`.stylua.toml`: width 140, `collapse_simple_statement
  = "Always"`; bootstrap installs it with devtools, `STYLUA_VERSION`, the
  release's static musl build on Linux). The file has old stylua diffs. Check only the changed lines;
  do not reformat the file.
- C-family formatting (`<C-f>`, formatter.nvim, 2026-12-21; filetypes c,
  cpp, cs, objc, objcpp): uncrustify, clang-format where uncrustify is not
  installed or where the nearest project config is `.clang-format` /
  `_clang-format` (`vim.fs.find` upward, `stop = $HOME`: the home links are
  defaults, not a project's). uncrustify always gets `-c` (the project's
  `.uncrustify.cfg`, else `~/.uncrustify.cfg`): its own search starts in
  the cwd, nvim's, and in `~/.dotfiles` it matched the `.uncrustify`
  directory and used its built-in defaults (tabs). clang-format gets the
  buffer's full path: with the basename (before) it looked for
  `.clang-format` from nvim's cwd, and with none found used LLVM (2
  spaces). vim-uncrustify was removed (its `<C-f>` took over from the
  second C buffer; its visual range map never parsed). Test:
  `test/nvim-c-format/test.sh` (stub formatters, fake `HOME`).
- `<leader>K` (2026-12-21; buffer-local in c, cpp, objcpp): cppman's page
  of the symbol under the cursor in a split below (scratch buffer,
  filetype man, `q` closes). The query is clangd's qualified name
  (`textDocument/symbolInfo`: `containerName` + `name`, e.g.
  `std::vector::push_back`, `std::basic_string::size`; inline namespaces
  already stripped); cppman shows the first match, so the bare word gave
  `std::list`'s `push_back`. Without clangd: `<cword>`. Async (request and
  `vim.system`). clangd is enabled where `clangd` is executable: the Mason
  loop enables only Mason's servers, so the clangd config (2025-11) never
  started on Fedora (`clang-tools-extra`). Test: `test/nvim-cppman/test.sh`
  (stub cppman; real clangd if installed).
- Keyboard layout is Bone 2 (some comments wrongly say Colemak): `b r n s` =
  left up down right, `gn`/`gr` = `gj`/`gk`, `(`/`)` = half page, `S-n`/`S-r`
  scroll, `S-b`/`S-s` word back/forward, `w` = `e`. Leader is Space,
  `timeoutlen` 500.
- Plugin buffers that map these keys or `<Space>` need a remap. Pattern:
  `FileType` autocmd, `vim.schedule` (plugins set maps after `filetype`),
  `nvim_buf_call`, read `maparg(..., true).callback`, move it. Examples:
  `gitsigns-blame` (`r` to `<C-r>`), `gitsigns-diff` (`<Space>` to `-`).
- New `<leader>` groups go in the which-key `wk.add` list.
- Theme: solarized.nvim, `init_solarized_scheme()` `on_highlights`, `is_dark`.
  `signcolumn = "number"` and `cursorline`, so sign groups need `Cul` variants.
  Plugin groups (flash.nvim) go in `on_highlights`: a mode change loads the
  colorscheme again and drops groups set once in a plugin config (light mode
  lost the flash backdrop). LeaderF (2026-11-30): its statusline palette
  `autoload/leaderf/colorscheme/<colors_name>.vim`, which also holds the
  selected line's color (`Lf_hl_cursorline`), reads `&background` once when
  sourced, and LeaderF's ColorScheme autocmd (registered at the first
  picker, so after the config's) reapplies it: the selected line kept the
  old mode's color. The config's ColorScheme autocmd sources it again,
  only when loaded (`exists()`: reading an autoload variable through
  `vim.g` sources the script, and at startup, before LeaderF is on the
  runtimepath, Vim remembers the miss for good). Test:
  `test/nvim-theme/test.sh`.
- gitsigns:
  - Pin >= `ef707fb`. It has `75a6649`: before it, one error in the watcher
    handler stopped all refreshes of the buffer until `:e`.
  - `show(revision, opts, callback)`. A file at a revision is `"HEAD:%"`;
    `show("HEAD")` opens the commit.
  - Hunk keys: buffer-local `<leader>s*` in `on_attach`. `<leader>sn` /
    `<leader>sr` jump through staged and unstaged hunks (`nav_hunk(dir,
    { target = "all" })`; the default `unstaged` skipped staged ones).
    Test: `test/nvim-hunk-nav/test.sh`. `<leader>sd` is
    global: `diff(nil, nil, { diff = "none" })`, the changed-files panel with
    index and worktree status columns.
  - Staged signs: `▌`, `#859900` (green) on dark, `#6c71c4` (violet) on light.
    Green on light has 3:1 contrast and is the unstaged add color there. The
    gitsigns default (`fg_factor` 0.5) gave 1.3-1.6:1.
- nvim-tree: `keep_layout` saves the window layout per tab, and a
  `WinClosed` autocmd restores it (q, `:q`, `quit_on_open`).
  `:NvimTreeKeepLayoutToggle` turns it off. Cause: `adaptive_size` and
  nvim-tree's `vsp` + `wincmd H`; `noequalalways` does not help.
- Split proportions (2026-11-30): on a terminal resize (sway fullscreen
  toggle) nvim gives every added or removed row and column to the last
  window, and a shrink past its size takes rows from the others for good
  (measured: top splits 10 -> 8 after a brief 12-line terminal). The
  `config.keep_split_proportions` block saves the layout on `WinResized`
  (a user's split, close or resize) and on `VimResized` scales every split
  from it through `winlayout()` (the last child of each row or column takes
  the remainder; `winfixwidth`/`winfixheight` windows keep their size).
  The `WinResized` right after a `VimResized` does not save, so repeated
  toggles do not drift. Other tabs scale on `TabEnter`. Not `wincmd =`: it
  drops sizes set by hand.
- Files changed outside nvim (2026-11-30): a language server takes an open
  buffer's text, not the disk's, and nvim's own focus check reloads only
  visible buffers (tested with a focus-in sequence through tmux), so
  rust-analyzer missed definitions (a `mod` line added by an agent to a
  file open in a hidden buffer) until the buffer was entered. A
  FocusGained autocmd ("Reload buffers changed outside nvim") runs
  `checktime` for every loaded, unmodified file buffer; no timer (the
  user: idle load, battery). Needs focus events (tmux `focus-events on`).
  FastFold's FileType and BufWritePost hooks (`windo`, `wincmd w`) left
  the autocmd window that nvim reloads a hidden buffer in; nvim then
  skipped the buffer's `on_reload` callbacks, the LSP client sent no
  didClose/didOpen, and the server kept the old text for good. Its plugin
  config replaces both hooks at VimEnter with ones that skip the autocmd
  window (`win_gettype()`). Test: `test/nvim-external-reload/test.sh`;
  checked end to end through lspmux (workspace symbol of the new module).
- rustaceanvim: the user's fork `leandros/rustaceanvim`, branch
  `reuse_client_v9.2.2` (v9.2.2 plus the fork's commits; source in
  `~/github/rustaceanvim`, `upstream` = mrcjkb). One client per Cargo root
  (2026-11-30): upstream adds a new root to any running client as a
  workspace folder, which put `src/service_impl.rs` into the `xtask`
  client (two rust-analyzers flychecking one crate, clippy warnings
  missing) and, before, mixed targets in `~/github/reflowcontroller`
  (`host/`, `cross/`, `shared/` each set `cargo.target` in their own
  `.vscode/settings.json`). Each root's settings come from codesettings,
  whose `root_dir` searches `.vscode` upward from the buffer. Bootstrap
  installs the commit in `lazy-lock.json`.
- Inlay hints at line ends (nvim-lsp-endhints, 2026-12-16): nvim 0.12
  requests the hints of the whole buffer at each edit and each
  `workspace/inlayHint/refresh` (once per window on the buffer), and
  endhints cleared all its marks and set them again for each response:
  every line of every window on the buffer was redrawn, with tree-sitter
  highlighting. `codesys_cext/src/lib.rs` (1985 lines, 1619 hints, 462 KiB;
  `implicitDrops` gives 312 of them, 189 `drop(_measure)`) in two windows:
  about 20 ms per response, 2.1 responses per key; typing felt slow. The
  config wraps endhints' handler: its `nvim_buf_clear_namespace` and
  `nvim_buf_set_extmark` calls for its namespace are caught (`vim.api`
  fields swapped during the call), then only rows whose virt_text differs
  are set (mark ids reused), marks of rows without hints deleted, extra
  marks on a row (a deleted line moves its marks down) deleted. Measured on
  that file: 18.8 ms to 4.4 ms per response; JSON decoding (about 4 ms)
  stays. endhints' toggle would put its own handler back (not mapped).
  Check it on every endhints bump. Test: `test/nvim-endhints-redraw/test.sh`
  (in-process LSP server, redrawn lines counted by a decoration provider).
  That was not enough (the user, same day): rust-analyzer sends
  `workspace/inlayHint/refresh` after each change, so with `lib.rs` in two
  windows four whole-buffer requests went out per key (one for didChange,
  one per window on each refresh buffer), 37 ms of main-loop work per key
  in a replay of the session (recorded hints and layout, fake server);
  indent-blankline and diagnostic pulls changed nothing, inlay hints off
  gave 1.3 ms. The config wraps `client.request` of each client at
  LspAttach (an instance field over the `Client:request` method): nvim's
  own `textDocument/inlayHint` requests (no handler) wait per buffer until
  its changes stop for `INLAY_HINT_DELAY_MS` (300 ms; 150 ms still fired
  between keys typed 180 ms apart), then one goes out with the latest
  params; calls with a handler pass. Replay: 2.0 ms per key at 180 ms
  between keys, 1.1 ms at 80 ms. Hints update 300 ms after typing stops;
  the marks move with the text meanwhile. Test:
  `test/nvim-inlay-hint-delay/test.sh` (five changes 200 ms apart, above
  nvim's 150 ms didChange batching, in a file in two windows: 15 requests
  before, 1 after). Busy main loop (2026-12-17, "handle ... is already
  closing" in the user's nvim): the timer's callback is scheduled, so a
  request can restart the timer and it can fire again before the first
  callback runs; both callbacks closed it, and each sent its own params.
  Now one entry per buffer holds the timer and the latest params; the
  first callback sends and closes, later ones find the entry gone. The
  test's second part blocks the loop (`vim.uv.sleep`) between two
  requests.
- Typst (2026-12-04): tinymist is a Mason `ensure_installed` server (the
  enable loop starts every Mason server); typst-preview.nvim uses the same
  binary (`dependencies_bin`), not its own download. The loop runs before
  Mason's first install finishes: the server starts from the next nvim.
- Snippet placeholders and the clipboard (2026-12-08): vsnip selects
  placeholders in Select mode; typing there deletes the selection into the
  unnamed register, which `clipboard=unnamed,unnamedplus` makes the system
  clipboard. A `ModeChanged` autocmd (group `select_keeps_clipboard`) sets
  `clipboard` to "" while in Select mode and restores it on leaving, so the
  placeholder goes to nvim's own register and `p` still pastes the
  clipboard. Test: `test/nvim-snippet-clipboard/test.sh` (fake `g:clipboard`
  with Lua functions, set with `--cmd` before the config).
- nvim-cmp (2026-12-08): Tab/S-Tab/C-n/C-r keep `SelectBehavior.Insert`
  (the user's choice). cmp writes each selected item through feedkeys and
  drops a write that comes while one is pending
  (`custom_entries_view._insert`, `this.pending`; still so upstream in
  2026-12): after quick Tabs the buffer showed one item and Enter inserted
  another. It also reads the typed text (`prefix`) from the buffer when a
  select comes after the "nothing selected" position: a pending write left
  an item there, and passing the end of the list later wrote that item.
  cmp's write waits for every queued key first (`feedkeys.call('', '',
  cb)` appends to the typeahead), so in a burst of `<C-n>` each one found
  a write pending. Since 2026-12-15 the config replaces `_insert`'s
  metatable `__call` in Insert mode with cmp's own keys (indentkeys off,
  backspaces over offset..cursor, the word, indentkeys back) fed at the
  front of the typeahead (`cmp.utils.feedkeys.call(keys, "int", ...)`,
  release of `cmp.suspend()` after them): each write is done before the
  next key, nothing is pending, the text is current at every select. Typed
  keys keep undo and `.` as with cmp's write (a direct
  `nvim_buf_set_text` lost the item from `.`). The command line and other
  modes keep cmp's write.
  Before (2026-12-08 to 12-15) writes during a pending one were queued and
  retried every 5 ms; the retry sometimes ran between cmp's two schedule
  steps of a release (`core.suspend` sets one boolean: each release ends
  every suspend), so cmp read the write as typed text and filtered the
  menu to that item, with no selection (seen in Rust files with fast
  `<C-n>`). Check it on every nvim-cmp bump. Test:
  `test/nvim-cmp-select/test.sh` (a stub source: two Tabs in one
  typeahead; Tab Tab Enter in one; three `<C-n>` in one with `vim.defer_fn`
  at 0 ms; past the end of the list and back).
- nvim-cmp Tab after `<C-j>` (2026-12-13): `<C-j>` closes the menu and
  stores buffer, changedtick and cursor; a Tab at that position inserts a
  tab instead of calling `cmp.complete()` (a snippet jump or expansion still
  goes first). The insert runs with cmp suspended (`core:suspend`, as
  nvim-cmp's own mappings do): tombi (Cargo.toml) has space as
  trigger character, lua_ls tab and space, so the inserted tab opened the menu again. Test:
  `test/nvim-cmp-dismiss/test.sh`.
- Neogit is installed. Diffview is a Neogit dependency only; upstream has no
  commits since 2024-06-13. Language servers stay on in diffviews
  (2026-12-07): its `view_opened`/`view_enter` hooks ran `LspStop` and
  turned diagnostics off for good (rust-analyzer gone until a restart).
  Now an `LspAttach` autocmd (group `diffview_no_lsp`) detaches clients
  from `diffview://` buffers: other revisions are `nowrite` (no client),
  but the index buffer has buftype "" and got lua_ls. The working-tree
  side is the real buffer and keeps its servers and diagnostics. The merge
  tool keeps `disable_diagnostics`. Test: `test/nvim-diffview-lsp/test.sh`.
- Headless tests: `nvim --headless +"luafile t.lua"` loads the full config.
  After bootstrap, `~/.config/nvim/init.lua` links to the `~/.dotfiles`
  clone, not the working repo; test working-repo edits with
  `nvim -u <repo>/.vim.init.lua`.
  `+` commands run before VimEnter, so which-key maps (`wk.add` with rhs) and
  VeryLazy plugins are missing. For those use
  `--cmd 'autocmd VimEnter * ++once lua vim.defer_fn(function() dofile("t.lua") end, 2000)'`.
  Use throwaway repos in `/tmp`. Wait with `vim.wait`; gitsigns buffer maps
  appear after `b:gitsigns_status_dict`. Call maps through
  `vim.fn.maparg(lhs, "n", false, true).callback()`; `feedkeys` is unreliable
  with async UIs. A plugin prints a deprecation message without a newline;
  pipe output through `sed 's/information/information\n/'`.
- Tests (need the plugins installed): `test/nvim-markdown-float/test.sh`
  (LSP-style markdown float, `buftype nofile`: render-markdown renders it
  but paints no background other than NormalFloat; code blocks, the
  language line, inline code and headings had ColorColumn and Diff*
  backgrounds), `test/nvim-split-resize/test.sh` (private tmux server, resizes its
  window around nvim and checks the split sizes),
  `test/nvim-external-reload/test.sh` (hidden buffers reloaded on focus with
  their callbacks, unsaved ones kept), `test/nvim-endhints-redraw/test.sh`
  (only lines whose inlay hints changed are redrawn),
  `test/nvim-inlay-hint-delay/test.sh` (one inlay hint request when changes
  stop),
  `test/nvim-rust-indent/test.sh` (a line after a comment
  block with parentheses indents 4: rust.vim's indent finds comments by
  regex syntax items, and with only tree-sitter highlighting it counted the
  comment's `(` as code and indented 8).
- Visual `<leader>ca` (2026-12-03): `vim.lsp.buf.code_action()` without a
  range, so nvim takes the live selection (`getpos('v')`, `'.'`). The old
  mapping read the `'<`/`'>` marks, which Visual mode sets only when it
  ends (a `<cmd>` mapping does not), so it sent the previous selection.
  Selecting the `use` lines offers rust-analyzer's "Remove all unused
  imports". Test: `test/nvim-visual-code-action/test.sh` (throwaway crate,
  rust-analyzer).
- `<leader>ca` (Normal, `code_action_live`, 2026-12-03): rust-analyzer
  keeps cargo check (clippy) fixes at the positions of the last check,
  does not move them on edits, and ignores `context.diagnostics`
  (`handle_code_action` reads only `context.only`). So when the buffer has
  unsaved edits and a push-namespace diagnostic moved (`has_moved`), it
  saves and waits for the check without blocking: `LspProgress` with token
  `rust-analyzer/flycheck/<id>`, a `begin` after the save, then its `end`
  (an `end` of a check cancelled by the save comes without our `begin`);
  no `begin` within 5 s (no checkOnSave): the list anyway. Meanwhile
  lualine_x shows `code_action_status()`. A second press while it waits
  opens the list at once; another window or new edits by the end: a
  message instead of the list. The live `context.diagnostics` stay for
  other servers. Never `vim.wait` here (the user: no freeze; the old code
  froze up to 10 s). The old buffer-local `ca` (rustaceanvim's grouped
  menu, `RustLsp codeaction`: wrong case, never worked) took `caw`/`ca(`:
  removed. Test: `test/nvim-code-action-check/test.sh` (rustc's
  `while_true` fix "use `loop`: `loop`" after two lines added above it).
- Docs in the browser: `experimental/externalDocs` (local docs if built,
  else the web page) through `vim.ui.open`, on `<leader>K` (as cppman in C++
  buffers) and `<leader>do`. Not `:RustLsp openDocs` (2026-12-28): rust-analyzer
  answers null for a URL it does not know (no target dir, or before the
  workspace is loaded), the null is `vim.NIL` (truthy), and rustaceanvim
  (fork and upstream) passes `"vim.NIL"` to `uri_to_fname`: "URI must
  contain a scheme". The map takes only string URLs. `tools.open_url` is `vim.ui.open` (2026-12-21): xdg-open
  (macOS open), the desktop's default browser; rustaceanvim's own opener
  tried sensible-browser first ($BROWSER, x-www-browser on Debian/Ubuntu;
  `.zshrc` sets `BROWSER` to Chrome). On sway xdg-open is generic: the
  `x-scheme-handler/https` / `text/html` handler (Firefox), `$BROWSER` only
  as a fallback. Over ssh or mosh (2026-12-21; `SSH_TTY`/`SSH_CONNECTION`,
  or Linux without `DISPLAY`/`WAYLAND_DISPLAY`) no local browser: both maps
  send `experimental/externalDocs` themselves and put the web URL
  (doc.rust-lang.org, docs.rs; not the local `file://` docs, which are on
  the remote host) into `+`, which the OSC 52 or tmux provider carries to
  the local terminal, with a notice. A socket-forwarded opener (opener,
  lemonade) was rejected (the user: a local daemon is too much; mosh
  forwards no sockets). Test: `test/nvim-rust-docs/test.sh` (throwaway
  crate, rust-analyzer; stub openers on PATH, a fake `g:clipboard`; local,
  ssh and no-display cases; `FAKE_DOCS` fakes answers with a null URL and
  fails on any error shown). The config's own `RustOpenDocs` was removed (2026-12-03): with
  `vim.lsp.config` the `commands` table holds client command handlers, not
  user commands, so it was never callable (`CargoReload` has its own user
  command).
- vim-visual-multi leader `,` (2026-12-16): with `\\` (twice Mod3 + c) the
  500 ms `timeoutlen` ran out between keys (which-key does not catch it);
  which-key waits after `,`. `,` is floaterm's prefix: the `vm_leader`
  group's `visual_multi_start` autocmd saves and deletes the global
  Normal-mode `,` maps (not which-key's triggers), `visual_multi_exit` puts
  them back with `mapset`. VM skips a motion map while a map starts with
  its key; with floaterm's maps gone it mapped `,` (repeat find), a full
  map, and which-key made no trigger: `VM_maps["Motion ,"] = ""`. VM's maps
  have no `desc` and are set after its start hooks: a scheduled pass gives
  its `,` maps labels (`VM_LABELS`, else the `<Plug>(VM-...)` name).
  which-key shows a spec's label over the map's own and keeps desc-only
  specs without a map, so floaterm's labels are on its maps (`mapset`),
  not `wk.add` specs. `,C` + letter replaces VM's case prompt (`Case
  Conversion Menu` off): buffer maps calling `b:VM_Selection.Case.convert()`,
  deleted at exit; the `,C` and `,0` groups are global specs, which
  which-key drops while no map is under them. `<CR>` (Toggle Mappings)
  maps VM's keys again without labels (read in VM's code, not tested).
  Test: `test/nvim-visual-multi/test.sh`.
- tmux clipboard provider (2026-12-17): in tmux without `DISPLAY` and
  `WAYLAND_DISPLAY` (ssh; on the desktops nvim uses wl-copy/xclip) the
  config sets `g:clipboard` "tmux" (unless set before, `--cmd`: tests):
  copy `load-buffer -w -`, paste `save-buffer -`, with `refresh-client -l`
  and nvim's `sleep 0.05` only for a ghostty client (`#{client_termtype}`,
  per paste: clients change). nvim's own provider (since neovim #36787)
  queried the terminal's clipboard before each paste (yankstack reads `+`
  on each yank too); WezTerm never answers OSC 52 reads, Alacritty only
  with `osc52 = "CopyPaste"` (default "OnlyCopy"); ghostty's config has
  `clipboard-read = allow`. Unanswered, tmux 3.8 held each Escape for
  500 ms for 5 s (see `terminals.md`). neovim #41503 reports the same.
  `cache_enabled` keeps linewise yanks linewise. Test:
  `test/nvim-tmux-clipboard/test.sh` (fake terminal on a pty as WezTerm or
  ghostty, private server, headless nvim with `TMUX` set).
- OSC 52 provider (2026-12-17): over ssh (`SSH_TTY`) without `TMUX`,
  `DISPLAY` and `WAYLAND_DISPLAY` no tool takes a yank, and nvim's own
  OSC 52 fallback runs only when 'clipboard' is empty (provider/clipboard.vim:
  `g:termfeatures.osc52 && &clipboard ==# ''`), so a yank stayed in nvim. The
  config sets `g:clipboard` "OSC 52" (unless set before): copy `+` with
  `vim.ui.clipboard.osc52`; `*` copies nothing (a yank writes both; each
  sequence made a tmux buffer at the other end); paste returns nvim's
  unnamed register (`:h clipboard-osc52`; WezTerm never answers reads,
  nvim's osc52 paste waits 10 s). Remote nvim inside tmux needs nothing:
  the remote tmux passes it on (tmux 3.8 detects an outer tmux by
  XTVERSION and gives it the clipboard feature); checked with nested
  servers. Test: `test/nvim-ssh-clipboard/test.sh` (nvim in a private tmux
  server's pane with `set-clipboard on`, `SSH_TTY` set: `yy` makes one
  buffer, `p` pastes at once).
- Neoclip (`Space p`, 2026-12-17): its TextYankPost autocmd exists only
  once the plugin is loaded; with only `keys`, it missed every yank before
  the first `Space p`. `event = "TextYankPost"` loads it at the first yank,
  and lazy.nvim fires the event again for it, so that yank counts. Test:
  `test/nvim-neoclip-history/test.sh` (no TMUX/DISPLAY, so the yank stays
  out of the caller's clipboard).
- Escape + key read together (2026-12-17): nvim reads an Escape and the
  next key that arrive in one read (a busy or slow moment, fast typing) as
  Alt+key (`i_ALT`: unmapped in Insert mode, Alt+key leaves the mode and
  runs the Normal-mode map). Since tmux 3.8a it happened mostly in the 5 s
  after a clipboard read (see the tmux clipboard provider note). vim-yankstack mapped `<M-p>`/`<M-P>` in
  Insert and Visual mode too, so "o, Escape, p" inserted a yank at the
  cursor and stayed in Insert mode. `yankstack_map_keys = 0` (in `init`)
  and the config maps them in Normal mode only; there, outside a paste,
  `<M-p>` is yankstack's `p`. Any other Insert-mode `<M-x>` map has the
  same risk. Test: `test/nvim-esc-paste/test.sh` (tmux `send-keys -H 1b
  70`; Escape is never sent right before another key in tests: it merges
  the same way).
- which-key labels (2026-12-16): every map under a prefix has a `desc`;
  without one which-key shows the rhs (`1gt`, `<Plug>Csurround`) or a
  built-in key's preset label (`gn` showed "Search forwards and select"
  for the config's `gj`). A map's own `desc` beats a preset; a `wk.add`
  spec's label beats the map's. Plugins' maps without one get it from
  `label_maps` (`maparg` + one-argument `mapset`, which keeps a `v` map one
  map) in the plugin's `config`; matchit (nvim's own, loads after the
  config) at VimEnter. EnhancedJumps maps `<C-i>`: label that lhs, a
  `<Tab>` one makes a second map. vim-bookmarks' `mc`, `mp`, `mkk`, `mjj`
  exist because `bookmark_no_default_key_mappings` is set in `config`,
  after the plugin was sourced. Test: `test/nvim-which-key-labels/test.sh`
  (`nvim -V1`, so `maparg()` gives the file of Lua maps; presets count only
  for plugin maps; global maps only, buffer-local ones need their buffers).

## Package quirks

- lazy.nvim before v11.17.5 misreads `"lua==5.1"` in rustaceanvim's rockspec
  and then needs luarocks, which Fedora does not ship. `pin_lazy_nvim` checks
  out the lockfile's lazy.nvim before `Lazy! restore`, because nvim rewrites
  the lock at startup. Other plugins move with `Lazy! restore`.
- `setup_nvim_plugins` (2026-12-13): an nvim start that installs a missing
  plugin writes the installed commits of all plugins into `lazy-lock.json`
  (a link into `~/.dotfiles`), and a restore then keeps the old commits. On
  macOS nvim-treesitter stayed on `master` ("attempt to call field
  'install'"). So: reset the lock, pin lazy.nvim, start nvim once (installs),
  reset, restore, start once more (builds the parsers with the new
  nvim-treesitter), reset. Test: `test/nvim-plugins/test.sh` (stub nvim).

## Tests

- Fast nvim-only container run: `BOOTSTRAP_SKIP` with every step except
  `packages home dotfiles nvim link nvim-plugins`, in image
  `dotfiles-bootstrap-<distro>` (built by `run.sh`), with the snapshot at
  `/src` and test files mounted at another path.
