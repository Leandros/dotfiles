#!/usr/bin/env bash
#
# <C-j> closes the completion menu; a <Tab> right after it, at the end of a
# word, must insert a tab. The Tab mapping opened the menu again
# (has_words_before), so there was no way to type one there. After more
# typing, or in a new insert, Tab opens the menu as before.
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-cmp-dismiss/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out"
FAILED=0

check() { # description, expected, actual
    if [[ "$2" == "$3" ]]; then
        printf 'ok:   %s\n' "$1"
    else
        printf "FAIL: %s: want '%s', got '%s'\n" "$1" "$2" "$3"
        FAILED=1
    fi
}

command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
: > "$OUT"
CMP_DISMISS_OUT="$OUT" timeout 30 nvim --headless -u "$INIT" \
    --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$HERE/check.lua') end, 500)" \
    > /dev/null 2>&1 || true

value() { sed -n "s/^$1=//p" "$OUT"; }
check "no error" "" "$(value error)"
check "typing opens the menu" true "$(value word_menu)"
check "C-j closes it" false "$(value dismissed_menu)"
check "C-j, Tab: no menu" false "$(value tab_menu)"
check "C-j, Tab: a tab" "al<T>" "$(value tab_line)"
check "a second Tab: no menu" false "$(value second_tab_menu)"
check "a second Tab: a tab" "al<T><T>" "$(value second_tab_line)"
check "typing after C-j opens the menu" true "$(value typed_menu)"
check "new insert: no menu yet" false "$(value reentered_menu)"
check "new insert, Tab: the menu" true "$(value reentered_tab_menu)"
check "new insert, Tab: no tab" "al<T>alp" "$(value reentered_tab_line)"
check "expandtab: no menu" false "$(value spaces_menu)"
check "expandtab: spaces" yes "$([[ "$(value spaces_line)" =~ ^al\ +$ ]] && echo yes || echo no)"
check "a typed trigger character still opens the menu" true "$(value space_key_menu)"
exit "$FAILED"
