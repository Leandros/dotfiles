#!/usr/bin/env bash
#
# Runs bin/idle-why with stubs (busctl, pactl, swaymsg, i3-msg,
# xidlehook-client, libinput) and a fake /proc, and checks that it names
# what keeps the session from locking or suspending: no idle daemon or no
# timeout, logind block inhibitors, audio streams (sway-audio-idle-inhibit
# in sway, xidlehook --not-when-audio in X), windows (sway inhibit_idle,
# fullscreen windows in X), disabled xidlehook timers, CanSuspend, the lid
# while docked; and that `input` counts events per input device.
#
# Usage: test/idle-why/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT="$HERE/../../bin/idle-why"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" SCEN="$TMP/scen" PROC="$TMP/proc"
FAILED=0
OUT=""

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

# has NAME LINE: the last run printed LINE (a whole line).
has() {
    if grep -qxF -- "$2" <<< "$OUT"; then
        ok "$1"
    else
        fail "$1: no line '$2' in:"$'\n'"$OUT"
    fi
}

lacks() {
    if grep -qF -- "$2" <<< "$OUT"; then
        fail "$1: '$2' in:"$'\n'"$OUT"
    else
        ok "$1"
    fi
}

# The stubs answer from files in $SCEN; a missing file is the quiet default.
write_stubs() {
    mkdir -p "$STUBS"
    cat > "$STUBS/busctl" <<EOF
#!/bin/sh
for a in "\$@"; do last="\$a"; done
case "\$*" in
    *ListInhibitors*) cat "$SCEN/inhibitors.json" 2>/dev/null || echo '{"type":"a(ssssuu)","data":[[]]}' ;;
    *CanSuspend*) echo "s \\"\$(cat "$SCEN/cansuspend" 2>/dev/null || echo yes)\\"" ;;
    *get-property*)
        if [ -f "$SCEN/prop.\$last" ]; then cat "$SCEN/prop.\$last"; exit; fi
        case "\$last" in
            Docked|OnExternalPower) echo "b false" ;;
            HandleLidSwitchDocked) echo 's "ignore"' ;;
            *) echo 's "suspend"' ;;
        esac ;;
    *) echo "busctl stub: \$*" >&2; exit 1 ;;
esac
EOF
    cat > "$STUBS/pactl" <<EOF
#!/bin/sh
for a in "\$@"; do last="\$a"; done
cat "$SCEN/\$last.json" 2>/dev/null || echo '[]'
EOF
    cat > "$STUBS/swaymsg" <<EOF
#!/bin/sh
cat "$SCEN/sway-tree.json" 2>/dev/null || echo '{"nodes":[]}'
EOF
    cat > "$STUBS/i3-msg" <<EOF
#!/bin/sh
cat "$SCEN/i3-tree.json" 2>/dev/null || echo '{"nodes":[]}'
EOF
    cat > "$STUBS/xidlehook-client" <<EOF
#!/bin/sh
printf '%s\n' "\$*" > "$SCEN/xidlehook-client.args"
cat "$SCEN/xidlehook-query" 2>/dev/null
EOF
    cat > "$STUBS/libinput" <<EOF
#!/bin/sh
cat "$SCEN/libinput"
EOF
    chmod +x "$STUBS"/*
}

# proc PID ENV ARGS...: a fake process of this user; ENV is one
# NAME=VALUE entry or empty.
proc() {
    local pid="$1" env="$2"
    shift 2
    mkdir -p "$PROC/$pid"
    printf '%s\0' "$@" > "$PROC/$pid/cmdline"
    if [[ -n "$env" ]]; then printf '%s\0' "$env" > "$PROC/$pid/environ"; else : > "$PROC/$pid/environ"; fi
    printf '%s\n' "${1##*/}" | cut -c1-15 > "$PROC/$pid/comm"
}

reset() { rm -rf "$SCEN" "$PROC"; mkdir -p "$SCEN" "$PROC"; }

# run SESSION ARGS...: SESSION is sway, x, xrdp or none; sets OUT to the
# exit status and the output.
run() {
    local session="$1" rc=0 out
    shift
    local -a env=(HOME="$TMP/home" PATH="$STUBS:/usr/bin:/bin" XDG_RUNTIME_DIR="$TMP/run"
        IDLE_WHY_PROC="$PROC")
    case "$session" in
        sway) env+=(DISPLAY=:1 SWAYSOCK=/run/sway.sock WAYLAND_DISPLAY=wayland-1) ;;
        x)    env+=(DISPLAY=:0) ;;
        xrdp) env+=(DISPLAY=:10 XRDP_SESSION=1) ;;
    esac
    out="$(env -i "${env[@]}" /bin/bash "$SCRIPT" "$@" 2>&1)" || rc=$?
    OUT="$rc"$'\n'"$out"
}

