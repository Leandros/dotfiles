#!/usr/bin/env bash
#
# Tests the eww bar scripts (.config/eww/scripts) and ~/bin/bar with stubs:
# status-blocks drops the i3bar framing and keys the blocks by name, block-click does i3status-kb's
# clicks, block-tooltips gives one block's text (battery, volume, VPN),
# net-info one JSON object per block, disk-info one entry per device, theme-mode and
# i3-workspaces follow changes, and bar opens one bar per output (tray on
# the primary one, height for Xft.dpi) and reopens them on output changes. cpu-info,
# cpu-usage and mem-info read fake /proc and /sys files. Under sway (swaymsg stub with
# answers of sway 1.12) the scripts and bar do the same through wm-msg.
#
# Usage: test/eww/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPTS="$HERE/../../.config/eww/scripts"
readonly BAR="$HERE/../../bin/bar"
readonly WM_MSG="$HERE/../../bin/wm-msg" YUCK="$HERE/../../.config/eww/eww.yuck"
readonly SCSS="$HERE/../../.config/eww/eww.scss"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" CALLS="$TMP/calls" HOME_DIR="$TMP/home"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then
        ok "$name"
    else
        fail "$name: want '$want', got '$got'"
    fi
}

# A stub that records "name args" and prints the file STUBS/name.out.
stub() {
    local name="$1" dir="${2:-$STUBS}"
    cat > "$dir/$name" <<EOF
#!/bin/sh
echo "$name \$*" >> "$CALLS"
[ -f "$STUBS/$name.out" ] && cat "$STUBS/$name.out"
exit 0
EOF
    chmod +x "$dir/$name"
}

# DISPLAY :7 and a runtime directory of the test: bar keeps its eww config
# per display there. Not sway: SWAYSOCK of the caller's session goes.
run() {
    env -u SWAYSOCK -u WAYLAND_DISPLAY HOME="$HOME_DIR" DISPLAY=:7 XDG_RUNTIME_DIR="$TMP/run" PATH="$STUBS:$PATH" "$@"
}

# A sway session: SWAYSOCK and WAYLAND_DISPLAY, and DISPLAY for Xwayland.
run_sway() {
    HOME="$HOME_DIR" DISPLAY=:7 WAYLAND_DISPLAY=wayland-1 SWAYSOCK="$TMP/sway.sock" \
        XDG_RUNTIME_DIR="$TMP/run" PATH="$STUBS:$PATH" "$@"
}

# swaymsg: answers from STUBS/swaymsg.<type> (pretty JSON, as swaymsg
# prints it; STUBS/swaymsg.<type>.once first, one time), the events of
# STUBS/swaymsg.events for subscribe, and commands are recorded. After a
# subscribe, sway is gone (get_version fails): the watchers end.
sway_stub() {
    cat > "$STUBS/swaymsg" <<EOF
#!/bin/sh
echo "swaymsg \$*" >> "$CALLS"
case "\$*" in
    "-t get_version")
        [ -e "$TMP/sway-gone" ] && exit 1
        echo '{"human_readable": "1.12", "variant": "sway"}' ;;
    "-t subscribe"*) touch "$TMP/sway-gone"; cat "$STUBS/swaymsg.events" ;;
    "-t "*)
        if [ -e "$STUBS/swaymsg.\$2.once" ]; then
            cat "$STUBS/swaymsg.\$2.once"
            rm "$STUBS/swaymsg.\$2.once"
        else
            cat "$STUBS/swaymsg.\$2"
        fi ;;
esac
exit 0
EOF
    chmod +x "$STUBS/swaymsg"
    rm -f "$TMP/sway-gone"
}

test_status_blocks() {
    # i3status-kb: header, "[", then status lines, later ones after ",".
    cat > "$HOME_DIR/bin/i3status-kb" <<'EOF'
#!/bin/sh
echo '{"version":1,"click_events":true}'
echo '['
echo '[{"name":"kb","full_text":"KB: de"}]'
echo ',[{"name":"kb","full_text":"KB: us"}]'
EOF
    chmod +x "$HOME_DIR/bin/i3status-kb"
    expect "status-blocks: one object per line, blocks by name" \
        '{"kb":{"name":"kb","full_text":"KB: de"}};{"kb":{"name":"kb","full_text":"KB: us"}}' \
        "$(run "$SCRIPTS/status-blocks" | paste -sd ';')"
    # Network and VPN names cut with "…": the wireless block at 20
    # characters, the VPN block at 24, others not; texts that fit stay.
    cat > "$HOME_DIR/bin/i3status-kb" <<'EOF'
#!/bin/sh
echo '{"version":1,"click_events":true}'
echo '['
echo '[{"name":"wireless","full_text":"W: 55% (Luke, I Am Your Fast Wi-Fi)"},{"name":"vpn","full_text":"VPN: ragnarlab-office-wireguard, Tailscale"},{"name":"time","full_text":"22:30 - Wed 02.12.2026 and some more"}]'
echo ',[{"name":"wireless","full_text":"W: 55% (Home)"},{"name":"vpn","full_text":"VPN: corp, Tailscale"}]'
EOF
    expect "status-blocks: long network and VPN names cut" \
        '{"wireless":"W: 55% (Luke, I Am…","vpn":"VPN: ragnarlab-office-w…","time":"22:30 - Wed 02.12.2026 and some more"};{"wireless":"W: 55% (Home)","vpn":"VPN: corp, Tailscale"}' \
        "$(run "$SCRIPTS/status-blocks" | jq -c 'map_values(.full_text)' | paste -sd ';')"
}

test_block_click() {
    stub kb "$HOME_DIR/bin"
    stub i3-msg
    stub pkill
    : > "$CALLS"
    run "$SCRIPTS/block-click" kb left
    expect "kb left: next layout, then redraw" "kb next;pkill -USR1 -x i3status" "$(paste -sd ';' "$CALLS")"
    : > "$CALLS"
    run "$SCRIPTS/block-click" kb right
    expect "kb right: previous layout" "kb prev;pkill -USR1 -x i3status" "$(paste -sd ';' "$CALLS")"
    : > "$CALLS"
    run "$SCRIPTS/block-click" wireless left
    expect "wireless: nmrs-gui through i3" "i3-msg -q exec --no-startup-id nmrs-gui" "$(cat "$CALLS")"
    : > "$CALLS"
    run "$SCRIPTS/block-click" volume left
    expect "volume: pavucontrol through i3" "i3-msg -q exec --no-startup-id pavucontrol" "$(cat "$CALLS")"
    sway_stub
    : > "$CALLS"
    run_sway "$SCRIPTS/block-click" wireless left
    expect "sway: nmrs-gui through sway" "swaymsg -q exec --no-startup-id nmrs-gui" "$(cat "$CALLS")"
    : > "$CALLS"
    run_sway "$SCRIPTS/block-click" volume left
    expect "sway: pavucontrol through sway" "swaymsg -q exec --no-startup-id pavucontrol" "$(cat "$CALLS")"
    : > "$CALLS"
    run "$SCRIPTS/block-click" time left
    expect "other blocks: nothing" "" "$(cat "$CALLS")"
}

