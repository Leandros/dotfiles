#!/usr/bin/env bash
#
# nvim's synchronized output ('termsync', DEC mode 2026, on by default)
# made tmux 3.8 send about 2.5 times the bytes per redraw to the terminal:
# scrolling a large highlighted file in splits was slow. tmux < 3.8 does
# not pass it on, so the config turns it off inside tmux.
#
# Scrolls a generated 2000-line Rust file (two splits, <C-e> through the
# config's N) in nvim with the repo's .vim.init.lua, in a private tmux
# server whose client (TERM xterm-256color, the sync feature) runs in an
# outer private server that records what the client writes. Once with the
# config as it is, once with `-c "set termsync"` after it: the config must
# send at most MAX_RATIO_PCT of the bytes.
#
# Needs tmux 3.8+ and the plugins installed (lazy.nvim data dir).
#
# Usage: test/nvim-tmux-termsync/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INIT="$(cd "$HERE/../.." && pwd)/.vim.init.lua"
readonly INIT
TMP="$(mktemp -d)"
readonly TMP
readonly KEYS=30 GAP_S=0.05 COLS=200 ROWS=50 MAX_RATIO_PCT=60
readonly FEATURES="256,clipboard,ccolour,cstyle,extkeys,focus,margins,mouse,RGB,strikethrough,sync,title,usstyle"
export TMUX_TMPDIR="$TMP"
unset TMUX
readonly IN_SOCK=termsync-in OUT_SOCK=termsync-out
in_tmux() { tmux -L "$IN_SOCK" -f /dev/null "$@"; }
out_tmux() { tmux -L "$OUT_SOCK" -f /dev/null "$@"; }
trap 'in_tmux kill-server 2>/dev/null || true; out_tmux kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT

gen_file() {
    local i
    {
        echo "// Generated for the termsync test."
        for i in $(seq 2000); do
            case $(( i % 4 )) in
                0) printf 'pub fn compute_%d(input: &[u32], scale: f64) -> Result<u64, String> {\n' "$i" ;;
                1) printf '    let value_%d = input.iter().map(|x| (*x as f64 * scale) as u64).sum::<u64>(); // %d\n' "$i" "$i" ;;
                2) printf '    if value_%d > %d { return Err(format!("too big: {}", value_%d)); }\n' "$(( i - 1 ))" "$i" "$(( i - 1 ))" ;;
                3) printf '    Ok(value_%d + "%d".len() as u64) }\n' "$(( i - 2 ))" "$i" ;;
            esac
        done
    } > "$TMP/lib.rs"
}

# $1: extra nvim arguments. Prints the bytes per scroll step.
bytes_per_key() {
    local extra="$1" log="$TMP/client.log"
    in_tmux kill-server 2>/dev/null || true
    out_tmux kill-server 2>/dev/null || true
    : > "$log"
    in_tmux new-session -d -s s -x "$COLS" -y "$ROWS" \
        "cd $TMP && nvim -u $INIT $extra -O lib.rs lib.rs"
    out_tmux new-session -d -s o -x "$COLS" -y "$ROWS" \
        "env -u TMUX TMUX_TMPDIR=$TMP TERM=xterm-256color tmux -L $IN_SOCK -T $FEATURES attach -t s"
    out_tmux pipe-pane -o -t o "cat >> $log"
    sleep 6
    in_tmux send-keys -t s ':normal! 1000Gzt' Enter
    sleep 2

    local before after
    before="$(stat -c %s "$log")"
    for _ in $(seq "$KEYS"); do
        in_tmux send-keys -t s N
        sleep "$GAP_S"
    done
    sleep 1
    after="$(stat -c %s "$log")"
    echo $(( (after - before) / KEYS ))
}

main() {
    command -v nvim >/dev/null || { echo "SKIP: nvim not installed"; exit 0; }
    command -v tmux >/dev/null || { echo "SKIP: tmux not installed"; exit 0; }
    local version
    version="$(tmux -V | sed -n 's/^tmux \([0-9]*\.[0-9]*\).*/\1/p')"
    if [[ "$(printf '%s\n' 3.8 "$version" | sort -V | head -n 1)" != 3.8 ]]; then
        echo "SKIP: tmux $version passes no synchronized output on"
        exit 0
    fi
    gen_file

    local config forced
    config="$(bytes_per_key "")"
    forced="$(bytes_per_key "-c 'set termsync'")"
    if (( forced > 0 && config * 100 <= forced * MAX_RATIO_PCT )); then
        echo "ok:   inside tmux: $config bytes per scroll step, $forced with termsync"
    else
        echo "FAIL: inside tmux: $config bytes per scroll step, $forced with termsync (want <= $MAX_RATIO_PCT %)"
        exit 1
    fi
}

main "$@"
