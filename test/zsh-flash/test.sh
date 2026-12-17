#!/usr/bin/env bash
#
# .zshrc's flash jump (t in vi normal mode), the block between
# '# >>> flash jump' and '# <<< flash jump'. Its functions with fixed input,
# then the widget in an interactive zsh through zpty: jumps by label, by
# Enter, cancel, a pattern without match, an operator (d t), visual mode,
# undo without the label edits, keys typed at once, the label colors.
#
# Needs zsh.
#
# Usage: test/zsh-flash/test.sh
#
# shellcheck disable=SC2016 # zsh code: zsh expands it, not this shell.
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

readonly BLOCK="$TMP/flash.zsh"
sed -n '/^# >>> flash jump$/,/^# <<< flash jump$/p' "$ROOT/.zshrc" >"$BLOCK"
if [[ ! -s "$BLOCK" ]]; then
    fail "no block between '# >>> flash jump' and '# <<< flash jump' in .zshrc"
    exit 1
fi

# Wide characters need a UTF-8 locale.
export LC_ALL=en_US.UTF-8

# unit CODE: runs CODE in a zsh with the block sourced, outside zle.
unit() {
    env -u TMUX zsh -f -c "source '$BLOCK'; $1"
}

# --- Functions ------------------------------------------------------------

expect "matches: nearest to the cursor first, ties forward" "6 0 8" \
    "$(unit 'fl_text="bxxcxxbxb"; fl_cursor=3; fl_pat=b; _flash_matches; print -r -- $fl_starts' 2>&1)"
expect "matches: substrings, 0-based" "13 9 17" \
    "$(unit 'fl_text="echo foo bar baz bar"; fl_cursor=11; fl_pat=ba; _flash_matches; print -r -- $fl_starts' 2>&1)"
expect "matches: lower case ignores case" "5 9" \
    "$(unit 'fl_text="echo Bar bar"; fl_cursor=0; fl_pat=b; _flash_matches; print -r -- $fl_starts' 2>&1)"
expect "matches: upper case is exact (smartcase)" "5" \
    "$(unit 'fl_text="echo Bar bar"; fl_cursor=0; fl_pat=B; _flash_matches; print -r -- $fl_starts' 2>&1)"
expect "matches: pattern characters are literal" "1 4" \
    "$(unit 'fl_text="a*b(*"; fl_cursor=0; fl_pat="*"; _flash_matches; print -r -- $fl_starts' 2>&1)"
expect "labels: none continues a match" "t i e o" \
    "$(unit 'fl_text="echo bc bd"; fl_pat=b; fl_starts=(5 8); _flash_labels; print -r -- ${fl_labels[1,4]}' 2>&1)"
expect "labels: ignore case as the search" "t i e o" \
    "$(unit 'fl_text="echo bC bD"; fl_pat=b; fl_starts=(5 8); _flash_labels; print -r -- ${fl_labels[1,4]}' 2>&1)"
expect "labels: an exact search keeps other cases" "c t i e" \
    "$(unit 'fl_text="echo BC BD"; fl_pat=B; fl_starts=(5 8); _flash_labels; print -r -- ${fl_labels[1,4]}' 2>&1)"

# render CODE: prints the shown text, its cursor and highlights, one a line.
render() {
    unit "typeset -A fl_style=(backdrop B match M label L); $1; _flash_render; print -r -- \"[\$fl_shown]\" \$fl_shown_cursor; print -rl -- \$fl_hl" 2>&1
}
expect "render: labels overlay the character after the match" \
    "[ac at] 0
0 5 B
0 1 M
3 4 M
1 2 L
4 5 L" \
    "$(render 'fl_text="ab ab"; fl_cursor=0; fl_pat=a; fl_starts=(0 3); fl_labels=(c t)')"
expect "render: inserted before a line break and at the end" \
    "[xac
yat] 5
0 7 B
1 2 M
5 6 M
2 3 L
6 7 L" \
    "$(render $'fl_text="xa\nya"; fl_cursor=4; fl_pat=a; fl_starts=(1 4); fl_labels=(c t)')"
expect "render: a wide character keeps its width" \
    "[ac x] 3
0 4 B
0 1 M
1 3 L" \
    "$(render 'fl_text="a日x"; fl_cursor=2; fl_pat=a; fl_starts=(0); fl_labels=(c)')"
expect "render: matches without a free label have no label" \
    "[ac a] 0
0 4 B
0 1 M
3 4 M
1 2 L" \
    "$(render 'fl_text="ab a"; fl_cursor=0; fl_pat=a; fl_starts=(0 3); fl_labels=(c)')"

