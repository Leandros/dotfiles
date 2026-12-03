#!/usr/bin/env bash
#
# Runs install_mosh from bootstrap.sh for amzn2 with stubs for
# amazon-linux-extras and yum. The internal AL2 build's extras catalog has
# only the docker topic: `install epel` exits 4 ("Topic epel is not
# found."), which stopped bootstrap. That case must warn and skip mosh;
# other failures must still stop it.
#
# Usage: test/mosh/test.sh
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

# install_mosh and what it uses, as defined in bootstrap.sh.
{
    grep -E '^(log|warn|die|have)\(\) ' "$BOOTSTRAP"
    grep -E '^readonly ALX_[A-Z_]+=' "$BOOTSTRAP" || true
    sed -n '/^install_mosh() {$/,/^}$/p' "$BOOTSTRAP"
} > "$FUNCS"

mkdir -p "$STUBS"
# Exits with $ALX_RC, as amazon-linux-extras does for the catalog's answer.
cat > "$STUBS/amazon-linux-extras" <<EOF
#!/bin/sh
echo "amazon-linux-extras \$*" >> '$CALLS'
[ "\$ALX_RC" = 4 ] && echo "Topic epel is not found." >&2
exit "\$ALX_RC"
EOF
printf '#!/bin/sh\necho "yum $*" >> %q\n' "$CALLS" > "$STUBS/yum"
chmod +x "$STUBS/amazon-linux-extras" "$STUBS/yum"

# $1: amazon-linux-extras exit code. Prints the output; returns its status.
run() {
    : > "$CALLS"
    ALX_RC="$1" PATH="$STUBS:$PATH" bash -c "
        set -euo pipefail
        DISTRO=amzn2 SUDO=''
        source '$FUNCS'
        install_mosh
    " 2>&1
}

if out="$(run 4)"; then
    ok "topic missing: bootstrap goes on"
else
    fail "topic missing: install_mosh failed: $out"
fi
if grep -q 'WARN:.*mosh' <<<"$out"; then
    ok "topic missing: warns"
else
    fail "topic missing: no warning: $out"
fi
if grep -q '^yum install' "$CALLS"; then
    fail "topic missing: yum install ran"
else
    ok "topic missing: no yum install"
fi

if out="$(run 0)" && grep -q '^yum install .*mosh' "$CALLS"; then
    ok "topic present: mosh installed"
else
    fail "topic present: $out"
fi

if out="$(run 1)"; then
    fail "other extras failure: install_mosh succeeded"
else
    ok "other extras failure: stops"
fi

exit "$FAILED"
