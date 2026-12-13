#!/usr/bin/env bash
#
# Runs install_rust_analyzer from bootstrap.sh with a stub rustup. rustup
# makes its proxies (~/.cargo/bin/rust-analyzer -> rustup) only when it
# installs or updates itself: with the link gone, "component add" succeeded
# and rust-analyzer was still not on PATH.
#
# Usage: test/rust-analyzer/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly BOOTSTRAP="$HERE/../../bootstrap.sh"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly BIN="$TMP/cargo/bin" FUNCS="$TMP/funcs.sh"
FAILED=0

check() { # description, expected, actual
    if [[ "$2" == "$3" ]]; then
        printf 'ok:   %s\n' "$1"
    else
        printf "FAIL: %s: want '%s', got '%s'\n" "$1" "$2" "$3"
        FAILED=1
    fi
}

sed -n '/^install_rust_analyzer() {$/,/^}$/p' "$BOOTSTRAP" > "$FUNCS"
mkdir -p "$BIN"
# As the real one: the name it is called by selects the tool.
cat > "$BIN/rustup" <<'EOS'
#!/bin/sh
echo "$(basename "$0") $*"
EOS
chmod +x "$BIN/rustup"

run() {
    bash -c "
        set -euo pipefail
        CARGO_HOME_DIR='$TMP/cargo' RUSTUP_HOME_DIR='$TMP/rustup' RUST_TOOLCHAIN=stable
        quiet() { \"\$@\" >/dev/null; }
        source '$FUNCS'
        install_rust_analyzer
    "
}

run
check "missing proxy is made" "rust-analyzer --version" "$("$BIN/rust-analyzer" --version 2>&1 || true)"
run
check "second run keeps it" "rustup" "$(readlink "$BIN/rust-analyzer")"

ln -sfn "$TMP/gone" "$BIN/rust-analyzer"
run
check "dangling link is replaced" "rustup" "$(readlink "$BIN/rust-analyzer")"

# rustup also makes its proxies as hard links or copies.
rm "$BIN/rust-analyzer"
echo other > "$BIN/rust-analyzer"
run
check "an existing file is kept" "other" "$(cat "$BIN/rust-analyzer")"

exit "$FAILED"
