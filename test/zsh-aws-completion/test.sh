#!/usr/bin/env bash
#
# Tab after `aws ... s3 cp build/a` must complete the local file.
# aws_completer completes commands and options only: for a local path it
# prints nothing, and zsh's matcher-list then ran it once per matcher (3)
# and completed nothing. .zshrc's bashcompinit line for aws needs `-o
# default`: with no match from aws_completer, zsh completes files.
#
# The block from .zshrc in an interactive zsh through zpty, with a stub
# aws_completer (logs each call; completes `s3 c` to `cp`), the user's
# matcher-list (oh-my-zsh), and Ctrl-T logging BUFFER.
#
# Needs zsh.
#
# Usage: test/zsh-aws-completion/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
readonly ROOT

command -v zsh >/dev/null || { echo "SKIP: zsh not installed"; exit 0; }

TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }
expect() {
    if [[ "$3" == "$2" ]]; then ok "$1"; else fail "$1: want '$2', got '$3'"; fi
}

readonly BLOCK="$TMP/block.zsh" LOG="$TMP/log" CALLS="$TMP/calls"
sed -n '/^# ━━ Terraform, OpenTofu and AWS CLI completion/,/^fi$/p' "$ROOT/.zshrc" >"$BLOCK"
if ! grep -q 'aws_completer' "$BLOCK"; then
    fail "no aws_completer line in .zshrc's bash-style completion block"
    exit 1
fi

mkdir -p "$TMP/bin" "$TMP/work/build"
touch "$TMP/work/build/app.tar.gz"
cat >"$TMP/bin/aws_completer" <<EOF
#!/bin/sh
echo call >>'$CALLS'
case "\$COMP_LINE" in
    *" s3 c") echo cp ;;
esac
EOF
chmod +x "$TMP/bin/aws_completer"

cat >"$TMP/rc.zsh" <<EOF
PATH='$TMP/bin':\$PATH
autoload -Uz compinit && compinit -u -d '$TMP/zcompdump'
zstyle ':completion:*' matcher-list 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' 'r:|=*' 'l:|=* r:|=*'
source '$BLOCK'
_t_log() { print -r -- "\$BUFFER" >>'$LOG' }
zle -N _t_log
bindkey '^T' _t_log
PS1='> '
cd '$TMP/work'
EOF
cat >"$TMP/drive.zsh" <<'EOF'
zmodload zsh/zpty
zpty -b z "env -u TMUX TERM=xterm-256color zsh -f -i"
drain() { local c; while zpty -r -t z c; do :; done }
zpty -w z "source $1"
sleep 1
drain
# Each case: the line, Tab, Ctrl-T logs BUFFER, Ctrl-U clears it.
case_() { zpty -w -n z "$1"$'\t'; sleep 1.5; drain; zpty -w -n z $'\C-t\C-u'; sleep 0.3; drain; }
case_ 'aws --region eu-central-1 s3 cp build/a'
case_ 'aws s3 c'
zpty -d z
EOF
: >"$CALLS"
zsh -f "$TMP/drive.zsh" "$TMP/rc.zsh" </dev/null >/dev/null 2>&1 || true

expect "a local path: Tab completes the file" "aws --region eu-central-1 s3 cp build/app.tar.gz " "$(sed -n 1p "$LOG" 2>/dev/null)"
expect "a subcommand: Tab uses aws_completer" "aws s3 cp " "$(sed -n 2p "$LOG" 2>/dev/null)"
expect "aws_completer runs once per Tab" 2 "$(wc -l <"$CALLS" | tr -d ' ')"

exit "$FAILED"
