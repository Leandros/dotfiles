# Dotfiles: context for changes

Read before changes to `bootstrap.sh`, its tests, or any tool config. The
`AGENTS.md` rules also apply; this file does not repeat them.

## Workflow

- The user commits. Do not commit. Commit subjects in the log are short,
  lower case, imperative ("install arandr and autorandr").
- Red/green: write or extend a test, see it fail, then change the code.
- Never edit `README.md`: it is the user's. Features, tests and their context
  go into the steering: the area's topic file (see Topic files), else this
  file.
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

## Topic files

Details per area are in `.kiro/steering/<topic>.md`. Kiro loads one when a
read file matches its `fileMatchPattern` (V3 engine only; V2, the default
of `kiro-cli chat --no-interactive`, does not). Claude Code loads them
through the links in `.claude/rules/` (`paths`). Before a change in an area
(its `bootstrap.sh` functions, configs, scripts or tests), read its file
if it is not in context.

| File | Area |
|---|---|
| `bootstrap-tools.md` | CLI and dev tool installs: KVM/libvirt, gdb and lldb, mosh, tree-sitter, yazi, man pages and zsh completions, difftastic, gh, AWS CLI, OpenTofu, Rust, rust-analyzer, sudo PATH, macOS and Homebrew; lspmux check |
| `desktop.md` | both desktops: Zoom, RHEL 10 (GNOME apps, keyboard), Tailscale, blueman, Sunshine, ssh, Syncthing, EasyEffects, desktop apps, nmrs-gui, kmscon; shared i3/sway keys (screenshot, ws-pick, scratchpad, dropdown) |
| `power.md` | idle (idle-timeout, idle-why, caffeinate), pwr and power modes, tuned-ppd, fans, sleep hooks |
| `x11-i3.md` | i3 and X: kb, xremap, xrdp, two X sessions, floating windows, i3status, `.xprofile`, Qt and DPI scaling, autorandr, media keys; picom, lxpolkit, EL9 gaps, CopyQ, wmfocus, rrandr; X test recipe |
| `sway.md` | sway session, config, keyboard, kanshi, xwayland-satellite, Proton Mail; sway fork, touchpad and mouse curves, Firefox prefs, cliphist, sway-easyfocus, swaytiles, sway-audio-idle-inhibit; sway tests |
| `bar.md` | eww bar (X and sway), i3bar fallback |
| `nvim.md` | Neovim config, plugin pins, nvim tests |
| `terminals.md` | tmux, wezterm, Alacritty, ghostty, Rio, theme following, ssh and mosh theme |
| `shell.md` | zsh (fzf-cache, clipboard, direnv), less keys |

