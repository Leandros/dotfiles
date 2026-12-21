#!/usr/bin/env bash
#
# .zshrc's bracketed-paste widget (_paste_strip_newline): a terminal paste
# drops trailing newlines, and in vi visual mode replaces the selection, as
# zsh's own widget does; in line mode the lines' text, not the line breaks
# around them (zsh's own joined the lines). Types into an interactive
# zsh through zpty; Ctrl-T logs CURSOR and BUFFER (line breaks as \n).
#
# Needs zsh.
#
# Usage: test/zsh-paste/test.sh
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

readonly WIDGET="$TMP/widget.zsh" LOG="$TMP/log"
sed -n '/^_paste_cut_region() {$/,/^}$/p; /^_paste_strip_newline() {$/,/^}$/p' "$ROOT/.zshrc" >"$WIDGET"
if ! grep -q '^_paste_strip_newline() {$' "$WIDGET"; then
    fail "no _paste_strip_newline function in .zshrc"
    exit 1
fi

cat >"$TMP/rc.zsh" <<EOF
source '$WIDGET'
zle -N bracketed-paste _paste_strip_newline
bindkey -v
KEYTIMEOUT=1
PS1='> '
_t_log() { print -r -- "\$CURSOR:\${BUFFER//\$'\\n'/\\\\n}" >>'$LOG' }
zle -N _t_log
bindkey -M viins '^T' _t_log
bindkey -M vicmd '^T' _t_log
bindkey -M visual '^T' _t_log
EOF
cat >"$TMP/drive.zsh" <<'EOF'
zmodload zsh/zpty
zpty -b z "env -u TMUX TERM=xterm-256color zsh -f -i"
drain() { local c; while zpty -r -t z c; do :; done }
send() { local k; for k; do zpty -w -n z "$k"; sleep 0.2; drain; done }
zpty -w z "source $1"
sleep 0.5
drain
# Each case ends with Ctrl-T, then Enter runs the line (echo, harmless).
case_() { send "$@" $'\C-t' $'\r'; }
E=$'\e'
paste() { print -rn -- $'\e[200~'"$1"$'\e[201~' }
case_ 'echo ' "$(paste $'XYZ\n\n')"
case_ 'echo foo bar' $E 0 w "$(paste XYZ)"
case_ 'echo foo bar' $E 0 w v e "$(paste XYZ)"
case_ 'echo foo bar' $E 0 w V "$(paste XYZ)"
case_ 'echo one' $'\C-v\C-j' two $E k 0 V "$(paste XYZ)"
case_ 'echo one' $'\C-v\C-j' two $E 0 V "$(paste XYZ)"
case_ 'echo foo bar' $E 0 w v e "$(paste XYZ)" u
case_ 'echo foo bar' $E 0 w e v b "$(paste XYZ)"
zpty -d z
EOF
zsh -f "$TMP/drive.zsh" "$TMP/rc.zsh" </dev/null >/dev/null 2>&1 || true

log() { sed -n "${1}p" "$LOG" 2>/dev/null; }
expect "insert mode: trailing newlines dropped" "8:echo XYZ" "$(log 1)"
expect "normal mode: inserted at the cursor" "8:echo XYZfoo bar" "$(log 2)"
expect "visual mode: replaces the selection" "8:echo XYZ bar" "$(log 3)"
expect "visual line mode: replaces the line" "2:XYZ" "$(log 4)"
expect "visual line mode, first line: the line break stays" "XYZ\\ntwo" "$(log 5 | cut -d: -f2-)"
expect "visual line mode, last line: the line break stays" "echo one\\nXYZ" "$(log 6 | cut -d: -f2-)"
expect "visual mode: one undo brings the selection back" "echo foo bar" "$(log 7 | cut -d: -f2-)"
expect "visual mode, selected backwards: replaces the selection" "8:echo XYZ bar" "$(log 8)"

exit "$FAILED"
