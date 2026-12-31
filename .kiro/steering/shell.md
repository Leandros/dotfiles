---
inclusion: fileMatch
fileMatchPattern: [".zshrc", ".lesskey", "bin/fzf-cache", "bin/pbcopy", "bin/pbpaste", "test/fzf-cache/**", "test/zsh-clipboard/**", "test/lesskey/**", "test/zsh-flash/**", "test/zsh-paste/**", "test/zsh-dbus/**", "AppData/Roaming/lazygit/**", "test/lazygit-clipboard/**", "test/lazygit-autofetch/**", "test/zsh-aws-completion/**"]
paths: [".zshrc", ".lesskey", "bin/fzf-cache", "bin/pbcopy", "bin/pbpaste", "test/fzf-cache/**", "test/zsh-clipboard/**", "test/lesskey/**", "test/zsh-flash/**", "test/zsh-paste/**", "test/zsh-dbus/**", "AppData/Roaming/lazygit/**", "test/lazygit-clipboard/**", "test/lazygit-autofetch/**", "test/zsh-aws-completion/**"]
---

# Shell

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

- fzf CTRL-T: `.zshrc` sets `FZF_CTRL_T_COMMAND` to `fzf-cache show` and binds
  `load:unbind(load)+reload-sync(fzf-cache update ...)`. `fzf-cache` refreshes
  in its own process group (fzf kills the reload group), locks per directory
  and command, and prunes caches older than `MAX_AGE_DAYS`. `Ctrl-O` in
  CTRL-T (2026-12-17) toggles the files git ignores: a `transform` bind
  checks `$FZF_PROMPT` and reloads `$FZF_DEFAULT_COMMAND --no-ignore-vcs`
  (streamed, no cache; `.ignore`/`.fdignore` still apply) with prompt
  `+ignored> `, or `$FZF_CTRL_T_COMMAND` (the cache, fresh from the load
  bind) with `> `. The transform runs in `$SHELL -c`: no line may start with
  `&&`/`||`. Test: `test/fzf-cache/test.sh` (`test_toggle_ignored`: fzf in
  zpty with `.zshrc`'s exports, a repo with an ignored file).
- Clipboard in zsh (vi mode `y`/`Y`/`p`, fzf's CTRL-Y): `bin/pbcopy` and
  `bin/pbpaste` (`--primary`), scripts, not zsh functions or aliases: fzf
  runs CTRL-Y with `$SHELL -c`, which reads no .zshrc. They decide at each
  call, `WAYLAND_DISPLAY` (wl-copy/wl-paste) before `DISPLAY` (xclip),
  else tmux's buffer; `.zshrc` keeps `_clip_paste` (p). Under sway `DISPLAY` is
  xwayland-satellite's, whose X clipboard did not hold what Wayland
  programs copied: xclip printed nothing and succeeded, so `p` pasted
  nothing. In tmux pbcopy writes tmux's buffer (`load-buffer -w`: tmux
  passes it on); over ssh outside tmux (`SSH_TTY`, 2026-12-21) it sends
  OSC 52 to `/dev/tty`, so the terminal at the other end gets it (before:
  `tmux load-buffer` without a server failed); else tmux's buffer
  (console). An empty clipboard falls back to the primary selection, then
  zsh's CUTBUFFER. Test: `test/zsh-clipboard/test.sh` (stubs; the OSC 52
  case in a pty from `script`).
- lazygit copy (2026-12-21): its clipboard library (atotto) needs xclip,
  xsel or wl-copy and failed over ssh ("No clipboard utilities
  available"). The config (`AppData/Roaming/lazygit/config.yml`, linked
  on Linux and macOS with devtools) sets `os.copyToClipboardCmd: printf
  '%s' {{text}} | pbcopy`: macOS's pbcopy, or `bin/pbcopy`. lazygit
  replaces `{{text}}` with the text in double quotes, `\ " $` and
  backtick escaped, and runs it with `bash -c`. Test:
  `test/lazygit-clipboard/test.sh` (lazygit in a private tmux server's
  pane, commit message with quotes, `$`, backtick and a body; with and
  without TMUX in the pane). `~/.zshrc`
  is a rendered copy: changes need bootstrap (`write_zshrc`).
- lazygit `git.autoFetch: false` (2026-12-31): the background fetch (at
  start, then every 60 s) asked 1Password's ssh agent (`IdentityAgent` for
  `Host *`) for a key each round, and the prompt named the "Proxmox Root"
  key: approval prompts out of nowhere (Dec 27, 29, 31). Fetch by
  hand (`f`). Test: `test/lazygit-autofetch/test.sh` (lazygit in a private
  tmux server's pane, ssh remote, `GIT_SSH_COMMAND` records a call; none
  within 5 s).
- less keys: `.lesskey` (source format; Bone 2: `b`/`s` scroll left/right,
  `n`/`r` a line, `(`/`)` a page, `?`/`-` next/previous match), linked on
  every machine (`install_lesskey`). less 582+ reads `~/.lesskey`
  (`$XDG_CONFIG_HOME/lesskey` or `~/.config/lesskey` first) and ignores
  `~/.less`; older less (AL2: 458) reads only the binary `~/.less`, so
  `install_lesskey` runs `lesskey` there (`LESSKEY_SOURCE_MIN_VERSION`).
  Fedora's less has no `lesskey` program. `less` is in every distro's
  package list (minimal images lack it). Test: `test/lesskey/test.sh` (less
  in a pseudo terminal in fedora:45, debian:12, amazonlinux:2).
