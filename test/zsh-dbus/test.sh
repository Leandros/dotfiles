#!/usr/bin/env bash
#
# .zshrc's "no session bus" block: on Linux without a session bus (ssh to a
# server: no DBUS_SESSION_BUS_ADDRESS, no $XDG_RUNTIME_DIR/bus), D-Bus
# clients start one with dbus-launch and leave it running. gh's keyring
# lookup (lazygit runs `gh auth token` at each start) left 3,720 of them on
# the AL2 dev desktop; they used up the user's inotify instances, and
# rust-analyzer started without a file watcher. The block sets
# DBUS_SESSION_BUS_ADDRESS=disabled:, so they fail at once. A real bus
# (desktops, systemd user bus) and macOS stay as they are.
#
# Functions with fixed input, then, where gh and dbus-launch exist, a real
# `gh auth token` must start no dbus-daemon.
#
# Needs zsh.
#
# Usage: test/zsh-dbus/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
readonly ROOT

command -v zsh >/dev/null || { echo "SKIP: zsh not installed"; exit 0; }

TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }
expect() {
    if [[ "$3" == "$2" ]]; then ok "$1"; else fail "$1: want '$2', got '$3'"; fi
}

readonly BLOCK="$TMP/block.zsh"
sed -n '/^# >>> no session bus$/,/^# <<< no session bus$/p' "$ROOT/.zshrc" >"$BLOCK"
if [[ ! -s "$BLOCK" ]]; then
    fail "no block between '# >>> no session bus' and '# <<< no session bus' in .zshrc"
    exit 1
fi

# A runtime directory with a bus socket, and one without.
mkdir -p "$TMP/run-bus" "$TMP/run-empty"
python3 -c 'import socket, sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$TMP/run-bus/bus"

# address OSTYPE XDG_RUNTIME_DIR [DBUS_SESSION_BUS_ADDRESS]: the address
# after the block, "unset" when it is not set.
address() {
    local envs=(env -u DBUS_SESSION_BUS_ADDRESS -u XDG_RUNTIME_DIR)
    [[ -n "$2" ]] && envs+=("XDG_RUNTIME_DIR=$2")
    [[ -n "${3:-}" ]] && envs+=("DBUS_SESSION_BUS_ADDRESS=$3")
    "${envs[@]}" zsh -f -c "OSTYPE='$1'; source '$BLOCK'; print -r -- \${DBUS_SESSION_BUS_ADDRESS-unset}"
}

expect "Linux, no bus: disabled" "disabled:" "$(address linux-gnu "$TMP/run-empty")"
expect "Linux, no XDG_RUNTIME_DIR: disabled" "disabled:" "$(address linux-gnu "")"
expect "Linux, bus socket in XDG_RUNTIME_DIR: unset" "unset" "$(address linux-gnu "$TMP/run-bus")"
expect "Linux, address set: kept" "unix:path=/tmp/b" "$(address linux-gnu "$TMP/run-empty" unix:path=/tmp/b)"
expect "macOS: unset" "unset" "$(address darwin23.0 "$TMP/run-empty")"
if [[ "$(env -u DBUS_SESSION_BUS_ADDRESS zsh -f -c "source '$BLOCK'; print -r -- \${(t)DBUS_SESSION_BUS_ADDRESS}")" == *export* ]]; then
    ok "the address is exported"
else
    fail "the address is not exported"
fi

# The leak itself: only where it can happen (no bus here, gh, dbus-launch).
if [[ "$OSTYPE" != linux* || -n "${DBUS_SESSION_BUS_ADDRESS:-}" || -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" ]] \
    || ! command -v gh >/dev/null || ! command -v dbus-launch >/dev/null; then
    ok "skip gh check: a session bus, or no gh or dbus-launch"
    exit "$FAILED"
fi
daemons() { pgrep -u "$(id -u)" -x dbus-daemon | sort -n || true; }
before="$(daemons)"
zsh -f -c "source '$BLOCK'; gh auth token --hostname github.com" >/dev/null 2>&1 || true
sleep 1
new="$(comm -13 <(echo "$before") <(daemons))"
if [[ -z "$new" ]]; then
    ok "gh auth token starts no dbus-daemon"
else
    fail "gh auth token started dbus-daemon $new"
    # shellcheck disable=SC2086 # one pid per word
    kill $new 2>/dev/null || true
fi

exit "$FAILED"
