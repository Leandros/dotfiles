#!/usr/bin/env bash
#
# Runs zsh_url from bootstrap.sh with a curl stub. zsh.org keeps only the
# newest release in pub/ and moves the older ones to pub/old/: at 5.9.3's
# release the pinned 5.9.2 gave a 404 and bootstrap stopped. The URL is
# pub/ while it exists there, else pub/old/.
#
# Usage: test/zsh-url/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly BOOTSTRAP="$HERE/../../bootstrap.sh"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" FUNCS="$TMP/funcs.sh"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }
check() { # description, expected, actual
    if [[ "$2" == "$3" ]]; then ok "$1"; else fail "$1: want '$2', got '$3'"; fi
}

sed -n '/^zsh_url() {$/,/^}$/p' "$BOOTSTRAP" > "$FUNCS"

# curl succeeds only for the URL in $EXISTS (its last argument is the URL).
mkdir -p "$STUBS"
cat > "$STUBS/curl" <<'EOF'
#!/bin/sh
for url; do :; done
[ "$url" = "$EXISTS" ] && exit 0
echo "curl: (22) The requested URL returned error: 404" >&2
exit 22
EOF
chmod +x "$STUBS/curl"

# $1: the URL that exists. Prints zsh_url's answer for 5.9.2.
url_for() {
    PATH="$STUBS:$PATH" EXISTS="$1" bash -c "
        set -euo pipefail
        readonly ZSH_VERSION_PIN=5.9.2
        source '$FUNCS'
        zsh_url
    " 2>/dev/null || true
}

readonly NEW="https://www.zsh.org/pub/zsh-5.9.2.tar.xz" OLD="https://www.zsh.org/pub/old/zsh-5.9.2.tar.xz"
check "the newest release: pub/" "$NEW" "$(url_for "$NEW")"
check "an older release: pub/old/" "$OLD" "$(url_for "$OLD")"

exit "$FAILED"