- `.zshrc` loads the oh-my-zsh `direnv` plugin only when `direnv` is on
  PATH (`${commands[direnv]:+direnv}` in `plugins`): without the devtools
  category the plugin printed a warning in every shell. `verify.sh` checks
  `zsh -i` for it.
- aws completion (2026-12-21): bashcompinit's `complete -o default -C
  aws_completer aws`. aws_completer (AWS CLI v2, a PyInstaller binary,
  0.2 s per start) completes commands, options and their values only; for
  a local path (`s3 cp build/...`) it prints nothing, and without `-o
  default` zsh ran it once per `matcher-list` entry (3, oh-my-zsh) and
  completed nothing. A Ctrl-C meanwhile hit one start and printed its
  `KeyboardInterrupt` traceback (`pyi_rth_setuptools`) into the line. It
  makes no API calls (checked: no credential_process run, no connect) and
  completes no `s3://` paths. Test: `test/zsh-aws-completion/test.sh`
  (zpty, stub aws_completer counting calls).
- No session bus (`# >>> no session bus` block, 2026-12-21): on Linux
  without `DBUS_SESSION_BUS_ADDRESS` and `$XDG_RUNTIME_DIR/bus` (ssh to a
  server; AL2's systemd 219 has no user bus) `.zshrc` exports
  `DBUS_SESSION_BUS_ADDRESS=disabled:`. Without it D-Bus clients start a
  bus with `dbus-launch` and leave it running: lazygit runs `gh auth token
  --hostname github.com` twice at each start (its GitHub pull request
  view; seen with strace), and gh's keyring lookup (Secret Service) left
  one `dbus-daemon --fork --print-pid 4 --print-address 6 --session` each.
  The dev desktop had 3,720 (Dec 7 to 21); 125 held the user's inotify
  instances (`fs.inotify.max_user_instances` 128), so rust-analyzer
  (`files.watcher = "server"`) started without a watcher (`notify error:
  Too many open files` in `journalctl -u lspmux`) and never saw files
  changed on disk, e.g. a build script's new `bindings.rs` in the same
  `OUT_DIR` after `:RebuildRustWorkspace`. With `disabled:` gh fails the
  lookup in 0.04 s and starts nothing. A real bus (desktops, systemd user
  bus) and macOS stay unset; bootstrap's `gnome_gsettings` treats
  `disabled:` as no bus (`dbus-run-session`). Test: `test/zsh-dbus/test.sh`
  (the block with fixed input; a real `gh auth token` where gh and
  dbus-launch exist and no bus runs).
- Terminal paste (`_paste_strip_newline`, bound as `bracketed-paste`):
  drops trailing newlines, and since 2026-12-17 replaces an active region
  (`_paste_cut_region`), as zsh's own widget does; it had inserted at the
  cursor inside the selection. Vi visual mode includes the character under
  the cursor (`KEYMAP` is vicmd there); line mode (`REGION_ACTIVE` 2)
  replaces the lines' text and keeps the line breaks around them (zsh's own
  joined the lines). One undo restores the selection. Test:
  `test/zsh-paste/test.sh` (zpty).
- Flash jump (2026-12-16): `t` in vi normal mode, flash.nvim's jump in
  pure zsh (`# >>> flash jump` block of `.zshrc`, widget `flash-jump`;
  replaces zsh's `vi-find-next-char-skip`, as `t` in nvim; `T` stays
  zsh's). Typed characters extend a literal, smartcase pattern; matches
  nearest the cursor get the Bone 2 labels of nvim and tmux-flash, minus
  any character after a match (it continues the pattern). Enter: nearest
  match; Escape: cancel; no match: ends, as flash.nvim. zsh cannot draw
  virtual text, so the labels are edits of BUFFER: a label overlays the
  character after its match (a wide one padded with spaces), and is
  inserted before a line break, a tab or at the end. An `always` block
  restores BUFFER, MARK, REGION_ACTIVE and `region_highlight`, also after
  Ctrl-C, and `zle undo $UNDO_CHANGE_NO` drops the edits from undo
  history. Keys come from `read -k`. Works as a motion (`d t`, viopp falls
  back to vicmd) and in visual mode. Colors: tmux-flash's RGB values,
  light or dark from tmux's `@color-mode`, else `_color_scheme`
  (palette numbers differ between the two terminal themes).
  zsh-autosuggestions wraps the widget (clears POSTDISPLAY during it,
  restores it: BUFFER is unchanged); fast-syntax-highlighting wraps only
  widgets defined before it loads, so not this one. Test:
  `test/zsh-flash/test.sh` (functions with fixed input, then zpty).

## Tests

- `test/fzf-cache/test.sh`, `test/zsh-flash/test.sh`, `test/zsh-paste/test.sh`, `test/zsh-dbus/test.sh`.