test_block_tooltips() {
    cat > "$STUBS/upower" <<'EOF'
#!/bin/sh
case "$1" in
    -e) echo /org/freedesktop/UPower/devices/battery_BAT0 ;;
    -i) printf '  state:               discharging\n  energy-rate:         7.5 W\n  time to empty:       3.2 hours\n  capacity:            95%%\n' ;;
esac
EOF
    printf '#!/bin/sh\necho 100.64.0.1\n' > "$STUBS/tailscale"
    # `netbird status --json`: one line; the state from TMP/netbird.
    cat > "$STUBS/netbird" <<EOF
#!/bin/sh
printf '{"peers":{"details":[{"status":"Connected","netbirdIp":"10.213.0.9"}]},"daemonStatus":"%s","netbirdIp":"10.213.0.1/16","netbirdIpv6":"fd44::1/64"}\n' "\$(cat "$TMP/netbird")"
EOF
    echo Connected > "$TMP/netbird"
    # The default output among several sinks (pactl of PipeWire).
    cat > "$STUBS/pactl" <<'EOF'
#!/bin/sh
case "$*" in
    get-default-sink) echo alsa_output.speaker ;;
    "list sinks") printf 'Sink #1\n\tName: alsa_output.hdmi\n\tDescription: HDMI 1 Output\nSink #2\n\tName: alsa_output.speaker\n\tDescription: HD Audio Speaker\n' ;;
esac
EOF
    chmod +x "$STUBS/upower" "$STUBS/tailscale" "$STUBS/netbird" "$STUBS/pactl"
    mkdir -p "$TMP/sys/class/power_supply/BAT0"
    echo 80 > "$TMP/sys/class/power_supply/BAT0/charge_control_end_threshold"

    expect "battery tooltip" \
        "State:    discharging|Power:    7.5 W|Time to empty: 3.2 hours|Health:   95%|Limit:    80%" \
        "$(BLOCK_TOOLTIPS_SYSFS="$TMP/sys" run "$SCRIPTS/block-tooltips" battery | paste -sd '|')"
    # NetworkManager VPN and WireGuard connections by name (the bar cuts
    # the block at 24 characters); `nmcli -t` escapes ":" and "\".
    printf '#!/bin/sh\nprintf "%%s\\n" "Luke Wi-Fi:802-11-wireless" "ragnarlab\\\\:office:wireguard" "lo:loopback" "wt0:wireguard" "corp:vpn"\n' \
        > "$STUBS/nmcli"
    chmod +x "$STUBS/nmcli"
    # wt0: NetBird's interface, which NetworkManager lists too.
    expect "vpn tooltip: NetworkManager connections, Tailscale and NetBird" \
        "VPN: ragnarlab:office|VPN: corp|Tailscale: 100.64.0.1|NetBird: 10.213.0.1 fd44::1" \
        "$(run "$SCRIPTS/block-tooltips" vpn | paste -sd '|')"
    printf '#!/bin/sh\nexit 0\n' > "$STUBS/nmcli"
    echo Idle > "$TMP/netbird"
    expect "vpn tooltip: NetBird only while connected" "Tailscale: 100.64.0.1" "$(run "$SCRIPTS/block-tooltips" vpn)"
    expect "volume tooltip: the default output" "Output: HD Audio Speaker" "$(run "$SCRIPTS/block-tooltips" volume)"
    # One block asks only its own program.
    : > "$CALLS"
    for prog in upower tailscale netbird; do
        printf '#!/bin/sh\necho "%s $*" >> "%s"\n' "$prog" "$CALLS" > "$STUBS/$prog"
    done
    run "$SCRIPTS/block-tooltips" volume >/dev/null
    expect "volume tooltip runs neither upower, tailscale nor netbird" "" "$(cat "$CALLS")"
    if grep -qF '(block :name "volume" (tooltip (text-tip :text volume_tip)' "$YUCK" &&
        grep -qF ':run-while {hover == "volume"} "scripts/block-tooltips volume")' "$YUCK"; then
        ok "volume block has the tooltip, polled only while hovered"
    else
        fail "volume block has no tooltip polled while hovered"
    fi
    rm -f "$STUBS/pactl" "$STUBS/upower" "$STUBS/tailscale" "$STUBS/netbird" "$STUBS/nmcli" "$TMP/netbird"
}

test_net_info() {
    # nmcli answers by its arguments, as NetworkManager would.
    cat > "$STUBS/nmcli" <<'EOF'
#!/bin/sh
case "$*" in
    "-t -f DEVICE,TYPE,STATE device") printf 'wlan0:wifi:connected\neth0:ethernet:unavailable\n' ;;
    "-t -g GENERAL.CONNECTION device show wlan0") echo 'Home: 5G' ;;
    "-t -g IP4.ADDRESS device show wlan0") echo '192.168.1.23/24' ;;
    "-t -g IP4.GATEWAY device show wlan0") echo '192.168.1.1' ;;
    "-t -g IP4.DNS device show wlan0") echo '192.168.1.1 | 9.9.9.9' ;;
    "-t -g IP6.ADDRESS device show wlan0") echo 'fd00\:\:23/64 | fe80\:\:1/64' ;;
    *"device wifi list ifname wlan0"*) echo '*:71:5500 MHz:1170 Mbit/s' ;;
esac
EOF
    chmod +x "$STUBS/nmcli"
    # Byte counters: 2.5 MB down and 40 kB up during the sample; the fake
    # sleep moves them on.
    local stats="$TMP/sys/class/net/wlan0/statistics"
    mkdir -p "$stats"
    echo 1000000 > "$stats/rx_bytes"
    echo 500000 > "$stats/tx_bytes"
    cat > "$STUBS/sleep" <<EOF
#!/bin/sh
echo 3500000 > "$stats/rx_bytes"
echo 540000 > "$stats/tx_bytes"
EOF
    chmod +x "$STUBS/sleep"

    local json
    json="$(NET_INFO_SYSFS="$TMP/sys" NET_INFO_SAMPLE_S=1 run "$SCRIPTS/net-info")"
    rm -f "$STUBS/sleep"
    expect "net-info: connected devices only" "wireless" "$(jq -r 'keys | join(",")' <<< "$json")"
    expect "net-info: wireless" \
        "Home: 5G on wlan0|Signal:  71%, 5500 MHz, 1170 Mbit/s|Down:    2.5 MB/s|Up:      40 kB/s|IPv4:    192.168.1.23/24|Gateway: 192.168.1.1|DNS:     192.168.1.1 9.9.9.9|IPv6:    fd00::23/64" \
        "$(jq -r .wireless <<< "$json" | paste -sd '|')"
}

