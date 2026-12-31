---
inclusion: fileMatch
fileMatchPattern: [".config/sway/**", ".config/fuzzel/**", ".config/sway-easyfocus/**", ".config/systemd/user/sway-session.target", ".config/systemd/user/swaytiles.service", "wayland-session/**", "xkb/**", "bin/sway-autostart", "bin/wm-msg", "bin/kanshi-save", "bin/clip-pick", "bin/vmware-ungrab", "bin/kb", "patches/sway-*", "patches/swaytiles-*", "patches/xwayland-satellite-*", "firefox/**", "applications/**", "test/sway/**", "test/sway-*/**", "test/swaytiles/**", "test/xwayland-satellite-patch/**", "test/vmware-ungrab/**", "test/wm-msg/**", "test/kanshi-save/**", "test/clip-pick/**", "test/xkb-bone2/**", "test/xkb-usuml/**", "test/firefox-prefs/**", "test/proton-mail-desktop/**", "test/touchpad/**", "test/mouse-accel/**"]
paths: [".config/sway/**", ".config/fuzzel/**", ".config/sway-easyfocus/**", ".config/systemd/user/sway-session.target", ".config/systemd/user/swaytiles.service", "wayland-session/**", "xkb/**", "bin/sway-autostart", "bin/wm-msg", "bin/kanshi-save", "bin/clip-pick", "bin/vmware-ungrab", "bin/kb", "patches/sway-*", "patches/swaytiles-*", "patches/xwayland-satellite-*", "firefox/**", "applications/**", "test/sway/**", "test/sway-*/**", "test/swaytiles/**", "test/xwayland-satellite-patch/**", "test/vmware-ungrab/**", "test/wm-msg/**", "test/kanshi-save/**", "test/clip-pick/**", "test/xkb-bone2/**", "test/xkb-usuml/**", "test/firefox-prefs/**", "test/proton-mail-desktop/**", "test/touchpad/**", "test/mouse-accel/**"]
---

# sway (desktop-wayland)

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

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
  package's: compare after Proton Mail updates. The entry
  (`applications/proton-mail.desktop`) shadows the package's entry (same file
  ID) with `--ozone-platform=x11`, `TryExec` hides it without the app
  (installed by hand). Test: `test/proton-mail-desktop/test.sh`.
- Known gaps: with sway's Xwayland, X11 apps (Qt 5, DaVinci Resolve) are
  blurry at a fractional scale; no xrdp (it stays with the i3 session); no
  mouse keys. lxpolkit (GTK 2) runs on X11.

## Package quirks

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
    mousemove`). No corner free (VMware in fullscreen covers the screen;
    2026-12-31, it had done nothing, so fullscreen kept the grab and synced
    no clipboard): XTest Ctrl+Alt press and release, VMware's default
    release hotkey (`pref.keyboardAndMouse.vmHotKey` unset); without a grab
    the focused X window gets two bare modifiers.
    Test: `test/vmware-ungrab/test.sh` (fake swaymsg; Xvfb in fedora:45
    with a grabbing client; full-screen client sees the keys).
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

## Tests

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