# The tilde stays: swayidle's sh expands it.
# shellcheck disable=SC2088
readonly SWAYIDLE=(swayidle -w timeout 600 'loginctl lock-session' timeout 900 'systemctl suspend'
    lock '~/bin/pwr lock' before-sleep '~/bin/pwr lock')
readonly XIDLEHOOK=(xidlehook --not-when-audio --not-when-fullscreen --detect-sleep
    --socket "$TMP/run/xidlehook.sock"
    --timer 300 'loginctl lock-session' '' --timer 420 'systemctl suspend' '')

# A sink input: index, corked, client, application, binary, pid, media.
stream() {
    printf '{"index":%s,"corked":%s,"client":%s,"properties":{"application.name":"%s","application.process.binary":"%s","application.process.id":"%s","media.name":"%s"}}' \
        "$@"
}

# A sway view: app_id, title, inhibit_idle, application inhibitor, visible,
# fullscreen_mode.
view() {
    printf '{"type":"con","app_id":"%s","name":"%s","inhibit_idle":%s,"idle_inhibitors":{"user":"fullscreen","application":"%s"},"visible":%s,"fullscreen_mode":%s,"nodes":[],"floating_nodes":[]}' \
        "$@"
}

inhibitors() {
    local IFS=,
    printf '{"type":"a(ssssuu)","data":[[%s]]}\n' "$*" > "$SCEN/inhibitors.json"
}

test_sway_clear() {
    reset
    proc 101 WAYLAND_DISPLAY=wayland-1 "${SWAYIDLE[@]}"
    proc 102 WAYLAND_DISPLAY=wayland-1 /usr/local/bin/sway-audio-idle-inhibit
    # Another sway session's swayidle (no timeouts) is not this one's.
    proc 103 WAYLAND_DISPLAY=wayland-2 swayidle -w
    inhibitors '["sleep","NetworkManager","turn off networks","delay",0,900]'
    printf '{"nodes":[%s]}' "$(view Alacritty nvim false none true 0)" > "$SCEN/sway-tree.json"
    run sway
    has "sway: session" "Session: sway (wayland-1)"
    has "sway: this session's swayidle and its timeouts" \
        "Idle daemon: swayidle (pid 101): lock after 10 min, suspend after 15 min"
    has "sway: nothing blocks" "Nothing blocks the idle lock or suspend now."
    lacks "sway: delay inhibitors are no blockers" "NetworkManager"
    lacks "sway: the other session's swayidle" "pid 103"
    expect "sway: exit 0" "0" "$(head -n 1 <<< "$OUT")"
}

test_sway_blocked() {
    reset
    proc 101 WAYLAND_DISPLAY=wayland-1 "${SWAYIDLE[@]}"
    proc 102 WAYLAND_DISPLAY=wayland-1 /usr/local/bin/sway-audio-idle-inhibit
    proc 300 WAYLAND_DISPLAY=wayland-1 bash /home/u/bin/caffeinate
    inhibitors '["idle","sway-audio-idle-inhibit","Audio is playing","block",1000,102]' \
        '["sleep","caffeinate","no idle suspend","block",1000,301]' \
        '["handle-lid-switch","gsd","lid","block",1000,302]'
    printf '[%s,%s,%s]' "$(stream 112 false '"111"' speech-dispatcher-dummy sd_dummy 7972 playback)" \
        "$(stream 113 true '"112"' Firefox firefox 6416 AudioStream)" \
        "$(stream 114 false null loopback '' '' 'Loopback')" > "$SCEN/sink-inputs.json"
    printf '[%s]' "$(stream 7 false '"120"' zoom zoom 4000 'audio capture')" > "$SCEN/source-outputs.json"
    printf '{"nodes":[{"type":"workspace","nodes":[%s,%s,%s]}]}' \
        "$(view org.mozilla.firefox 'YouTube - Mozilla Firefox' true enabled true 0)" \
        "$(view mpv 'video.mkv - mpv' true none true 1)" \
        "$(view org.mozilla.firefox 'Meet - Mozilla Firefox' false enabled false 0)" > "$SCEN/sway-tree.json"
    echo "b true" > "$SCEN/prop.Docked"
    echo no > "$SCEN/cansuspend"
    run sway
    has "sway: lock heading" "Blocks the idle lock and suspend:"
    has "sway: logind idle inhibitor" \
        "  - logind idle inhibitor: sway-audio-idle-inhibit (pid 102): Audio is playing"
    has "sway: the uncorked stream that keeps sway-audio-idle-inhibit on" \
        "  - audio playback (sway-audio-idle-inhibit): speech-dispatcher-dummy (sd_dummy, pid 7972): playback"
    has "sway: recording counts for sway-audio-idle-inhibit" \
        "  - audio recording (sway-audio-idle-inhibit): zoom (zoom, pid 4000): audio capture"
    lacks "sway: corked streams are no blockers" "Firefox (firefox"
    lacks "sway: streams without a client are ignored" "Loopback"
    has "sway: the application's idle inhibitor" \
        "  - window org.mozilla.firefox \"YouTube - Mozilla Firefox\": the application inhibits idle"
    has "sway: fullscreen" "  - window mpv \"video.mkv - mpv\": fullscreen (inhibit_idle fullscreen)"
    has "sway: suspend heading" "Blocks the idle suspend and pwr sleep:"
    has "sway: logind sleep inhibitor" "  - logind sleep inhibitor: caffeinate (pid 301): no idle suspend"
    has "sway: CanSuspend" "  - logind CanSuspend is no: systemctl suspend fails"
    has "sway: lid heading" "Lid close does not suspend:"
    has "sway: docked" "  - docked (an external display or a dock): HandleLidSwitchDocked=ignore"
    has "sway: lid inhibitor" "  - logind handle-lid-switch inhibitor: gsd (pid 302): lid"
    has "sway: hidden application inhibitor is a note" \
        "  - window org.mozilla.firefox \"Meet - Mozilla Firefox\": inhibits idle while visible (hidden now)"
    lacks "sway: no all-clear" "Nothing blocks"
}

