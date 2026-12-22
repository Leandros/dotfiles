#!/usr/bin/env bash
#
# delta, for evaluation next to difftastic (devtools):
# - `git delta <command>` (bin/git-delta) runs one git command with delta
#   as pager: diff gets --no-ext-diff, else difftastic's diff.external
#   would replace git's diff; colors from tmux's @color-mode, else
#   ~/bin/theme, else LC_COLOR_SCHEME, else dark (Solarized syntax theme of
#   that mode). Paths are relative to the caller's directory.
# - lazygit (AppData/Roaming/lazygit/config.yml): the diff view stays git's
#   own; `|` cycles to "delta", then "delta side-by-side", then back.
#
# git's pager and delta need a terminal: the alias runs in `script`'s pty,
# lazygit in a private tmux server. DELTA_PAGER=cat: delta's less would wait.
# delta's line numbers have `⋮` between old and new number; lazygit draws
# its panel borders with `│`, never `⋮`.
#
# Needs delta, git and script; lazygit and tmux for the lazygit part.
#
# Usage: test/delta/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
readonly ROOT

for tool in delta git script; do
    command -v "$tool" >/dev/null || { echo "SKIP: $tool not installed"; exit 0; }
done

TMP="$(mktemp -d)"
readonly TMP SOCK="$TMP/sock"
export TMUX_TMPDIR="$TMP"
t() { tmux -S "$SOCK" "$@"; }
trap 't kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

# Solarized's body text in delta's syntax themes: base0 dark, base00 light.
readonly DARK_TEXT="38;2;131;148;150" LIGHT_TEXT="38;2;101;123;131"

readonly REPO="$TMP/repo"
mkdir -p "$REPO/src"
git -C "$REPO" init -q
printf 'fn main() {}\n' > "$REPO/src/a.rs"
git -C "$REPO" add src/a.rs
git -C "$REPO" -c user.name=t -c user.email=t@t commit -qm one
printf 'fn main() { let x = 1; }\n' > "$REPO/src/a.rs"

# difftastic's diff.external where difft exists: git-delta must get past it.
: > "$TMP/gitconfig"
if command -v difft >/dev/null; then
    printf '[include]\n    path = %s\n' "$ROOT/git/difftastic.gitconfig" > "$TMP/gitconfig"
fi

# alias DIR ENV... -- GIT-ARGS: `git delta GIT-ARGS` in DIR, in a pty.
alias_run() {
    local dir="$1"
    shift
    local envs=()
    while [[ "$1" != -- ]]; do envs+=("$1"); shift; done
    shift
    (cd "$dir" && env -u TMUX -u LC_COLOR_SCHEME HOME="$TMP/home" GIT_CONFIG_GLOBAL="$TMP/gitconfig" PATH="$ROOT/bin:$PATH" \
        DELTA_PAGER=cat TERM=xterm-256color SHELL=/bin/sh "${envs[@]+"${envs[@]}"}" \
        script -qec "git delta $*" /dev/null 2>&1 | tr -d '\r') || true
}
mkdir -p "$TMP/home"
# Without colors: syntax highlighting puts escape codes between words.
plain() { sed 's/\x1b\[[0-9;]*m//g'; }

out="$(alias_run "$REPO" -- diff)"
if [[ "$(plain <<<"$out")" == *"⋮"*"let x = 1"* ]]; then ok "git delta diff: delta with line numbers"; else fail "git delta diff: $(printf '%q' "${out:0:300}")"; fi
if [[ "$out" != *"a.rs --- "* ]]; then ok "git delta diff: not difftastic"; else fail "git delta diff: difftastic's output"; fi
if [[ "$out" == *"$DARK_TEXT"* ]]; then ok "git delta diff: dark without a setting"; else fail "git delta diff: no Solarized dark text color"; fi

out="$(alias_run "$REPO" LC_COLOR_SCHEME=light -- diff)"
if [[ "$out" == *"$LIGHT_TEXT"* ]]; then ok "git delta diff: LC_COLOR_SCHEME=light"; else fail "git delta diff: no Solarized light text color"; fi

out="$(alias_run "$REPO/src" -- diff a.rs)"
if [[ "$(plain <<<"$out")" == *"let x = 1"* ]]; then ok "git delta diff: a path relative to the caller's directory"; else fail "git delta diff a.rs in src/: $(printf '%q' "${out:0:300}")"; fi

out="$(alias_run "$REPO" -- show)"
if [[ "$(plain <<<"$out")" == *"⋮"*"fn main() {}"* ]]; then ok "git delta show: delta"; else fail "git delta show: $(printf '%q' "${out:0:300}")"; fi

# --- lazygit ---------------------------------------------------------------
if ! command -v lazygit >/dev/null || ! command -v tmux >/dev/null; then
    ok "skip lazygit part: no lazygit or tmux"
    exit "$FAILED"
fi

# Waits up to 10 s until the pane shows $1.
wait_pane() {
    local _
    for _ in $(seq 100); do
        t capture-pane -p 2>/dev/null | grep -qF -- "$1" && return 0
        sleep 0.1
    done
    return 1
}
# The pane's line that shows the new code.
new_line() { t capture-pane -p | grep -F 'let x = 1' | head -n 1; }

printf 'disableStartupPopups: true\nupdate:\n  method: never\n' > "$TMP/overlay.yml"
t -f /dev/null new-session -d -x 200 -y 40 -c "$REPO" \
    "env -u DISPLAY -u WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS=disabled: HOME='$TMP/home' \
     GIT_CONFIG_GLOBAL='$TMP/gitconfig' XDG_STATE_HOME='$TMP/state' PATH='$PATH' \
     lazygit --use-config-file '$ROOT/AppData/Roaming/lazygit/config.yml,$TMP/overlay.yml'; sleep 600"
if ! wait_pane "let x = 1"; then
    fail "lazygit: no diff shown"
    exit "$FAILED"
fi
sleep 1

line="$(new_line)"
if [[ "$line" == *"+fn main() { let x = 1; }"* && "$line" != *"⋮"* ]]; then
    ok "lazygit: git's own diff first"
else
    fail "lazygit: first view: $(printf '%q' "$line")"
fi

t send-keys '|'
sleep 2
line="$(new_line)"
if [[ "$line" == *"⋮"*"fn main() { let x = 1; }"* && "$line" != *"+fn"* ]]; then
    ok "lazygit |: delta with line numbers"
else
    fail "lazygit |: $(printf '%q' "$line")"
fi

t send-keys '|'
sleep 2
line="$(new_line)"
if [[ "$line" == *"fn main() {}"*"│"*"let x = 1"* ]]; then
    ok "lazygit | |: delta side-by-side (old and new on one row)"
else
    fail "lazygit | |: $(printf '%q' "$line")"
fi

t send-keys '|'
sleep 2
line="$(new_line)"
if [[ "$line" == *"+fn main() { let x = 1; }"* ]]; then ok "lazygit | | |: back to git's diff"; else fail "lazygit | | |: $(printf '%q' "$line")"; fi

exit "$FAILED"
