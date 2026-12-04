#!/usr/bin/env bash
#
# The first Tab after `just ` must complete the justfile's recipes. just's
# zsh completion is dynamic: from fpath its first call only registered the
# completer, so the first Tab completed nothing. write_just_compl from
# bootstrap.sh appends a call of the completer. Types into an interactive
# zsh through zpty.
#
# Needs just and zsh.
#
# Usage: test/just-completion/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly BOOTSTRAP="$HERE/../../bootstrap.sh"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

command -v just >/dev/null || { echo "SKIP: just not installed"; exit 0; }
command -v zsh >/dev/null || { echo "SKIP: zsh not installed"; exit 0; }

# $1: completion directory. Prints the line after `just b` and one Tab.
first_tab() {
    rm -f "$TMP/zcompdump"
    zsh -f -c '
        zmodload zsh/zpty
        zpty -b z "env -i HOME=$HOME PATH=$PATH TERM=dumb zsh -f -i"
        zpty -w z "fpath=($1 \$fpath); autoload -Uz compinit; compinit -u -d $2; cd $3; PS1=\"> \""
        sleep 1
        zpty -r -t z junk 2>/dev/null || true
        zpty -w -n z "just b"$'"'"'\t'"'"'
        sleep 2
        out=""
        while zpty -r -t z chunk 2>/dev/null; do out+="$chunk"; done
        zpty -d z
        print -r -- "${out//$'"'"'\r'"'"'/}"
    ' zsh "$1" "$TMP/zcompdump" "$TMP/proj" | tail -n 1
}

mkdir -p "$TMP/proj" "$TMP/plain" "$TMP/fixed"
printf 'build:\n\techo b\ntest:\n\techo t\n' > "$TMP/proj/justfile"

# just's own script, as upstream suggests it.
JUST_COMPLETE=zsh just > "$TMP/plain/_just"
# bootstrap's.
bash -c "
    set -euo pipefail
    $(grep -E '^die\(\) ' "$BOOTSTRAP")
    $(sed -n '/^write_just_compl() {$/,/^}$/p' "$BOOTSTRAP")
    write_just_compl \"\$(command -v just)\" '$TMP/fixed/_just'
"

if [[ "$(first_tab "$TMP/plain")" != *"just build"* ]]; then
    ok "just's own script: the first Tab completes nothing (the bug)"
else
    ok "just's own script completes on the first Tab now: the workaround may go"
fi
got="$(first_tab "$TMP/fixed")"
if [[ "$got" == *"just build"* ]]; then
    ok "bootstrap's: the first Tab completes 'just build'"
else
    fail "bootstrap's: first Tab gave '$got'"
fi

exit "$FAILED"
