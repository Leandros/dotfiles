#!/usr/bin/env bash
#
# Runs install_debuggers from bootstrap.sh with stubs for the package
# managers, for each distro case:
# - Debian/Ubuntu (apt-get), Fedora/EL/AL2023 (dnf): gdb and lldb.
# - AL2: gdb only (no lldb package), with a warning.
# - macOS: no install, a warning for gdb: lldb comes with the Command Line
#   Tools (Homebrew needs them), Homebrew's gdb does not run on Apple
#   Silicon.
# Every case links ~/.gdbinit, ~/.gdbinit.local, ~/.gdb.py (.gdbinit
# sources both) and ~/.lldbinit to the repo's files.
#
# Usage: test/debuggers/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
readonly REPO
readonly BOOTSTRAP="$REPO/bootstrap.sh"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" FUNCS="$TMP/funcs.sh" CALLS="$TMP/calls"
readonly INIT_FILES=".gdbinit .gdbinit.local .gdb.py .lldbinit"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

# install_debuggers and what it uses, as defined in bootstrap.sh.
{
    grep -E '^(log|warn|die|have)\(\) ' "$BOOTSTRAP"
    sed -n '/^link() {$/,/^}$/p' "$BOOTSTRAP"
    sed -n '/^link_lldb_python() {$/,/^}$/p' "$BOOTSTRAP"
    sed -n '/^install_debuggers() {$/,/^}$/p' "$BOOTSTRAP"
} > "$FUNCS"

mkdir -p "$STUBS"
for cmd in apt-get dnf yum brew; do
    printf '#!/bin/sh\necho "%s $*" >> %q\n' "$cmd" "$CALLS" > "$STUBS/$cmd"
    chmod +x "$STUBS/$cmd"
done
# `lldb -P` fails: no Python module link to make (Fedora's lldb finds it).
cat > "$STUBS/lldb" <<'EOF'
#!/bin/sh
[ "$1" = -P ] && exit 1
echo "lldb version 21.1.8"
EOF
chmod +x "$STUBS/lldb"

# $1: DISTRO. Runs in a fresh HOME; prints the output, returns its status.
run() {
    local distro="$1"
    : > "$CALLS"
    rm -rf "${TMP:?}/home"
    mkdir -p "$TMP/home"
    HOME="$TMP/home" PATH="$STUBS:/usr/bin:/bin" bash -c "
        set -euo pipefail
        DISTRO='$distro' SUDO='' DOTFILES_DIR='$REPO' BACKUP_DIR='$TMP/backup'
        source '$FUNCS'
        install_debuggers
    " 2>&1
}

check_links() {
    local name="$1" file
    for file in $INIT_FILES; do
        if [[ "$(readlink "$TMP/home/$file" 2>/dev/null)" == "$REPO/$file" ]]; then
            ok "$name: ~/$file links to the repo"
        else
            fail "$name: ~/$file -> $(readlink "$TMP/home/$file" 2>/dev/null || echo MISSING)"
        fi
    done
}

for distro in debian ubuntu; do
    if out="$(run "$distro")" && grep -q '^apt-get install .*\bgdb\b.*\blldb\b' "$CALLS"; then
        ok "$distro: apt-get installs gdb and lldb"
    else
        fail "$distro: $out $(cat "$CALLS")"
    fi
    check_links "$distro"
done

for distro in fedora rhel amzn2023; do
    if out="$(run "$distro")" && grep -q '^dnf install .*\bgdb\b.*\blldb\b' "$CALLS"; then
        ok "$distro: dnf installs gdb and lldb"
    else
        fail "$distro: $out $(cat "$CALLS")"
    fi
    check_links "$distro"
done

if out="$(run amzn2)" && grep -q '^yum install .*\bgdb\b' "$CALLS" \
    && ! grep -q 'lldb' "$CALLS"; then
    ok "amzn2: yum installs gdb, no lldb"
else
    fail "amzn2: $out $(cat "$CALLS")"
fi
if grep -q 'WARN:.*lldb' <<<"$out"; then
    ok "amzn2: warns about lldb"
else
    fail "amzn2: no lldb warning: $out"
fi
check_links amzn2

if out="$(run macos)" && [[ ! -s "$CALLS" ]]; then
    ok "macos: nothing installed"
else
    fail "macos: $out $(cat "$CALLS")"
fi
if grep -q 'WARN:.*gdb' <<<"$out" && ! grep -q 'WARN:.*lldb' <<<"$out"; then
    ok "macos: warns about gdb only"
else
    fail "macos: warnings: $out"
fi
check_links macos

exit "$FAILED"
