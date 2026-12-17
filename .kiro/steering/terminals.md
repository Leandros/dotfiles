---
inclusion: fileMatch
fileMatchPattern: ["tmux/**", ".tmux/**", ".wezterm.lua", ".config/alacritty/**", "alacritty/**", ".config/ghostty/**", "ghostty/**", ".config/rio/**", ".config/systemd/user/alacritty-theme.service", "bin/alacritty-theme", "bin/term", "bin/theme", "sshd-conf/**", "patches/alacritty-*", "test/tmux-*/**", "test/wezterm/**", "test/alacritty/**", "test/alacritty-patch/**", "test/ghostty/**", "test/rio/**", "test/term/**", "test/theme/**", "test/ssh-theme/**"]
paths: ["tmux/**", ".tmux/**", ".wezterm.lua", ".config/alacritty/**", "alacritty/**", ".config/ghostty/**", "ghostty/**", ".config/rio/**", ".config/systemd/user/alacritty-theme.service", "bin/alacritty-theme", "bin/term", "bin/theme", "sshd-conf/**", "patches/alacritty-*", "test/tmux-*/**", "test/wezterm/**", "test/alacritty/**", "test/alacritty-patch/**", "test/ghostty/**", "test/rio/**", "test/term/**", "test/theme/**", "test/ssh-theme/**"]
---

# Terminals: tmux, wezterm, Alacritty, ghostty, Rio, theme

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

