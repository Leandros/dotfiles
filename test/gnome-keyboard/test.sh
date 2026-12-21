#!/usr/bin/env bash
#
# Runs setup_gnome_keyboard from bootstrap.sh (RHEL 10 desktop apps) with
# stubs for gsettings (values in files), localectl, dbus-run-session and
# link: Bone 2 is added to GNOME's input sources after the ones there (a
# fresh user has none: then localed's layout, else us, comes first), the
# left Alt/Ctrl swap to the xkb options, nothing twice on a second run, and
# without a session bus gsettings runs in dbus-run-session.
#
# Usage: test/gnome-keyboard/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly BOOTSTRAP="$HERE/../../bootstrap.sh"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" FUNCS="$TMP/funcs.sh" CALLS="$TMP/calls" STORE="$TMP/store"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then ok "$name"; else fail "$name: want '$want', got '$got'"; fi
}

{
    grep -E '^(log|warn|die|have)\(\) ' "$BOOTSTRAP"
    grep -E '^readonly (CONSOLE_XKB_OPTIONS|GNOME_[A-Z_]+)=' "$BOOTSTRAP"
    sed -n '/^gnome_gsettings() {$/,/^}$/p; /^localed_layouts() {$/,/^}$/p; /^setup_gnome_keyboard() {$/,/^}$/p' "$BOOTSTRAP"
    # link is bootstrap's; here it records its arguments.
    echo "link() { echo \"link \$*\" >> '$CALLS'; }"
} > "$FUNCS"

mkdir -p "$STUBS"
# gsettings get|set SCHEMA KEY [VALUE]; the empty defaults as GNOME's.
cat > "$STUBS/gsettings" <<EOF
#!/usr/bin/env bash
echo "gsettings \$*" >> '$CALLS'
f='$STORE/'"\$2.\$3"
case "\$1" in
    get)
        if [[ -f "\$f" ]]; then cat "\$f"
        elif [[ "\$3" == sources ]]; then echo '@a(ss) []'
        else echo '@as []'; fi
        ;;
    set) mkdir -p '$STORE'; echo "\$4" > "\$f" ;;
esac
EOF
cat > "$STUBS/dbus-run-session" <<EOF
#!/usr/bin/env bash
echo "dbus-run-session" >> '$CALLS'
[[ "\$1" == -- ]] && shift
exec "\$@"
EOF
chmod +x "$STUBS"/*

# $1: localectl's X11 Layout ("" for none), $2: DBUS_SESSION_BUS_ADDRESS.
run() {
    : > "$CALLS"
    rm -f "$STUBS/localectl"
    if [[ -n "$1" ]]; then
        printf '#!/bin/sh\nprintf "   System Locale: LANG=en_US.UTF-8\\n       X11 Layout: %s\\n"\n' "$1" > "$STUBS/localectl"
        chmod +x "$STUBS/localectl"
    fi
    env -u DBUS_SESSION_BUS_ADDRESS ${2:+DBUS_SESSION_BUS_ADDRESS="$2"} PATH="$STUBS:/usr/bin:/bin" bash -c "
        set -euo pipefail
        DOTFILES_DIR=/dots
        source '$FUNCS'
        setup_gnome_keyboard
    " 2>&1
}

value() { cat "$STORE/org.gnome.desktop.input-sources.$1" 2>/dev/null || echo unset; }

# Fresh user, localed says de.
rm -rf "$STORE"
out="$(run de unix:path=/run/user/1000/bus)" || fail "fresh: $out"
expect "fresh: localed's layout, then bone2" "[('xkb', 'de'), ('xkb', 'bone2')]" "$(value sources)"
expect "fresh: Alt/Ctrl swap" "['ctrl:swap_lalt_lctl']" "$(value xkb-options)"
expect "fresh: ~/.config/xkb linked" "link /dots/xkb $HOME/.config/xkb" "$(grep '^link' "$CALLS")"
if grep -q '^dbus-run-session' "$CALLS"; then fail "session bus: dbus-run-session used"; else ok "session bus: gsettings direct"; fi

# Second run: nothing added twice, nothing written.
out="$(run de unix:path=/run/user/1000/bus)" || fail "rerun: $out"
expect "rerun: sources unchanged" "[('xkb', 'de'), ('xkb', 'bone2')]" "$(value sources)"
expect "rerun: options unchanged" "['ctrl:swap_lalt_lctl']" "$(value xkb-options)"
expect "rerun: no set" "" "$(grep 'gsettings set' "$CALLS" || true)"

# The user's own sources and options stay, in their order.
rm -rf "$STORE"
mkdir -p "$STORE"
echo "[('xkb', 'us'), ('xkb', 'de+nodeadkeys')]" > "$STORE/org.gnome.desktop.input-sources.sources"
echo "['compose:ralt']" > "$STORE/org.gnome.desktop.input-sources.xkb-options"
out="$(run de unix:path=/run/user/1000/bus)" || fail "existing: $out"
expect "existing: bone2 appended" "[('xkb', 'us'), ('xkb', 'de+nodeadkeys'), ('xkb', 'bone2')]" "$(value sources)"
expect "existing: swap appended" "['compose:ralt', 'ctrl:swap_lalt_lctl']" "$(value xkb-options)"

# localed with two layouts and no localectl at all.
rm -rf "$STORE"
out="$(run "us,de" unix:path=/run/user/1000/bus)" || fail "two layouts: $out"
expect "localed us,de: both, then bone2" "[('xkb', 'us'), ('xkb', 'de'), ('xkb', 'bone2')]" "$(value sources)"
rm -rf "$STORE"
out="$(run "" unix:path=/run/user/1000/bus)" || fail "no localed: $out"
expect "no localed: us, then bone2" "[('xkb', 'us'), ('xkb', 'bone2')]" "$(value sources)"

# No session bus (bootstrap over ssh): a private one.
rm -rf "$STORE"
out="$(run de "")" || fail "no bus: $out"
expect "no bus: still set" "[('xkb', 'de'), ('xkb', 'bone2')]" "$(value sources)"
if grep -q '^dbus-run-session' "$CALLS"; then ok "no bus: dbus-run-session"; else fail "no bus: gsettings without dbus-run-session"; fi

# .zshrc sets "disabled:" without a session bus (ssh): no bus either.
rm -rf "$STORE"
out="$(run de "disabled:")" || fail "disabled: $out"
expect "disabled: still set" "[('xkb', 'de'), ('xkb', 'bone2')]" "$(value sources)"
if grep -q '^dbus-run-session' "$CALLS"; then ok "disabled: dbus-run-session"; else fail "disabled: gsettings without dbus-run-session"; fi

exit "$FAILED"
