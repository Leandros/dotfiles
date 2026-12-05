#!/usr/bin/env bash
#
# Tests the power modes of bin/pwr and power-mode/power-mode-auto against a
# stub busctl that keeps the active profile in a file, and a fake sysfs.
# The udev rule is checked with `udevadm test` on this machine's power
# supplies (skipped without them or without --extra-rules-dir).
#
# Usage: test/power-mode/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PWR="$HERE/../../bin/pwr"
readonly AUTO="$HERE/../../power-mode/power-mode-auto"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly CALLS="$TMP/calls" STATE="$TMP/profile" STUBS="$TMP/stubs" SYSFS="$TMP/sys"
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

write_stubs() {
    mkdir -p "$STUBS"
    # busctl [--timeout=N] get-property|set-property BUS PATH IFACE PROP [s VALUE]
    cat > "$STUBS/busctl" <<EOF
#!/usr/bin/env bash
echo "busctl \$*" >> "$CALLS"
[[ -f "$TMP/down" ]] && { echo "Unit tuned-ppd.service not found." >&2; exit 1; }
args=()
for a in "\$@"; do [[ "\$a" == --* ]] || args+=("\$a"); done
case "\${args[0]}" in
    get-property) printf 's "%s"\n' "\$(cat "$STATE")" ;;
    set-property) echo "\${args[6]}" > "$STATE" ;;
esac
EOF
    printf '#!/bin/sh\necho "pkill $*" >> "%s"\n' "$CALLS" > "$STUBS/pkill"
    # systemctl: lists nvidia-powerd.service only where $TMP/powerd exists.
    cat > "$STUBS/systemctl" <<EOF
#!/usr/bin/env bash
if [[ "\$1" == list-unit-files ]]; then
    [[ -f "$TMP/powerd" ]] && echo "nvidia-powerd.service enabled enabled"
    exit 0
fi
echo "systemctl \$*" >> "$CALLS"
EOF
    chmod +x "$STUBS/busctl" "$STUBS/pkill" "$STUBS/systemctl"
}

pwr() { PATH="$STUBS:$PATH" "$PWR" "$@" || fail "pwr $* exited $?"; }
auto() { POWER_MODE_SYSFS="$SYSFS" POWER_MODE_STATE="$TMP/last-ac" PATH="$STUBS:$PATH" "$AUTO" || fail "power-mode-auto exited $?"; }

# add_supply NAME TYPE ONLINE
add_supply() {
    local dir="$SYSFS/class/power_supply/$1"
    mkdir -p "$dir"
    echo "$2" > "$dir/type"
    echo "$3" > "$dir/online"
}

test_pwr() {
    echo balanced > "$STATE"
    : > "$CALLS"
    pwr performance
    expect "pwr performance sets the performance profile" "performance" "$(cat "$STATE")"
    expect "pwr mode prints performance" "performance" "$(pwr mode)"
    if grep -q "pkill -USR1 -x i3status" "$CALLS"; then
        ok "pwr redraws the bar after a switch"
    else
        fail "pwr did not signal i3status: $(cat "$CALLS")"
    fi

    pwr battery
    expect "pwr battery sets power-saver" "power-saver" "$(cat "$STATE")"
    expect "pwr mode prints battery for power-saver" "battery" "$(pwr mode)"

    pwr balanced
    expect "pwr balanced sets balanced" "balanced" "$(cat "$STATE")"
    expect "pwr mode prints balanced" "balanced" "$(pwr mode)"

    : > "$CALLS"
    pwr mode > /dev/null
    if grep -q "^busctl --timeout=" "$CALLS"; then
        ok "pwr mode cannot hang the bar"
    else
        fail "pwr mode calls busctl without a timeout: $(cat "$CALLS")"
    fi

    touch "$TMP/down"
    local out status=0
    out="$(PATH="$STUBS:$PATH" "$PWR" mode 2>/dev/null)" || status=$?
    rm -f "$TMP/down"
    expect "pwr mode without a daemon prints nothing" "" "$out"
    if [[ $status -ne 0 ]]; then
        ok "pwr mode without a daemon fails"
    else
        fail "pwr mode without a daemon exited 0"
    fi

    expect "pwr rejects extra arguments" \
        "usage: pwr lock [--nofork] | sleep | hibernate | performance | balanced | battery | mode" \
        "$(PATH="$STUBS:$PATH" "$PWR" battery now 2>&1 || true)"
}

