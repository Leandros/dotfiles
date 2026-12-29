#!/usr/bin/env bash
#
# <leader>K in a Rust buffer: the docs of the item under the cursor.
# Local (a display, or macOS): :RustLsp openDocs through vim.ui.open, the
# desktop's default browser (xdg-open, macOS open); rustaceanvim's own
# opener tried sensible-browser first, which on Debian/Ubuntu follows
# $BROWSER or x-www-browser instead. Over ssh (no local browser): the web
# URL (the local docs are files on the remote host) into the + register,
# which the OSC 52 or tmux provider carries to the local terminal.
#
# rust-analyzer answers null for a URL it does not know (no local docs
# path, or before the workspace is loaded): the JSON null is vim.NIL, which
# is truthy. A faked answer checks the map skips it and opens the other URL.
#
# Opens a throwaway crate with the repo's .vim.init.lua; records the URL
# given to vim.ui.open and the text a fake clipboard provider gets. Stub
# xdg-open and sensible-browser come first on PATH, so no browser opens.
#
# Needs the plugins installed (lazy.nvim data dir) and rust-analyzer.
#
# Usage: test/nvim-rust-docs/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly OUT="$TMP/out" CLIP="$TMP/clip" CHECK="$TMP/check.lua" CRATE="$TMP/crate" STUBS="$TMP/stubs"
readonly TIMEOUT_S=240
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

write_files() {
    mkdir -p "$CRATE/src" "$STUBS"
    printf '[package]\nname = "t"\nversion = "0.1.0"\nedition = "2021"\n' > "$CRATE/Cargo.toml"
    cat > "$CRATE/src/main.rs" <<'EOF'
fn main() {
    let v: Vec<u8> = Vec::new();
    drop(v);
}
EOF
    local name
    for name in xdg-open sensible-browser; do
        printf '#!/bin/sh\necho "%s $1" >> "%s/opened"\n' "$name" "$TMP" > "$STUBS/$name"
        chmod +x "$STUBS/$name"
    done
    # Writes "ui.open <url>", "clipboard <text>", "nothing", "no map" or
    # "no client", then "error <message>" if an error was shown.
    # \$FAKE_DOCS (local|web|none): rust-analyzer answers null for the other
    # URL (none: for both).
    cat > "$CHECK" <<EOF
local function finish(text)
  local err = vim.v.errmsg ~= "" and (" error " .. vim.v.errmsg:gsub("\n", " ")) or ""
  vim.fn.writefile({ text .. err }, "$OUT"); vim.cmd("qa!")
end
vim.cmd("edit $CRATE/src/main.rs")
if not vim.wait(60000, function() return #vim.lsp.get_clients({ bufnr = 0, name = "rust-analyzer" }) > 0 end, 200) then
  return finish("no client")
end
local map = vim.fn.maparg("<leader>K", "n", false, true)
if not map.callback and (map.rhs or "") == "" then return finish("no map") end
local fake = os.getenv("FAKE_DOCS")
if fake then
  local client = vim.lsp.get_clients({ bufnr = 0, name = "rust-analyzer" })[1]
  local request = client.request
  client.request = function(self, method, params, handler, bufnr)
    if method ~= "experimental/externalDocs" then return request(self, method, params, handler, bufnr) end
    local res = { ["local"] = vim.NIL, web = vim.NIL }
    if fake == "local" then res["local"] = "file://$CRATE/Cargo.toml#fake-local" end
    if fake == "web" then res.web = "https://docs.rs/fake-web" end
    vim.schedule(function() handler(nil, res) end)
    return true, 1
  end
end
local url
vim.ui.open = function(u) url = u end
local function clip() return vim.fn.filereadable("$CLIP") == 1 and vim.fn.readfile("$CLIP")[1] or nil end
vim.api.nvim_win_set_cursor(0, { 2, 21 }) -- on Vec in Vec::new()
vim.v.errmsg = "" -- errors of the config's startup are not the map's
-- rust-analyzer answers externalDocs once it has loaded std: retry.
for _ = 1, 40 do
  vim.api.nvim_feedkeys(vim.keycode("<leader>K"), "x", false)
  if vim.wait(3000, function() return url ~= nil or clip() ~= nil end, 100) or fake == "none" then break end
end
finish(url and ("ui.open " .. url) or clip() and ("clipboard " .. clip()) or "nothing")
EOF
}

# A clipboard provider that writes + to $CLIP; set before the config, which
# then keeps it.
readonly FAKE_CLIPBOARD="lua vim.g.clipboard = { name = 'fake',
  copy = { ['+'] = function(lines) vim.fn.writefile(lines, '$CLIP') end, ['*'] = function() end },
  paste = { ['+'] = function() return {} end, ['*'] = function() return {} end } }"

# $@: environment (env arguments). Prints the check's result.
run() {
    : > "$OUT"
    rm -f "$CLIP" "$TMP/opened"
    (cd "$CRATE" && env -u SSH_TTY -u SSH_CONNECTION -u DISPLAY -u WAYLAND_DISPLAY -u TMUX "$@" \
        PATH="$STUBS:$PATH" timeout "$TIMEOUT_S" nvim --headless -u "$INIT" --cmd "$FAKE_CLIPBOARD" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 100)" \
        > /dev/null 2>&1) || true
    cat "$OUT"
}

# $1: description; $2: the check's result; $3: its expected prefix; $4: a
# part of the URL.
expect_url() {
    if [[ "$2" == *" error "* ]]; then fail "$1: an error: $2"
    elif [[ "$2" == "$3"*"$4"* ]]; then ok "$1"
    else fail "$1: want '$3 ...$4...', got '$2'"; fi
    if [[ -s "$TMP/opened" ]]; then fail "$1: an opener ran: $(sort -u "$TMP/opened")"; fi
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v rust-analyzer >/dev/null || { echo "SKIP: rust-analyzer not installed"; exit 0; }
    write_files

    expect_url "local (display): vim.ui.open with Vec's docs" \
        "$(run WAYLAND_DISPLAY=wayland-test)" "ui.open" "struct.Vec.html"
    expect_url "ssh: the web URL in the clipboard" \
        "$(run SSH_TTY=/dev/pts/9 SSH_CONNECTION="10.0.0.2 5000 10.0.0.1 22")" "clipboard" "https://doc.rust-lang.org/"
    expect_url "no display (mosh): the web URL in the clipboard" \
        "$(run)" "clipboard" "struct.Vec.html"
    expect_url "local (display), no local docs: vim.ui.open with the web URL" \
        "$(run WAYLAND_DISPLAY=wayland-test FAKE_DOCS=web)" "ui.open" "https://docs.rs/fake-web"
    expect_url "local (display), no web URL: vim.ui.open with the local docs" \
        "$(run WAYLAND_DISPLAY=wayland-test FAKE_DOCS=local)" "ui.open" "#fake-local"
    expect_url "ssh, no web URL: nothing, no error" \
        "$(run SSH_TTY=/dev/pts/9 FAKE_DOCS=local)" "nothing" ""
    expect_url "local (display), no docs: nothing, no error" \
        "$(run WAYLAND_DISPLAY=wayland-test FAKE_DOCS=none)" "nothing" ""
    exit "$FAILED"
}

main "$@"