test_sway_no_daemon() {
    reset
    # shellcheck disable=SC2088
    proc 101 WAYLAND_DISPLAY=wayland-1 swayidle -w lock '~/bin/pwr lock'
    printf '[%s]' "$(stream 112 false '"111"' speech-dispatcher-dummy sd_dummy 7972 playback)" \
        > "$SCEN/sink-inputs.json"
    run sway
    has "sway: no timeouts" "Idle daemon: swayidle (pid 101): no timeouts"
    has "sway: no lock timeout" \
        "  - swayidle (pid 101) has no lock timeout (no ~/.config/idle.conf at its start? idle-timeout)"
    has "sway: no suspend timeout" \
        "  - swayidle (pid 101) has no suspend timeout (no ~/.config/idle.conf at its start? idle-timeout)"
    has "sway: audio inhibitor missing" \
        "  - sway-audio-idle-inhibit does not run: playing audio does not keep the session awake"
    lacks "sway: streams do not matter without it" "speech-dispatcher"

    # caffeinate display-off: the outputs turn off in place of the suspend.
    reset
    # shellcheck disable=SC2088
    proc 101 WAYLAND_DISPLAY=wayland-1 swayidle -w timeout 600 'loginctl lock-session' \
        timeout 900 'swaymsg "output * power off"' resume 'swaymsg "output * power on"' lock '~/bin/pwr lock'
    run sway
    has "sway: display-off timeout" "Idle daemon: swayidle (pid 101): lock after 10 min, display off after 15 min"
    has "sway: display-off in place of suspend" \
        "  - swayidle (pid 101) turns the display off in place of the suspend (caffeinate display-off)"
    lacks "sway: display-off is not a missing idle.conf" "has no suspend timeout"

    reset
    run sway
    has "sway: no swayidle" "Idle daemon: none"
    has "sway: no swayidle blocks" "  - no swayidle runs in this session (idle-timeout start)"
}