test_disk_info() {
    # df -P -T -k: two mounts of one btrfs device, and /boot.
    cat > "$STUBS/df" <<'EOF'
#!/bin/sh
cat <<'DF'
Filesystem     Type  1024-blocks     Used Available Capacity Mounted on
/dev/dm-0      btrfs   104857600 26214400  78643200      25% /
/dev/dm-0      btrfs   104857600 26214400  78643200      25% /home
/dev/nvme0n1p5 ext4      2097152  1887437    209715      90% /boot
DF
EOF
    chmod +x "$STUBS/df"
    expect "disk-info: one entry per device" \
        '{"mounts":"/ /home","used":"25 GiB","size":"100 GiB","pct":25};{"mounts":"/boot","used":"1.8 GiB","size":"2 GiB","pct":90}' \
        "$(run "$SCRIPTS/disk-info" | jq -c '.[]' | paste -sd ';')"
    rm -f "$STUBS/df"
}

# A /proc/<pid>/stat line: pid, comm, utime, stime, rss (pages).
proc_stat() {
    echo "$1 ($2) S 1 1 1 0 -1 0 0 0 0 0 $3 $4 0 0 20 0 1 0 100 0 $5"
}

test_cpu_info() {
    local proc="$TMP/proc" sys="$TMP/sys"
    mkdir -p "$proc"/{10,20,30,40} "$sys/class/hwmon/hwmon3" "$sys/devices"/cpu_{core,atom,lowpower}
    # Four cores: 0-1 performance, 2 efficiency, 3 low-power efficiency.
    echo 0-1 > "$sys/devices/cpu_core/cpus"
    echo 2 > "$sys/devices/cpu_atom/cpus"
    echo 3 > "$sys/devices/cpu_lowpower/cpus"
    # Load: yellow from 0.7 per core (2.8), red from one per core (4).
    echo "0.52 3.00 4.10 2/300 1234" > "$proc/loadavg"
    echo coretemp > "$sys/class/hwmon/hwmon3/name"
    echo "Package id 0" > "$sys/class/hwmon/hwmon3/temp1_label"
    echo 84000 > "$sys/class/hwmon/hwmon3/temp1_input"
    # ThinkPad fans (thinkpad_acpi): two on the P14s Gen 6.
    mkdir -p "$sys/class/hwmon/hwmon5"
    echo thinkpad > "$sys/class/hwmon/hwmon5/name"
    echo 2516 > "$sys/class/hwmon/hwmon5/fan1_input"
    echo 5900 > "$sys/class/hwmon/hwmon5/fan2_input"
    # thinkpad_acpi's temperatures: CPU and GPU labelled, the rest not.
    echo CPU > "$sys/class/hwmon/hwmon5/temp1_label"
    echo 62000 > "$sys/class/hwmon/hwmon5/temp1_input"
    echo GPU > "$sys/class/hwmon/hwmon5/temp2_label"
    echo 78000 > "$sys/class/hwmon/hwmon5/temp2_input"
    echo 46000 > "$sys/class/hwmon/hwmon5/temp3_input"
    # SSD (Composite, not its other sensors), two RAM modules, Wi-Fi.
    mkdir -p "$sys/class/hwmon"/hwmon{4,7,8,11}
    echo nvme > "$sys/class/hwmon/hwmon4/name"
    echo Composite > "$sys/class/hwmon/hwmon4/temp1_label"
    echo 31850 > "$sys/class/hwmon/hwmon4/temp1_input"
    echo "Sensor 1" > "$sys/class/hwmon/hwmon4/temp2_label"
    echo 90000 > "$sys/class/hwmon/hwmon4/temp2_input"
    echo spd5118 > "$sys/class/hwmon/hwmon7/name"
    echo 41000 > "$sys/class/hwmon/hwmon7/temp1_input"
    echo spd5118 > "$sys/class/hwmon/hwmon8/name"
    echo 72000 > "$sys/class/hwmon/hwmon8/temp1_input"
    echo iwlwifi_1 > "$sys/class/hwmon/hwmon11/name"
    echo 52000 > "$sys/class/hwmon/hwmon11/temp1_input"
    # /proc/stat: the second sample adds 100 ticks per core, 25, 100, 50
    # and 0 of them busy. Processes: 150 and 60 ticks in that time (per
    # core: 150 % and 60 %), 0; 40 ends between the samples. The fake
    # sleep swaps the files between the samples.
    printf 'cpu  0 0 0 0 0 0 0 0\ncpu0 100 0 100 800 0 0 0 0\ncpu1 0 0 0 1000 0 0 0 0\ncpu2 0 0 0 0 0 0 0 0\ncpu3 0 0 0 0 0 0 0 0\n' \
        > "$proc/stat"
    proc_stat 10 "Web Content" 1000 500 3072 > "$proc/10/stat"
    proc_stat 20 "a) b" 10 0 300000 > "$proc/20/stat"
    proc_stat 30 "kworker/0:1" 0 0 0 > "$proc/30/stat"
    proc_stat 40 gone 0 0 0 > "$proc/40/stat"
    cp -r "$proc" "$TMP/proc-first"
    cat > "$STUBS/sleep" <<EOF
#!/bin/sh
printf 'cpu  0 0 0 0 0 0 0 0\ncpu0 125 0 100 875 0 0 0 0\ncpu1 50 0 50 1000 0 0 0 0\ncpu2 50 0 0 50 0 0 0 0\ncpu3 0 0 0 100 0 0 0 0\n' > "$proc/stat"
$(declare -f proc_stat)
proc_stat 10 "Web Content" 1100 550 3072 > "$proc/10/stat"
proc_stat 20 "a) b" 70 0 300000 > "$proc/20/stat"
rm -r "$proc/40"
EOF
    chmod +x "$STUBS/sleep"

    # No saved sample yet: two, SAMPLE_S apart (the fake sleep).
    local json state="$TMP/cpu-info.sample"
    rm -f "$state"
    json="$(CPU_INFO_PROC="$proc" CPU_INFO_SYSFS="$sys" CPU_INFO_STATE="$state" run "$SCRIPTS/cpu-info")"
    rm -f "$STUBS/sleep"
    expect "cpu-info: load 1, 5, 15 min, yellow and red per core count" \
        '[{"v":"0.52","lvl":""},{"v":"3.00","lvl":"mid"},{"v":"4.10","lvl":"high"}]' "$(jq -c .load <<< "$json")"
    expect "cpu-info: cores with type and level" \
        '[{"n":0,"pct":25,"type":"p","lvl":""},{"n":1,"pct":100,"type":"p","lvl":"high"},{"n":2,"pct":50,"type":"e","lvl":"mid"},{"n":3,"pct":0,"type":"lp","lvl":""}]' \
        "$(jq -c .cores <<< "$json")"
    expect "cpu-info: temperatures, each value as read" \
        '[{"name":"CPU Package","v":"84","lvl":"mid"},{"name":"CPU (ThinkPad)","v":"62","lvl":""},{"name":"GPU (ThinkPad)","v":"78","lvl":"mid"},{"name":"SSD","v":"31","lvl":""},{"name":"RAM","v":"41 / 72","lvl":"mid"},{"name":"Wi-Fi","v":"52","lvl":""}]' \
        "$(jq -c .temps <<< "$json")"
    expect "cpu-info: fan speeds, red from 5500 rpm" '{"v":"2516 / 5900","lvl":"high"}' "$(jq -c .fans <<< "$json")"
    expect "cpu-info: processes by CPU (per core), resident memory" \
        '[{"name":"Web Content","cpu":"150.0","mem":"12.0M","lvl":"high"},{"name":"a) b","cpu":"60.0","mem":"1.1G","lvl":"mid"},{"name":"kworker/0:1","cpu":"0.0","mem":"0B","lvl":""}]' \
        "$(jq -c .procs <<< "$json")"

    # The next poll compares with the sample the last one saved, here 2 s
    # old: one sample, no wait. Since then core 0: 50 of 100 ticks busy,
    # process 10: 20 ticks.
    printf 'cpu  0 0 0 0 0 0 0 0\ncpu0 175 0 100 925 0 0 0 0\ncpu1 50 0 50 1100 0 0 0 0\ncpu2 50 0 0 150 0 0 0 0\ncpu3 0 0 0 200 0 0 0 0\n' \
        > "$proc/stat"
    proc_stat 10 "Web Content" 1110 560 3072 > "$proc/10/stat"
    printf '#!/bin/sh\necho "sleep $*" >> "%s"\n' "$CALLS" > "$STUBS/sleep"
    chmod +x "$STUBS/sleep"
    sed -i "1s/.*/@ $((EPOCHSECONDS - 2))/" "$state"
    : > "$CALLS"
    json="$(CPU_INFO_PROC="$proc" CPU_INFO_SYSFS="$sys" CPU_INFO_STATE="$state" run "$SCRIPTS/cpu-info")"
    expect "cpu-info: against the last poll's sample: cores" "50 0 0 0" "$(jq -r '[.cores[].pct] | join(" ")' <<< "$json")"
    expect "cpu-info: against the last poll's sample: processes" "Web Content 20.0" "$(jq -r '.procs[0] | "\(.name) \(.cpu)"' <<< "$json")"
    expect "cpu-info: against the last poll's sample: no wait" "" "$(cat "$CALLS")"
    # A sample older than MAX_AGE_S (the popup was closed): two again.
    sed -i "1s/.*/@ $((EPOCHSECONDS - 60))/" "$state"
    json="$(CPU_INFO_PROC="$proc" CPU_INFO_SYSFS="$sys" CPU_INFO_STATE="$state" run "$SCRIPTS/cpu-info")"
    expect "cpu-info: an old sample: waits for a new one" "sleep 0.5" "$(cat "$CALLS")"
    expect "cpu-info: leaves only its sample" "cpu-info.sample" "$(cd "$TMP" && ls -d cpu-info.sample*)"
    rm -f "$STUBS/sleep" "$state"

    # No fans, no core types (not hybrid): fans empty, every core "p".
    rm -r "$sys/class/hwmon/hwmon5" "$sys/devices" "$proc"
    cp -r "$TMP/proc-first" "$proc"
    json="$(CPU_INFO_PROC="$proc" CPU_INFO_SYSFS="$sys" CPU_INFO_STATE="$state" CPU_INFO_SAMPLE_S=0 run "$SCRIPTS/cpu-info")"
    expect "cpu-info: no ThinkPad fans: empty" "" "$(jq -r .fans.v <<< "$json")"
    expect "cpu-info: no ThinkPad sensors: no rows for them" "CPU Package SSD RAM Wi-Fi" \
        "$(jq -r '[.temps[].name] | join(" ")' <<< "$json")"
    # A sensor that cannot be read (here a directory; the GPU asleep gives
    # ENXIO): "off", no level.
    rm "$sys/class/hwmon/hwmon11/temp1_input"
    mkdir "$sys/class/hwmon/hwmon11/temp1_input"
    json="$(CPU_INFO_PROC="$proc" CPU_INFO_SYSFS="$sys" CPU_INFO_STATE="$state" CPU_INFO_SAMPLE_S=0 run "$SCRIPTS/cpu-info")"
    expect "cpu-info: an unreadable sensor: off" '{"name":"Wi-Fi","v":"off","lvl":""}' "$(jq -c '.temps[-1]' <<< "$json")"
    expect "cpu-info: no core types: performance" "p p p p" "$(jq -r '[.cores[].type] | join(" ")' <<< "$json")"

    # The popup reads the real scripts, the graph user and system.
    local want
    for want in '"scripts/cpu-info")' '"scripts/cpu-usage")' ':value {cpu_usage.user}' ':value {cpu_usage.system}'; do
        if grep -qF -- "$want" "$YUCK"; then ok "CPU popup: $want"; else fail "CPU popup misses $want"; fi
    done
}

