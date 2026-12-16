#!/usr/bin/env bash
#
# Starts gdb with the repo's .gdbinit (and the .gdbinit.local and .gdb.py
# it sources) in fedora:45 (gdb 18), ubuntu:22.04 (gdb 12.1, the first with
# `set logging enabled`) and amazonlinux:2 (gdb 8, AL2's):
# - no warning at the start. gdb 12+ warned about `set logging on/off`
#   (deprecated for `set logging enabled on/off`, which gdb 8 lacks).
# - step_to_call, run in /bin/true stopped in exit(), switches logging:
#   its line "step_to_call command stopped at:" with a call instruction
#   lands in ~/gdb.txt, and logging is off afterwards.
#
# Needs docker and network (gdb packages).
#
# Usage: test/gdbinit/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
readonly REPO
readonly IMAGES="fedora:45 ubuntu:22.04 amazonlinux:2"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

# Prints "start=<output>", "trace=<gdb.txt>", "after=<show logging>",
# one value per line, newlines as " | ".
probe() {
    local image="$1" install="dnf install -y -q gdb"
    case "$image" in
        amazonlinux:2) install="yum install -y -q gdb" ;;
        ubuntu:*) install="apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends gdb" ;;
    esac
    docker run --rm -v "$REPO:/src:ro,z" "$image" bash -c "
        { $install; } >/dev/null 2>&1
        cp /src/.gdbinit /src/.gdbinit.local /src/.gdb.py ~/
        flat() { tr '\n' '|' | sed 's/|/ | /g'; }
        echo \"start=\$(gdb -batch -ex quit 2>&1 | flat)\"
        # disable-randomization off: docker does not allow it (personality).
        out=\"\$(gdb -batch -ex 'set disable-randomization off' -ex 'break exit' -ex run -ex step_to_call -ex 'show logging' /bin/true 2>&1)\"
        echo \"trace=\$(cat ~/gdb.txt 2>/dev/null | flat)\"
        echo \"after=\$(printf '%s\n' \"\$out\" | grep -i -E 'logging enabled|logs will be written|currently logging' | flat)\"
        echo \"errors=\$(printf '%s\n' \"\$out\" | grep -i -E 'undefined|error|warning' | flat)\"
    "
}

for image in $IMAGES; do
    result="$(probe "$image")"
    value() { sed -n "s/^$1=//p" <<<"$result"; }

    start="$(value start)"
    if [[ -z "$start" ]]; then
        ok "$image: gdb starts without output"
    else
        fail "$image: gdb start: $start"
    fi

    trace="$(value trace)"
    if [[ "$trace" == *"step_to_call command stopped at:"*call* ]]; then
        ok "$image: step_to_call logs to ~/gdb.txt"
    else
        fail "$image: ~/gdb.txt: '$trace'"
    fi

    # gdb 12+: "logging enabled: off"; gdb 8: "Future logs will be written".
    after="$(value after)"
    if [[ "$after" == *"Logging is disabled"* || "$after" == *"Future logs will be written"* ]]; then
        ok "$image: logging off after step_to_call"
    else
        fail "$image: logging after step_to_call: '$after'"
    fi

    errors="$(value errors)"
    if [[ -z "$errors" ]]; then
        ok "$image: step_to_call without errors or warnings"
    else
        fail "$image: step_to_call: $errors"
    fi
done

exit "$FAILED"