New topic file: front matter `inclusion: fileMatch`, and `fileMatchPattern`
and `paths` with the same list; a link
`.claude/rules/<topic>.md -> ../../.kiro/steering/<topic>.md`.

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
| `bin/delta-pager` | `~/bin`, link, devtools (`install_delta`); git's pager (`git/delta.gitconfig`) |
| `git/delta.gitconfig` | `~/.config/git/delta.gitconfig`, link, devtools (`install_delta`); `.gitconfig` includes it (git skips a missing include): `core.pager`, `interactive.diffFilter` (delta-pager), `[delta]` line numbers, navigate, side-by-side, zebra (moved lines), `delta tui`'s Bone 2 keys |
| `git/merge-zdiff3.gitconfig` | `~/.config/git/merge-zdiff3.gitconfig`, link, always where git is 2.35+ (`link_merge_zdiff3`); `.gitconfig` includes it after its `[merge]` (diff3) |
| `.lesskey` | `~/.lesskey`, link, always (`install_lesskey` in `link_dotfiles`); less < 582 also gets `~/.less` compiled by `lesskey` |
| `.clang-format`, `.uncrustify.cfg` | `$HOME`, links, always (`link_dotfiles`): the C-family formatters' defaults (`nvim.md`). `.uncrustify/` (`cxx.cfg`, `c.cfg`, `linux.cfg`, `csharp.cfg`) is not linked |
| `.gdbinit`, `.gdbinit.local`, `.gdb.py`, `.lldbinit` | `$HOME`, links, devtools (`install_debuggers`); `.gdbinit` sources the other two gdb files |
| `bin/{pbcopy,pbpaste}` | `~/bin`, links, Linux (macOS has its own) |
| `.config/{sway,fuzzel,sway-easyfocus}`, `.config/systemd/user/sway-session.target`, `xkb` (as `~/.config/xkb`) | `$HOME`, links, desktop-wayland only |
| `bin/{wm-msg,sway-autostart,kanshi-save,clip-pick,vmware-ungrab}` | `~/bin`, links; `wm-msg` also for desktop (the eww scripts and i3status-kb use it) |
| `bin/{sunshine-session,sunshine-pin}`, `.config/systemd/user/app-dev.lizardbyte.app.Sunshine.service.d/session.conf` | `~/bin`, `~/.config/systemd/user/...`, links, Fedora desktops (`install_sunshine`) |
| `wayland-session/sway-session` | `/usr/local/bin/sway-session` (root copy, 0755; the lightdm session's wrapper) |
| `wayland-session/swaytiles`, `.config/systemd/user/swaytiles.service` | `/usr/local/bin/swaytiles` (root copy, 0755; launcher of `/usr/local/lib/swaytiles/swaytiles.py`), user unit (link, enabled), desktop-wayland (`install_swaytiles`) |
| `firefox/autoconfig.js`, `firefox/dotfiles.cfg` | `/usr/lib64/firefox/defaults/pref/dotfiles-autoconfig.js`, `/usr/lib64/firefox/dotfiles.cfg` (root copies, 0644, desktop-wayland: `install_firefox_prefs`) |
| `.config/rio` | `~/.config/rio`, link, Linux desktops (Rio installed by hand) |
| `applications/proton-mail.desktop` | `~/.local/share/applications/proton-mail.desktop`, link, desktop-wayland (`link_wayland_dotfiles`; `sway.md`) |
| `.config/feh` | `~/.config/feh`, link, both desktops (`desktop.md`) |
| `.config/alacritty/{alacritty.toml,themes}`, `alacritty/linux.toml`, `bin/alacritty-theme`, `.config/systemd/user/alacritty-theme.service` | `~/.config/alacritty/{alacritty.toml,themes,linux.toml}`, `~/bin`, `~/.config/systemd/user`, links, both desktops (`install_alacritty`); `alacritty.toml` is shared with macOS (linked by hand there) |
| `.config/ghostty/{config,themes}`, `ghostty/linux.conf` | `~/.config/ghostty/{config,themes,linux.conf}`, links, Fedora desktops (`install_ghostty`); not linked on macOS (the user links it by hand there) |
| `wayland-session/sway-dotfiles.desktop` | `/usr/share/wayland-sessions/` (root copy, 0644; lightdm reads only `/usr/share`) |
| `~/.config/sway.d/` | real directory, never a link: `output.conf` (bootstrap), `theme.conf` (`bin/theme`), `kb.conf` (`bin/kb`) |
| `xkb/symbols/bone2` | generated from `.Xmodmap` by `xkb/xmodmap-to-xkb.py`; regenerate when `.Xmodmap` changes |
| `xkb/rules/evdev.xml` | user XKB registry: names `bone2` so GNOME lists it (RHEL 10 desktop apps) |
| `xkb/symbols/usuml` | hand-written: `us(basic)` plus ä ö ü (Shift: Ä Ö Ü) on right Alt + a, o, u (`level3(ralt_switch)`); for the ErgoDox, which sends US keys (2026-11-25) |
| `xorg-conf/*.conf` | `/etc/X11/xorg.conf.d/` (root copy) |
| `sshd-conf/50-color-scheme.conf` | `/etc/ssh/sshd_config.d/` (root copy, Linux, where sshd_config includes the directory; not AL2) |
| `pam-conf/{swaylock,i3lock}` | `/etc/pam.d/` (root copies; `power.md`) |
| `logind-conf/50-lid-suspend.conf` | `/etc/systemd/logind.conf.d/` (root copy, applies after reboot) |
| `modprobe-conf/nvidia-power.conf` | `/etc/modprobe.d/` (root copy, both desktops, NVIDIA only; `power.md`) |
| `modprobe-conf/thinkpad-fan.conf` | `/etc/modprobe.d/` (root copy, both desktops, ThinkPads only; `power.md`) |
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
- Categories: `basic` always; `devtools` (lazygit, gh, difftastic, delta, direnv, just, typst, stylua, uncrustify, cppman, aws, tofu,
  rust-analyzer, lspmux, codelldb, gdb, lldb, KVM/libvirt), `desktop` (the Xorg/i3 desktop) and `desktop-wayland`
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
  Rows are cut to the terminal width (`stty size` at each draw, `...` at
  the cut; 2026-12-31): a wrapped row took two lines, the redraw went up
  one per row and left copies of the rows above. Busybox `stty size`
  (the `bash:<ver>` images are Alpine) prints nothing at 0 rows, as
  `script`'s pty starts: the test sets `stty rows 24 cols 40`. The host
  has no `script`: run the test in fedora:45 (`util-linux-script`).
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

New tool: choose its category first. Version constant with URL, install
function with stamp, `step` (basic) or `category_step` in `run_all`,
`print_version` in `report` (in the category's block), `check_version` in
`verify.sh` (dev tools in `check_devtools`, plus an absence check in
`check_no_devtools`), the area's topic file.
New link or system file: install function, `check_link` or `cmp` check in
`verify.sh`, the area's topic file.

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
- Tests: `test/<name>/test.sh` (`ls test/`), most with stubs and fake sysfs.
  The topic files name each area's tests. Add new tests in this style.
- Docker pitfalls: `pkill -f` kills its own `bash -c`, use `pkill -x`. Root
  that reads another user's `/proc/*/environ` needs `--cap-add SYS_PTRACE`.
  A `-v` bind of a missing host path creates a root-owned directory there.
  The host has cgroup v1: only old systemd (AL2 image) boots as PID 1 in a
  `--privileged` container.
