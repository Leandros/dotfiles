# Dotfiles: context for changes

Read before changes to `bootstrap.sh`, its tests, or any tool config. The
`AGENTS.md` rules also apply; this file does not repeat them.

## Workflow

- The user commits. Do not commit. Commit subjects in the log are short,
  lower case, imperative ("install arandr and autorandr").
- Red/green: write or extend a test, see it fail, then change the code.
- Never edit `README.md`: it is the user's. Features, tests and their context
  go into this file.
- Keep `CHEATSHEET.md` in sync with key bindings in the i3, tmux and nvim
  configs.
- `bootstrap.sh` is fetched from GitHub `master`. Changes reach a machine only
  after the user pushes. Tests use the local working tree.
- Bash: `set -euo pipefail`, shellcheck clean. POSIX sh files (`.xprofile`)
  need `-s sh`. Shellcheck command (no local install):
  `docker run --rm -v "$PWD:/mnt:ro" -w /mnt koalaman/shellcheck:stable <files>`
- Agent tool calls in one block run in parallel. Never put dependent calls
  in the same block. That includes several edits of one file, and a read or
  command that needs an edit: edits can overwrite each other, and a read can
  see the old file.

## Known failures that are not regressions

- `FAIL: .zshrc HOME not set to /home/arvid`: the working tree `.zshrc` has a
  local edit that replaced the `##NEWHOME##` placeholder.
- Ubuntu: `console keymap: unknown keysym 'dead_abovedot' (bone2.map)`.

## Repository layout