test_auto() {
    add_supply BAT0 Battery 1
    add_supply AC Mains 1
    echo balanced > "$STATE"
    auto
    expect "on AC: performance" "performance" "$(cat "$STATE")"

    echo 0 > "$SYSFS/class/power_supply/AC/online"
    auto
    expect "on battery: balanced (power-saver is too slow)" "balanced" "$(cat "$STATE")"

    # A USB-C port that powers a phone is not the laptop's power source.
    add_supply ucsi-source-psy-USBC000:001 USB 1
    auto
    expect "a USB supply does not count as AC" "balanced" "$(cat "$STATE")"

    # A replayed event (`udevadm trigger`, e.g. from an installer) with the
    # same AC state keeps a mode chosen by hand.
    echo power-saver > "$STATE"
    auto
    expect "same AC state again: the manual choice stays" "power-saver" "$(cat "$STATE")"
    echo 1 > "$SYSFS/class/power_supply/AC/online"
    auto
    expect "plugged in: performance" "performance" "$(cat "$STATE")"
    echo balanced > "$STATE"
    rm -f "$TMP/last-ac"
    auto
    expect "boot (no state yet): sets the mode" "performance" "$(cat "$STATE")"

    rm -rf "$SYSFS"
    add_supply BAT0 Battery 1
    echo balanced > "$STATE"
    : > "$CALLS"
    auto
    expect "without an AC adapter nothing changes" "balanced" "$(cat "$STATE")"
    expect "without an AC adapter busctl is not called" "" "$(cat "$CALLS")"
}

# nvidia-powerd (Dynamic Boost) runs only on AC: on battery it has nothing
# to boost and keeps waking the machine.
test_nvidia_powerd() {
    rm -rf "$SYSFS" "$TMP/last-ac"
    add_supply BAT0 Battery 1
    add_supply AC Mains 1
    : > "$CALLS"
    auto
    expect "no nvidia-powerd unit: not touched" "" "$(grep '^systemctl' "$CALLS" || true)"

    touch "$TMP/powerd"
    rm -f "$TMP/last-ac"
    : > "$CALLS"
    auto
    expect "on AC: nvidia-powerd started" "systemctl start --no-block nvidia-powerd.service" \
        "$(grep '^systemctl' "$CALLS" || true)"

    echo 0 > "$SYSFS/class/power_supply/AC/online"
    : > "$CALLS"
    auto
    expect "on battery: nvidia-powerd stopped" "systemctl stop --no-block nvidia-powerd.service" \
        "$(grep '^systemctl' "$CALLS" || true)"

    : > "$CALLS"
    auto
    expect "same AC state again: nvidia-powerd left alone" "" "$(grep '^systemctl' "$CALLS" || true)"
}

# The rule starts the service on a change of any power supply: the P14s
# Gen 6 (kernel 7.2) sends no uevent for the AC adapter (Mains) itself,
# only for BAT0 and the USB-C supplies, which see the new AC state.
test_rule() {
    local rules="$TMP/rules" supply name n=0
    if ! udevadm test --help 2>&1 | grep -q -- --extra-rules-dir; then
        ok "rule: skipped (udevadm without --extra-rules-dir)"
        return
    fi
    mkdir -p "$rules"
    cp "$HERE/../../power-mode/90-power-mode-auto.rules" "$rules/"
    for supply in /sys/class/power_supply/*; do
        [[ -e "$supply" ]] || continue
        name="$(basename "$supply")"
        n=$((n + 1))
        if udevadm test --action=change --extra-rules-dir="$rules" "$supply" 2>&1 \
            | grep -q 'RUN{program} : /usr/bin/systemctl start --no-block power-mode-auto.service'; then
            ok "rule: change of $name ($(cat "$supply/type")) starts the service"
        else
            fail "rule: change of $name ($(cat "$supply/type")) does not start the service"
        fi
    done
    [[ $n -gt 0 ]] || ok "rule: skipped (no power supplies)"
}

main() {
    write_stubs
    test_rule
    test_pwr
    test_auto
    test_nvidia_powerd
    exit "$FAILED"
}

main "$@"
