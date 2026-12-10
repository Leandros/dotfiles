#!/usr/bin/env bash
#
# Proton Mail under sway runs through X11 (xwayland-satellite): Chromium's
# native Wayland touchpad scrolling is far too fast and has no setting.
# applications/proton-mail.desktop shadows the package's entry (same file
# ID) with --ozone-platform=x11; bootstrap links it into
# ~/.local/share/applications with desktop-wayland, verify.sh checks it.
# Static: desktop-file-validate (where installed), the flag, TryExec (no
# entry without the app), the package's keys kept, the link and its check.
#
# Usage: test/proton-mail-desktop/test.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
readonly ROOT
FILE="$ROOT/applications/proton-mail.desktop"
FAILED=0

ok() { echo "ok:   $1"; }
fail() { echo "FAIL: $1"; FAILED=1; }
key() { sed -n "s/^$1=//p" "$FILE" 2>/dev/null; }
expect() {
    if [[ "$2" == "$3" ]]; then ok "$1"; else fail "$1: want '$2', got '$3'"; fi
}

if [[ -f "$FILE" ]]; then ok "applications/proton-mail.desktop exists"; else fail "applications/proton-mail.desktop missing"; fi
if command -v desktop-file-validate >/dev/null; then
    if out="$(desktop-file-validate "$FILE" 2>&1)" && [[ -z "$out" ]]; then
        ok "desktop-file-validate"
    else
        fail "desktop-file-validate: $out"
    fi
fi
expect "Exec through X11" "proton-mail --ozone-platform=x11 %U" "$(key Exec)"
expect "TryExec" "proton-mail" "$(key TryExec)"
# The package's entry (proton-mail 1.16.1): name, icon, mailto handler.
expect "Name" "Proton Mail" "$(key Name)"
expect "Icon" "proton-mail" "$(key Icon)"
expect "MimeType" "x-scheme-handler/mailto;" "$(key MimeType)"
expect "Categories" "Network;Email;" "$(key Categories)"

# Function bodies captured first: grep -q in a pipe ends early, and sed's
# SIGPIPE fails the pipe under pipefail.
# shellcheck disable=SC2016 # the lines as they are in the files
want_link='link "$d/applications/proton-mail.desktop" "$HOME/.local/share/applications/proton-mail.desktop"'
# shellcheck disable=SC2016
want_check='check_link "$HOME/.local/share/applications/proton-mail.desktop" "$D/applications/proton-mail.desktop"'
body="$(sed -n '/^link_wayland_dotfiles() {/,/^}/p' "$ROOT/bootstrap.sh")"
if grep -qF "$want_link" <<< "$body"; then
    ok "bootstrap links it (desktop-wayland)"
else
    fail "link_wayland_dotfiles does not link it"
fi
body="$(sed -n '/^check_wayland() {/,/^}/p' "$ROOT/test/bootstrap/verify.sh")"
if grep -qF "$want_check" <<< "$body"; then
    ok "verify.sh checks the link"
else
    fail "check_wayland has no check_link for it"
fi
exit "$FAILED"
