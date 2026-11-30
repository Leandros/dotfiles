#!/usr/bin/env bash
#
# Checks the screen locker PAM stacks (pam-conf/swaylock, pam-conf/i3lock)
# with pamtester in a fedora:45 container: the password is checked before
# the fingerprint, so a typed password unlocks without waiting for a finger;
# an empty or wrong password reaches the fingerprint module.
#
# pam_fprintd needs fprintd and a sensor, so the test swaps its line for
# pam_exec with a stub that logs the call and sleeps like a waiting sensor.
#
# Usage: test/lock-pam/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
readonly HERE REPO

# z: SELinux hosts relabel the mount so the container may read it.
docker run --rm -i -v "$REPO/pam-conf:/pam-conf:ro,z" fedora:45 bash -s <<'EOF'
set -euo pipefail
dnf install -y -q pamtester >/dev/null
useradd -m tester
echo 'tester:secret' | chpasswd

FAILED=0
fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

cat > /usr/local/bin/finger <<'STUB'
#!/bin/sh
echo called >> /tmp/finger.log
sleep 5
exit 1
STUB
chmod +x /usr/local/bin/finger
touch /tmp/finger.log
chmod 666 /tmp/finger.log

# Prints "<pamtester exit> <seconds> <fingerprint calls>".
auth() {
    local service="$1" password="$2" start rc=0
    : > /tmp/finger.log
    start="$(date +%s)"
    printf '%s\n' "$password" | su tester -c "pamtester $service tester authenticate" >/dev/null 2>&1 || rc=$?
    echo "$rc $(( $(date +%s) - start )) $(wc -l < /tmp/finger.log)"
}

for name in swaylock i3lock; do
    grep -q '^-auth   sufficient  pam_fprintd.so ' "/pam-conf/$name" \
        && ok "$name: fingerprint line present" \
        || fail "$name: no pam_fprintd line"
    sed 's|^-auth   sufficient  pam_fprintd.so .*|auth sufficient pam_exec.so quiet /usr/local/bin/finger|' \
        "/pam-conf/$name" > "/etc/pam.d/$name"

    read -r rc secs calls <<< "$(auth "$name" secret)"
    [[ $rc -eq 0 && $secs -le 2 && $calls -eq 0 ]] \
        && ok "$name: password unlocks without the fingerprint (${secs}s)" \
        || fail "$name: password: exit $rc, ${secs}s, fingerprint calls $calls"

    read -r rc secs calls <<< "$(auth "$name" '')"
    [[ $rc -ne 0 && $calls -eq 1 ]] \
        && ok "$name: empty field reaches the fingerprint" \
        || fail "$name: empty field: exit $rc, fingerprint calls $calls"

    read -r rc secs calls <<< "$(auth "$name" wrong)"
    [[ $rc -ne 0 && $calls -eq 1 ]] \
        && ok "$name: wrong password falls through to the fingerprint, then fails" \
        || fail "$name: wrong password: exit $rc, fingerprint calls $calls"
done
exit "$FAILED"
EOF