- tmux: one config per tmux version; a version bump needs a new
  `tmux/tmux_linux_<ver>/` directory. `prefix T` runs
  `.tmux/custom/toggle-dark-mode`. tpm is pinned (`TPM_REF`); the `@plugin`
  lines are not. `setup_tmux_plugins` runs tpm's `install_plugins` in a
  private server (`env -u TMUX`, own `TMUX_TMPDIR`): tpm reads its plugin
  path from the server, and in a server without tpm loaded it aborted
  ("Tmux Plugin Manager not configured"). Then it runs `source-file
  ~/.tmux.conf` in a running server of the same version, which loads new
  plugins. A failed
  install warns with tpm's output. Test: `test/tmux-plugins/test.sh`
  (fake HOME, private tmux sockets; never the caller's server).
- tmux on macOS (2026-12-13): copies go to `pbcopy` (`copy-command`, with
  `copy-pipe` bindings; `@fastcopy-action` runs it after `load-buffer`, in
  sequence: its window's end kills background jobs). OSC 52 alone failed:
  Homebrew's tmux 3.4, ahead of `/usr/local/bin` in PATH, sends none. The
  status bar has only the window list, `absolute-centre`. Test:
  `test/tmux-macos/test.sh [tmux]` (stub pbcopy, private servers; the
  config of `TMUX_VERSION_MACOS`, and the tmux must be that version).
- tmux 3.8a (2026-12-14, both `TMUX_VERSION_*`). macOS: built with
  `--enable-jemalloc` (brew jemalloc; 3.7c+ uses it there against a calloc
  bug, tmux issue 5385); `warn_brew_tmux` warns while a Homebrew tmux
  exists: it comes first in PATH and would read the 3.8a config. 3.8's
  built-in themes (`theme detect`) draw RGB colours (messages
  darkgoldenrod, inactive borders gray70, popups/menus/tree on gray15,
  tmux-flash's backdrop too); both configs set `theme terminal` (ANSI, so
  Solarized) and the pre-3.8 defaults of the grey styles and
  `fill-character`. 3.8 also binds `prefix g` (move table, hidden by
  tmux-flash; both configs bind it to `prefix y` (`prefix F` until
  2026-12-17), tests move a floating pane with `y 4` / `y 1`), `prefix T`
  (hidden by the theme toggle), `prefix Tab`/`BTab`
  (switch-mode), `*` (floating pane), `@`. `prefix m` is tmux's
  `select-pane -m`, which toggles the mark; `prefix M` (tmux: clear the
  mark) swaps the marked pane with the active one (`swap-pane`, which
  takes the marked pane without `-s`; a message without one); both
  configs, checked in both tests. macOS only:
  `terminal-features ',xterm-256color:margins@'`. 3.8 uses DECSLRM
  margins on WezTerm (XTVERSION) to scroll and clear panes that are not
  full width; WezTerm 20240203 (the Mac's stable) clamps the left margin
  to the row count (wezterm#5750, commit 03407ca, 2024-07-30), so a clear
  in a right pane wiped the border and the left pane from that column on
  (seen in a 334x102 window; reproduced through `wezterm cli spawn` +
  `get-text`). The Linux nightly has the fix and keeps margins. Applies
  to clients that attach after the config loads. The macOS config also
  got `bind q display-panes -d 0` (Linux had it since 2025-06). Linux: builds with bootstrap's
  deps on every distro (AL2: gcc 7.3, its libevent 2.1.12, ncurses 6.0);
  the Ms override still sends `ESC]52;c;`. display-panes is a mode now
  (`panes-mode`); `prefix q` (`-d 0`) still waits for the number: no timer
  for a zero delay (window-panes.c); the tests check it is up after 3 s
  with `display-panes-time` 100. Any other key ends it, and so does a focus
  event (`focus-events on`: switching WezTerm tabs or apps), also in 3.5a
  (the overlay closed on every key it did not take). vi copy
  of a whole line no longer ends with a newline (3.5a copied one). The
  client protocol is the same as 3.5a's (8): the new tmux reaches a server
  started before the upgrade, which rejects the 3.8 options, so
  `reload_tmux_conf` skips the reload when `#{version}` differs and warns
  to restart the server. Test: `test/tmux-linux/test.sh [tmux]` (private
  servers; OSC 52 from the client's output via `pipe-pane`, `prefix q`,
  colours).
- tmux 3.8 Escape delay (2026-12-17): while any query to the terminal is
  open (`tty-keys.c`: OSC 10/11 colours, window size, OSC 52 clipboard
  read, forwarded pane requests), tmux 3.8 raises `escape-time` to 500 ms
  (tmux #5388: a split OSC 52 reply was typed into the pane). A clipboard
  read (`refresh-client -l`) stays open 5 s (`TTY_QUERY_TIMEOUT`) when the
  terminal never answers (WezTerm; Alacritty by default): Escape + key
  within 500 ms reached panes as Alt+key, Escape alone 500 ms late. 3.5a
  kept 1 ms. nvim's tmux clipboard provider sent one per paste and yank;
  the config avoids it (see `nvim.md`). Checked with a fake terminal on a
  pty answering like WezTerm: after `refresh-client -l`, Escape and p
  150 ms apart reached the pane as `\x1bp` (3.5a: two reads).
- tmux 3.8 and nvim scrolling (2026-12-17): with nvim's `termsync` (DEC
  2026, default on) tmux 3.8a sent about 2.5 times the bytes per scrolled
  line to the terminal (60 KB vs 24 KB per <C-e> in three 107x65 splits);
  with `notermsync` 3.8a sent as much as 3.5a. The config sets
  `notermsync` inside tmux (before 3.8 tmux did not pass 2026 on). The
  slowness showed when `codesys_cext/src/lib.rs` grew past 2000 lines; it
  may have been there before at a smaller scale. Test:
  `test/nvim-tmux-termsync/test.sh` (generated 2000-line Rust file, two
  splits, client output of a private server: at most 60 % of the bytes
  with `termsync` forced on; skips before tmux 3.8).
- tmux-fastcopy (`prefix f`, replaces find-window): tpm plugin, binary from
  the GitHub release (`TMUX_FASTCOPY_VERSION`, static); the plugin falls back
  to `tmux-fastcopy` on PATH, else builds with Go at every start. Action
  `tmux load-buffer -w -` (clipboard too). Its `--version` prints several
  lines: `| head -n 1` under pipefail failed 21 of 300 times (SIGPIPE); use
  `sed -n 1p`.
- tmux-flash (`prefix g` the active pane, `prefix G` all panes of the
  window): Rust, its own repository
  <https://github.com/Leandros/tmux-flash> (locally
  `~/github/tmux-flash`, with its own steering file; read it before changes
  there). Bootstrap step `tmux-flash` (basic, next to `tmux-fastcopy`, no
  cargo): the release archive `tmux-flash-<target>.tar.gz` of
  `TMUX_FLASH_VERSION` (`RUST_TARGET_LINUX_MUSL`: static, also on AL2;
  `RUST_TARGET_DARWIN`: Apple Silicon only). Also on crates.io and with
  `cargo binstall tmux-flash`. Bindings: `run-shell -b 'tmux-flash
  --multi-pane off|on --pane ... --client ...'` (the popup needs the client;
  the flag overrides the `@flash-multi-pane` option, which is not set;
  `--multi-pane` needs 0.2.0). `@flash-labels` in the tmux
  configs sets the Bone 2 labels of the nvim flash config (the default is
  QWERTY). `toggle-dark-mode` sets `@color-mode dark|light` for its colors.
  verify.sh types `prefix g`, `alpi`, Enter through a second tmux server as
  the client and checks the copy-mode cursor; checks that `prefix g` has
  `--multi-pane off`; then in a window with two panes types `prefix G`,
  `om` and the label it reads from the client screen, and checks that the
  right pane is active in copy mode.
- tmux-jump (Ruby) was its predecessor. Removed from this machine (the AL2
  dev box, the only one that ran it): the private Ruby, the stamp and the
  plugin. bootstrap removes nothing.
- wezterm: Xorg only, rolling nightly (GitHub `.deb` on Debian/Ubuntu, COPR on
  Fedora/EL). It reads the DPI from `~/.Xresources`. On Linux its scheme
  follows `gsettings get ... color-scheme` (set by `theme`), read in the
  config; `wezterm.gui.get_appearance()` only without gsettings: it returned
  Light in every other config evaluation on a dark desktop (nightly
  20261108). wezterm still reloads the config when the portal setting
  changes. Glyphs on Linux: `freetype_load_target = 'Light'`,
  `freetype_load_flags = 'FORCE_AUTOHINT'` (ghostty's hinting; with
  wezterm's default, the font's full hinting below 100 dpi, text on the
  4k monitor at scale 1 looked blurry next to ghostty, 2026-11-17). On
  the 1.5 panel wezterm draws at 2x and sway scales it down (no
  fractional-scale support), ghostty draws at 1.5.
  `test/wezterm/test.sh` loads `.wezterm.lua`
  with a fake `wezterm` module in `nvim -l`.
- wezterm copy mode (`Leader+[`) mirrors tmux's copy-mode keys. `set_keys`
  replaces default entries with the same key and modifiers. While a search
  pattern is edited, wezterm uses the `search_mode` table, not `copy_mode`
  (copy.rs `update_key_table`), and only `AcceptPattern` ends editing: Enter
  = PriorMatch + AcceptPattern, Escape = ClearPattern + AcceptPattern.
  `config.key_tables` must list `search_mode` too. wezterm keeps the last
  pattern per tab (`SAVED_PATTERN`); a new copy mode with one shows the search
  bar and jumps to its first match, so every exit (q, Ctrl+c, Ctrl+g, Y) runs
  `ClearPattern` first (`leave_copy_mode`). The config also runs in LuaJIT
  (tests): no `table.unpack`. Check with
  `wezterm show-keys --lua --key-table copy_mode|search_mode`.
- nvim, tmux and wezterm all use Solarized dark and light. Keep their colors
  the same. nvim has `EnableDarkMode()` and `EnableLightMode()`.
- On Linux all three follow `theme` by reading the desktop, never by `theme`
  writing their configs. tmux: `.tmux.conf` runs `.tmux/custom/follow-system-theme`
  (`gsettings monitor` color-scheme, then `toggle-dark-mode dark|light`; one
  per server via `@theme_watcher`, ends with the server; checked every 60 s).
  nvim: `desktop_color_mode()` (`gsettings get`) sets `background` before the
  colorscheme loads; a `gsettings monitor` job started at VimEnter calls
  `set_color_mode`. Tests: `test/tmux-theme/test.sh`, `test/nvim-theme/test.sh`
  (headless, needs the plugins installed).
- Over ssh: the zsh `ssh` function sends `LC_COLOR_SCHEME` (`theme show`, else
  the received value) with `-o SendEnv`. sshd needs `AcceptEnv` (Fedora/EL
  accept only listed `LC_*` names): bootstrap step `sshd` installs the drop-in.
  mosh runs the ssh binary (not the function) and forwards only standard
  locale variables, so the zsh `mosh` function passes
  `--server="LC_COLOR_SCHEME=<scheme> mosh-server"` (mosh puts the string
  unquoted into the remote command; the login shell mosh-server starts
  inherits it; no AcceptEnv needed, so AL2 too). `_color_scheme` picks the
  value for both and passes only `dark` or `light` (it ends up in a remote
  shell command).
  Without a desktop preference, tmux and nvim use `LC_COLOR_SCHEME`; tmux adds
  it to `update-environment` and a `client-attached` hook runs
  `follow-system-theme apply <session>`. Test: `test/ssh-theme/test.sh`.
- `theme dark|light|toggle|show|restore`: i3 base colors are
  `set_from_resource $<name> i3wm.<name> <dark fallback>`, merged with xrdb,
  then `i3-msg reload`. The choice lives in gsettings
  `org.gnome.desktop.interface color-scheme` (portal, Firefox). GTK 3/4 on
  X11 ignore it: `theme` sets `gtk-application-prefer-dark-theme` in
  `~/.config/gtk-{3.0,4.0}/settings.ini`, read at app start; `.xprofile`
  runs `theme restore` before i3. i3 cannot use variables set in an included
  file, so the theme is not an include.

## Package quirks

- ghostty (both desktops, Fedora only: copr `GHOSTTY_COPR`
  `scottames/ghostty`, 1.4.0 in 2026-11, no EL chroot): a second terminal,
  `bin/term` ($mod+Return) starts Alacritty or wezterm. `.config/ghostty/config` is shared with
  macOS (opt+ keys type Bone 2 symbols there) and ends with `config-file =
  ?linux.conf`, resolved next to the link, so only machines where
  bootstrap links `ghostty/linux.conf` get it (kept out of
  `.config/ghostty` for a macOS link of the whole directory). linux.conf
  does `keybind = clear` and binds wezterm's Linux keys (Alt = physical
  Ctrl): tabs, clipboard, palette, the `alt+e>` leader (no timeout in
  ghostty), resize in pixels (100). Copy mode is partial: key table `copy`
  (`activate_key_table`, `catch_all=ignore`), `adjust_selection` needs a
  selection, search with `/ ? -`; no QuickSelect, no launcher, no
  runtime theme toggle (`theme = dark:...,light:...` follows the
  desktop). Themes match `.wezterm.lua` (dark brights = normal colors, except
  bright black: base01, since 2026-11-26; base02 on the background was
  1.2:1 and zsh fast-syntax-highlighting draws comments bold black).
  `mouse-scroll-multiplier precision:1.67` for sway's touchpad
  scroll_factor 0.3 (precision: pixel deltas only).
  `ghostty --version` prints several lines: report reads the stamp.
  Test: `test/ghostty/test.sh` (copr in fedora:45, `+validate-config`,
  `+list-keybinds`, which shows opt as alt; themes against the Lua).
- Alacritty (`install_alacritty`, `ALACRITTY_VERSION`, both desktops, all
  their distros): `cargo install --locked` (Debian 12 packages 0.11, before
  the TOML config; Ubuntu 22.04 none), deps from its INSTALL.md; desktop
  entry and icon from the crate in cargo's registry. TERM is
  `xterm-256color` (the shared config), so no terminfo. Being evaluated
  against wezterm's sway bug (#6463, see `sway.md`): the default of `bin/term`
  ($mod+Return) since 2026-11-19. Layout as ghostty: `.config/alacritty/alacritty.toml` is
  the user's old config, shared with macOS (colors moved to `themes/`);
  it imports `themes/solarized-dark.toml`, the link
  `~/.local/state/alacritty/theme.toml`, then `linux.toml` (linked from
  `alacritty/linux.toml`, so a macOS link of the directory lacks it).
  Alacritty loads imports first and the importing file last (so no theme
  colors in it), appends arrays (bindings, hints) and skips missing
  imports. `bin/alacritty-theme watch` (`gsettings monitor`; user unit
  `alacritty-theme.service`, WantedBy `graphical-session.target`, which
  both session targets bind) points the link at the desktop's theme with a
  rename (Alacritty watches the imports' directories and reloads; a
  removed link would show a config error). Bootstrap makes the first link,
  so it is watched from the first start. linux.toml: wezterm's Linux keys
  (Alt = physical Ctrl), Alacritty defaults wezterm did not have given
  back (`ReceiveChar`: Ctrl+Shift+C/V/F/B/Space, Ctrl+0/=/+/-), vi mode
  (Alt+Shift+Space) with wezterm's copy-mode keys: Alacritty binds vi
  motions (`Left`, `Up`, ...), and a user binding removes the defaults
  with the same key, mods and mode; several bindings on one key run in
  order. The shared Ctrl+C `chars` binding replaces Alacritty's vi-mode
  Ctrl+c exit. Bone 2's Mod3 layer (Level3) is no modifier to Alacritty:
  its symbols (`$ ^ % { } * # ? ( )`) arrive without Shift, and the vi
  defaults for them require Shift (us, de), so linux.toml binds each
  vi-mode symbol key with and without Shift. Hints: URL (Alt+Shift+o, click) and copy (Alt+Shift+t,
  QuickSelect). `decorations = "Full"` (2026-11-24): "None" asked sway
  for client-side decorations, so a floating Alacritty (the scratchpad)
  had no border (`border csd`); tiled ones get sway's anyway.
  `[scrolling] multiplier = 8` in linux.toml (sway's scroll_factor:
  touchpad 0.3, mice 0.5; one multiplier for both, an integer, default 3;
  25 at touchpad 0.1). wezterm: `mouse_scroll_factor 0.33` (nightlies
  from 2026-12-09; wheel and touchpad; `set_if_supported` in
  `.wezterm.lua` skips it on older builds). Alacritty
  0.17 ignores the multiplier in mouse mode (Claude Code, nvim, less read
  the wheel), so a touchpad swipe there gave a report or two:
  `patches/alacritty-touchpad-scroll.patch` (`ALACRITTY_PATCH`, stamp
  `<version>+touchpad-scroll`; built from the `.crate` with `cargo install
  --path`) keeps it for pixel (touchpad) deltas, a wheel notch stays one
  report. Test: `test/alacritty-patch/test.sh` (crate download, patch,
  `cargo test -- input::`; the font and xcb headers). Check the patch on
  every version bump. No tabs, splits, leader, launcher, palette, theme toggle,
  ligatures or font features. Font size in points, as wezterm. Test:
  `test/alacritty/test.sh` (tomllib; follower with a stub gsettings;
  Fedora 45's alacritty under Xvfb: no `[WARN`/`[ERROR` in `-vv` output,
  `alacritty msg get-config`, reload on a theme flip). winit dlopens
  libXcursor/libXi/libXrandr: a bare container needs them.
- Rio (`.config/rio`, both desktops, config only; the user installs Rio,
  bootstrap did from 2026-11-18 until the user removed it the same day).
  No distro package; upstream ships one rpm/deb per backend, both named
  `rioterm` with the same `/usr/bin/rio`, and the Wayland build fails
  under X ("neither WAYLAND_DISPLAY nor WAYLAND_SOCKET is set; note:
  enable the `winit/x11` feature"). Only the rpms ship terminfo.
  `fonts.size` is in logical pixels
  (18.67 = wezterm's 14 pt at 96 dpi; checked by the test);
  `.wezterm.lua`'s Linux keys (Alt = physical Ctrl). Rio 0.5.32 has no key
  sequences, so the Alt+e leader keys are Alt+Shift+key (split right
  `i`, down `u` because Alt+Shift+t opens a tab, previous/next split
  `b`/`s`, close `d`, dividers Alt+Shift+arrows); no way to drop all
  default keys, no split zoom, no move by direction, no QuickSelect,
  vi-mode keys fixed (hjkl; Rio's vi mode, Alt+Shift+Space, is the copy
  mode). `theme = "solarized-dark"` as fallback: without a desktop
  appearance Rio ignores `[adaptive-theme]` and used its black default.
  Config errors show only in Rio's window (nothing on stderr or in its
  log file); checked once in a fedora:45 container with headless sway and
  grim (the only warning: PragmataPro missing). Test: `test/rio/test.sh`
  (tomllib; actions, key names, modifiers and modes from Rio's source,
  `frontends/rioterm/src/bindings/mod.rs`; themes against the Lua).