# User and system share of all cores between two /proc/stat samples, one
# JSON line per interval.
test_cpu_usage() {
    local proc="$TMP/proc-usage"
    mkdir -p "$proc"
    printf 'cpu  100 0 50 850 0 0 0 0 0 0\ncpu0 100 0 50 850 0 0 0 0 0 0\n' > "$proc/stat"
    # user + nice 40, system + irq + softirq 10, idle 50: of 100.
    cat > "$STUBS/sleep" <<EOF
#!/bin/sh
printf 'cpu  130 10 55 900 0 2 3 0 0 0\ncpu0 130 10 55 900 0 2 3 0 0 0\n' > "$proc/stat"
EOF
    chmod +x "$STUBS/sleep"
    expect "cpu-usage: user and system percent" '{"user":40,"system":10}' \
        "$(CPU_USAGE_PROC="$proc" run timeout 5 "$SCRIPTS/cpu-usage" | head -n 1)"
    rm -f "$STUBS/sleep"
}

test_mem_info() {
    local proc="$TMP/proc-mem"
    mkdir -p "$proc"/{10,20,30}
    # In kB: 16 GiB total, 3 available (13 used: yellow from 75 %), 1 free,
    # 4 cache, swap 3 of 8 GiB used (yellow from 25 %).
    cat > "$proc/meminfo" <<'EOF'
MemTotal:       16777216 kB
MemFree:         1048576 kB
MemAvailable:    3145728 kB
Buffers:         1048576 kB
Cached:          3145728 kB
SwapTotal:       8388608 kB
SwapFree:        5242880 kB
EOF
    # Resident pages: 4 GiB (red from 25 % of the memory), 12 MiB, none (a
    # kernel thread: left out).
    proc_stat 10 "Web Content" 0 0 1048576 > "$proc/10/stat"
    proc_stat 20 "a) b" 0 0 3072 > "$proc/20/stat"
    proc_stat 30 "kworker/0:1" 0 0 0 > "$proc/30/stat"
    local json
    json="$(MEM_INFO_PROC="$proc" run "$SCRIPTS/mem-info")"
    expect "mem-info: total" '"16.0 GiB"' "$(jq -c .total <<< "$json")"
    expect "mem-info: used, available, cached, free with percent of the total" \
        '[{"key":"Used","v":"13.0 GiB","pct":81,"lvl":"mid"},{"key":"Available","v":"3.0 GiB","pct":19,"lvl":""},{"key":"Cached","v":"4.0 GiB","pct":25,"lvl":""},{"key":"Free","v":"1.0 GiB","pct":6,"lvl":""}]' \
        "$(jq -c .rows <<< "$json")"
    expect "mem-info: bar of used, reclaimable, free (100 %)" '{"used":81,"cached":13,"free":6}' "$(jq -c .stack <<< "$json")"
    expect "mem-info: swap" '{"v":"3.0 GiB","total":"8.0 GiB","pct":38,"lvl":"mid"}' "$(jq -c .swap <<< "$json")"
    expect "mem-info: processes by resident memory, percent of the total" \
        '[{"name":"Web Content","mem":"4.0G","pct":"25.0","lvl":"high"},{"name":"a) b","mem":"12.0M","pct":"0.1","lvl":""}]' \
        "$(jq -c .procs <<< "$json")"
    if grep -qF '"scripts/mem-info")' "$YUCK"; then ok "RAM popup: scripts/mem-info"; else fail "RAM popup does not read scripts/mem-info"; fi
}

