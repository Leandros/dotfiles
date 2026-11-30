#!/usr/bin/env bash
#
# Files changed on disk by another program (an agent in another tmux pane)
# must reach nvim's hidden buffers on focus, without entering them: nvim's
# own focus check covers visible buffers only, and a language server takes
# an open buffer's text, not the disk's. rust-analyzer then missed a `mod`
# line added to a file open in a hidden buffer.
#
# Opens three files with the repo's .vim.init.lua, hides them, changes them
# on disk, sends FocusGained and checks: the unmodified one is reloaded and
# its buffer callbacks see the reload (nvim's LSP client sends the new text
# from on_reload; FastFold's FileType hook used to suppress it for hidden
# buffers), the one with unsaved changes keeps them (no prompt; nvim must
# not block), the deleted one stays as it was.
#
# Needs the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-external-reload/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CHECK="$TMP/check.lua"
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

# Writes "<clean> <dirty> <deleted> <on_reload calls of clean>": the first
# three are each buffer's first line.
write_check() {
    cat > "$CHECK" <<EOF
local function line(name) return vim.api.nvim_buf_get_lines(vim.fn.bufnr("$TMP/" .. name), 0, 1, false)[1] end
vim.cmd("edit $TMP/clean.rs")
local reloads = 0
vim.api.nvim_buf_attach(0, false, { on_reload = function() reloads = reloads + 1 end })
vim.cmd("edit $TMP/deleted.rs")
vim.cmd("edit $TMP/dirty.rs")
vim.api.nvim_buf_set_lines(0, 0, 1, false, { "unsaved" })
vim.cmd("enew")
-- Past the timestamp's second, as another program's write would be.
vim.defer_fn(function()
  os.execute("echo new > $TMP/clean.rs; echo new > $TMP/dirty.rs; rm $TMP/deleted.rs")
  vim.cmd("doautocmd FocusGained")
  vim.defer_fn(function()
    local f = io.open("$OUT", "w")
    f:write(line("clean.rs"), " ", line("dirty.rs"), " ", line("deleted.rs"), " ", reloads)
    f:close()
    vim.cmd("qa!")
  end, 500)
end, 1100)
EOF
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    local f
    for f in clean dirty deleted; do echo old > "$TMP/$f.rs"; done
    write_check

    : > "$OUT"
    timeout 30 nvim --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1 || true
    expect "hidden buffers after an outside change: reloaded (callbacks told), unsaved kept, deleted kept" \
        "new unsaved old 1" "$(cat "$OUT")"

    exit "$FAILED"
}

main "$@"
