---
inclusion: fileMatch
fileMatchPattern: ["bin/screenshot", "bin/ws-pick", "bin/scratchpad", "bin/dropdown", "bin/sunshine-session", "bin/sunshine-pin", ".config/systemd/user/app-dev.lizardbyte.app.Sunshine.service.d/**", "console/**", "xkb/rules/**", ".config/feh/**", "test/feh/**", "test/screenshot/**", "test/ws-pick/**", "test/scratchpad/**", "test/dropdown/**", "test/sunshine-session/**", "test/sunshine-pin/**", "test/tailscale/**", "test/gnome-keyboard/**", "test/kmscon-conf/**", "test/kmscon-cursor/**"]
paths: ["bin/screenshot", "bin/ws-pick", "bin/scratchpad", "bin/dropdown", "bin/sunshine-session", "bin/sunshine-pin", ".config/systemd/user/app-dev.lizardbyte.app.Sunshine.service.d/**", "console/**", "xkb/rules/**", ".config/feh/**", "test/feh/**", "test/screenshot/**", "test/ws-pick/**", "test/scratchpad/**", "test/dropdown/**", "test/sunshine-session/**", "test/sunshine-pin/**", "test/tailscale/**", "test/gnome-keyboard/**", "test/kmscon-conf/**", "test/kmscon-cursor/**"]
---

# Desktops: shared apps, keys, business, RHEL 10, console

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

## bootstrap.sh

- Zoom (`install_zoom`, step `zoom`, business; 2026-12-03): Zoom's own
  `.deb`/`.rpm` from `https://zoom.us/client/<ZOOM_VERSION>/`, installed
  with apt/dnf (they resolve the dependencies), stamp `zoom`. x86_64 only:
  the aarch64 packages answer 403, so other architectures warn and skip.
  Newest version: the redirect of `https://zoom.us/client/latest/zoom_x86_64.rpm`.
