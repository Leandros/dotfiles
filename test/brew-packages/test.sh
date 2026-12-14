#!/usr/bin/env bash
#
# Runs install_system_packages from bootstrap.sh for macOS with stubs for
# brew and xcode-select. The formulae come from Homebrew's API, newer than a
# Homebrew whose auto-update is off (.zshrc sets HOMEBREW_NO_AUTO_UPDATE):
# Homebrew 6.0.2 failed to upgrade gnupg 2.5.24_1, a dependent `brew
# install` upgrades, with "unknown install step: terminate_process"
# (2026-12). So `brew update` runs before `brew install`, and its failure
# stops bootstrap, as apt-get update does.
# `brew install` also runs a periodic `brew cleanup`, which failed it on
# root-owned files in Homebrew's bootsnap cache (Permission denied, from a
# `sudo brew` in 2025): bootstrap's installs (packages, mosh) skip it.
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
    grep --color=never -E '^readonly ALX_[A-Z_]+=' "$BOOTSTRAP" || true
    sed -n '/^brew_install() {$/,/^}$/p' "$BOOTSTRAP"
    sed -n '/^install_system_packages() {$/,/^}$/p' "$BOOTSTRAP"
    sed -n '/^install_mosh() {$/,/^}$/p' "$BOOTSTRAP"
} > "$FUNCS"

mkdir -p "$STUBS"
# brew logs its first argument (install: and HOMEBREW_NO_INSTALL_CLEANUP)
# and exits with $BREW_UPDATE_RC for update.
cat > "$STUBS/brew" <<EOF
#!/bin/sh
if [ "\$1" = install ]; then
    echo "brew install cleanup=\${HOMEBREW_NO_INSTALL_CLEANUP:+off}" >> '$CALLS'
else
    echo "brew \$1" >> '$CALLS'
fi
[ "\$1" = update ] && exit "\${BREW_UPDATE_RC:-0}"
exit 0
EOF
printf '#!/bin/sh\necho /Library/Developer/CommandLineTools\n' > "$STUBS/xcode-select"
chmod +x "$STUBS/brew" "$STUBS/xcode-select"

# Runs a function (default install_system_packages) for macOS; prints its
# output and the exit code. Extra env assignments come first.
run() {
    local env=() func=install_system_packages
    while [[ $# -gt 0 && "$1" == *=* ]]; do env+=("$1"); shift; done
    [[ $# -eq 0 ]] || func="$1"
    : > "$CALLS"
    env -u HOMEBREW_NO_INSTALL_CLEANUP PATH="$STUBS:$PATH" ${env[@]+"${env[@]}"} bash -c "
        set -euo pipefail
        DISTRO=macos SUDO=
        source '$FUNCS'
        $func
    " 2>&1 && echo "rc=0" || echo "rc=$?"
}

out="$(run)"
calls="$(tr '\n' ' ' < "$CALLS")"
if [[ "$calls" == "brew update brew install cleanup=off " ]]; then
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

out="$(run install_mosh)"
calls="$(tr '\n' ' ' < "$CALLS")"
if [[ "$calls" == "brew install cleanup=off " && "$out" == *"rc=0" ]]; then
    ok "mosh: brew install without cleanup"
else
    fail "mosh: calls '$calls', $out"
fi

exit "$FAILED"