test_theme_mode() {
    # gsettings: the value from GS, and one change on monitor.
    cat > "$STUBS/gsettings" <<EOF
#!/bin/sh
case "\$1" in
    get) cat "$TMP/gs" ;;
    monitor) echo "'prefer-light'" > "$TMP/gs"; echo "color-scheme: 'prefer-light'" ;;
esac
EOF
    chmod +x "$STUBS/gsettings"
    echo "'prefer-dark'" > "$TMP/gs"
    expect "theme-mode: now, then after the change" "dark;light" "$(run "$SCRIPTS/theme-mode" | paste -sd ';')"
}

test_i3_workspaces() {
    # One round: the list, one event and the list again; then X is gone.
    # Each workspace gets the key the binding mode gives its number: none
    # in the default mode.
    cat > "$STUBS/i3-msg" <<'EOF'
#!/bin/sh
case "$2" in
    get_workspaces) echo '[{"num":1}]' ;;
    get_binding_state) echo '{"name":"default"}' ;;
    subscribe) echo '{"change":"focus"}' ;;
esac
EOF
    cat > "$STUBS/xset" <<EOF
#!/bin/sh
[ -e "$TMP/x-gone" ] && exit 1
touch "$TMP/x-gone"
EOF
    chmod +x "$STUBS/i3-msg" "$STUBS/xset"
    rm -f "$TMP/x-gone"
    local plain='{"keymap":false,"list":[{"num":1,"key":"","suffix":""}]}'
    expect "i3-workspaces: list, again on a change, ends with X" "$plain;$plain" \
        "$(I3_WORKSPACES_RETRY_S=0 run timeout 5 "$SCRIPTS/i3-workspaces" | paste -sd ';')"

    # sway prints the list on many lines; eww reads one value per line. A
    # mode named as a key map (the workspace mode, "1c 2t ... 0g") gives
    # each numbered workspace its key; 10 has the key of 0.
    sway_stub
    printf '[\n  {\n    "num": 1\n  },\n  {\n    "num": 10\n  },\n  {\n    "num": -1\n  }\n]\n' \
        > "$STUBS/swaymsg.get_workspaces"
    printf '{\n  "name": "1c 2t 0g"\n}\n' > "$STUBS/swaymsg.get_binding_state"
    echo '{ "change": "1c 2t 0g", "pango_markup": false }' > "$STUBS/swaymsg.events"
    local keyed='{"keymap":true,"list":[{"num":1,"key":"c","suffix":""},{"num":10,"key":"g","suffix":""},{"num":-1,"key":"","suffix":""}]}'
    expect "sway: list with the mode's keys on one line, again on a change, ends with sway" "$keyed;$keyed" \
        "$(I3_WORKSPACES_RETRY_S=0 run_sway timeout 5 "$SCRIPTS/i3-workspaces" | paste -sd ';')"

    # suffix: the name after the number, unfocused ones cut at 10
    # characters with "…"; none for a bare number or a name without one.
    sway_stub
    printf '%s\n' '[{"num":3,"name":"3: web","focused":false},' \
        '{"num":6,"name":"6: infrastructure-terraform","focused":false},' \
        '{"num":7,"name":"7: customer-support-tickets","focused":true},' \
        '{"num":8,"name":"8"},{"num":-1,"name":"scratch"},{"num":9,"name":"9foo-bar-baz-qux"}]' \
        > "$STUBS/swaymsg.get_workspaces"
    printf '{"name": "default"}\n' > "$STUBS/swaymsg.get_binding_state"
    expect "sway: workspace name suffixes, unfocused ones cut" \
        ': web|: infrast…|: customer-support-tickets|||foo-bar-b…' \
        "$(I3_WORKSPACES_RETRY_S=0 run_sway timeout 5 "$SCRIPTS/i3-workspaces" | sed -n 1p | jq -r '[.list[].suffix] | join("|")')"
}

test_i3_mode() {
    # The current mode, then one per mode event; "default" is empty (no
    # indicator, as in i3bar). Then X is gone.
    cat > "$STUBS/i3-msg" <<'EOF'
#!/bin/sh
case "$2" in
    get_binding_state) echo '{"name":"default"}' ;;
    subscribe) echo '{"change":"resize","pango_markup":false}'; echo '{"change":"default","pango_markup":false}' ;;
esac
EOF
    cat > "$STUBS/xset" <<EOF
#!/bin/sh
[ -e "$TMP/x-gone" ] && exit 1
touch "$TMP/x-gone"
EOF
    chmod +x "$STUBS/i3-msg" "$STUBS/xset"
    rm -f "$TMP/x-gone"
    expect "i3-mode: current mode, then each change; default is empty" ';resize;' \
        "$(I3_MODE_RETRY_S=0 run timeout 5 "$SCRIPTS/i3-mode" | paste -sd ';')"

    sway_stub
    printf '{\n  "name": "default"\n}\n' > "$STUBS/swaymsg.get_binding_state"
    printf '{ "change": "resize", "pango_markup": false }\n{ "change": "default", "pango_markup": false }\n' \
        > "$STUBS/swaymsg.events"
    expect "sway: current mode, then each change, ends with sway" ';resize;' \
        "$(I3_MODE_RETRY_S=0 run_sway timeout 5 "$SCRIPTS/i3-mode" | paste -sd ';')"
}