- RHEL 10 (2026-12-04): EL10 + EPEL 10 have no Xorg server (Xwayland
  only), i3, sway, swaybg, swayidle, swaylock, kanshi, fuzzel, grim, slurp,
  lightdm, dunst, feh, rofi, picom or blueman (checked in `almalinux:10`);
  wlroots is 0.18. So there `desktop` is the apps alone (`desktop_apps_only`:
  rhel above `RHEL_XORG_MAX_MAJOR`; menu label "desktop apps (GNOME, no
  X11)"), installed by `setup_desktop_apps` (step `desktop-apps`, after
  `wayland`) into RHEL's own GNOME session, left as shipped (the user's
  choice: the default window manager is the most stable): Firefox, VLC,
  Okular, Remmina, Syncthing (enabled), btop, pavucontrol, cifs-utils,
  samba-client, firewall-config, Alacritty (with its theme follower, which
  reads GNOME's color-scheme); virt-manager with devtools. No window
  manager, bar, xremap, idle, lock, power-mode, sleep, logind or console
  settings, no display scale prompt. The one GNOME change is the keyboard
  (`setup_gnome_keyboard`, 2026-12-04): `xkb` linked to `~/.config/xkb`
  (as on sway), `bone2` appended to `org.gnome.desktop.input-sources
  sources` and `ctrl:swap_lalt_lctl` (`CONSOLE_XKB_OPTIONS`) to
  `xkb-options`, after what the user has; a fresh user has no sources
  (GNOME then uses localed's), so localed's X11 layouts, else `us`, come
  first. mutter 49.4 compiles `bone2` from `~/.config/xkb` (libxkbcommon
  default include paths) and gnome-desktop 3/4 lists it from
  `xkb/rules/evdev.xml` (user registry; checked in `almalinux:10`, not in a
  real GNOME session). Without a session bus (bootstrap over ssh; also
  `DBUS_SESSION_BUS_ADDRESS=disabled:`, which `.zshrc` sets there) gsettings
  runs in `dbus-run-session` (package `dbus-daemon`); the private dconf
  service writes the same `~/.config/dconf/user`, read at the next login.
  `kb` does not handle GNOME: GNOME's switcher (Super+Space) instead. Test:
  `test/gnome-keyboard/test.sh` (stubs). No wezterm (copr: no EL10 chroot),
  ghostty (Fedora only), EasyEffects (not in EPEL 10). `setup_xorg` returns
  quietly there. Alacritty's `linux.toml` assumes the Ctrl/Alt swap, which
  GNOME does not do. `business` moved with it (Zoom's rpm, Tailscale's
  `rhel/10` repository). Test distro `alma10` (`almalinux:10`) in
  `test/bootstrap/run.sh`.
- Tailscale (`install_tailscale`, step `tailscale`, business; 2026-12-03):
  Tailscale's own repository (`TAILSCALE_PKGS_URL`, the stable track, no
  pin): `fedora/tailscale.repo`, `rhel/<major>/tailscale.repo` into
  `/etc/yum.repos.d`, Debian/Ubuntu `<codename>.noarmor.gpg` and
  `<codename>.tailscale-keyring.list` (`DISTRO_CODENAME` from os-release);
  `install_repo_file` (cmp, `install`, restorecon) and a package install
  only when a repository file changed or `tailscale` is missing. Enables
  (and with systemd starts) `tailscaled`; no `tailscale up` (login is the
  user's), no firewall change. zsh completion: `tailscale completion zsh`
  into `/usr/local/share/zsh-completions/_tailscale` (on `.zshrc`'s fpath;
  replaced when the output changes, so updates bring new subcommands). Not on Amazon Linux (the user's choice; the
  category is not offered there either). The corporate network
  DNS-sinkholes `pkgs.tailscale.com` (cert
  `chalupa-dns-sinkhole.corp.amazon.com`), so on the dev desktop, and in
  its containers, a business run fails at this step. Test:
  `test/tailscale/test.sh` (stubs).

## Package quirks

- Fedora: blueman needs `gobject-introspection` (xlib typelib); arandr needs
  `gtk3`. `/usr/local/sbin` is a link to `/usr/local/bin`.
- Sunshine (Moonlight remote-desktop host): Fedora, both desktops, from the
  `lizardbyte/stable` copr (`SUNSHINE_COPR`, package `Sunshine`; chroots
  fedora-43..45). Not started or enabled, no firewall ports opened; its
  launcher starts the user unit `app-dev.lizardbyte.app.Sunshine.service`.
  `install_sunshine` links `bin/sunshine-session` and the drop-in
  `.config/systemd/user/app-dev.lizardbyte.app.Sunshine.service.d/session.conf`
  (ExecStart = the wrapper). The wrapper passes settings on the command
  line (they override `sunshine.conf`, so keep them out of it): with
  `SWAYSOCK` set `capture=wlr encoder=vaapi adapter_name=<render node of
  the boot_vga GPU>`, under X nothing (X11 capture, Sunshine's encoder
  choice; checked in a fedora:45 Xvfb container). Why (2026-11, Sunshine
  2026.914, P14s Gen 6): with the NVIDIA driver loaded Sunshine picks
  nvenc, whose EGL cannot import sway's Intel dmabufs (`Couldn't import
  RGB Image: 00003004`, no video); with xdg-desktop-portal-wlr running it
  tries the ScreenCast portal first, which waits on a `slurp` output
  picker; `capture = wlr` fails in an X session. The unit gets the
  session from the user manager: sway-autostart imports `SWAYSOCK` and
  unsets it when sway ends; Fedora's xinitrc.d `50-systemd-user.sh`
  imports `DISPLAY`. Restart Sunshine after switching sessions. Test:
  `test/sunshine-session/test.sh`. `bin/sunshine-pin PIN [NAME]` pairs a client
  from a terminal: POST `{"pin","name"}` to `https://localhost:47990/api/pin`
  (the web UI's PIN page; endpoint read from its JS), web UI user
  `SUNSHINE_USER` (default `$USER`); curl asks for the password, the JSON
  goes on stdin. Test: `test/sunshine-pin/test.sh`. Moonlight frame drops, constant `IDX_REQUEST_IDR_FRAME` and a
  black screen above some bitrate were the network (the client's
  Thunderbolt Ethernet dongle or its cable/port: iperf3 `-R -u -b 50M/200
  -l 1392` lost 66 %), not sway: test the path with iperf3 first.
- ssh (`enable_sshd_home`, both desktops, only with `firewall-cmd`):
  installs openssh-server if missing, enables (and starts, with systemd)
  `sshd`, allows the `ssh` service in firewalld's `home` zone (permanent
  and runtime; `firewall-offline-cmd` where firewalld is not running, as in
  containers). Fedora's default zones already allow ssh in `home` and
  `public`; bootstrap removes nothing. `firewall-offline-cmd
  --remove-service` is a lokkit option for the default zone: with
  `--zone` use `--remove-service-from-zone`.
- Syncthing (desktop): distro package (Fedora 2.x; Debian 12 1.19, Ubuntu
  22.04 1.18; not in EPEL 9, so not on EL9). `enable_syncthing` enables
  the package's user unit `syncthing.service` (`systemctl --user enable`
  works without a running user manager) and starts it only where the
  user manager answers. One instance per user, outside the X sessions.
  Devices and folders are set up by hand in its web UI (127.0.0.1:8384).
- EasyEffects (both desktops; distro package, not in EPEL 9 or Ubuntu
  22.04, which has only PulseEffects). On a
  ThinkPad (`ThinkPad` in DMI `product_version`) `install_easyeffects_preset`
  writes `thinkpad-unsuck.json` (`EASYEFFECTS_THINKPAD_REF`, made for the
  P14s Gen 2 AMD) once per ref: EasyEffects 7 reads
  `~/.config/easyeffects/output`, 8 `~/.local/share/easyeffects/output` (8
  moves the old directory there). Not loaded or autostarted by bootstrap.
- Desktop apps (desktop category, `install_xorg_packages`): feh, vlc,
  okular, Firefox, remmina. Debian has only `firefox-esr`; Ubuntu 22.04's
  `firefox` package installs the snap (fails without snapd), so no Firefox
  there (the user's choice); EL9 has no feh (vlc and okular from EPEL).
- nmrs-gui: built with `cargo install` (needs Rust 1.95+); desktop file in
  `/usr/local/share/applications/nmrs.desktop`.
- kmscon.conf (`kmscon_conf`): `font-size`, `palette=solarized` (libtsm
  built-in; also `solarized-black`, `solarized-white`), and
  `font-name=PragmataPro Mono` only where `fc-list` finds it (commercial font;
  Mono: the console does no shaping). kmscon reads it at console start and
  does not follow `theme`. `no-mouse` (the user's choice; booleans take a
  `no-` prefix in the file, `mouse=off` is no option). Test:
  `test/kmscon-conf/test.sh`.
- kmscon cursor (10.1.1, upstream main in 2026-11): a beam (DECSCUSR 5/6)
  replaces the character under it (`src/render/text.c`, `cursor.cell.ch =
  FONT_VBAR`); an underline keeps it. On `TERM=kmscon` (kmscon's default)
  the insert cursor is an underline: `.zshrc` (`_cursor_ins`), nvim
  (`guicursor` ver25 -> hor20), and tmux's `terminal-overrides` for
  `kmscon` clients (`Ss` maps 5/6 to 3/4; zsh and nvim inside tmux see
  tmux's TERM). Test: `test/kmscon-cursor/test.sh`.
- kmscon Ctrl/Alt swap: `ctrl:swap_lalt_lctl` in localed's X11 options
  (`CONSOLE_XKB_OPTIONS` in bootstrap's `kmscon_swap_ctrl_alt`, which keeps
  localed's layout, model and variant, and in `bin/kb`'s localectl call).
  kmscon takes the whole keymap from localed (at start and on every
  change) and none of it once kmscon.conf sets any `xkb-*` option, so the
  option cannot go into kmscon.conf without losing `kb --console`. The
  same options are the X server's defaults (`00-keyboard.conf`): the
  login screen swaps too, and every X-side `setxkbmap` (`.xprofile`,
  `kb`) passes `-option ""` first (setxkbmap adds to the server's
  options), else xremap swaps a second time. sway sets its own
  `xkb_options`. Tests: `test/kmscon-conf/test.sh`, `test/kb/test.sh`,
  `test/xprofile/test.sh`.

- feh (`.config/feh`; installed on both desktops, not on EL9): `themes` holds
  the theme `feh`, which feh loads on every start: `--scale-down --auto-zoom`
  (images fit the window); `buttons`: Ctrl+wheel zooms (the wheel alone still
  changes the image). Test: `test/feh/test.sh` (Xorg dummy driver, zoom from
  the `%z` title).

## i3 and sway

- Shared i3 and sway keys (same lines in both configs): `$mod+Escape`
  `pwr lock`; `Print` / `Shift+Print` `bin/screenshot [--area]` (sway:
  grim, slurp, wl-copy; X: maim, xclip; `~/Pictures/Screenshots`, then
  notify-send; a cancelled selection saves nothing; test
  `test/screenshot/test.sh`); `$mod+Print` / `$mod+Shift+Print`
  `screenshot --video [--area]` (2026-11-26): a toggle. Areas: drag, or
  click a window: in sway slurp gets the visible windows' contents
  (`rect` + `window_rect`, no border or title bar) as boxes on stdin (a
  snapshot: it does not follow a moved window; the ScreenCast portal
  would, but returns a PipeWire stream neither recorder reads); X's slop
  takes the window under a click on its own, the same key stops;
  `--audio` (default output's monitor, AAC; not bound) adds sound. sway:
  wf-recorder (focused output: without `-o` it asks on stdin); X: ffmpeg
  x11grab (slop area, even size for H.264). `h264_vaapi` on the boot GPU's
  render node where a one-frame test encode works (0.1 s; NVIDIA stays
  asleep), else libx264, else libopenh264 (ffmpeg-free). Recorder detached
  with `setsid`, pid and file in `$XDG_RUNTIME_DIR/screenshot-video`;
  stop is SIGTERM (non-interactive bash starts background jobs with
  SIGINT ignored, and shell stubs cannot trap it) and a wait. Never use
  `_` as a loop variable: bash sets it to each command's last argument.
  Packages: wf-recorder, `/usr/bin/ffmpeg` and `/usr/bin/pactl` by path
  (ffmpeg-free and RPM Fusion's ffmpeg conflict), slop; EL9 has no
  ffmpeg; media keys `playerctl`; `$mod+Tab`
  `workspace back_and_forth`; `$mod+comma` / `$mod+period`
  `workspace prev_on_output` / `next_on_output`; `$mod+e` `bin/ws-pick` (a menu of the
  workspaces: fuzzel in sway, dmenu in X; a bare number goes by `number`,
  so 3 reaches "3: web", any other text to exactly that name, quoted; a
  new name creates the workspace; test `test/ws-pick/test.sh`),
  `$mod+Shift+e` `ws-pick --rename` (a number moves the workspace there);
  `$mod+y` `ws-pick --new` (a prompt; goes to exactly the typed name,
  creating it: "3" is a workspace named 3, not "3: web");
  the eww bar's workspace click is `ws-pick --go '${ws.name}'` (a
  workspace without a number has num -1); `$mod+z` fullscreen;
  `$mod+Shift+k` move to the scratchpad; `$mod+k` `bin/scratchpad toggle`
  (2026-12-05, the user's design): one scratchpad window at a time, the
  last shown (state `$XDG_RUNTIME_DIR/scratchpad-<display>`), and the
  mode `scratchpad`: `$mod+b`/`$mod+s` show the previous/next by con id
  and hide the shown one (show first: hiding first focused a tiled
  window), `$mod+k` hides and leaves, `$mod+Return` leaves. No Escape
  binding (the user: the windows need it; unbound keys reach the window).
  In the mode (2026-12-06): `$mod+Shift+j` kill (and leave),
  `$mod+Shift+space` `floating toggle` (2026-12-10: tiles the window, which
  takes it out of the scratchpad; and leave),
  `$mod+Shift+b/n/r/s` move 50 px, `$mod+Ctrl+b/n/r/s` resize 50 px
  (with Shift 10 px; `$mod+Ctrl` moves the workspace in the default mode).
  `scratchpad watch` (started by toggle, one per session by flock, ends
  with the mode) leaves the mode on focus of another window or workspace.
  The dropdown is never one of them (plain `scratchpad show` cycled to
  it); test `test/scratchpad/test.sh`; `bindcode $mod+49`
  (the key left of 1, any layout) and `bindsym $mod+q` (2026-12-06, q for
  Quake: the ErgoDox EZ has no key left of 1; by letter, as its firmware
  makes Bone 2 and sends the letter's US key) `bin/dropdown` (2026-12-04): one
  quake-style Alacritty (`--class dropdown`: sway app_id, X class) for
  all workspaces, in the scratchpad; a `for_window` rule floats it at the
  top (100 ppt x 50 ppt), `window.opacity=0.85` (background only; i3:
  picom composites it); focused, a press hides it, else it comes here
  through the scratchpad (also from another workspace) and is sized to
  this output; test `test/dropdown/test.sh`; `$mod+Ctrl+direction` `move workspace to
  output`. dunst (notifications) starts in `.xprofile` (`stop -x` first)
  and `sway-autostart`; one owner of `org.freedesktop.Notifications` per
  user bus, so with two sessions the newer dunst exits.