mkdir -p "$TMP/bin"
cat >"$TMP/bin/tmux" <<'EOF'
#!/usr/bin/env bash
[[ "$*" == "show-options -gqv @color-mode" ]] && echo light
EOF
chmod +x "$TMP/bin/tmux"
expect "scheme: dark without a setting" dark "$(unit '_flash_scheme')"
expect "scheme: _color_scheme outside tmux" light "$(unit '_color_scheme() { print light }; _flash_scheme')"
expect "scheme: tmux's @color-mode in tmux" light \
    "$(PATH="$TMP/bin:$PATH" TMUX=/tmp/x,1,0 zsh -f -c "source '$BLOCK'; _flash_scheme")"

# --- The widget in zle -------------------------------------------------------

# Each case types a line and keys, then Ctrl-T logs CURSOR, MARK,
# REGION_ACTIVE and BUFFER, and Enter runs the line (echo, harmless).
readonly LOG="$TMP/log"
cat >"$TMP/rc.zsh" <<EOF
source '$BLOCK'
bindkey -v
KEYTIMEOUT=1
PS1='> '
_t_log() { print -r -- "\$CURSOR:\$MARK:\$REGION_ACTIVE:\$BUFFER" >>'$LOG' }
zle -N _t_log
bindkey -M vicmd '^T' _t_log
bindkey -M visual '^T' _t_log
EOF
cat >"$TMP/drive.zsh" <<'EOF'
zmodload zsh/zpty
zpty -b z "env -u TMUX TERM=xterm-256color LC_ALL=$LC_ALL zsh -f -i"
zpty -w z "source $1"
sleep 0.5
out=''
# Read as it comes: a full pty buffer would stop the shell.
drain() { local chunk; while zpty -r -t z chunk; do out+=$chunk; done }
send() { local k; for k; do zpty -w -n z "$k"; sleep 0.15; drain; done }
case_() { send "$@" $'\C-t' $'\r'; sleep 0.2; }
E=$'\e'
case_ 'echo foo bar baz' $E 0 t b t
case_ 'echo bc bd' $E 0 t b c c
case_ 'echo foo bar baz' $E '$' t b $'\r'
case_ 'echo abc' $E '$' t a $E
case_ 'echo abc' $E '$' t q 0
case_ 'echo foo bar baz' $E 0 d t b c
case_ 'echo foo' $E A ' bar' $E 0 t f c u
case_ 'echo foo bar baz' $E 0tbt
case_ 'echo foo bar baz' $E 0 v t b t
send 'echo foo bar baz' $E 0 t b
sleep 0.3
drain
print -r -- "$out" >"$2"
send $E $'\r'
zpty -d z
EOF
zsh -f "$TMP/drive.zsh" "$TMP/rc.zsh" "$TMP/screen" </dev/null >/dev/null 2>&1 || true

log() { sed -n "${1}p" "$LOG" 2>/dev/null; }
expect "zle: a label jumps to its match" "13:0:0:echo foo bar baz" "$(log 1)"
expect "zle: a character that continues a match is no label" "5:0:0:echo bc bd" "$(log 2)"
expect "zle: Enter jumps to the nearest match" "13:0:0:echo foo bar baz" "$(log 3)"
expect "zle: Escape keeps the cursor" "7:0:0:echo abc" "$(log 4)"
expect "zle: no match ends the jump, later keys are commands" "0:0:0:echo abc" "$(log 5)"
expect "zle: d t deletes to the match" "0:0:0:bar baz" "$(log 6)"
expect "zle: undo skips the label edits" "echo foo" "$(log 7 | cut -d: -f4-)"
expect "zle: keys typed at once" "13:0:0:echo foo bar baz" "$(log 8)"
expect "zle: visual mode extends the selection" "13:0:1:echo foo bar baz" "$(log 9)"

# Dark colors: the label c on white, the match b on yellow, the rest dim.
screen="$(cat "$TMP/screen" 2>/dev/null || true)"
label=$'\e[1m\e[38;2;0;39;49m\e[48;2;255;255;255mc'
if [[ "$screen" == *"38;2;0;39;49"*"48;2;255;255;255"*c* ]]; then
    ok "zle: label drawn in the label colors"
else
    fail "zle: no label in the label colors (want something like $(printf '%q' "$label"))"
fi
if [[ "$screen" == *"38;2;0;43;54"*"48;2;181;137;0"*b* && "$screen" == *"38;2;88;110;117"* ]]; then
    ok "zle: match and backdrop colors"
else
    fail "zle: no match or backdrop colors in $(printf '%q' "${screen: -600}")"
fi

exit "$FAILED"