test_bar() {
    stub eww
    # ~/bin/pkill-display: records its arguments.
    cat > "$HOME_DIR/bin/pkill-display" <<EOF
#!/bin/sh
echo "pkill-display \$*" >> "$CALLS"
exit 0
EOF
    chmod +x "$HOME_DIR/bin/pkill-display"
    # Two outputs, the primary one second; one output change (three events
    # at once, as when a monitor is plugged in) arrives while the watcher
    # runs, then X is gone.
    cat > "$STUBS/i3-msg" <<EOF
#!/bin/sh
echo "i3-msg \$*" >> "$CALLS"
case "\$*" in
    "-t get_outputs") echo '[{"name":"HDMI-1","active":true,"primary":false},{"name":"eDP-1","active":true,"primary":true},{"name":"DP-1","active":false,"primary":false}]' ;;
    # TMP/hold: no output event for 1 s, then the stream ends.
    "-t subscribe"*)
        if [ -e "$TMP/hold" ]; then
            sleep 1
        else
            printf '{"change":"unspecified"}\n{"change":"unspecified"}\n{"change":"unspecified"}\n'
        fi ;;
    # The docked bars, one per active output: heights from TMP/heights,
    # one line per check (the last one repeats), 34 without the file.
    # TMP/zombie: once, a second bar on eDP-1 (one eww lost track of).
    "-t get_tree")
        h=34
        if [ -s "$TMP/heights" ]; then
            h="\$(head -n 1 "$TMP/heights")"
            [ "\$(wc -l < "$TMP/heights")" -gt 1 ] && sed -i 1d "$TMP/heights"
        fi
        extra=""
        if [ -e "$TMP/zombie" ]; then
            rm "$TMP/zombie"
            extra=",{\"output\":\"eDP-1\",\"window_properties\":{\"class\":\"Eww\"},\"rect\":{\"height\":34}}"
        fi
        echo "{\"nodes\":[{\"output\":\"HDMI-1\",\"window_properties\":{\"class\":\"Eww\"},\"rect\":{\"height\":\$h}},{\"output\":\"eDP-1\",\"window_properties\":{\"class\":\"Eww\"},\"rect\":{\"height\":\$h}}\$extra]}" ;;
esac
exit 0
EOF
    # xrdb -query: the Xft.dpi of XFT_DPI.
    cat > "$STUBS/xrdb" <<'EOF'
#!/bin/sh
printf 'Xft.dpi:\t%s\n' "${XFT_DPI:-}"
EOF
    chmod +x "$STUBS/i3-msg" "$STUBS/xrdb"
    rm -f "$TMP/x-gone"
    : > "$CALLS"
    rm -f "$TMP/heights"
    XFT_DPI=144 BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 run timeout 5 "$BAR" watch || true

    expect "bars per active output, tray on the primary one" \
        "eww -c $TMP/run/eww/display7 --no-daemonize open bar --id bar-eDP-1 --screen eDP-1 --arg output=eDP-1 --arg height=34 --arg tray=true;eww -c $TMP/run/eww/display7 --no-daemonize open bar --id bar-HDMI-1 --screen HDMI-1 --arg output=HDMI-1 --arg height=34 --arg tray=false" \
        "$(grep ' open ' "$CALLS" | head -n 2 | paste -sd ';')"
    # Start, then once for the output change: its three events at once
    # reopen once.
    expect "bars reopened once when outputs change" "2" "$(grep -c ' close-all' "$CALLS")"
    # eww starts the hover polls with the window; a change of hover stops
    # them (:run-while), after the bars are open.
    expect "hover polls stopped after opening" \
        "update hover=none;update hover=" \
        "$(grep -o 'update hover=.*' "$CALLS" | head -n 2 | paste -sd ';')"
    # Two outputs: the first reset follows the second open.
    local reset_line open_line
    reset_line="$(grep -n ' update hover=none' "$CALLS" | head -n 1 | cut -d: -f1)"
    open_line="$(grep -n ' open ' "$CALLS" | sed -n 2p | cut -d: -f1)"
    if [[ "$reset_line" -gt "$open_line" ]]; then
        ok "hover reset after the bars open"
    else
        fail "hover reset before the bars open"
    fi

    : > "$CALLS"
    rm -f "$TMP/x-gone"
    XFT_DPI=96 BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 run timeout 5 "$BAR" watch || true
    # Every bar (2 outputs, opened at start and after the output change).
    expect "height for 96 dpi" "$(grep -c ' open ' "$CALLS")" "$(grep -c -- '--arg height=23 ' "$CALLS")"

    # A bar docked 0 px high is opened again, until it has a height.
    : > "$CALLS"
    rm -f "$TMP/x-gone"
    printf '0\n34\n' > "$TMP/heights"
    XFT_DPI=144 BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 run timeout 5 "$BAR" watch || true
    # Start: 0 px, then 34 (2 rounds); the output change: 1 round.
    expect "bar without height opened again" "3" "$(grep -c ' close-all' "$CALLS")"
    expect "bar without height: a new daemon first" "1" "$(grep -c ' kill$' "$CALLS")"

    # A second bar on one output: one of another eww daemon of this config
    # (an `eww open` that found none started its own), which close-all
    # and kill do not reach. Every eww process of the config goes, then a
    # new daemon (once it answers) gets the bars.
    local cfg="eww -c $TMP/run/eww/display7"
    : > "$CALLS"
    rm -f "$TMP/x-gone" "$TMP/heights"
    touch "$TMP/zombie"
    XFT_DPI=144 BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 run timeout 5 "$BAR" watch || true
    expect "two bars on one output: all eww of the config stopped, new daemon, bars again" \
        "$cfg kill;pkill-display -f eww -c $TMP/run/eww/display7 ;$cfg daemon;$cfg ping;$cfg close-all" \
        "$(grep -E ' (kill|daemon|ping|close-all)$|^pkill-display -f eww' "$CALLS" | sed -n '2,6p' | paste -sd ';')"

    # An eww open that hangs does not stop the watcher: the next output
    # gets its bar.
    cat > "$STUBS/eww" <<EOF
#!/bin/sh
echo "eww \$*" >> "$CALLS"
case "\$*" in *"open bar --id bar-eDP-1 "*) sleep 30 ;; esac
exit 0
EOF
    : > "$CALLS"
    rm -f "$TMP/x-gone"
    XFT_DPI=144 BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 BAR_OPEN_TIMEOUT_S=0.2 run timeout 5 "$BAR" watch || true
    # At start and after the output change.
    expect "a hanging open: the next bar opens" "2" "$(grep -c 'open bar --id bar-HDMI-1 ' "$CALLS")"

    # The daemon dies while no output changes (eww's tray crashed in
    # libdbusmenu): after the first bars it stops answering until a new
    # `eww daemon`. The watcher notices, starts one and opens the bars.
    # The daemon's output (eww writes it to its own log only from a
    # terminal) goes to the display's log, with the watcher's messages.
    cat > "$STUBS/eww" <<EOF
#!/bin/sh
echo "eww \$*" >> "$CALLS"
case "\$*" in
    *" ping") [ -e "$TMP/dead" ] && exit 1 ;;
    *" daemon") rm -f "$TMP/dead"; echo "daemon stderr" >&2 ;;
    *" update hover=") [ -e "$TMP/died" ] || touch "$TMP/died" "$TMP/dead" ;;
