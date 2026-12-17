#!/usr/bin/env bash
#
# nvim's tmux clipboard provider ran `tmux refresh-client -l` before each
# paste (and yankstack reads `+` on each yank): tmux asks the terminal for
# its clipboard (OSC 52). WezTerm and Alacritty (osc52 "OnlyCopy") never
# answer, and tmux 3.8 then holds every Escape for 500 ms for 5 s, so
# Escape + key became Alt+key. The config asks only a ghostty client
# (`clipboard-read = allow` answers); others read tmux's buffer.
#
# A private tmux server with a fake terminal attached, which answers tmux's
# start queries and reports itself (XTVERSION) as WezTerm or ghostty; the
# ghostty one also answers clipboard reads. Headless nvim with the repo's
# .vim.init.lua, TMUX pointing at that server and no DISPLAY, reads `+`:
# - WezTerm: tmux's buffer, no clipboard query reaches the terminal.
# - ghostty: one query; the terminal's clipboard.
#
# Needs tmux, python3 and the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-tmux-clipboard/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly INIT="$HERE/../../.vim.init.lua"
TMP="$(mktemp -d)"
readonly TMP
readonly SOCK="$TMP/sock" TERM_PY="$TMP/term.py" CHECK="$TMP/check.lua"
readonly TMUX_BUFFER_TEXT="from-tmux-buffer" TERMINAL_CLIP_TEXT="from-terminal-clipboard"
FAILED=0
TERM_PID=""

t() { tmux -S "$SOCK" -f /dev/null "$@"; }
trap '[[ -n "$TERM_PID" ]] && kill "$TERM_PID" 2>/dev/null; t kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

# A terminal on a pty: answers tmux's start queries; with "ghostty" it
# reports ghostty and answers OSC 52 reads. Counts the reads it sees.
cat > "$TERM_PY" <<'EOF'
import base64, os, pty, select, sys
name, count_file, clip, sock = sys.argv[1:5]
version = b"ghostty 1.3.1" if name == "ghostty" else b"WezTerm 20261121-002403-ee6f3044"
answers = [
    (b"\x1b[c", b"\x1b[?65;4;6;18;22c"), (b"\x1b[>c", b"\x1b[>1;277;0c"),
    (b"\x1b[>q", b"\x1bP>|" + version + b"\x1b\\"), (b"\x1b[?2026$p", b"\x1b[?2026;2$y"),
    (b"\x1b]10;?\x1b\\", b"\x1b]10;rgb:8383/9494/9696\x1b\\"),
    (b"\x1b]11;?\x1b\\", b"\x1b]11;rgb:0000/2b2b/3636\x1b\\"),
]
pid, fd = pty.fork()
if pid == 0:
    os.environ["TERM"] = "xterm-256color"
    os.execvp("tmux", ["tmux", "-S", sock, "attach"])
seen, reads = b"", 0
open(count_file, "w").write("0")
while True:
    if not select.select([fd], [], [], 1)[0]:
        continue
    try:
        seen += os.read(fd, 65536)
    except OSError:
        break
    for query, answer in answers:
        while query in seen:
            seen = seen.replace(query, b"", 1)
            os.write(fd, answer)
    for query in (b"\x1b]52;;?\x07", b"\x1b]52;;?\x1b\\", b"\x1b]52;c;?\x07", b"\x1b]52;c;?\x1b\\"):
        while query in seen:
            seen = seen.replace(query, b"", 1)
            reads += 1
            open(count_file, "w").write(str(reads))
            if name == "ghostty":
                os.write(fd, b"\x1b]52;c;" + base64.b64encode(clip.encode()) + b"\x07")
    seen = seen[-512:]
EOF

cat > "$CHECK" <<'EOF'
local text = vim.fn.getreg("+")
vim.fn.writefile({ text }, vim.env.CHECK_OUT)
vim.cmd("qa!")
EOF

# $1: terminal name. Prints "<pasted text>|<clipboard reads>".
run() {
    local name="$1" count="$TMP/count-$1" out="$TMP/out-$1"
    t kill-server 2>/dev/null || true
    t new-session -d -s s -x 80 -y 20 "sleep 600"
    # Unnamed: save-buffer without -b reads the newest automatic buffer.
    t set-buffer "$TMUX_BUFFER_TEXT"
    python3 "$TERM_PY" "$name" "$count" "$TERMINAL_CLIP_TEXT" "$SOCK" &
    TERM_PID=$!
    for _ in $(seq 50); do
        [[ -n "$(t list-clients -F '#{client_termtype}' 2>/dev/null)" ]] && break
        sleep 0.1
    done
    sleep 0.5
    local server_pid
    server_pid="$(t display -p '#{pid}')"
    env -u DISPLAY -u WAYLAND_DISPLAY TMUX="$SOCK,$server_pid,0" CHECK_OUT="$out" \
        timeout 60 nvim --headless -u "$INIT" \
        --cmd "autocmd VimEnter * ++once lua vim.defer_fn(function() dofile('$CHECK') end, 2000)" \
        > /dev/null 2>&1 || true
    sleep 0.3
    printf '%s|%s\n' "$(cat "$out" 2>/dev/null || echo NONE)" "$(cat "$count" 2>/dev/null || echo ?)"
    kill "$TERM_PID" 2>/dev/null || true
    wait "$TERM_PID" 2>/dev/null || true
    TERM_PID=""
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v tmux >/dev/null || { echo "SKIP: tmux not installed"; exit 0; }

    local result text reads
    result="$(run wezterm)"
    IFS="|" read -r text reads <<<"$result"
    if [[ "$text" == "$TMUX_BUFFER_TEXT" ]]; then ok "WezTerm: + is tmux's buffer"; else fail "WezTerm: + is '$text'"; fi
    if [[ "$reads" == 0 ]]; then ok "WezTerm: no clipboard query to the terminal"; else fail "WezTerm: $reads clipboard queries"; fi

    result="$(run ghostty)"
    IFS="|" read -r text reads <<<"$result"
    if [[ "$text" == "$TERMINAL_CLIP_TEXT" ]]; then ok "ghostty: + is the terminal's clipboard"; else fail "ghostty: + is '$text'"; fi
    if [[ "$reads" == 1 ]]; then ok "ghostty: one clipboard query"; else fail "ghostty: $reads clipboard queries"; fi

    exit "$FAILED"
}

main "$@"