test_x() {
    reset
    proc 201 DISPLAY=:0 "${XIDLEHOOK[@]}"
    proc 202 DISPLAY=:0 bash /home/u/bin/caffeinate display
    cat > "$SCEN/xidlehook-query" <<'EOF'
QueryResult(
    [
        QueryResult {
            timer: 0,
            time: 300s,
            activation: [
                "loginctl lock-session",
            ],
            abortion: [],
            deactivation: [],
            disabled: true,
        },
        QueryResult {
            timer: 1,
            time: 420s,
            activation: [
                "systemctl suspend",
            ],
            abortion: [],
            deactivation: [],
            disabled: true,
        },
    ],
)
EOF
    printf '[%s,%s]' "$(stream 112 false '"111"' speech-dispatcher-dummy sd_dummy 7972 playback)" \
        "$(stream 114 false null loopback '' '' 'Loopback')" > "$SCEN/sink-inputs.json"
    printf '[%s]' "$(stream 7 false '"120"' zoom zoom 4000 'audio capture')" > "$SCEN/source-outputs.json"
    cat > "$SCEN/i3-tree.json" <<'EOF'
{"nodes":[{"window":null,"fullscreen_mode":0,"nodes":[
  {"window":1234,"fullscreen_mode":1,"name":"Resolve","window_properties":{"class":"resolve"},"nodes":[]},
  {"window":1235,"fullscreen_mode":0,"name":"term","window_properties":{"class":"Alacritty"},"nodes":[]}]}]}
EOF
    inhibitors '["idle","someapp","busy","block",1000,500]'
    run x
    has "X: session" "Session: X (:0)"
    has "X: xidlehook, chained times, conditions" \
        "Idle daemon: xidlehook (pid 201): lock after 5 min, suspend after 12 min; not while audio plays or a window is fullscreen"
    expect "X: query on xidlehook's socket" "--socket $TMP/run/xidlehook.sock query" \
        "$(cat "$SCEN/xidlehook-client.args")"
    has "X: disabled lock timer" "  - xidlehook timer 0 (lock) is disabled: caffeinate (pid 202) holds it off"
    has "X: disabled suspend timer" "  - xidlehook timer 1 (suspend) is disabled: caffeinate (pid 202) holds it off"
    has "X: any uncorked playback stream" \
        "  - audio playback (xidlehook --not-when-audio): speech-dispatcher-dummy (sd_dummy, pid 7972): playback"
    has "X: also without a client" "  - audio playback (xidlehook --not-when-audio): loopback: Loopback"
    lacks "X: recording does not count" "zoom"
    has "X: fullscreen window" "  - window resolve \"Resolve\": fullscreen (xidlehook --not-when-fullscreen)"
    lacks "X: other windows" "Alacritty"
    has "X: logind idle inhibitors are a note" \
        "  - logind idle inhibitor: someapp (pid 500): busy (xidlehook ignores it)"

    rm "$PROC/202" -r
    run x
    has "X: disabled without caffeinate" \
        "  - xidlehook timer 1 (suspend) is disabled, no caffeinate runs (xidlehook-client --socket $TMP/run/xidlehook.sock control --action enable)"

    reset
    run x
    has "X: no xidlehook" "  - no xidlehook runs in this session (idle-timeout start)"

    reset
    run xrdp
    has "xrdp: no daemon by design" "  - xrdp session: no idle daemon (idle-timeout starts none)"
}

test_no_session() {
    reset
    proc 101 "WAYLAND_DISPLAY=wayland-1" "${SWAYIDLE[@]}"
    # A tty or ssh: the session comes from the running swayidle.
    printf 'WAYLAND_DISPLAY=wayland-1\0SWAYSOCK=/run/sway.sock\0' > "$PROC/101/environ"
    run none
    has "no session: swayidle's" "Session: sway (wayland-1), from swayidle (pid 101)"
    has "no session: its timeouts" "Idle daemon: swayidle (pid 101): lock after 10 min, suspend after 15 min"
}

test_input() {
    reset
    cat > "$SCEN/libinput" <<'EOF'
-event6   DEVICE_ADDED                 SYNA8022:00 06CB:CE67 Touchpad    seat0 default group1  cap:pg  size 112x57mm
-event3   DEVICE_ADDED                 AT Translated Set 2 keyboard      seat0 default group7  cap:k
-event4   DEVICE_ADDED                 TPPS/2 Elan TrackPoint            seat0 default group8  cap:p left
-event3   KEYBOARD_KEY                 +0.054s	*** (-1) released
-event4   POINTER_MOTION               1  +2.309s	 -0.85/  0.00 ( -1.00/ +0.00)
 event4   POINTER_MOTION               2  +2.344s	 -0.60/  0.00 ( -1.00/ +0.00)
-event6   GESTURE_HOLD_BEGIN           +5.054s	2
 event6   GESTURE_HOLD_END             +5.062s	2 cancelled
-event4   POINTER_MOTION               3  +9.100s	 -0.60/  0.00 ( -1.00/ +0.00)
EOF
    run sway input 5
    has "input: per device, by count" "event4 TPPS/2 Elan TrackPoint: 3 events (POINTER_MOTION 3)"
    has "input: event types" "event6 SYNA8022:00 06CB:CE67 Touchpad: 2 events (GESTURE_HOLD_BEGIN 1, GESTURE_HOLD_END 1)"
    lacks "input: the Enter key-up at the start is skipped" "keyboard"

    printf -- '-event3   DEVICE_ADDED                 AT Translated Set 2 keyboard      seat0 default\n' \
        > "$SCEN/libinput"
    run sway input 5
    has "input: quiet" "No input events in 5 s: input does not keep the session awake."

    echo "Failed to open /dev/input/event3 (Permission denied)" > "$SCEN/libinput"
    run sway input 5
    expect "input: no access fails" "1" "$(head -n 1 <<< "$OUT")"

    run sway input 0
    expect "input: bad seconds" "2" "$(head -n 1 <<< "$OUT")"
    run sway bogus
    expect "unknown command: usage, exit 2" "2" "$(head -n 1 <<< "$OUT")"
}

main() {
    write_stubs
    test_sway_clear
    test_sway_blocked
    test_sway_no_daemon
    test_x
    test_no_session
    test_input
    [[ "$FAILED" -eq 0 ]] && echo "all passed"
    return "$FAILED"
}

main "$@"