esac
exit 0
EOF
    : > "$CALLS"
    rm -f "$TMP/x-gone" "$TMP/dead" "$TMP/died"
    local log="$TMP/run/eww/display7.log"
    # Over BAR_LOG_MAX_BYTES (400): trimmed in place to its last quarter.
    printf 'old line %s\n' $(seq 1 50) > "$log"
    touch "$TMP/hold"
    XFT_DPI=144 BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 BAR_ALIVE_CHECK_S=0.2 BAR_LOG_MAX_BYTES=400 \
        run timeout 5 "$BAR" watch || true
    rm -f "$TMP/hold"
    expect "dead daemon: a new one" "$cfg kill;pkill-display -f eww -c $TMP/run/eww/display7 ;$cfg daemon" \
        "$(grep -E ' (kill|daemon)$|^pkill-display -f eww' "$CALLS" | paste -sd ';')"
    expect "dead daemon: bars opened again" "2" "$(grep -c ' close-all' "$CALLS")"
    expect "dead daemon: the watcher logs it" "1" "$(grep -c ' bar: the eww daemon does not answer; starting a new one$' "$log")"
    expect "dead daemon: the daemon's output in the log" "1" "$(grep -c '^daemon stderr$' "$log")"
    expect "log trimmed: old lines gone" "0" "$(grep -c '^old line 1$' "$log")"
    if [[ "$(stat -c %s "$log")" -le 400 ]]; then
        ok "log trimmed below its limit"
    else
        fail "log not trimmed: $(stat -c %s "$log") bytes"
    fi

    # Started, the daemon does not answer: logged, the cause is in its
    # output.
    cat > "$STUBS/eww" <<EOF
#!/bin/sh
echo "eww \$*" >> "$CALLS"
case "\$*" in *" ping") exit 1 ;; esac
exit 0
EOF
    rm -f "$TMP/x-gone" "$log"
    touch "$TMP/hold"
    XFT_DPI=144 BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 BAR_ALIVE_CHECK_S=0.2 BAR_DAEMON_WAIT_TRIES=2 run timeout 5 "$BAR" watch || true
    rm -f "$TMP/hold"
    if grep -q ' bar: the new eww daemon does not answer$' "$log"; then
        ok "a daemon that does not come up is logged"
    else
        fail "a daemon that does not come up is not logged: $(cat "$log")"
    fi
    stub eww

    # One eww daemon per X display (two sessions: local and xrdp). eww
    # names its socket by the resolved config path, so each display has a
    # config directory of its own, linking the real files.
    expect "per-display config links the eww files" "$HOME_DIR/.config/eww/eww.yuck" \
        "$(readlink "$TMP/run/eww/display7/eww.yuck")"
    : > "$CALLS"
    rm -f "$TMP/x-gone"
    env -u SWAYSOCK -u WAYLAND_DISPLAY HOME="$HOME_DIR" DISPLAY=:10.0 XDG_RUNTIME_DIR="$TMP/run" PATH="$STUBS:$PATH" BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 \
        timeout 5 "$BAR" watch || true
    # At start and after the output change of the stub.
    expect "another display, another config directory" "2" \
        "$(grep -c "^eww -c $TMP/run/eww/display10.0 close-all" "$CALLS")"

    # bar (start): a new daemon; a running one is replaced (it reads the
    # config again and drops windows it lost track of; eww does not see
    # edits behind the display directory's links). X is gone: the started
    # watcher ends at once.
    touch "$TMP/x-gone"
    : > "$CALLS"
    run "$BAR"
    expect "bar again: every eww of the config replaced by a new daemon" \
        "$cfg ping;$cfg kill;pkill-display -f eww -c $TMP/run/eww/display7 ;$cfg daemon;$cfg ping" \
        "$(grep -E ' (ping|kill|reload|daemon)$|^pkill-display -f eww' "$CALLS" | paste -sd ';')"
    # No daemon until `eww daemon` ran (TMP/up).
    cat > "$STUBS/eww" <<EOF
#!/bin/sh
echo "eww \$*" >> "$CALLS"
case "\$*" in
    *" ping") [ -e "$TMP/up" ] || exit 1 ;;
    *" daemon") touch "$TMP/up" ;;
esac
exit 0
EOF
    rm -f "$TMP/up"
    : > "$CALLS"
    run "$BAR"
    expect "bar: starts the daemon when none runs, waits until it answers" "$cfg ping;$cfg daemon;$cfg ping" \
        "$(grep -E ' (ping|reload|daemon)$' "$CALLS" | paste -sd ';')"
}

