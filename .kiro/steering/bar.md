---
inclusion: fileMatch
fileMatchPattern: [".config/eww/**", "bin/bar", "bin/i3status-kb", "bin/syncthing-status", ".config/i3/i3bar.conf", "test/eww/**", "test/eww-sway/**", "test/i3-bar/**", "test/syncthing-status/**", "test/i3status-kb/**"]
paths: [".config/eww/**", "bin/bar", "bin/i3status-kb", "bin/syncthing-status", ".config/i3/i3bar.conf", "test/eww/**", "test/eww-sway/**", "test/i3-bar/**", "test/syncthing-status/**", "test/i3status-kb/**"]
---

# Bar (eww, i3bar)

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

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
  resume, and the bar stayed gone). Log: `$XDG_RUNTIME_DIR/eww/<display>.log`
  (`wayland-1.log`, `display0.log`): the watcher's messages (timestamped:
  a daemon that does not answer, or does not come up) and the daemon's
  output. eww writes `~/.cache/eww/*.log` only when started from a
  terminal, so before (2026-12-29) a daemon that died across a resume
  left no core, no log and no message, and restarts failed for a minute
  unseen. Trimmed in place to its last quarter past `BAR_LOG_MAX_BYTES`
  (1 MiB; tmpfs), at each daemon start and alive check. Scripts in `scripts/`:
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
  NetworkManager VPN names (not NetBird's `wt0`), then `Tailscale:`
  (`tailscale ip`) and `NetBird:` (its own IPv4 and IPv6 without prefix
  length, jq over `netbird status --json`, only while connected).
  Never `:limit-width` in the bar: it turns on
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

## sway

- Bar: the same eww config (Wayland properties `:exclusive`, `:focusable`,
  `:namespace` next to the X11 ones). On sway: 23 logical px high (sway
  scales), tray on the first active output, `small=true` (8pt instead of
  10pt, class `small`) on outputs at scale 1 below 4k (conventional
  ~110 ppi screens, where a logical pixel is larger than on the 4k
  monitor; sway's IPC has no physical size, so mode and scale decide;
  optional window arg `?small`, not passed on X), `bars_ok` checks that each
  output's workspace rect starts one bar height below the output top
  (assumes no top gaps).

## Package quirks

- eww is built with default features (X11 and Wayland in one binary;
  gtk-layer-shell dev package on every desktop distro). The stamp is
  `$EWW_REF+wayland`, so machines with the X11-only build rebuild once.
  eww picks the backend at start from `XDG_SESSION_TYPE` and
  `WAYLAND_DISPLAY`; one yuck file holds both property sets.

## Tests

- `test/syncthing-status/test.sh`.
