#!/usr/bin/env bash
#
# patches/sway-audio-idle-inhibit-<SWAY_AUDIO_IDLE_INHIBIT_PATCH>.patch
# (upstream pull request #49): 0.2.0 opens its system bus connection at
# start and first uses it when audio starts. Left alone that long, the
# connection is gone (sd-bus authenticates only on use), logind's Inhibit
# fails with ENOTCONN and the daemon aborts: on this machine at every
# login where the first stream came a minute or more after it.
#
# Downloads the release bootstrap.sh pins, applies the patch, builds it
# with meson as bootstrap does, then links a small program against the
# patched and the unpatched src/idle.cpp. Each takes the idle inhibitor
# DELAY seconds after it started (as for the first stream), checks it in
# logind's list, and releases it. The unpatched one must abort (control:
# the delay shows the bug), the patched one must hold and release it.
#
# Needs network, the build dependencies (bootstrap: meson gcc-c++
# pulseaudio-libs-devel systemd-devel) and the host's system bus with
# logind; holds an idle inhibitor for a moment. Takes DELAY (70 s; 35 s
# still worked) plus the build.
#
# Usage: test/sway-audio-idle-inhibit-patch/test.sh [DELAY]
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
readonly ROOT
readonly DELAY="${1:-70}"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

constant() { sed -n "s/^readonly $1=\"\(.*\)\"$/\1/p" "$ROOT/bootstrap.sh"; }
VERSION="$(constant SWAY_AUDIO_IDLE_INHIBIT_VERSION)"
PATCH_NAME="$(constant SWAY_AUDIO_IDLE_INHIBIT_PATCH)"
readonly VERSION PATCH_NAME
readonly PATCH="$ROOT/patches/sway-audio-idle-inhibit-$PATCH_NAME.patch"

# Exit status: 0 held and released, 1 not held, 2 not released, 134 abort.
# The handler ends an abort() without a core dump.
cat > "$TMP/harness.cpp" <<'EOF'
#include <csignal>
#include <cstdlib>
#include <string>
#include <unistd.h>

#include "idle.hpp"

static bool held() {
    std::string cmd = "busctl --json=short call org.freedesktop.login1 /org/freedesktop/login1 "
                      "org.freedesktop.login1.Manager ListInhibitors | grep -q "
                      "'\"idle\",\"sway-audio-idle-inhibit\",\"Audio is playing\",\"block\",[0-9]*," +
                      std::to_string(getpid()) + "\\]'";
    return system(cmd.c_str()) == 0;
}

int main(int argc, char **argv) {
    signal(SIGABRT, [](int) { _exit(134); });
    Idle idle;
    sleep(atoi(argv[1]));
    idle.update(true);
    if (!held()) return 1;
    idle.update(false);
    if (held()) return 2;
    return 0;
}
EOF

# harness SRC NAME: builds the program against SRC's idle.cpp.
harness() {
    # shellcheck disable=SC2046 # pkg-config prints separate flags
    g++ -std=c++17 -DHAVE_SYSTEMD -I"$1/include" "$1/src/idle.cpp" "$TMP/harness.cpp" \
        $(pkg-config --cflags --libs libsystemd) -o "$TMP/$2"
}

main() {
    if [[ -n "$VERSION" && -n "$PATCH_NAME" && -f "$PATCH" ]]; then
        ok "bootstrap.sh pins $VERSION with $PATCH_NAME"
    else
        fail "bootstrap.sh: no version, patch name or patch file ($VERSION, $PATCH)"
        exit 1
    fi
    curl -fsSL "https://github.com/ErikReider/SwayAudioIdleInhibit/archive/refs/tags/v$VERSION.tar.gz" |
        tar -xz -C "$TMP"
    local src="$TMP/SwayAudioIdleInhibit-$VERSION"
    cp -r "$src" "$TMP/unpatched-src"
    if patch -d "$src" -p1 -s < "$PATCH"; then
        ok "the patch applies to $VERSION"
    else
        fail "the patch does not apply to $VERSION"
        exit 1
    fi
    if (cd "$src" && meson setup build --buildtype=release -Dwerror=false >/dev/null &&
        meson compile -C build >/dev/null); then
        ok "the patched release builds"
    else
        fail "the patched release does not build"
    fi
    harness "$src" patched
    harness "$TMP/unpatched-src" unpatched

    echo "Taking the inhibitor $DELAY s after the start, patched and unpatched..."
    local rc_patched=0 rc_unpatched=0 pid
    "$TMP/patched" "$DELAY" > "$TMP/patched.out" 2>&1 &
    pid=$!
    "$TMP/unpatched" "$DELAY" > "$TMP/unpatched.out" 2>&1 || rc_unpatched=$?
    wait "$pid" || rc_patched=$?

    if [[ "$rc_unpatched" == 134 ]]; then
        ok "control: unpatched aborts ($(head -n 1 "$TMP/unpatched.out"))"
    else
        fail "control: unpatched exited $rc_unpatched, not an abort: a longer DELAY? $(cat "$TMP/unpatched.out")"
    fi
    case "$rc_patched" in
        0) ok "patched: holds the idle inhibitor and releases it" ;;
        *) fail "patched: exit $rc_patched (1 not held, 2 not released, 134 abort): $(cat "$TMP/patched.out")" ;;
    esac
    [[ "$FAILED" -eq 0 ]] && echo "all passed"
    return "$FAILED"
}

main "$@"
