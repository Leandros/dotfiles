#!/usr/bin/env bash
#
# Runs install_system_packages from bootstrap.sh for macOS with stubs for
# brew and xcode-select. The formulae come from Homebrew's API, newer than a
# Homebrew whose auto-update is off (.zshrc sets HOMEBREW_NO_AUTO_UPDATE):
# Homebrew 6.0.2 failed to upgrade gnupg 2.5.24_1, a dependent `brew
# install` upgrades, with "unknown install step: terminate_process"
# (2026-12). So `brew update` runs before `brew install`, and its failure
# stops bootstrap, as apt-get update does.
#
# Usage: test/brew-packages/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly BOOTSTRAP="$HERE/../../bootstrap.sh"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" FUNCS="$TMP/funcs.sh" CALLS="$TMP/calls"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

# install_system_packages and what it uses, as defined in bootstrap.sh.
{
    grep --color=never -E '^(log|warn|die|have)\(\) ' "$BOOTSTRAP"
    sed -n '/^install_system_packages() {$/,/^}$/p' "$BOOTSTRAP"
} > "$FUNCS"

mkdir -p "$STUBS"
# brew logs its first argument and exits with $BREW_UPDATE_RC for update.
cat > "$STUBS/brew" <<EOF
#!/bin/sh
echo "brew \$1" >> '$CALLS'
[ "\$1" = update ] && exit "\${BREW_UPDATE_RC:-0}"
exit 0
EOF
printf '#!/bin/sh\necho /Library/Developer/CommandLineTools\n' > "$STUBS/xcode-select"
chmod +x "$STUBS/brew" "$STUBS/xcode-select"

# Runs the function for macOS; prints its output and the exit code.
run() {
    : > "$CALLS"
    env PATH="$STUBS:$PATH" "$@" bash -c "
        set -euo pipefail
        DISTRO=macos SUDO=
        source '$FUNCS'
        install_system_packages
    " 2>&1 && echo "rc=0" || echo "rc=$?"
}

out="$(run)"
calls="$(tr '\n' ' ' < "$CALLS")"
if [[ "$calls" == "brew update brew install " ]]; then
    ok "brew update before brew install"
else
    fail "brew calls: '$calls' ($out)"
fi
if [[ "$out" == *"rc=0" ]]; then ok "succeeds"; else fail "exit: $out"; fi

out="$(run BREW_UPDATE_RC=1)"
calls="$(tr '\n' ' ' < "$CALLS")"
if [[ "$out" != *"rc=0" && "$calls" != *install* ]]; then
    ok "a failed brew update stops before brew install"
else
    fail "failed update: calls '$calls', $out"
fi

exit "$FAILED"
