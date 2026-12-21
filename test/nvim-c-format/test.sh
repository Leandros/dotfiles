#!/usr/bin/env bash
#
# Formats C-family files in nvim headless with the repo's .vim.init.lua and
# stub formatters, which print their name and arguments as the new text.
# uncrustify is the default; clang-format only where uncrustify is not
# installed or where the nearest project config is a .clang-format. Without
# a project config uncrustify gets -c ~/.uncrustify.cfg: its own search
# starts in the cwd (nvim's), where the dotfiles' .uncrustify directory
# made it use its built-in defaults. The configs in $HOME (links into the
# dotfiles) are defaults, not a project's.
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-c-format/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly CHECK="$TMP/check.lua" OUT="$TMP/out"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then
        ok "$name"
    else
        fail "$name: want '$want', got '$got'"
    fi
}

# $1: directory; the stubs named in the other arguments.
write_stubs() {
    local dir="$1" name
    shift
    mkdir -p "$dir"
    for name in "$@"; do
        # Formatter output is stdout: print the name and the arguments.
        printf '#!/bin/sh\necho "%s $*"\n' "$name" > "$dir/$name"
        chmod +x "$dir/$name"
    done
}

# Opens $1, runs :Format and writes the first line once the formatter
# replaced it.
write_check() {
    cat > "$CHECK" <<'EOF'
local file, out = vim.env.FMT_FILE, vim.env.FMT_OUT
vim.cmd("edit " .. vim.fn.fnameescape(file))
vim.cmd("Format")
vim.wait(5000, function() return vim.api.nvim_buf_get_lines(0, 0, 1, false)[1] ~= "int x;" end, 20)
local f = io.open(out, "w")
f:write(vim.api.nvim_buf_get_lines(0, 0, 1, false)[1])
f:close()
vim.cmd("qa!")
EOF
}

# $1: PATH for nvim; $2: HOME; $3: the file. Prints the formatted first
# line. The XDG directories stay the caller's: the plugins live there.
format() {
    printf 'int x;\n' > "$3"
    : > "$OUT"
    PATH="$1" HOME="$2" FMT_FILE="$3" FMT_OUT="$OUT" \
        XDG_DATA_HOME="$XDG_DATA" XDG_STATE_HOME="$XDG_STATE" XDG_CACHE_HOME="$XDG_CACHE" \
        "$TIMEOUT" 30 "$NVIM" --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1 || true
    cat "$OUT"
}

main() {
    NVIM="$(command -v nvim)" || { echo "SKIP: nvim not installed"; exit 0; }
    TIMEOUT="$(command -v timeout)"
    readonly NVIM TIMEOUT
    readonly XDG_DATA="${XDG_DATA_HOME:-$HOME/.local/share}" XDG_STATE="${XDG_STATE_HOME:-$HOME/.local/state}" \
        XDG_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}"
    write_check
    local both="$TMP/bin-both" clang="$TMP/bin-clang"
    write_stubs "$both" uncrustify clang-format
    write_stubs "$clang" clang-format
    local sys="/usr/bin:/bin"

    # A home with both default configs, one without.
    local home="$TMP/home" bare="$TMP/bare"
    mkdir -p "$home/proj" "$bare" "$TMP/unc/src" "$TMP/clang/src" "$TMP/nested/sub"
    touch "$home/.uncrustify.cfg" "$home/.clang-format"
    touch "$TMP/unc/.uncrustify.cfg" "$TMP/clang/.clang-format"
    # The nearest config wins: the project's .clang-format above, a
    # subdirectory's .uncrustify.cfg below.
    touch "$TMP/nested/.clang-format" "$TMP/nested/sub/.uncrustify.cfg"

    expect "cpp under HOME, no project config: uncrustify -c ~/.uncrustify.cfg" \
        "uncrustify -q -l CPP -c $home/.uncrustify.cfg" "$(format "$both:$sys" "$home" "$home/proj/a.cpp")"
    expect "c: uncrustify -l C" \
        "uncrustify -q -l C -c $home/.uncrustify.cfg" "$(format "$both:$sys" "$home" "$home/proj/a.c")"
    expect "no config anywhere: uncrustify without -c" \
        "uncrustify -q -l CPP" "$(format "$both:$sys" "$bare" "$bare/a.cpp")"
    expect "project .uncrustify.cfg: uncrustify -c it" \
        "uncrustify -q -l CPP -c $TMP/unc/.uncrustify.cfg" "$(format "$both:$sys" "$home" "$TMP/unc/src/a.cpp")"
    expect "project .clang-format: clang-format" \
        "clang-format -assume-filename $TMP/clang/src/a.cpp" "$(format "$both:$sys" "$home" "$TMP/clang/src/a.cpp")"
    expect "nearer .uncrustify.cfg wins over .clang-format above" \
        "uncrustify -q -l CPP -c $TMP/nested/sub/.uncrustify.cfg" "$(format "$both:$sys" "$home" "$TMP/nested/sub/a.cpp")"
    expect "uncrustify not installed: clang-format" \
        "clang-format -assume-filename $TMP/unc/src/a.cpp" "$(format "$clang" "$home" "$TMP/unc/src/a.cpp")"

    exit "$FAILED"
}

main "$@"