| Source | Target |
|---|---|
| `.vim.init.lua` | `~/.config/nvim/init.lua` (link) |
| `.vsnip` | `~/.vsnip` (link); public snippets only. Internal ones go in `~/.vsnip-internal` (0700, outside the repo; `:VsnipOpen` writes there) |
| `lazy-lock.json` | `~/.config/nvim/lazy-lock.json` (link) |
| `.config/nvim/` | legacy vim files, not used by nvim |
| `tmux/tmux_linux_<TMUX_VERSION_LINUX>/.tmux.conf`, `tmux/tmux_macOS_<ver>/` | `~/.tmux.conf`; one directory per tmux version |
| `.tmux/custom` | `~/.tmux/custom` |
| `.zshrc` | `~/.zshrc`, rendered copy (`##NEWHOME##`, `##NEWUSER##`) |
| `.Xresources` | `~/.Xresources`, rendered copy (`##XFT_DPI##`) |
| `.wezterm.lua`, `.xinitrc`, `.xprofile`, `.xsession`, `.Xmodmap`, `.config/{i3,i3status,xremap,picom,eww}`, `.config/autorandr/postswitch` (the file only: profiles are per machine), `.config/systemd/user/i3-session.target` | `$HOME`, links, Xorg only |
| `bin/{kb,i3status-kb,pwr,theme,flightmode,touchpad,charge,caffeinate,fan,smb,input-restore,bar,pkill-display,term,xrdp-keys,syncthing-status,screenshot,ws-pick,dropdown,scratchpad,idle-timeout,idle-why}` | `~/bin`, links, Xorg only |
| `bin/fzf-cache` | `~/bin`, link, always |
| `git/difftastic.gitconfig` | `~/.config/git/difftastic.gitconfig`, link, devtools (`install_difftastic`); `.gitconfig` includes it (git skips a missing include), so `diff.external = difft` only where difft is installed |
| `.lesskey` | `~/.lesskey`, link, always (`install_lesskey` in `link_dotfiles`); less < 582 also gets `~/.less` compiled by `lesskey` |
| `bin/{pbcopy,pbpaste}` | `~/bin`, links, Linux (macOS has its own) |
| `.config/{sway,fuzzel,sway-easyfocus}`, `.config/systemd/user/sway-session.target`, `xkb` (as `~/.config/xkb`) | `$HOME`, links, desktop-wayland only |
| `bin/{wm-msg,sway-autostart,kanshi-save,clip-pick,vmware-ungrab}` | `~/bin`, links; `wm-msg` also for desktop (the eww scripts and i3status-kb use it) |
| `bin/{sunshine-session,sunshine-pin}`, `.config/systemd/user/app-dev.lizardbyte.app.Sunshine.service.d/session.conf` | `~/bin`, `~/.config/systemd/user/...`, links, Fedora desktops (`install_sunshine`) |
| `wayland-session/sway-session` | `/usr/local/bin/sway-session` (root copy, 0755; the lightdm session's wrapper) |
| `wayland-session/swaytiles`, `.config/systemd/user/swaytiles.service` | `/usr/local/bin/swaytiles` (root copy, 0755; launcher of `/usr/local/lib/swaytiles/swaytiles.py`), user unit (link, enabled), desktop-wayland (`install_swaytiles`) |
| `firefox/autoconfig.js`, `firefox/dotfiles.cfg` | `/usr/lib64/firefox/defaults/pref/dotfiles-autoconfig.js`, `/usr/lib64/firefox/dotfiles.cfg` (root copies, 0644, desktop-wayland: `install_firefox_prefs`) |
| `.config/rio` | `~/.config/rio`, link, Linux desktops (Rio installed by hand) |
| `applications/proton-mail.desktop` | `~/.local/share/applications/proton-mail.desktop`, link, desktop-wayland (`link_wayland_dotfiles`); shadows the package's entry (same file ID) with `--ozone-platform=x11`, `TryExec` hides it without the app (installed by hand). Test: `test/proton-mail-desktop/test.sh` |
| `.config/feh` | `~/.config/feh`, link, both desktops (feh installed on both; not on EL9); `themes` holds the theme `feh`, which feh loads on every start: `--scale-down --auto-zoom` (images fit the window); `buttons`: Ctrl+wheel zooms (the wheel alone still changes the image). Test: `test/feh/test.sh` (Xorg dummy driver, zoom from the `%z` title) |
| `.config/alacritty/{alacritty.toml,themes}`, `alacritty/linux.toml`, `bin/alacritty-theme`, `.config/systemd/user/alacritty-theme.service` | `~/.config/alacritty/{alacritty.toml,themes,linux.toml}`, `~/bin`, `~/.config/systemd/user`, links, both desktops (`install_alacritty`); `alacritty.toml` is shared with macOS (linked by hand there) |
| `.config/ghostty/{config,themes}`, `ghostty/linux.conf` | `~/.config/ghostty/{config,themes,linux.conf}`, links, Fedora desktops (`install_ghostty`); not linked on macOS (the user links it by hand there) |
| `wayland-session/sway-dotfiles.desktop` | `/usr/share/wayland-sessions/` (root copy, 0644; lightdm reads only `/usr/share`) |
| `~/.config/sway.d/` | real directory, never a link: `output.conf` (bootstrap), `theme.conf` (`bin/theme`), `kb.conf` (`bin/kb`) |
| `xkb/symbols/bone2` | generated from `.Xmodmap` by `xkb/xmodmap-to-xkb.py`; regenerate when `.Xmodmap` changes |
| `xkb/rules/evdev.xml` | user XKB registry: names `bone2` so GNOME lists it (RHEL 10 desktop apps) |
| `xkb/symbols/usuml` | hand-written: `us(basic)` plus ä ö ü (Shift: Ä Ö Ü) on right Alt + a, o, u (`level3(ralt_switch)`); for the ErgoDox, which sends US keys (2026-11-25) |
| `xorg-conf/*.conf` | `/etc/X11/xorg.conf.d/` (root copy) |
| `sshd-conf/50-color-scheme.conf` | `/etc/ssh/sshd_config.d/` (root copy, Linux, where sshd_config includes the directory; not AL2) |
| `pam-conf/{swaylock,i3lock}` | `/etc/pam.d/` (root copies, `install_lock_pam`: i3lock with the Xorg desktop, swaylock with sway; replace the packages' `auth include login`, updates leave `.rpmnew`). Password before fingerprint (2026-11-30): `system-auth` (authselect `with-fingerprint`) runs `pam_fprintd` first, and the lockers start PAM only after Enter with the typed password, so a password waited up to 30 s (pam_fprintd's `timeout`) on "verifying". Now `pam_unix`, then `-auth pam_fprintd timeout=10` (fingerprint: Enter on the empty field, then the sensor; a wrong password waits 10 s or a finger). Bypasses system-auth: authselect features (faillock, sssd) do not reach the lock screens. Test: `test/lock-pam/test.sh` (pamtester in fedora:45, pam_fprintd swapped for a pam_exec stub) |
| `logind-conf/50-lid-suspend.conf` | `/etc/systemd/logind.conf.d/` (root copy, applies after reboot) |
| `modprobe-conf/nvidia-power.conf` | `/etc/modprobe.d/` (root copy, both desktops, only with an NVIDIA display controller: PCI vendor `0x10de`, class `0x03*`; options: S0ix power management, runtime D3 (`NVreg_DynamicPowerManagement=0x02`), video memory saved to `/var/tmp` across suspend (`PreserveVideoMemoryAllocations`, `TemporaryFilePath`); `install_nvidia_power` also enables the driver's `nvidia-suspend`/`nvidia-resume`/`nvidia-hibernate` units where installed: `PreserveVideoMemoryAllocations` needs them; test `test/nvidia-power/test.sh`; applies after reboot; `restorecon` on every run, also when the file is current: a copy made by hand kept `user_home_t`, which SELinux keeps from `systemd-modules-load`) |
| `modprobe-conf/thinkpad-fan.conf` | `/etc/modprobe.d/` (root copy, both desktops, ThinkPads only: `is_thinkpad`, DMI `product_version`; `options thinkpad_acpi fan_control=1` for `bin/fan`; applies after reboot; same `install_modprobe_conf` as nvidia-power.conf: install, then `restorecon` on every run) |
| `system-sleep/{power-button-wake,vmware-suspend}` | `/usr/lib/systemd/system-sleep/` (root copies) |
| `xinitrc-d/90-xprofile.sh` | `/etc/X11/xinit/xinitrc.d/` (root copy, Fedora/EL) |
| `power-mode/*` | `/usr/local/libexec`, `/etc/systemd/system`, `/etc/udev/rules.d` (root copies, Fedora/EL) |
| `lspmux.service` | `/etc/systemd/system/` (rendered root copy, runs as the user, Linux) |
| `console/bone2.map` | generated from `.Xmodmap` by `console/xmodmap-to-console.py`; regenerate when `.Xmodmap` changes |

Root-run files are root-owned copies, never links into `$HOME`.

The target desktop is a ThinkPad P14s Gen 6 with Fedora and i3.

## bootstrap.sh

Sections in order: Settings, Versions, Constants, Helpers, Detection, steps,
Report, Main.

- Settings (`IDLE_LOCK_MINUTES`, `IDLE_SUSPEND_MINUTES`) and all versions are
  `readonly` at the top. Each version has its release URL in a comment above.
  Git pins are `*_REF` commits (bump with `git ls-remote <url> HEAD`).
- `verify.sh` evals lines that match
  `readonly NAME_(VERSION|VERSION_PIN|REF|VERSION_LINUX|VERSION_MACOS|VERSION_AL2_AARCH64|TOOLCHAIN)=`.
  Name new pins with one of these suffixes.
- `run_all` lists `step <name> <function>`. `BOOTSTRAP_SKIP="name ..."` skips
  steps. Env: `BOOTSTRAP_CATEGORIES`, `BOOTSTRAP_XORG=1` (adds `desktop`;
  the prompt still runs), `BOOTSTRAP_DPI_SCALE`, `BOOTSTRAP_NONINTERACTIVE=1`,
  `BOOTSTRAP_DOTFILES_REPO`, `BOOTSTRAP_DOTFILES_REF`.
- Categories: `basic` always; `devtools` (lazygit, gh, difftastic, direnv, just, typst, stylua, aws, tofu,
  rust-analyzer, lspmux, codelldb, KVM/libvirt), `desktop` (the Xorg/i3 desktop) and `desktop-wayland`
  (sway, Fedora 43+ only: `wayland_supported`) and `business` (Zoom, Tailscale; the
  desktop's distros, `xorg_supported || desktop_apps_only`, needs no desktop category) are
  optional; both desktops
  can be installed together. `choose_categories` in `main` sets `CATEGORIES` from `BOOTSTRAP_CATEGORIES`
  (`all`, `""`), else a menu on a terminal, else basic only. A category is
  not offered and is dropped with a warning where `category_supported`
  fails (`category_unsupported_reason`; `category_drop` removes
  whole words: `desktop` is a prefix of `desktop-wayland`). Steps
  of a category: `category_step <category> <name> <function>`; other code
  checks `category_selected`. A run with fewer categories removes nothing.
  Rust stays in basic: tree-sitter (basic) and nmrs-gui/wmfocus (desktop)
  build with cargo. Test: `test/categories/test.sh` (pulls the functions out
  with `sed`; also passes with AL2's bash 4.2).
- Menu: `menu_select` (pure bash, draws on stderr, prints the chosen
  indices; Up/Down as CSI and SS3, Space, Enter); `prompt_categories` maps
  them to names. Tests run it in a pseudo terminal with `script -qec` and
  piped keys. Tested on bash 3.2, 4.2 and 5.2 (docker `bash:<ver>`).
- bash 4.2 (AL2) fails on `"${a[@]}"` of an empty array under `set -u`; use
  `${a[@]+"${a[@]}"}`.
- Ask all prompts in `main` before the installs, so a run does not stall
  after minutes of work. Validate static settings there too
  (`check_idle_settings`).
- Idempotent: tools use `is_current`/`mark_current` stamps in
  `/usr/local/share/bootstrap`. `link` backs up real files to
  `~/.dotbackup/<timestamp>`. Root copies: `cmp -s` first, then
  `$SUDO install -D -m <mode>`, then `restorecon` if present (SELinux).
- systemd: always `systemctl enable`. Run `start`, `daemon-reload` and
  `udevadm control --reload-rules` only if `/run/systemd/system` exists
  (containers have no systemd).
- AL2's systemd 219 has no user instances (`user@.service`). Services for the
  user are system units with `User=`, rendered from `##...##` placeholders
  (`lspmux.service`).
- Distro cases: `debian|ubuntu`, `fedora`, `rhel` (EL9 clones; EPEL and CRB),
  `amzn2`, `amzn2023`, `macos`. Tools go to `/usr/local`.
- `clone_dotfiles` resets `lazy-lock.json`, stashes local edits around a
  fast-forward update, and dies on local commits.
- Xorg (`setup_xorg`) runs only with the `desktop` category on debian, ubuntu,
  fedora, rhel <= 9.
- sway (`setup_wayland`, step `wayland`, after `xorg`) runs only with
  `desktop-wayland` on Fedora >= 43. It calls the shared install functions
  too (wezterm, Sunshine, nmrs-gui, eww, logind, sleep hook, power modes,
  Bluetooth, Syncthing, idle.conf, console font), none of the X-only ones
  (xremap, xidlehook, wmfocus, rrandr, xorg-conf, xprofile hook, autorandr,
  xrdp, .Xresources, CopyQ). `main` asks the display scale and checks the
  idle settings once when either desktop is selected; for sway the scale
  becomes `output * scale` in `~/.config/sway.d/output.conf`.
- verify.sh: `check_desktop_shared` (either desktop), the Xorg block, and
  `check_wayland`; absence checks for the categories not selected.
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
  real GNOME session). Without a session bus (bootstrap over ssh) gsettings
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

New tool: choose its category first. Version constant with URL, install
function with stamp, `step` (basic) or `category_step` in `run_all`,
`print_version` in `report` (in the category's block), `check_version` in
`verify.sh` (dev tools in `check_devtools`, plus an absence check in
`check_no_devtools`), this file.
New link or system file: install function, `check_link` or `cmp` check in
`verify.sh`, this file.

### Package quirks

- sway desktop (Fedora 43+):
  - Fedora's `/usr/bin/sway` has the file capability `cap_sys_nice=ep`:
    in docker without `--cap-add SYS_NICE` it fails with "Operation not
    permitted". verify.sh validates the config (`sway -C`) with a copy of
    the binary (no capabilities), a private 0700 `XDG_RUNTIME_DIR` and
    `WLR_BACKENDS=headless WLR_RENDERER=pixman` (else it fails on the DRM
    session). `report` prints the sway stamp. kanshi has no `--version`.
  - sway is built from the user's fork (`install_sway`, `SWAY_REF`:
    <https://github.com/Leandros/sway/tree/v1.12>, 1.12 plus PR #8592
    `accel_profile custom` / `pointer_accel_custom`; swaywm/sway#8488;
    upstream 1.12 has only adaptive|flat). meson into `/usr/local`
    (first in PATH), `-Dwerror=false`, deps in `SWAY_BUILD_DEPS` (test/sway
    reads them and `SWAY_REF` from bootstrap.sh), `setcap cap_sys_nice=ep`
    as Fedora's binary. Fedora's `sway` package stays (wlroots, portal
    config, fallback). Stamp `<SWAY_REF>+wlroots-<version>`: a wlroots
    update rebuilds; a failed build warns and keeps Fedora's. The build
    links `libwlroots-0.20.so`: a Fedora wlroots update to a new soname
    breaks it, so `sway-session` runs `/usr/local/bin/sway --version` and
    execs `/usr/bin/sway` when that fails (the config's custom lines then
    show in swaynag). Drop the fork once a sway release has the profile.
    The touchpad block has the X curve (`xorg-conf/40-touchpad.conf`:
    step 0.5, the same points, checked by `test/touchpad/test.sh`; user:
    adaptive was worse for small targets). Since 2026-11-17: macOS's
    trackpad curve at tracking speed 0.6875 (the user: "the fourth lowest
    setting"), Apple's parametric HIDAccelCurves converted to this
    laptop (derivation in the X file's comment; libinput's custom profile
    gets raw device units, 12/mm on this pad). Before: a hand-tuned power
    curve, 10-15 % faster below 170 mm/s. X moves physical pixels, so i3
    is 2/3 as fast as sway with the same points.
    `pointer_accel` does not apply to a custom curve.
    Mice (since 2026-11-20): 15 % slower at every speed, a custom curve
    of 0.85 times libinput's adaptive mouse profile (filter-mouse.c) at
    the speed they had (sway -0.27, X 0 in `xorg-conf/45-mouse.conf`,
    `NoMatchProduct "TrackPoint"`): a mouse's speed changes only
    threshold, incline and maximum, so slow mouse moves stayed the same.
    Custom curves get raw units, adaptive 1000 dpi units: equal for mice
    without hwdb `MOUSE_DPI` (the MX Vertical). Test:
    `test/mouse-accel/test.sh` (recomputes the points). The laptop's
    TrackPoint: adaptive, `pointer_accel -0.36` in an `input
    "2:10:TPPS/2_Elan_TrackPoint"` block after the type block (sway has no
    TrackPoint type; identifier settings win over the type block in the
    config, but a later runtime `swaymsg input type:pointer` overrides
    them; libinput scales the TrackPoint's whole curve by
    `speed_factor(s)`, filter-trackpoint.c), both
    `scroll_factor 0.5` (touchpad 0.1 from 2026-11-17: Proton Mail
    (Electron) and wezterm scrolled too fast; 0.3 since 2026-12-10: GTK
    apps (Papers, its kinetic scrolling) were very slow at 0.1 and have no
    multiplier of their own; the apps below were scaled to keep their
    touchpad speed). Firefox: autoconfig
    (`firefox/dotfiles.cfg`, sandboxed, `getenv("SWAYSOCK")`) sets
    `defaultPref`s only in sway: `mousewheel.default.delta_multiplier_y`
    167, `widget.swipe.page-size` "24.0" and `pixel-size` "660.0" (5/3x
    and 0.6 of the defaults, for 0.5 -> 0.3; the multiplier also applies
    to mice; float prefs are strings in Firefox's store, a number makes
    an int pref). No profile in the repo (personal data). Fedora's Firefox
    does not read `/etc/firefox/pref` (tested); `defaults/pref` works.
    Values set in about:config win. In every session (outside the
    SWAYSOCK block): `general.autoScroll` true, `middlemouse.paste`
    false (the user's choice), `media.webspeech.synth.enabled` false
    (2026-12-06; Firefox's speech-dispatcher client starts only with it,
    `SpeechDispatcherService::Init`; see `bin/idle-why`). Test: `test/firefox-prefs/test.sh`
    (Fedora 45 Firefox headless, a probe appended to the .cfg saves the
    values with `pref()` to prefs.js). The adaptive touchpad speed is a factor
    `(s+1)^2.38 * 0.95 + 0.05` (libinput 1.32): `pointer_accel 1` was 5
    times the default, "way too fast". swaymsg reads a negative value as
    an option: `swaymsg -- input ... pointer_accel -0.2`.
  - xremap of an i3 session outlives the logout (logind keeps the user's
    processes); in sway it cancels the XKB Alt/Ctrl swap (swapped twice).
    `sway-autostart` stops it (`pkill -u $UID -x xremap`, the one plain
    pkill: xremap holds the machine's keyboards).
  - cliphist: Fedora 43 has no package; the pinned release binary
    (`CLIPHIST_VERSION`, x86_64) on every release. CopyQ 17 under sway
    stores data marked `x-kde-passwordManagerHint` (tested with a GTK
    clipboard owner); cliphist with wl-clipboard 2.3 skips it. So no CopyQ
    on sway.
  - sway-easyfocus (`SWAY_EASYFOCUS_VERSION`, cargo; gtk4-devel,
    gtk4-layer-shell-devel; Rust edition 2024). 1.0.1 ignores its whole
    yaml on an unknown key or without `show_confirmation`; colors come on
    the command line from sway variables. Built from the `.crate`
    (static.crates.io) with `patches/sway-easyfocus-labels.patch`
    (`SWAY_EASYFOCUS_PATCH`, stamp `<version>+labels`; `+title-bar-x`
    until 2026-11-26): 1.0.1 added sway's `deco_rect.x`
    (relative to the parent, or the workspace for its direct and floating
    children) to the absolute `rect.x`, so labels of windows right of
    x = 0 went off the output (upstream issue #24, open). The patch makes
    `deco_rect.x` absolute in `get_all_windows` (zero `deco_rect`: no title
    bar, `rect.x`). Windows inside a tab have title bars one row (25 px)
    below the tab bar, and the 48 px font labels are taller than a row: their
    labels start at their tab where it lies on their title bar, and
    `spread_labels` moves any label that would cover one above or left of
    it to the right past it (sizes measured by GTK; workspace 7, 2026-11-26:
    tabbed `[VMware, splith: [term, term]]`, the left terminal's label
    covered VMware's). Rust tests with real trees; it adds no
    dependency (`--locked`). Source: `~/github/sway-easyfocus` (working
    tree on 1.0.1 = `b954062`; regenerate with `git add -N tests/fixtures
    && git diff b954062 -- src tests`). Test: `test/sway-easyfocus-patch/test.sh`
    (crate download, patch, `cargo test`). Drop the patch once upstream
    releases a fix.
  - xwayland-satellite (`install_xwayland_satellite`,
    `XWAYLAND_SATELLITE_VERSION`, cargo from the GitHub release tarball;
    libxcb-devel, xcb-util-cursor-devel, clang-devel for bindgen) in
    `/usr/local/bin`, ahead of Fedora's package, which stays (Xwayland,
    fallback). Patched (`patches/xwayland-satellite-clipboard-timestamp.patch`,
    stamp `<version>+clipboard-timestamp`), 2026-11-22: VMware Workstation
    copies the host clipboard into the guest when it grabs the input (the
    mouse enters its window), from the newer of CLIPBOARD and PRIMARY by
    their `TIMESTAMP` targets, else from PRIMARY (open-vm-tools
    `copyPasteUIX11.cpp`, `LocalPrimTimestampCB`; checked with a logging X
    selection owner). Satellite answered no `TIMESTAMP`, so the guest got
    the highlighted text, or nothing. The patch answers it for CLIPBOARD
    only (the time from satellite's own XFixes owner event; it takes both
    selections at once on every focus, so PRIMARY must stay without one)
    and takes a selection at `CurrentTime`, not the last X owner's time
    (else the time equals the guest copy's and VMware takes PRIMARY).
    Satellite gets the Wayland clipboard only while one of its windows has
    the keyboard focus (`wl_data_device`, no data-control). VMware copies
    host to guest when it grabs the input (a click into the guest; not on
    keyboard focus or pointer enter, tested), guest to host when it lets
    go, and it lets go only when the X pointer leaves its window: after a
    keyboard-only switch in sway it kept both X grabs (an `XGrabPointer`
    of another client got `AlreadyGrabbed`), so neither copy happened.
    `bin/vmware-ungrab watch` (started by `sway-autostart`, ends with
    sway's subscription) follows window and workspace focus events; when
    the focus leaves a VMware window (app_id or class `Vmware`) it runs
    `release`: one XTest motion (`python3-xlib`) to a corner of the X
    screen no VMware window covers; the grabbing VMware gets it and lets
    go (tested live). Xwayland ignores `XWarpPointer` (`xdotool
    mousemove`). No corner free (VMware covers the screen): nothing.
    Test: `test/vmware-ungrab/test.sh` (fake swaymsg; Xvfb in fedora:45
    with a grabbing client).
    VMware's Edit > Paste types the text as keys, mapped with the host's
    Bone 2 layout. Test: `test/xwayland-satellite-patch/test.sh` (fedora:45,
    release download, patch, build, the patch's integration test only:
    upstream's other integration tests wait 50-100 ms for events and fail
    or hang now and then, also unpatched). Drop the patch once a release
    answers `TIMESTAMP`.
  - swaytiles (`SWAYTILES_REF`, a commit: no releases or tags; started
    2026-10, one author): per-workspace layouts, one Python file
    (standard library, 3.10+) in `/usr/local/lib/swaytiles`, precompiled
    (upstream's launcher imports it so the daemon does not keep the
    compile's memory; ours points at `/usr/local/lib`). User unit
    `swaytiles.service`, `PartOf`/`WantedBy` `sway-session.target`, not
    upstream's `--wait` from `default.target` (would idle in i3 sessions).
    Bootstrap starts it where `sway-session.target` is active (restart
    after an install or update): enabling alone waits for the next login,
    and without the daemon the `$mod+t` menu's choice (an IPC tick for the
    daemon) is lost silently. Test: `test/swaytiles/test.sh` (stubs).
    `--no-keys` (the user's choice): without it the daemon rebinds the
    move, kill, float, scratchpad and move-to-workspace keys at runtime.
    No default layout (the user's choice): workspaces stay sway's own until
    one is picked (`swaytiles default LAYOUT` would change that; state in
    `~/.local/state/swaytiles.json`). It follows workspace renames
    (`ws-pick --rename` is safe). Patched
    (`patches/swaytiles-master-right-tabs.patch`, `SWAYTILES_PATCH`, stamp
    `<ref>+master-right-tabs`): `tabbed-master-right` and
    `stacked-master-right` (`tile(..., master_last=True)` entries in
    `LAYOUTS`, `DESCRIPTIONS`, `LEADING`; the menu, its pictures and the
    recognition of manual changes take them from the table). Offered
    upstream as a pull request; drop the patch once a pinned commit has
    them. Upstream's own suite (pytest, headless sway, wtype, GTK 4 with
    `gobject-introspection`) has container-flaky multi-output tests: the
    five `test_tabs_and_stacked_titles_take_a_window_where_sway_would`
    cases fail unchanged too. `$mod+Shift+Return` is `nop layout
    master`, read by the daemon from binding events. Upstream suggests
    `$mod+m` for the swap: that is the mark key here. No `--version`:
    verify checks the stamp, the launcher and `--help` (prints the layouts,
    exits 2: capture it before `grep -q`, pipefail). Test: the
    swaytiles block of `test/sway/test.sh` (installs the pinned commit,
    runs the unit's ExecStart, master layout, swap, `--no-keys`, the
    patch's two layouts).
  - sway-audio-idle-inhibit (`SWAY_AUDIO_IDLE_INHIBIT_VERSION`, meson from
    the tag, `-Dwerror=false`; libpulse, libsystemd): no `--version` (stamp
    and `ldd`), no systemd unit; holds a logind idle lock (not Wayland), so
    it stays after a logout: sway-autostart stops the old one
    (`pkill-display -f`, the name is longer than `pgrep -x`'s 15 characters).
    Patched (`patches/sway-audio-idle-inhibit-bus-per-inhibit.patch`,
    `SWAY_AUDIO_IDLE_INHIBIT_PATCH`, stamp `<version>+bus-per-inhibit`;
    2026-12-06): 0.2.0 opened its system bus connection at start and first
    used it at the first stream; sd-bus authenticates only on use, so after
    a minute or so (35 s worked, 65 s did not) logind's Inhibit failed with
    `System.Error.ENOTCONN` (read from the core: `coredumpctl`, the
    `sd_bus_error` at `rsp+0x20` in `Idle::block`) and it aborted. It died
    so at the logins of 2026-11-22 and 11-28 and stayed gone (its output
    goes to /dev/null). The patch is upstream pull request #49 (open),
    ported to 0.2.0 (master also prints the error name): a connection per
    inhibit, and a failure retries at the next audio event. Drop it once a
    release has the fix. Test: `test/sway-audio-idle-inhibit-patch/test.sh`
    (network, build deps, the host's system bus and logind: links the
    patched and the unpatched `idle.cpp` into a program that inhibits 70 s
    after its start; the unpatched one must abort).
  - eww is built with default features (X11 and Wayland in one binary;
    gtk-layer-shell dev package on every desktop distro). The stamp is
    `$EWW_REF+wayland`, so machines with the X11-only build rebuild once.
    eww picks the backend at start from `XDG_SESSION_TYPE` and
    `WAYLAND_DISPLAY`; one yuck file holds both property sets.
- KVM/libvirt (`install_virt`, step `virt`, devtools; 2026-11-30, for
  local k3s VMs): Fedora/EL9 `libvirt-daemon-kvm` (QEMU driver only, not
  `libvirt`'s Xen/VirtualBox drivers), `libvirt-daemon-config-network`
  (NAT network `default`), `virt-install`, `qemu-img`; Debian/Ubuntu
  `qemu-system-x86` (aarch64: `qemu-system-arm qemu-efi-aarch64`),
  `qemu-utils`, `libvirt-daemon-system`, `libvirt-clients`, `virtinst`;
  `virt-manager` too with a desktop. Not on Amazon Linux (no libvirt in
  AL2023, no nested KVM on EC2) or macOS. The packages enable the daemon
  (Fedora/EL9 the modular `virt*d` sockets, Debian/Ubuntu `libvirtd`), so
  bootstrap enables nothing. The user joins `libvirt` (polkit:
  `qemu:///system` without sudo) and `kvm` (`/dev/kvm` is 0660 on Debian;
  0666 on Fedora) through `add_user_to_group` (also xremap's `input`).
  No k3d/kubectl (the user's choice). verify checks the tools and groups;
  no `virsh` without devtools.
- mosh (`install_mosh`, step `mosh`, basic; 2026-12-02): client and server
  from distro packages (Debian/Ubuntu, Fedora, EL9 from EPEL, AL2 from
  EPEL 7 through `amazon-linux-extras install epel`, macOS brew). AL2023
  has no package and no EPEL: skipped with a warning (the user's choice
  over a source build). The internal AL2 build (`system-release`
  `amzn2int`, Kingfisher repos, e.g. the dev desktop) has only the docker
  topic in its extras catalog: `install epel` exits 4 ("Topic epel is not
  found.", `ALX_TOPIC_NOT_FOUND`), so mosh is skipped with a warning there
  too; other exit codes stop bootstrap (2026-12-03). Test:
  `test/mosh/test.sh` (stubs). verify.sh on such a host reports mosh
  missing; the AL2 container (public catalog) gets EPEL. `enable_epel` (EPEL and CRB) is shared with the EL9
  desktop packages. mosh-server needs the client's UTF-8 locale installed
  (`ensure_locale`, `glibc-langpack-en`). `enable_sshd_home` allows
  firewalld's `mosh` service (UDP 60000-61000) in the `home` zone next to
  ssh (desktops only, as ssh); EC2 security groups are the user's. verify.sh starts `mosh-server new` and checks its
  `MOSH CONNECT` line.
- Fedora: blueman needs `gobject-introspection` (xlib typelib); arandr needs
  `gtk3`. `/usr/local/sbin` is a link to `/usr/local/bin`.
- picom: only for tear-free drawing (`backend = "glx"`, `vsync`; Xorg 21.1
  modesetting has no TearFree, xf86-video-intel no Arrow Lake). Config keeps
  to options picom 9 (Debian/Ubuntu) and 13 (Fedora) share; `.xprofile`
  runs `picom -b`.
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
  against wezterm's sway bug (#6463, see sway): the default of `bin/term`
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
- lxpolkit: polkit agent, started by `.xprofile` (`pkill -x` first). Without
  an agent in i3, polkit refuses silently: firewall-config and other GUIs
  that run as the user cannot change anything. Not in EL9 EPEL (it has
  mate-polkit, polkit-gnome, xfce-polkit).
- EL9 has no xss-lock, blueman, arandr, autorandr, picom, syncthing, dunst,
  lxpolkit, rrandr.
  `.xprofile` must work without them. RHEL 10 has no Xorg or i3.
- CopyQ: Debian/Ubuntu only if the candidate is >= `COPYQ_MIN_VERSION`
  (8.0.0); older versions keep passwords from password managers.
- tuned-ppd: `dnf install --allowerasing` replaces power-profiles-daemon.
  Skip if `tlp` is installed.
- nmrs-gui: built with `cargo install` (needs Rust 1.95+); desktop file in
  `/usr/local/share/applications/nmrs.desktop`.
- wmfocus (`$mod+g`): `cargo install --features i3`. Build needs the
  cairo-gobject, fontconfig, freetype and expat headers; without the last two
  its crates build them with cmake. Escape is hard-coded as exit; with
  `--exit-keys` set, a wrong key no longer closes it. Missing font family:
  falls back to the first monospace font.
- rrandr (desktop): monitor layout GUI with refresh rate (arandr has none).
  No release or crate: `cargo install --git --rev "$RRANDR_REF"`. Needs
  GTK >= 4.6 (Ubuntu 22.04 has 4.6.9), pango >= 1.50 (EL9 has 1.48: not
  built there), `glib-compile-resources` and `msgfmt` at build time. No `--version`: verify checks the stamp and `ldd`. WM_CLASS
  `rrandr`, `rrandr` (checked under Xvfb). No profiles; autorandr saves them.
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
- tree-sitter CLI: built with cargo; release binaries need glibc 2.39.
- yazi: the release's glibc build where glibc >= 2.39 (`YAZI_GNU_MIN_GLIBC`,
  Fedora 43+), else musl (Debian 12, Ubuntu 22.04, EL9, AL2, AL2023). Rust's
  std reads birth times with statx only on glibc: in the musl build
  `cha.btime` is nil, so `sort btime` (the config's default) ordered
  nothing and `linemode btime` was empty. Stamp `<version>+<target>`.
  verify.sh checks the build with `ldd`.
- Man pages and zsh completions (2026-12-04): helpers `install_man`
  (section from the name, into `$MAN_DIR` = `$PREFIX/share/man`, which man
  finds next to `$PREFIX/bin`), `install_man_from DIR PATTERN`,
  `install_zsh_compl NAME FILE` (into `$ZSH_COMPLETION_DIR` =
  `$PREFIX/share/zsh-completions`, on `.zshrc`'s fpath; cmp first),
  `gen_zsh_compl NAME CMD...` (a command's output, every run: follows the
  installed version), `archive_file DIR NAME` (assign its result: set -e
  does not apply to an argument). No `install -D`: macOS's install has no
  -D. From the release archive: zoxide (pages, `_zoxide`), yazi (`_yazi`,
  `_ya`), fd, ripgrep, bat (`bat.zsh` as `_bat`), just (`just.1`). Generated:
  uv, uvx, dua, typst, tree-sitter, mise, rustup, cargo (rustup's `_cargo`
  sources the toolchain's through `rustc`). just's completion is dynamic
  (`JUST_COMPLETE=zsh just`: defines a completer, then `compdef`); from
  fpath its first call only registered, so the first Tab completed nothing
  (checked with zpty); `write_just_compl` appends a call of the
  completer. Test: `test/just-completion/test.sh` (zpty; just's own script
  as the red case). fzf's page
  from the source at the tag (`fzf --man` prints it formatted), direnv's
  from its source archive, eza's from the release's `man-` and
  `completions-` archives (own stamp `eza-docs`: no rebuild). nvim and node
  pages stay in `$NVIM_HOME`/`$NODE_HOME` (man does not look there): links
  in `$MAN_DIR/man1`. Archive tools whose stamp is current but lack the
  completion or page download once more. None for: lazygit, stylua, lspmux,
  tmux-fastcopy, tmux-flash, cliphist and the cargo desktop tools. verify.sh
  `check_docs`: the files, and compinit maps each command.
- difftastic (`install_difftastic`, step `difftastic`, devtools;
  2026-12-07): the release's `difft` (`DIFFTASTIC_VERSION`; x86_64 static
  musl, aarch64 glibc 2.18 build, macOS aarch64-apple-darwin; no man page or
  completion upstream). `git diff` uses it through the include (`diff.external`):
  `git log -p`/`git show` only with `--ext-diff`, a patch for `git apply`
  needs `git diff --no-ext-diff`. `git df` (alias `-c diff.external=difft
  diff`) is difftastic even without the include; `git difftool` stays
  `diff.tool` (p4merge). lazygit has no difft renderer (the user's choice, 2026-12-07: difftastic
  sizes its columns to the content, so the split moved from file to file;
  lazygit gives it the pane's width through a pty, `COLUMNS`). Without
  `git.diffRenderers` lazygit still shows git's diff with the global
  `diff.external` set (checked in tmux). lazygit's
  `git.autoStageResolvedConflicts: false` (2026-12-08): it staged a binary
  conflict at once (no markers), with the new base's version, so the
  replayed commit's change was dropped. verify.sh
  `check_difftastic` (a Rust change: difft's `a.rs --- Rust` header) and
  no `diff.external` without devtools.
- gh (`install_gh`, step `gh`, devtools; 2026-12-04): the release archive
  (`GH_VERSION`; static Go binary, also AL2; `macOS_arm64.zip` on macOS),
  its man pages into `$PREFIX/share/man/man1` (`gh.1` and `gh-*.1` of the
  old version removed first: one page per subcommand; not `gh*.1`, which
  would take `ghostty.1`) and `gh completion -s zsh` into
  `$PREFIX/share/zsh-completions/_gh` (on `.zshrc`'s fpath). The stamp
  check also wants the completion file, so an install without it repeats.
- AWS CLI v2 (`install_aws_cli`, step `aws-cli`, devtools; 2026-12-05):
  AWS's bundled installer zip (`AWS_CLI_VERSION`, newest in
  <https://github.com/aws/aws-cli/tags>; own Python, runs on AL2) into
  `/usr/local/aws-cli/v2/<version>`, `aws` and `aws_completer` linked into
  `/usr/local/bin`; the installer keeps old versions, so others are removed
  after an update. macOS: the `.pkg` with `installer`. OpenTofu
  (`install_tofu`, step `tofu`, devtools): the release zip
  (`OPENTOFU_VERSION`, static Go binary). Both complete through
  bashcompinit in `.zshrc` (`complete -C aws_completer aws`, `complete -C
  tofu tofu`, next to terraform's), not fpath files. Downloads from
  `awscli.amazonaws.com` broke off mid-TLS with the VPN connected
  (2026-12-05); without it they work.
- Rust is not pinned: `install_rust` runs `rustup toolchain install stable`
  (installs or updates) and `rustup default stable` on every run. The
  `rust-analyzer` in `~/.cargo/bin` is a rustup proxy that runs the default
  toolchain's component; with another default it failed ("Unknown binary
  'rust-analyzer' in official toolchain").
  `component add` does not bring back a missing proxy (macOS, 2026-12-13:
  component installed, `rust-analyzer` not found), so `install_rust_analyzer`
  links it to `rustup`. Test: `test/rust-analyzer/test.sh` (stub rustup).
- rust-analyzer, rust-src and llvm-tools (devtools): rustup components of
  stable. Their builds need glibc 2.17 at most and run on AL2 (tested: analysis-stats in the
  AL2 image). A toolchain binary copied out of its toolchain fails: it loads
  `librustc_driver` from the toolchain.
- AL2 aarch64: node 16 (`NODE_VERSION_AL2_AARCH64`).
- sudo resets PATH to `secure_path` (`/sbin:/bin:/usr/sbin:/usr/bin` on AL2,
  no `/usr/local/bin`, no `~/bin`). Build as the user; run only the install
  as root (`cmake --install`), never `sudo make install`: make runs again
  and can select other tools. nvim builds from source where glibc < 2.34
  (AL2); its Makefile selects Ninja when `ninja` is in PATH.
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
- macOS: `.zshrc` puts `/opt/homebrew/bin` before `/usr/local/bin`, so a
  Homebrew neovim shadows bootstrap's. The pinned nvim-treesitter fails on
  0.11 (`config.lua`: "attempt to index field 'list'").
- macOS: `install_system_packages` runs `brew update` before `brew
  install`. `.zshrc` sets `HOMEBREW_NO_AUTO_UPDATE`, but formulae come from
  Homebrew's API: Homebrew 6.0.2 (not updated since 2026-06) failed with
  "unknown install step: terminate_process" when `brew install` upgraded
  gnupg 2.5.24_1 as a dependent (2026-12-14). bootstrap's `brew install`s
  go through `brew_install` (`HOMEBREW_NO_INSTALL_CLEANUP=1`): the periodic
  `brew cleanup` inside `brew install` (due after 30 days; `.cleaned` in
  the cache is touched only on success, so a failing one runs every time)
  failed on root-owned files in `~/Library/Caches/Homebrew/bootsnap`
  (Permission denied, from a `sudo brew` in 2025). Test:
  `test/brew-packages/test.sh` (stub brew).

## Tests

- `test/bootstrap/run.sh <distro>`: distros `debian12 ubuntu2204 fedora43
  fedora44 fedora45 rocky9 alma10 al2 al2023`. Snapshots the working tree (uncommitted files
  too) into a git repo mounted at `/src`, runs bootstrap twice with
  `BOOTSTRAP_CATEGORIES` (default `"devtools desktop"`; `BOOTSTRAP_CATEGORIES=
  run.sh <distro>` for basic only) and `BOOTSTRAP_DPI_SCALE=1.5`, then
  `verify.sh`, which reads the same variable. Log:
  `test/bootstrap/logs/<distro>-<categories>.log` (`fedora43-devtools-desktop.log`,
  `fedora43-basic.log`). Runs take minutes; run in background
  and tail the log. Run one distro at a time with pauses: parallel runs get
  GitHub 403 (rate limit).
- Fast nvim-only container run: `BOOTSTRAP_SKIP` with every step except
  `packages home dotfiles nvim link nvim-plugins`, in image
  `dotfiles-bootstrap-<distro>` (built by `run.sh`), with the snapshot at
  `/src` and test files mounted at another path.
- Unit tests with stubs and fake sysfs: `test/fzf-cache/test.sh`,
  `test/i3status-kb/test.sh`, `test/power-mode/test.sh`, `test/i3-session/test.sh`,
  `test/xprofile/test.sh` (runs `.xprofile` with only stubs on PATH),
  `test/tmux-plugins/test.sh` (fake HOME, private tmux sockets; never the
  caller's server),
  `test/idle-settings/test.sh`, `test/caffeinate/test.sh`, `test/idle-why/test.sh`, `test/eww/test.sh`,
  `test/pkill-display/test.sh`, `test/i3-bar/test.sh`, `test/xrdp/test.sh`,
  `test/xrdp-conf/test.sh`, `test/syncthing-status/test.sh`, `test/screenshot/test.sh`,
  `test/sway-easyfocus-patch/test.sh` (network, cargo, gtk4 headers),
  `test/sway-audio-idle-inhibit-patch/test.sh` (network, build deps, host system bus),
  `test/xwayland-satellite-patch/test.sh` (docker, network),
  `test/vmware-ungrab/test.sh` (docker for the X part),
  `test/thinkpad-fan/test.sh`, `test/lock-pam/test.sh` (docker),
  `test/autorandr-hook/test.sh`, `test/dropdown/test.sh`, `test/scratchpad/test.sh`,
  `test/input-restore/test.sh`,
  `test/rust-analyzer/test.sh`,
  `test/nvim-plugins/test.sh`, `test/tmux-macos/test.sh`, `test/tmux-linux/test.sh`,
  `test/brew-packages/test.sh`,
  `test/tailscale/test.sh`, `test/mosh/test.sh`, `test/gnome-keyboard/test.sh`,
  `test/fetch/test.sh` (`fetch_unpack` must die on a failed download: it runs
  in `$(...)`, where `set -e` does not apply),
  `test/system-sleep/power-button-wake.sh`, `test/system-sleep/vmware-suspend.sh`,
  `test/sunshine-session/test.sh`, `test/sunshine-pin/test.sh`, `test/ghostty/test.sh`, `test/rio/test.sh`, `test/alacritty/test.sh`,
  `test/alacritty-patch/test.sh` (network, cargo, font and xcb headers),
  `test/firefox-prefs/test.sh`, `test/proton-mail-desktop/test.sh`, `test/feh/test.sh`, `test/mouse-accel/test.sh`, `test/swaytiles/test.sh`, `test/zsh-clipboard/test.sh`, `test/lesskey/test.sh`, `test/kmscon-cursor/test.sh`, `test/nvidia-power/test.sh`, `test/term/test.sh`
  (less in a pseudo terminal in fedora:45, debian:12, amazonlinux:2). Add new tests in this style.
- X programs: Xorg dummy driver in a container. i3 bindings: Xvfb + i3 with
  the repo config in a Fedora image, `xdotool key super+j`, then read the
  started program's `/proc/<pid>/cmdline`. `test/i3-swap/test.sh` does this for the
  window swap (`$mod+m` mark `swap`, shown in the title; `_` marks are hidden; `$mod+Shift+m` swap) with `docker cp` (SELinux). `bin/theme light` switches the
  colors there too (gsettings fails, xrdb and the i3 reload work).
- Put no dependent tool calls in one block: an edit and the command that
  needs it run in parallel, and the command sees the old file.
- Docker pitfalls: `pkill -f` kills its own `bash -c`, use `pkill -x`. Root
  that reads another user's `/proc/*/environ` needs `--cap-add SYS_PTRACE`.
  A `-v` bind of a missing host path creates a root-owned directory there.
  The host has cgroup v1: only old systemd (AL2 image) boots as PID 1 in a
  `--privileged` container.
- Fast lspmux check: bootstrap with `BOOTSTRAP_SKIP` for all steps except
  `packages home dotfiles rust lspmux`, then `verify.sh | grep lspmux`.
- sway tests: `test/sway/test.sh` (fedora:45, headless sway, `docker
  create --cap-add SYS_NICE` + `docker cp`): config validation, bindings
  through `wtype` with stubs on sway's PATH (sway built from the fork at
  `SWAY_REF`; the config needs its custom profile), swap, only $mod+digit switches workspaces, window
  rules by app_id and class, idle inhibit, swaybar fallback, fuzzel,
  Ctrl+Alt+Backspace. `test/eww-sway/test.sh` (image `dotfiles-eww-sway`,
  eww built at `EWW_REF`): one bar per output, tray on the first, reopen
  after an output change. `test/sway-session/test.sh` (lightdm's Xsession
  wrapper runs sway in English; `~/.xprofile` does not run).
  `test/xkb-bone2/test.sh` (regenerate check, libxkbcommon levels against
  `.Xmodmap`). `test/xkb-usuml/test.sh` (libxkbcommon: umlaut levels,
  every ASCII character as in us; X: the real `kb usuml` on Xorg's dummy
  driver, keymap equal to us but a, o, u and right Alt, which equals de's
  AltGr; Xvfb ignores every keymap change, also `setxkbmap de`). Stub tests: `test/sway-autostart`, `test/wm-msg`,
  `test/kanshi-save`, `test/clip-pick`, `test/pwr-lock`, `test/ws-pick`,
  `test/idle-timeout`.
- Headless sway in a container: `WLR_BACKENDS=headless WLR_RENDERER=pixman
  WLR_LIBINPUT_NO_DEVICES=1`, a user with a 0700 `XDG_RUNTIME_DIR`,
  `--cap-add SYS_NICE`. `wtype -M logo j -m logo` triggers bindings; a
  client that grabs the keyboard needs `wtype -s 1500`. fuzzel needs
  `--no-exit-on-keyboard-focus-loss` (wtype's keyboard takes the focus).
  Layer surfaces (bars) are not in `get_tree`; the workspace rect moves by
  the exclusive zone. sway's `/proc/<pid>/environ` is not readable (file
  capabilities): ask a child (`swaymsg exec 'echo "$DISPLAY" > file'`).
  Stubs that run at the same time must write each line in one call.
  `systemd-analyze --user verify` fails on the AL2 host (systemd 219):
  `test/i3-session` fails there for that reason only.

## Neovim (`.vim.init.lua`)

- Format with stylua (`.stylua.toml`: width 140, `collapse_simple_statement
  = "Always"`; bootstrap installs it with devtools, `STYLUA_VERSION`, the
  release's static musl build on Linux). The file has old stylua diffs. Check only the changed lines;
  do not reformat the file.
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
  before, 1 after).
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
  goes first). Test: `test/nvim-cmp-dismiss/test.sh`.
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
- Docs in the browser: `:RustLsp openDocs` (rustaceanvim: local docs if
  built, else the web page; `open` on macOS, sensible-browser or xdg-open
  on Linux). The config's own `RustOpenDocs` was removed (2026-12-03): with
  `vim.lsp.config` the `commands` table holds client command handlers, not
  user commands, so it was never callable (`CargoReload` has its own user
  command).

## i3 and X

- `$mod` is Mod4. xremap swaps left Alt and Ctrl for all layouts. `kb`
  switches `us de bone2 usuml`: inside X only the session's X keyboard, with
  `--console` also the console; on a tty (no DISPLAY) only the console
  (kmscon: `localectl` with `de(bone)`, which is also the X server default:
  login screen, added keyboards; fbcon: `loadkeys`). Some of the user's
  keyboards make bone2 in firmware: never use XKB groups. Test:
  `test/kb/test.sh`. `usuml` (`xkb/symbols/usuml`) is in no system xkb
  directory: on X `setxkbmap -I<repo>/xkb ... -print | xkbcomp -I<repo>/xkb
  - $DISPLAY` (that leaves the rules names, so `detect_x` finds it by ä on
  keycode 38); sway reads `~/.config/xkb`; consoles get plain `us`.
  Login layout is `de`: `.xprofile` starts xremap, waits (max
  3 s) for its virtual keyboard in `xinput`, then runs `kb de`. A keyboard
  added later gets the server default from `00-keyboard.conf` (`kb` changes
  it only with `--console` or on a tty), not kb's layout, and the bar would
  be wrong.
  `bin/input-restore` (started by `.xprofile`, stopped with `pkill -f`: it runs
  as `bash`) watches `udevadm monitor` input add/change events and, once they
  settle, runs `kb <kb show>` and `touchpad restore` (the session's last
  choice). Installers that run `udevadm trigger` re-add every input device.
- i3status `wireless`: `W: %quality (%essid)` (signal first, so the eww
  bar's cut keeps it; 2026-12-02), `format_quality = "%d%s"` (no padding).
- xrdp (desktop): packages `xrdp xorgxrdp` (Debian/Ubuntu, 0.9: the unit
  runs it as `User=xrdp`), `xrdp xorgxrdp-glamor` (Fedora, EPEL 9; 0.10:
  root unless `runtime_user`/`runtime_group` are set; the packages ship
  them commented out, with the `xrdp` user, `root:xrdp` 0640 key files
  and sesman's `SessionSockdirGroup=xrdp`). `install_xrdp`:
  `xrdp_drop_privileges` edits `[Globals]` of `/etc/xrdp/xrdp.ini` in place
  (no include directory), restorecon, `systemctl enable`, restart on a
  change. No firewall rule (port 3389), as for Sunshine. Test:
  `test/xrdp-conf/test.sh`; verify checks `/etc/X11/xrdp/xorg.conf`
  (without xorgxrdp the session's Xorg failed on the real GPU).
- Two X sessions at once (local plus xrdp, which starts its own session:
  startwm.sh runs Xsession without arguments, which runs `~/.xsession`:
  `.xprofile` unless `XPROFILE_LOADED` (Fedora's xinitrc.d hook loaded it;
  Debian's Xsession does not), then `exec i3`): `.xprofile` and `bar` stop old instances with
  `bin/pkill-display -x|-f` (only processes whose `/proc/<pid>/environ`
  has the caller's DISPLAY; plain pkill stopped the other session's
  xremap, picom, xidlehook, ...). With `XRDP_SESSION` set, `.xprofile`
  skips autorandr, xremap (it grabs the machine's keyboards), input-restore,
  xidlehook (a remote idle would suspend the laptop), picom, blueman and
  `kb de` (the RDP client sets the layout; the user wants it kept). CopyQ:
  `COPYQ_SESSION_NAME=xrdp` (exported before i3) gives the session its own
  server; i3's `copyq toggle` inherits it. $mod over RDP from the Mac
  (Royal TSx): Cmd loses key-ups of keys pressed with it (macOS; they stay
  pressed in X and i3's grab keeps the keyboard), Ctrl with "Windows Keys
  Passthrough" arrives as Super only on release, Ctrl without it not at all
  (client keylayout 0); F19 and Ctrl-with-passthrough arrive as a tap when
  pressed, the Application key as scancode 0. xorgxrdp turns every
  repeated key-down of an ordinary key into release + press
  (`sendDownUpKeyEvent`, rdpKeyboard.c); only Shift, Caps, Ctrl, Alt, Win,
  Menu and Meta pass unchanged. So right Shift (keycode 62) is $mod in
  xrdp: Karabiner (Royal TSx only) sends right Shift for Cmd and left Shift
  for the physical right Shift; `bin/xrdp-keys` removes Shift_R from Shift,
  makes keycode 62 Super_L in Mod4 and checks `xmodmap -pm` every 2 s
  (xrdp loads a fresh keymap per connect; xev has no mapping mask and gets
  no core MappingNotify under XKB). `bin/term` ($mod+Return, fuzzel):
  Alacritty (default) or wezterm, chosen with `term --use alacritty|wezterm`
  (`term --show` prints the choice)
  (`$XDG_STATE_HOME/term`; the other one when the chosen is missing). Every
  window a process of its own: Alacritty is by default; wezterm `start
  --always-new-process` (`-e PROG` becomes `-- PROG`): joining the running
  GUI opened xrdp windows on the local screen, and under sway a process
  with several windows crashed when they moved between scale 1 and 1.5
  outputs (wezterm#2445, fix PR #8250 open), taking every window with it. Test: `test/term/test.sh`.
  `kb` keeps its state per display
  (`kb-layout-$DISPLAY`). eww: one daemon per display, see Bar. xrdp needs
  `xorgxrdp` (or `xorgxrdp-glamor`), else Xorg finds no `xrdp/xorg.conf`
  and fails on the real GPU. Tests: `test/pkill-display/test.sh` (real
  processes), `test/xprofile/test.sh`, `test/kb/test.sh`.
- Floating windows need `for_window` rules: nmrs (`class`), `blueman-*`,
  copyq (`move position mouse`), arandr, rrandr and pavucontrol (`instance`),
  LANDrop (AppImage, not installed by bootstrap: class `LANDrop`; on sway
  also app_id `(?i)^landrop`, Electron's program or product name, not seen
  on a real window yet), install4j installers (JDownloader 2's
  `JDownloader2Setup_unix_nojre.sh`, 2026-11-21: Java 25's "Failed to open
  Wayland display, fallback to X11" is harmless; tiled, the fixed-size
  wizard was cut off: class `install4j-Installer<number>`, new per run, so
  `^install4j-`; on sway app_id and class), 1Password (8.12, Electron;
  `(?i)^(com\.onepassword\.|1password)`: its desktop file's
  StartupWMClass is `com.onepassword.OnePassword`, older versions
  `1Password`; on sway app_id and class; not seen on a real window yet),
  Thunar (app_id and class `Thunar`, 4.20, seen on real windows).
- Bar: eww (`.config/eww`, linked; `install_eww`, desktop, commit
  `EWW_REF`, `--no-default-features --features x11`: release 0.6.0 pins
  Rust 1.76). `bin/bar` (run by `.xprofile` before the tray apps) starts the
  daemon, waiting until it answers (a running one is replaced: eww does
  not see edits behind the per-display links, an i3 restart does not
  restart eww, and `eww reload` stacked bars, see below), then `bar watch` (stopped with `pkill -f '/bin/bar watch$'`)
  waits for i3, opens `bar` per active output (`--arg output/height/tray`;
  tray on the primary one; height 34 px at 144 dpi, scaled by `Xft.dpi`)
  and reopens on output events. One daemon per X display: eww names its
  socket by the canonical config path, so `bar` points it at
  `$XDG_RUNTIME_DIR/eww/display<N>/`, a real directory of links to
  `~/.config/eww/*` (a symlinked directory would resolve to the same path;
  a changed XDG_RUNTIME_DIR would leak into kb and the other scripts). i3bar is only the fallback: its block is
  `.config/i3/i3bar.conf`, the i3 config has `include
  ~/.config/i3-bar.d/*.conf` (variables of the main config reach it), and
  bootstrap's `select_bar` links it there only without `$PREFIX/bin/eww`
  (removes the link otherwise). Test: `test/i3-bar/test.sh` (i3 on Xvfb,
  `get_bar_config`). An `eww open` that finds no daemon (not up yet, busy
  in a reload) forks a daemon of its own (eww 0.6 main.rs; its process
  keeps the `open` command line): it takes the socket, the old daemon
  keeps its bars, and close-all and kill reach only one. Outputs had up
  to five bars stacked, or none. So `open` runs with `--no-daemonize`
  (then it fails) and `timeout` (a hung open blocked the watcher), only
  `start_daemon` starts one, and a restart stops every eww process of the
  display's config (`pkill-display -f "eww -c <config> "`). After opening,
  `bar` checks that i3 docks exactly one eww bar with a height per active
  output (a bar was sometimes 0 px high too), else restarts the daemon
  and opens again, at most 3 times. Output events are debounced
  (`BAR_SETTLE_S`, 1 s): a plugged monitor sends several. Between events
  the watcher pings the daemon every `BAR_ALIVE_CHECK_S` (5 s); one that
  does not answer is replaced and the bars reopen (2026-11, sway: eww
  0.6's tray crashed with SIGSEGV in `libdbusmenu` `root_changed` after a
  resume, and the bar stayed gone). Scripts in `scripts/`:
  `status-blocks` reads `~/bin/i3status-kb` (own process group: it exits
  with `kill 0`) and keys the blocks by name: the bar draws each block in
  its own widget, in i3status order, hidden while missing. No `for` over
  blocks: eww rebuilds a `for` body on every update, so a tooltip graph lost
  its history every 5 s, and a widget after a `for` in the same box was not
  drawn. `block-click` repeats its clicks, `block-tooltips BLOCK` (battery,
  volume: the default sink's description from `pactl`, vpn) prints one
  block's text, polled per block (`battery_tip`, `volume_tip`, `vpn_tip`):
  one poll for all three ran upower, tailscale and pactl whichever was
  hovered (`BLOCK_TOOLTIPS_SYSFS` for tests),
  `net-info` (network blocks: addresses, down/up rate from two
  `/sys/class/net/*/statistics` samples), `disk-info` (`df`, one entry per
  device: btrfs `/` and `/home` share one), `theme-mode` follows gsettings (class `bar dark|light`), `i3-workspaces`
  reconnects after an i3 restart, `i3-mode` too (binding mode, empty for
  `default`; label after the workspaces in the urgent colors, as i3bar). Syncthing: `i3status-kb` adds `ST: idle`,
  `ST: <percent>%` (db/completion of the local copy, rounded down) or
  `ST: off` from `~/bin/syncthing-status`, no block without Syncthing;
  the tooltip polls `syncthing-status --details` (state, down/up rate
  from two `system/connections` samples, needed files and bytes, folder
  and system errors, devices, folder states). It reads address and API
  key with `syncthing cli config gui dump-json` and gives the key to curl
  on stdin (`-H @-`), never in arguments. Tooltips are their own windows, so one
  look for both themes. Tray menus too (GTK menus in popup windows): eww's CSS reaches
  them, and `* { all: unset; }` stripped their background; `menu` rules
  in eww.scss give them the tooltip look (test: `test_tray_menu_style`,
  GTK 3 from Python on the caller's display). Tray: StatusNotifierItem only (eww is the watcher).
  CPU popup (2026-11-25, the user's design): sections under headings in a
  line across the popup (`tip-heading`, an empty line above each): CPU
  Usage (user blue and system red, two `graph`s in an `overlay`; a
  vertical bar per core, colored by type: performance blue, efficiency
  cyan, low-power violet, from `/sys/devices/cpu_{core,atom,lowpower}/cpus`,
  all performance without them), Load Average, Temperature (2026-11-26:
  one row per sensor present, each value as read, not averaged: CPU
  package, thinkpad_acpi's CPU and GPU (the embedded controller's; the
  GPU sensor fails with ENXIO while the NVIDIA GPU sleeps: "off"), SSD
  (nvme Composite), RAM (spd5118, one value per module), Wi-Fi (iwlwifi,
  "off" while unreadable); the package value jumps 10-30 °C on
  millisecond turbo bursts at a few percent load, real), Fans
  (thinkpad_acpi's hwmon `fan*_input`, hidden elsewhere), Top Processes
  (15, CPU in percent of one core as top, resident memory; from
  `/proc/<pid>/stat` deltas over the same interval as the cores). Values
  above the norm yellow (`mid`) or red (`high`), decided by `cpu-info`:
  cores 50/80 %, load 0.7/1 per core, CPU 80/95 °C, GPU 75/87, SSD
  60/70, RAM 70/85, Wi-Fi 70/90 (`TEMP_LEVELS`), fans 4000/5500
  rpm (a guess: hwmon reports no maximum), processes 50/90 %. The graph's
  data comes from `scripts/cpu-usage` (deflisten, all the time: a graph
  keeps history only while it gets values; one `read` of `/proc/stat`
  and one `sleep` every 5 s, as i3status before), not i3status (no
  user/system split). eww CPU (2026-11-25, the user: it had grown): idle
  about 0.2 % of a core plus `cpu-usage`; hovered, the popup's script
  dominates: `cpu-info` 0.24 s CPU per 2 s poll before (a `cat` per
  sensor file, jq over every process), 0.11 s after (builtin `read`s, one
  `cat` per sample, the top 15 picked in awk), then about half: the kernel
  has only CPU time totals, so usage needs two samples, and each run saves
  its sample (`$XDG_RUNTIME_DIR/eww-cpu-info.sample`, renamed into place:
  one bar per display) and compares with the last run's, 2 s before (as
  top); only without one 1 to `MAX_AGE_S` (5) s old, the first poll of a
  hover, two samples 0.5 s apart. `test_yuck` checks that every
  `defpoll` has `:run-while {hover == ...}` and lists the deflistens.
  RAM popup (2026-11-25, the user's pick of two designs), in the CPU
  popup's look (shared class `info-tip`): Memory (a bar of used, cached
  and free adding up to 100 %, its cached part the rest of available,
  what can be reclaimed; rows Used, Available, Cached (buffers and page
  cache), Free with GiB and percent of the total), Swap (bar, used /
  total, percent), Top Processes (15 by resident memory, size,
  percent of the total; no bars, the user's choice). Yellow/red: used 75/90 %,
  swap 25/50 %, a process 10/25 % of the memory.
  CPU, RAM and time have widget tooltips (`tooltip`: content built once,
  so the graphs keep 5 min of history). A
  graph needs `:width`/`:height` (it requests only its line thickness; CSS
  min-width does not apply); 0-100 %, not scaled to the peak (the user's
  choice). Disks are colored by usage (75 %, 90 %). Every tooltip is a widget tooltip:
  with a label `:tooltip` text the bar sometimes came up 0 px high, and the
  reopen guard reopening too early made it worse (`BAR_SIZE_CHECK_S`).
  Each `for` sits in a box of its own (no widget after it).
  Fit on the laptop (2048 logical px, 2026-12-02: a long Wi-Fi name, a
  VPN plus Tailscale and named workspaces cut off both ends, clock and
  tray included): `status-blocks` cuts the wireless block to 20
  characters and the VPN block to 24 (`LIMITS`, ending in "…");
  `i3-workspaces` gives each workspace `suffix`, the name after its
  number, cut to 10 unless focused; the "down" network block is hidden
  while the other one is up (`block :hide`); the VPN tooltip lists the
  NetworkManager VPN names. Never `:limit-width` in the bar: it turns on
  GTK ellipsizing, which also shrinks a label below its limit, and the
  `centerbox` (both sides `expand`) then gave the status side half the
  bar and cut every block to about 7 characters. All details,
  network, battery and VPN included, poll only while hovered; the bar
  text is i3status (`disk "/"` for `D:`). Their details (`cpu-info`,
  `mem-info`, `uptime -p`, date for `calendar`) poll only while hovered:
  eventbox `onhover` sets `hover`, polls use `:run-while`. eww ignores
  `:run-while` when a window opens and starts every poll the window uses;
  `bar` sets hover twice after opening to stop them. Load: 1, 5, 15 min
  (the kernel has no 30). "Wired" (macOS term): Unevictable + SUnreclaim +
  KernelStack + PageTables; dropped from the RAM tooltip (used, available,
  cached, free, swap).
  Test: `test/eww/test.sh`.
- i3bar fallback (`.config/i3/i3bar.conf`): no `tray_output`: with `primary`, the tray vanishes when no output is
  primary. i3bar shows the tray on one output only.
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
- `i3-msg` exec needs one string: `i3-msg -q "exec --no-startup-id nmrs-gui"`.
- `status_command` is `~/bin/i3status-kb`: adds `KB:`, `PWR:`, `☀:` (backlight, `I3STATUS_KB_SYSFS` for tests) and `VPN:`
  (NetworkManager `vpn`/`wireguard` connections via `nmcli`, Tailscale via
  `tailscale status --json` BackendState) blocks and
  click handling around i3status.
- lightdm on Fedora/EL does not source `~/.xprofile`; the xinitrc.d hook does.
- Language: `.xprofile` exports `LANG=en_US.UTF-8` before i3. lightdm sets
  LANG from the AccountsService language, which came back as `de_DE.utf8`
  after `SetLanguage en_US.UTF-8` (greeter suspected); arandr, pavucontrol
  and blueman were German. Test: `test/xprofile/test.sh`.
- Qt scaling: `.xprofile` exports `QT_SCALE_FACTOR=Xft.dpi/96` and
  `QT_FONT_DPI=96`. Qt 6 already scales by `Xft.dpi` (alone, QT_SCALE_FACTOR
  doubles it to 2.25); Qt 5 (Resolve bundles 5.15) scales only fonts by it.
  Measured with PyQt5/PyQt6 `devicePixelRatio`/`logicalDotsPerInch`.
- `.xprofile` starts `i3-session.target` (`.config/systemd/user/`, linked);
  it binds `graphical-session.target`, which xdg-desktop-portal requires since
  Fedora 45. The i3 exit binding stops it. Without it the portal does not
  start and Firefox ignores `theme`.
- Scale per monitor setup: X has one Xft.dpi for all screens. autorandr's
  global hook `.config/autorandr/postswitch` sets Xft.dpi from the
  profile's `xft-dpi` file (`~/.config/autorandr/<profile>/xft-dpi`), else
  from `~/.Xresources`, and restarts i3 in place when it changed (the bar
  reopens on the output event at the new height). Laptop desk: profile
  `desk`, 120 (1.25x; 32" 4k DP-2 and eDP-1 at scale 1, the 1440p DP-1
  `--scale 1.25`); elsewhere 144. `.xprofile` runs autorandr before it
  computes the Qt scale. Running apps keep their DPI; `autorandr --load`
  of the current profile skips hooks ("Config already loaded").
- Media keys (volume and mic with amixer, brightness with brightnessctl,
  players with playerctl) are bound in the i3 config alone: X lets one
  client grab a key, and a second key daemon (xbindkeys) took them from i3;
  its brightness binds needed sudo, which has no password prompt from a
  hotkey. Test: `test/media-keys/test.sh` (no other grabber). The sway
  config binds the same keys.
- Key repeat is set in `xorg-conf/50-keyboard-repeat.conf`; `xset r rate` does
  not reach the xremap device.
- Idle: `bin/idle-timeout start` (run by `.xprofile` and
  `sway-autostart`) starts the session's idle daemon, xidlehook or
  swayidle (stopping the old one with `pkill-display`, detached with
  `setsid -f`; none in xrdp), with the times of `~/.config/idle.conf`
  (written from the `IDLE_*` settings; `check_idle_settings` needs suspend
  > lock, test `test/idle-settings/test.sh`) or the override that
  `idle-timeout set LOCK [SUSPEND]` keeps in `$XDG_STATE_HOME/idle-timeout`
  (bootstrap leaves it alone; `reset` removes it). `set` restarts the
  daemon of the calling session; from a tty it applies at the next login.
  Bare `idle-timeout` shows the times in use.
  caffeinate disables its timers again every interval, as a restart turns
  them on. Test: `test/idle-timeout/test.sh`. xidlehook (cargo, desktop) runs both
  timers, `--not-when-audio --not-when-fullscreen --detect-sleep`: timer 0
  `loginctl lock-session` after the lock minutes, timer 1 `systemctl
  suspend` after the difference (timers chain). Socket
  `$XDG_RUNTIME_DIR/xidlehook.sock`; `caffeinate` disables timer 1 (with
  `display` all) through `xidlehook-client`. `xss-lock` (`pwr lock
  --nofork`) is only the locker (before suspend, on lock-session); `xset s
  off`, because it would lock on X's timer during video. Replaced xautolock:
  in i3 nothing implements Firefox's idle inhibit (no
  `org.freedesktop.ScreenSaver`, no GNOME session manager). xidlehook's last
  release is 0.10.0 (2021); links libxcb and libpulse. One crate, two
  binaries: `xidlehook-client --version` prints the crate name (`xidlehook
  0.10.0`), so verify.sh matches the version only; a missing client
  installs the crate again. autorandr runs before i3.
- What blocks idle (2026-12-06): `bin/idle-why` (both desktops) lists
  what keeps the session from locking or suspending, by what the daemon
  obeys: this session's swayidle/xidlehook and its timeouts (read from
  `/proc/<pid>/cmdline`, session by environ as `pkill-display`), logind
  block inhibitors (`idle`: swayidle 1.9 turns off every timeout while
  `BlockInhibited` has it, xidlehook ignores it; `sleep`: `systemctl
  suspend` refused; `handle-lid-switch`), uncorked audio streams
  (sway-audio-idle-inhibit 0.2.0: playback and recording with a client;
  xidlehook `--not-when-audio`: playback only, any), windows (sway
  `inhibit_idle` in the tree; X: any `fullscreen_mode` window, xidlehook
  checks every window's `_NET_WM_STATE`), disabled xidlehook timers
  (`xidlehook-client query`, Rust Debug output), `CanSuspend`, the lid
  action (Docked, then external power). Without SWAYSOCK and DISPLAY
  (ssh) it takes the session of the user's swayidle or xidlehook. `input
  [SECONDS]` counts `libinput debug-events` per device (input group;
  `timeout -s INT`; the first second is the starting Enter's key-up).
  Found on the P14s (2026-12-06): Firefox started speech-dispatcher
  (`--spawn`) at its start, and its fallback module `sd_dummy` kept an
  uncorked, silent playback stream open for days, so a running
  sway-audio-idle-inhibit never let the session lock; it ran only because
  that stream's late start had crashed the inhibitor (see its patch).
  Fixed with `media.webspeech.synth.enabled` false (`firefox/dotfiles.cfg`;
  no read-aloud in Firefox). Test: `test/idle-why/test.sh` (stubs, fake
  `/proc` through `IDLE_WHY_PROC`).
- `pwr lock|sleep|hibernate|performance|balanced|battery|mode`. Modes use
  busctl `org.freedesktop.UPower.PowerProfiles` (tuned-ppd).
  `power-mode-auto` selects performance on AC and balanced on battery (not power-saver: unusably slow, the user, 2026-12-05), only
  when the AC state changed since its last run (`/run/power-mode-auto/ac`), so
  a replayed udev event keeps a mode set with `pwr`. It also starts
  `nvidia-powerd` (Dynamic Boost, where its unit exists) on AC and stops it
  on battery (`--no-block`; the unit is ordered after it, so a boot on
  battery stops it). 2026-11: on battery it was a top wake-up source, and
  is reported to keep the GPU from runtime D3. The udev rule fires on a
  change of any power supply (2026-12-05): the P14s Gen 6 (kernel 7.2)
  sends no uevent for the AC adapter (`Mains`) on plug or unplug, only for
  `BAT0` and the `ucsi-source-psy-*` USB-C supplies, by when `AC/online`
  has changed (checked with `udevadm monitor`); the `Mains`-only rule
  never fired. Battery level events start the service too, which then
  changes nothing. Test: the rule block of `test/power-mode/test.sh`
  (`udevadm test --extra-rules-dir` on the machine's supplies).
  ThinkPad Fn+L/M/H (2026-12-14) set the firmware's ACPI platform profile;
  tuned-ppd's `sysfs_acpi_monitor=true` (Fedora's `/etc/tuned/ppd.conf`,
  not managed by bootstrap) follows it to the whole `pwr` mode, so the bar
  shows it (Fn+L is the full `powersave`: turbo off). Keep it so (the
  user's choice): with the monitor off, Fn+L would change only the
  firmware's power limits and fans, unseen. `balanced-battery` is no mode
  of its own: ppd.conf's `[battery]` section maps `balanced` to it on
  battery.
- Fans: `bin/fan [show]|max|auto` (thinkpad_acpi, `/proc/acpi/ibm/fan`,
  through sudo unless writable). `max` = `level full-speed` then
  `watchdog 120` (the driver's maximum): without a further command the
  firmware takes over after 120 s, so a forgotten max (or a fixed level
  under load) cannot stay; run it again to extend. `auto` = `level auto`,
  `watchdog 0`. Never `disengaged` (beyond the rating, unmonitored).
  Levels need `fan_control=1` (`modprobe-conf/thinkpad-fan.conf`, read at
  module load; before it the module option was `N` and writes failed);
  `fan` says so when it is off. The P14s Gen 6 has two fans (hwmon
  `fan1_input`, `fan2_input`); `level` sets both. Test:
  `test/thinkpad-fan/test.sh` (bootstrap function with a fake DMI, the
  script with fake proc/sysfs and a sudo stub).
- Sleep hook: only LNXPWRBN, PNP0C0C, intel-hid and intel-vbtn may wake,
  plus e1000e (the I219-LM): with its wakeup disabled, or Wake-on-LAN off
  (`ethtool wol d`), e1000e leaves it powered in suspend (`GBE_PGD0_PG_STS`
  unmet in `pmc_core/substate_requirements`) and the SoC gets no S0ix:
  2026-11-24, P14s Gen 6 on battery, 0 s of 60 s, 48 s with wakeup and
  `wol g`; overnight it drew 0.8 W (10 % in 9 h). So a magic packet on a
  wired network can wake it. Check S0ix over a sleep with the delta of
  `/sys/kernel/debug/pmc_core/slp_s0_residency_usec` (root);
  `suspend_stats/total_hw_sleep` stays 0 on this machine. On AC the
  USB-C charger also kept S0ix off in a test.
- VMware sleep hook (`vmware-suspend`, `pre`): `runuser -u <owner> -- vmrun
  -T ws suspend <vmx> hard` for each `vmware-vmx` (vmx path = last argument),
  60 s timeout each. Cause: at resume from s2idle the host TSC has counted
  the sleep and CLOCK_MONOTONIC has not; vmx logs `PTSC: using reference
  clock` and the guest stays slow until the vmx process restarts (a guest
  reboot does not). No vmx setting found that avoids it. The user resumes
  the VM by hand. Encrypted VMs (vTPM): vmrun reads the password from stdin
  (only other way: `-vp`, visible in `ps`); the hook pipes in
  `/etc/vmware-suspend/<vmx name>.pw` (root, 0600, made by hand, the user's
  choice), else `/dev/null`. vmrun reads stdin: never let it inherit a loop's.
  Fedora hibernation: zram swap only, and Secure Boot lockdown blocks it.

## sway (desktop-wayland)

- Session: lightdm, entry "Sway (dotfiles)" -> `/usr/local/bin/sway-session`
  (exports LANG=en_US.UTF-8, the XDG desktop/session variables, Electron
  and Java hints, `GSK_RENDERER=ngl` (GTK 4's default Vulkan renderer
  enumerates every Vulkan driver, which wakes the runtime-suspended NVIDIA
  GPU: sway-easyfocus took 1.5 s to show its labels, 0.05 s with ngl,
  2026-11-20), `__EGL_VENDOR_LIBRARY_FILENAMES` = Mesa's `50_mesa.json`
  where `10_nvidia.json` exists (also in `.xprofile`; glvnd loads every EGL
  vendor at the first EGL call, NVIDIA's wakes the GPU: 1.5 s, measured
  2026-11-21; Electron, Firefox, Alacritty, Xwayland had it loaded;
  `GLVND_EGL_VENDOR_DIR` for tests), `VK_LOADER_DRIVERS_DISABLE='*nvidia*'`
  where `nvidia_icd*.json` exists (also in `.xprofile`; the Vulkan loader
  loads every driver on `vkCreateInstance`, NVIDIA's wakes the GPU; 2026-11-22
  VMware Workstation's renderer `mksSandbox` was a compute process on it,
  the GPU woke 1-3 times a minute and the guest felt slow; Mesa's Intel
  and llvmpipe stay, unlike `VK_DRIVER_FILES` with Intel's file;
  `VULKAN_ICD_DIR` for tests; checked with a ctypes device list: no
  NVIDIA device and no NVIDIA library mapped), offload: `env -u
  __EGL_VENDOR_LIBRARY_FILENAMES -u VK_LOADER_DRIVERS_DISABLE
  __NV_PRIME_RENDER_OFFLOAD=1 PROGRAM`, `DISPLAY` and
  `WLR_BACKENDS` for xwayland-satellite (see
  below); not `QT_QPA_PLATFORM`: Qt picks Wayland from
  `XDG_SESSION_TYPE`, and old bundled Qt 5 aborts on a list). lightdm runs
  Wayland sessions through `/etc/X11/xinit/Xsession` too, so
  `xinitrc-d/90-xprofile.sh` skips `~/.xprofile` when `XDG_SESSION_TYPE` is
  `wayland`. lightdm sets `XDG_SESSION_DESKTOP` to the entry's file name.
- `.config/sway/config` is the i3 config ported; order: dark color
  defaults, the input blocks, `include ~/.config/sway.d/*.conf` (so
  `kb.conf` wins over the default `xkb_layout de`), the rest, `exec
  ~/bin/sway-autostart`, `include ~/.config/sway-bar.d/*.conf` (swaybar,
  linked only without eww). Colors only in top-level lines: `bin/theme`
  sets the variables at runtime and runs those lines again, without
  `reload` (a sway 1.12 reload drops runtime output and input settings:
  kanshi's layout, touchpad tapping; an `exec_always` runs `kanshictl
  reload` and `touchpad restore` after each reload). Over IPC sway strips
  the quotes of `bindsym` arguments, so a color in a binding is
  `--opt=$var`, never a quoted shell word that starts with `#` (a comment
  once unquoted; sway-easyfocus got no colors so). Differences from i3: fuzzel
  (`$mod+i`), `clip-pick` (`$mod+c`, cliphist), sway-easyfocus (`$mod+g`), swaytiles (`$mod+t`
  layout menu, `$mod+Shift+Return` swap with the master),
  wdisplays (XF86Display), `$mod+Shift+a` reloads, swaynag exit,
  `Ctrl+Alt+BackSpace` exits.
- Workspace mode (both desktops, 2026-11-24): `$mod+w`, then the Bone 2
  home-row key below a digit (`c t i e o b n r s g` = 1 ... 0, the
  finger of `$mod+digit`) goes to workspace number 1 ... 10, with Shift
  moves the window there; each key ends the mode, as do Return, Escape
  and `$mod+w`. The mode's name is the key map (`1c 2t 3i 4e 5o 6b 7n 8r
  9s 0g`): eww's `scripts/i3-workspaces` (also subscribed to mode
  events) gives each numbered workspace `key` (the key of its last digit;
  `keymap` true while such a mode is on), and the bar draws it right after
  the number ("4e", "3i: web"; class `ws-key`, the mode colors) instead of
  the mode label. Only existing workspaces are in the bar, so only they
  show a key. The key must come with the list: eww does not update widgets
  inside a `for` when another variable changes (a separate `i3_mode`
  JSON never showed; the resize label outside the `for` did). Wrongly
  blamed on repainting first (2026-11-24): `output * dpms on` after each
  mode change only seemed to help (its output event makes `bar watch`
  reopen the bars), flickered the screen and looped every 2-3 s. For the
  far digits (the user: hard to reach). Other options weighed: Bone 2's
  level-5 numpad (three-key chord, absent on firmware-Bone 2 keyboards), swayr
  (window switcher, one more cargo tool), workspace groups (no custom
  names).
- Workspaces switch only with `$mod+digit` (`$mod+Shift+digit` moves), in
  both desktops: Ctrl+digit (physical Alt+digit after the swap) goes to the
  application. Before, sway bound `Ctrl+N` and xremap mapped it to Super.
- No xremap on sway: `xkb_options ctrl:swap_lalt_lctl` (applies to new
  keyboards too). sway applies `input type:...` settings, also runtime
  `swaymsg input` ones, to devices plugged in later: no `input-restore`.
- `bin/sway-autostart` is the `.xprofile` of sway: imports
  `WAYLAND_DISPLAY SWAYSOCK XDG_CURRENT_DESKTOP XDG_SESSION_TYPE DISPLAY`
  into systemd and D-Bus, starts `sway-session.target` (graphical-session
  for xdg-desktop-portal), `try-restart xdg-desktop-portal` (also in
  `.xprofile`; 2026-11-26: a portal left from an earlier sway session kept
  its environment and had lost its wlr backend with the old sway, so
  `ScreenCast.AvailableSourceTypes` was 0 and OBS had no screen capture;
  the portal picks backends only at start), theme restore, `kb de`, kanshi (only with
  `~/.config/kanshi/config`), swayidle, sway-audio-idle-inhibit, `wl-paste
  --watch cliphist store`, xwayland-satellite (where no X server listens
  on `DISPLAY`), the bar, blueman-applet, lxpolkit. A watcher
  stops the target and removes the variables when sway ends (D-Bus gets
  empty values): the user manager outlives a logout while ssh or lingering
  keeps it, and a later i3 login would see `SWAYSOCK`.
- Session detection in every script: `SWAYSOCK` before `DISPLAY` (set in
  sway too: `sway-session`, or sway's Xwayland). Per-session keys use `WAYLAND_DISPLAY` (state
  files, eww's config directory `$XDG_RUNTIME_DIR/eww/wayland-N`,
  `pkill-display`). `bin/wm-msg` runs `swaymsg` in sway, else `i3-msg`.
- Idle: swayidle timeouts count from the last input (not chained):
  `loginctl lock-session` after IDLE_LOCK_MINUTES, `systemctl suspend`
  after IDLE_SUSPEND_MINUTES; `lock` and `before-sleep` run `pwr lock`
  (swaylock). `inhibit_idle fullscreen` for all windows.
  `caffeinate` takes a logind inhibitor (`systemd-inhibit --what=sleep`,
  with `display` also `idle`); swayidle honours it, and `pwr sleep` is
  refused meanwhile (lid close still suspends).
- Bar: the same eww config (Wayland properties `:exclusive`, `:focusable`,
  `:namespace` next to the X11 ones). On sway: 23 logical px high (sway
  scales), tray on the first active output, `small=true` (8pt instead of
  10pt, class `small`) on outputs at scale 1 below 4k (conventional
  ~110 ppi screens, where a logical pixel is larger than on the 4k
  monitor; sway's IPC has no physical size, so mode and scale decide;
  optional window arg `?small`, not passed on X), `bars_ok` checks that each
  output's workspace rect starts one bar height below the output top
  (assumes no top gaps).
- Keyboard: `xkb/symbols/bone2` (one group, eight levels; Neo Mod3 =
  level 3, Mod4 = level 5; name "Bone 2 (dotfiles)"); libxkbcommon finds it
  in `~/.config/xkb`. Differences from the X keymap: Mod4+Space gives 0,
  Mod4+Return KP_Enter, Mod4 on the keypad navigation, both orders lock
  Mod4, no mouse keys; the Neo Mod4 lock uses the NumLock modifier (do not
  set `xkb_numlock enabled`). `kb` on sway: `swaymsg input type:keyboard
  xkb_layout`, plus `~/.config/sway.d/kb.conf` for reloads.
- Monitors: kanshi profiles in `~/.config/kanshi/config` (the user's file,
  not in the repo); `kanshi-save NAME` writes the current outputs (matched
  by make, model, serial) and runs `kanshictl reload`.
- Slow scrolling under sway (2026-11, ThinkPad P14s Gen 6, Arrow Lake
  i915, kernel 7.2, sway 1.12, wlroots 0.20): mostly the `battery` power
  mode left on while on AC (`pwr performance` fixed it). Sway's log
  (`~/.xsession-errors`) also showed bursts of up to 91/s `Atomic commit
  failed: Device or resource busy` / `Page-flip failed on output eDP-1`
  (dropped frames), and the kernel logged `Selective fetch area
  calculation failed in pipe A` (PSR2 selective fetch). Turning PSR off
  at runtime (`echo 0x1 | sudo tee
  /sys/kernel/debug/dri/0000:00:02.0/i915_edp_psr_debug`, until reboot)
  left one more failure. Not made permanent, by the user's choice. If the
  failures come back: kernel option `i915.enable_psr2_sel_fetch=0`, or
  `i915.enable_psr=0` (`grubby --update-kernel=ALL --args=...`; a little
  more battery use). Xorg never hit it (no atomic page flips).
- wezterm on Wayland at scale 1.5 (nightly 20261108): a new tiled window
  draws only part of its area (the first buffer keeps a stale height or
  width; the rest shows swaybg's `#073642`) until the next repaint, e.g.
  a keypress. Under Xwayland (`enable_wayland = false`) it fills, but
  blurry. Upstream: issue #6463, fix PR #7966 (open in 2026-11): the
  window learns its scale after the first configure, the DPI change
  (96 -> 192) counts as "simple", and `apply_dimensions` resizes itself
  with `set_inner_size` to keep rows/cols, overriding sway's tile size;
  the PR adds `WindowState::TILED` so `can_resize()` is false when tiled.
  No config option avoids it (that path ignores
  `adjust_window_size_when_changing_font_size`); only scale 1 outputs,
  where the DPI stays 96, are spared.
- X11 programs: xwayland-satellite (patched build, see Package quirks), not
  sway's Xwayland, which draws X windows at scale 1 and lets sway scale
  them up (blurry at 1.5; VMware). Switch: `xwayland disable` in the sway
  config (sway reads it only at start; comment it out to go back).
  `sway-session` sets `DISPLAY` to the first display without
  `/tmp/.X11-unix/X<n>` or `/tmp/.X<n>-lock` (`X11_TMPDIR` for tests):
  sway has no command to set its environment, so bindings and fuzzel
  get it only from there. With `DISPLAY` set and no `WLR_BACKENDS`,
  wlroots 0.20 runs sway nested in that X server (backend.c) and fails, so
  the wrapper sets `WLR_BACKENDS=libinput,drm` (what autodetect picks on a
  console; the caller's value stays). Children inherit it: a nested
  wlroots compositor or `sway -C` in the session needs `env -u
  WLR_BACKENDS`. With sway's Xwayland on, sway replaces `DISPLAY`.
  `sway-autostart` starts satellite when no socket exists for `DISPLAY`
  (else it merges `Xft.dpi: 96` for sway's Xwayland) and waits up to 5 s
  for the socket before lxpolkit. Satellite facts (source v0.8.3):
  app_id = WM_CLASS class (instance is lost: `instance=` and `class=`
  rules match only on sway's Xwayland); X screen in output pixels; global
  scale = smallest output scale; Xft.dpi (XSETTINGS `Xft/DPI` and the
  `RESOURCE_MANAGER` line) = scale x 96, set from the integer
  `wl_output.scale` (2 at 1.5) until an X window gets the fractional
  scale (then 144); `Gdk/WindowScalingFactor` = int(scale), so GTK 3
  X11 apps get 1.5x text and 1x widgets. No keyboard-shortcuts-inhibit:
  sway keeps `$mod` keys while a VMware guest has the focus. Open
  upstream: #194 (blurry cursor at 200%), #371 (popups off by the title
  bar height), PR #420 (relative pointer scaling). `test/sway/test.sh`
  runs it (output pixels, Xft.dpi 144, app_id), the switch, and the whole
  session (wrapper, real sway-autostart, `swaymsg exec xterm`).
- Xwayland DPI (sway's own Xwayland): sway scales X windows by the output
  scale, so `sway-autostart` loads `Xft.dpi: 96` with `xrdb -merge`
  (package `xrdb`). Without any resources Xlib reads `~/.Xdefaults` (the
  repo's legacy file, `Xft.dpi: 192`, copied by `setup.sh`), and VMware
  Workstation's GTK 3 text came out 2x on top of the scale (icons normal).
- Proton Mail (Electron, Chromium 150; 2026-12-10) runs through X11
  (xwayland-satellite): Chromium's Wayland touchpad scrolling goes much
  further per swipe than other toolkits (upstream: Chromium issue
  425717219, a fix in 143 was reverted), has no flag in this build
  (`WaylandUnscaledTouchpadScrolling` is not in the binary) and no
  multiplier; sway's `scroll_factor` is per device. Under X11 it is
  usable at touchpad 0.3 (the user). No fling there; the clipboard as
  every satellite client (only with focus). The entry is a copy of the
  package's: compare after Proton Mail updates.
- Known gaps: with sway's Xwayland, X11 apps (Qt 5, DaVinci Resolve) are
  blurry at a fractional scale; no xrdp (it stays with the i3 session); no
  mouse keys. lxpolkit (GTK 2) runs on X11.

## tmux and wezterm

- tmux: one config per tmux version; a version bump needs a new
  `tmux/tmux_linux_<ver>/` directory. `prefix T` runs
  `.tmux/custom/toggle-dark-mode`. tpm is pinned (`TPM_REF`); the `@plugin`
  lines are not. `setup_tmux_plugins` runs tpm's `install_plugins` in a
  private server (`env -u TMUX`, own `TMUX_TMPDIR`): tpm reads its plugin
  path from the server, and in a server without tpm loaded it aborted
  ("Tmux Plugin Manager not configured"). Then it runs `source-file
  ~/.tmux.conf` in a running server of the same version, which loads new
  plugins. A failed
  install warns with tpm's output. Test: `test/tmux-plugins/test.sh`.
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
  tmux-flash; both configs bind it to `prefix F`, tests move a floating
  pane with `F 4` / `F 1`), `prefix T` (hidden by the theme toggle), `prefix Tab`/`BTab`
  (switch-mode), `*` (floating pane), `@`. macOS only:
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

## Shell

- fzf CTRL-T: `.zshrc` sets `FZF_CTRL_T_COMMAND` to `fzf-cache show` and binds
  `load:unbind(load)+reload-sync(fzf-cache update ...)`. `fzf-cache` refreshes
  in its own process group (fzf kills the reload group), locks per directory
  and command, and prunes caches older than `MAX_AGE_DAYS`.
- Clipboard in zsh (vi mode `y`/`Y`/`p`, fzf's CTRL-Y): `bin/pbcopy` and
  `bin/pbpaste` (`--primary`), scripts, not zsh functions or aliases: fzf
  runs CTRL-Y with `$SHELL -c`, which reads no .zshrc. They decide at each
  call, `WAYLAND_DISPLAY` (wl-copy/wl-paste) before `DISPLAY` (xclip),
  else tmux's buffer; `.zshrc` keeps `_clip_paste` (p). Under sway `DISPLAY` is
  xwayland-satellite's, whose X clipboard did not hold what Wayland
  programs copied: xclip printed nothing and succeeded, so `p` pasted
  nothing. An empty clipboard falls back to the primary selection, then
  zsh's CUTBUFFER. Test: `test/zsh-clipboard/test.sh` (stubs). `~/.zshrc`
  is a rendered copy: changes need bootstrap (`write_zshrc`).
- less keys: `.lesskey` (source format; Bone 2: `b`/`s` scroll left/right,
  `n`/`r` a line, `(`/`)` a page, `?`/`-` next/previous match), linked on
  every machine (`install_lesskey`). less 582+ reads `~/.lesskey`
  (`$XDG_CONFIG_HOME/lesskey` or `~/.config/lesskey` first) and ignores
  `~/.less`; older less (AL2: 458) reads only the binary `~/.less`, so
  `install_lesskey` runs `lesskey` there (`LESSKEY_SOURCE_MIN_VERSION`).
  Fedora's less has no `lesskey` program. `less` is in every distro's
  package list (minimal images lack it). Test: `test/lesskey/test.sh`.
- `.zshrc` loads the oh-my-zsh `direnv` plugin only when `direnv` is on
  PATH (`${commands[direnv]:+direnv}` in `plugins`): without the devtools
  category the plugin printed a warning in every shell. `verify.sh` checks
  `zsh -i` for it.