# The bar window: X11 properties (an i3 dock with a strut) and the
# Wayland ones (a layer surface with an exclusive zone); eww reads the
# set of its backend. Workspace clicks through i3 or sway.
test_yuck() {
    local window prop
    # Popup details are fetched only while their block is hovered: every
    # poll has :run-while. In the background only the bar's own feeds and
    # the CPU graph's.
    local polls listens
    polls="$(grep -c '^(defpoll ' "$YUCK")"
    expect "every poll runs only while hovered" "$polls" "$(grep -c '^(defpoll .*:run-while {hover == ' "$YUCK")"
    listens="$(grep -o '^(deflisten [a-z_0-9]*' "$YUCK" | cut -d' ' -f2 | sort | paste -sd ' ')"
    expect "background feeds: the bar's and the CPU graph's" "blocks cpu_usage i3_mode theme workspaces" "$listens"
    window="$(sed -n '/^(defwindow bar /,/^  (centerbox/p' "$YUCK")"
    for prop in ':windowtype "dock"' ':reserve (struts :side "top"' ':exclusive true' ':focusable "none"' \
        ':namespace "eww-bar"'; do
        if [[ "$window" == *"$prop"* ]]; then ok "bar window: $prop"; else fail "bar window misses $prop"; fi
    done
    # By name: a workspace without a number (num -1) has no `number` to go to.
    if grep -qF ":onclick \"~/bin/ws-pick --go '\${ws.name}'\"" "$YUCK"; then
        ok "workspace click by name through ws-pick"
    else
        fail "workspace click not ~/bin/ws-pick --go '\${ws.name}'"
    fi
    # Long texts are cut by the scripts (status-blocks, i3-workspaces), not
    # with :limit-width: it makes GTK ellipsize, and the centerbox squeezed
    # every block of the status half to half the bar.
    local name down other other_down
    expect "no :limit-width in the bar's labels" "" \
        "$(sed -n '/^(defwidget workspace-buttons /,/^;; A section title/p; /^(defwidget block-label /,/^$/p' "$YUCK" | grep -F ':limit-width' || true)"
    if grep -qF '(label :visible {ws.suffix != ""} :text {ws.suffix})' "$YUCK"; then
        ok "workspace name from i3-workspaces' suffix"
    else
        fail "workspace name not from i3-workspaces' suffix"
    fi
    # The signal before the network name, so a cut keeps it.
    expect "wireless: signal first" 'format_up = "W: %quality (%essid)"' \
        "$(grep -o 'format_up = "W: [^"]*"' "$HERE/../../.config/i3status/config")"
    # A "down" network block is noise while the other one is up.
    for block in "ethernet,E: down,wireless,W: down" "wireless,W: down,ethernet,E: down"; do
        IFS=, read -r name down other other_down <<< "$block"
        if grep -qF "(block :name \"$name\" :hide {(blocks?.$name?.full_text ?: \"\") == \"$down\" && (blocks?.$other?.full_text ?: \"$other_down\") != \"$other_down\"}" "$YUCK"; then
            ok "$name hidden while down and $other up"
        else
            fail "$name not hidden while down and $other up"
        fi
    done
    if grep -qF ':visible {(blocks?.[name]?.full_text ?: "") != "" && hide != true}' "$YUCK"; then
        ok "block applies :hide"
    else
        fail "block ignores :hide"
    fi
    # Commands only: comments may name i3-msg.
    expect "no i3-msg in the eww config" "" "$(grep -rl 'i3-msg -' "$YUCK" "$SCRIPTS" || true)"
}

# bar under sway: outputs and workspaces as swaymsg prints them (samples of
# sway 1.12, headless: HEADLESS-1, HEADLESS-2 at scale 1.5, HEADLESS-3
# disabled; a 23 px bar on each output). No primary output: the tray goes
# on the first one. sway scales layer surfaces, so the height is for 96
# dpi. HEADLESS-1 (scale 1, below 4k) is a conventional screen: its bar
# gets the smaller font (small=true). Bars are not in sway's tree: their exclusive zone moves the
# workspaces down by the bar height.
# Tray menus (right click on a tray icon) are GTK menus in popup windows of
# their own. eww's CSS reaches them too, and `* { all: unset; }` left them
# without a background. The rules from the "// Tray menus" block of
# eww.scss (variables replaced), after the reset, must give menus a solid
# background. Needs PyGObject with GTK 3 and a display (X or Wayland).
test_tray_menu_style() {
    if [[ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] \
        || ! python3 -c 'import gi; gi.require_version("Gtk", "3.0")' 2>/dev/null; then
        echo "skip: tray menu style (no display or no GTK 3 for Python)"
        return
    fi
    local got
    got="$(python3 -I - "$SCSS" <<'PY'
import re, sys
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, Gdk
scss = open(sys.argv[1]).read()
var = dict(re.findall(r"^\$([a-z]+): ([^;]+);", scss, re.M))
m = re.search(r"^// Tray menus.*?\n\n", scss, re.M | re.S)
if not m:
    print("no tray menu block")
    sys.exit()
block = re.sub(r"//[^\n]*", "", m.group(0))
block = re.sub(r"\$([a-z]+)", lambda v: var[v.group(1)], block)
css = Gtk.CssProvider()
css.load_from_data(("* { all: unset; }\n" + block).encode())
Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css, 800)
menu = Gtk.Menu()
item = Gtk.MenuItem(label="x")
menu.append(item)
bg = menu.get_style_context().get_property("background-color", Gtk.StateFlags.NORMAL)
hover = item.get_style_context().get_property("background-color", Gtk.StateFlags.PRELIGHT)
print("menu alpha %.0f, hover alpha %.0f" % (bg.alpha, hover.alpha))
PY
)"
    expect "tray menu: solid background, highlighted item on hover" "menu alpha 1, hover alpha 1" "$got"
}

test_bar_sway() {
    stub eww
    sway_stub
    cp "$HERE/sway-get_outputs.json" "$STUBS/swaymsg.get_outputs"
    cp "$HERE/sway-get_workspaces.json" "$STUBS/swaymsg.get_workspaces"
    # One output change: three events at once.
    printf '{ "change": "unspecified" }\n{ "change": "unspecified" }\n{ "change": "unspecified" }\n' \
        > "$STUBS/swaymsg.events"
    local cfg="eww -c $TMP/run/eww/wayland-1"
    : > "$CALLS"
    XFT_DPI=144 BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 run_sway timeout 5 "$BAR" watch || true
    expect "sway: bars per active output, tray on the first, 96 dpi height, small font at scale 1 below 4k" \
        "$cfg --no-daemonize open bar --id bar-HEADLESS-1 --screen HEADLESS-1 --arg output=HEADLESS-1 --arg height=23 --arg tray=true --arg small=true;$cfg --no-daemonize open bar --id bar-HEADLESS-2 --screen HEADLESS-2 --arg output=HEADLESS-2 --arg height=23 --arg tray=false --arg small=false" \
        "$(grep ' open ' "$CALLS" | head -n 2 | paste -sd ';')"
    expect "sway: bars reopened once when outputs change" "2" "$(grep -c ' close-all' "$CALLS")"
    expect "sway: bars in place, no new daemon" "0" "$(grep -c ' kill$' "$CALLS")"
    expect "sway: no i3-msg" "" "$(grep '^i3-msg' "$CALLS" || true)"
    expect "per-session config of WAYLAND_DISPLAY links the eww files" "$HOME_DIR/.config/eww/eww.yuck" \
        "$(readlink "$TMP/run/eww/wayland-1/eww.yuck")"

    # No exclusive zone on HEADLESS-2 (no bar), then two on HEADLESS-1
    # (bars of two daemons): opened again with a new daemon each time.
    local missing
    for missing in 'select(.output == "HEADLESS-2").rect.y = 0' 'select(.output == "HEADLESS-1").rect.y = 46'; do
        sway_stub
        jq "map($missing)" "$HERE/sway-get_workspaces.json" > "$STUBS/swaymsg.get_workspaces.once"
        : > "$CALLS"
        BAR_RETRY_S=0 BAR_SIZE_CHECK_S=0 run_sway timeout 5 "$BAR" watch || true
        # Start: 2 rounds; the output change: 1.
        expect "sway: $missing: opened again" "3" "$(grep -c ' close-all' "$CALLS")"
        expect "sway: $missing: a new daemon of this config first" \
            "$cfg kill;pkill-display -f eww -c $TMP/run/eww/wayland-1 " \
            "$(grep -E ' kill$|^pkill-display -f eww' "$CALLS" | paste -sd ';')"
    done

    # bar (start) without DISPLAY (sway without Xwayland); sway is gone, so
    # the watcher ends at once.
    touch "$TMP/sway-gone"
    : > "$CALLS"
    run_sway env -u DISPLAY "$BAR" || fail "sway: bar exited $?"
    expect "sway: bar starts without DISPLAY" "$cfg ping;$cfg kill;$cfg daemon;$cfg ping" \
        "$(grep -E ' (ping|kill|daemon)$' "$CALLS" | paste -sd ';')"
}

main() {
    command -v jq >/dev/null || { echo "SKIP: jq not installed"; exit 0; }
    mkdir -p "$STUBS" "$HOME_DIR/bin" "$HOME_DIR/.config/eww"
    touch "$HOME_DIR/.config/eww/eww.yuck" "$HOME_DIR/.config/eww/eww.scss"
    ln -s "$(readlink -f "$WM_MSG")" "$HOME_DIR/bin/wm-msg"
    test_yuck
    test_status_blocks
    test_block_click
    test_block_tooltips
    test_net_info
    test_disk_info
    test_cpu_info
    test_cpu_usage
    test_mem_info
    test_theme_mode
    test_i3_workspaces
    test_i3_mode
    test_bar
    test_bar_sway
    test_tray_menu_style
    exit "$FAILED"
}

main "$@"
