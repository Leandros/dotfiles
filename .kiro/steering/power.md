---
inclusion: fileMatch
fileMatchPattern: ["bin/idle-timeout", "bin/idle-why", "bin/pwr", "bin/fan", "bin/caffeinate", "power-mode/**", "system-sleep/**", "logind-conf/**", "modprobe-conf/**", "pam-conf/**", "test/idle-timeout/**", "test/idle-why/**", "test/idle-settings/**", "test/caffeinate/**", "test/power-mode/**", "test/pwr-lock/**", "test/thinkpad-fan/**", "test/system-sleep/**", "test/nvidia-power/**", "test/lock-pam/**"]
paths: ["bin/idle-timeout", "bin/idle-why", "bin/pwr", "bin/fan", "bin/caffeinate", "power-mode/**", "system-sleep/**", "logind-conf/**", "modprobe-conf/**", "pam-conf/**", "test/idle-timeout/**", "test/idle-why/**", "test/idle-settings/**", "test/caffeinate/**", "test/power-mode/**", "test/pwr-lock/**", "test/thinkpad-fan/**", "test/system-sleep/**", "test/nvidia-power/**", "test/lock-pam/**"]
---

# Idle, power and sleep (both desktops)

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

## Package quirks

- tuned-ppd: `dnf install --allowerasing` replaces power-profiles-daemon.
  Skip if `tlp` is installed.

## Idle, power, sleep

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
  them on. `start display-off` (sway; 2026-12-22): the suspend timeout
  becomes `swaymsg "output * power off"` with `resume` power on (quoted:
  swayidle runs it in sh); X keeps its timers (DPMS blanks on its own).
  `caffeinate display-off` (the user: the display never slept with
  caffeinate, as in sway only the suspend turns the outputs off): sleep
  inhibitor as without an argument, `idle-timeout start display-off`
  first, and on exit `idle-timeout start` and `output * power on` (a
  signal can end it while the outputs are off). An `idle-timeout set`
  meanwhile brings back the normal swayidle: the display stays on until
  caffeinate starts again. Each power change is an output event: `bar
  watch` reopens the bars once at blanking and once at wake (no loop).
  `idle-why` shows "display off after N min" and names it as the reason
  for no idle suspend. Edit `bin/caffeinate` through a new file and `mv`:
  a running caffeinate (bash reads scripts as it goes) keeps its inode. Test: `test/idle-timeout/test.sh`. xidlehook (cargo, desktop) runs both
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
  that stream's late start had crashed the inhibitor (see its patch in `sway.md`).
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

## System files

- `pam-conf/{swaylock,i3lock}` (`/etc/pam.d/`, `install_lock_pam`): i3lock
  with the Xorg desktop, swaylock with sway; replace the packages' `auth
  include login`, updates leave `.rpmnew`. Password before fingerprint
  (2026-11-30): `system-auth` (authselect `with-fingerprint`) runs
  `pam_fprintd` first, and the lockers start PAM only after Enter with the
  typed password, so a password waited up to 30 s (pam_fprintd's `timeout`) on
  "verifying". Now `pam_unix`, then `-auth pam_fprintd timeout=10`
  (fingerprint: Enter on the empty field, then the sensor; a wrong password
  waits 10 s or a finger). Bypasses system-auth: authselect features
  (faillock, sssd) do not reach the lock screens. Test:
  `test/lock-pam/test.sh` (pamtester in fedora:45, pam_fprintd swapped for a
  pam_exec stub).
- `modprobe-conf/nvidia-power.conf` (`/etc/modprobe.d/`): only with an NVIDIA
  display controller: PCI vendor `0x10de`, class `0x03*`; options: S0ix power
  management, runtime D3 (`NVreg_DynamicPowerManagement=0x02`), video memory
  saved to `/var/tmp` across suspend (`PreserveVideoMemoryAllocations`,
  `TemporaryFilePath`); `install_nvidia_power` also enables the driver's
  `nvidia-suspend`/`nvidia-resume`/`nvidia-hibernate` units where installed:
  `PreserveVideoMemoryAllocations` needs them; test
  `test/nvidia-power/test.sh`; applies after reboot; `restorecon` on every
  run, also when the file is current: a copy made by hand kept `user_home_t`,
  which SELinux keeps from `systemd-modules-load`.
- `modprobe-conf/thinkpad-fan.conf` (`/etc/modprobe.d/`): ThinkPads only:
  `is_thinkpad`, DMI `product_version`; `options thinkpad_acpi fan_control=1`
  for `bin/fan`; applies after reboot; same `install_modprobe_conf` as
  nvidia-power.conf: install, then `restorecon` on every run.

## Tests

- `test/caffeinate/test.sh`, `test/system-sleep/power-button-wake.sh`,
  `test/system-sleep/vmware-suspend.sh`.
