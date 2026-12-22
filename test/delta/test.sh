#!/usr/bin/env bash
#
# delta is git's diff view (devtools), in place of difftastic:
# - git: `git diff`, `git show`, `git log -p` page through bin/delta-pager
#   (core.pager in git/delta.gitconfig), `git add -p` colors hunks with it
#   (interactive.diffFilter, --color-only). Colors from tmux's @color-mode,
#   else ~/bin/theme, else LC_COLOR_SCHEME, else dark (Solarized syntax
#   theme of that mode). difftastic stays as `git df`.
# - delta's settings (git/delta.gitconfig): line numbers, navigate (file
#   labels start with Δ), `side-by-side = hunk,140` (a hunk that removes
#   and adds lines side by side from 140 columns; a one-sided hunk in one
#   column), moved lines (git's colorMoved) on a background of the mode.
# - lazygit (AppData/Roaming/lazygit/config.yml): delta first; `|` cycles to
#   "delta side-by-side", then git's own diff, then back.
# - `delta tui` with git/delta.gitconfig's Bone 2 keys: no refused key,
#   the moved actions on their new keys in its help, and n, r, S, B act.
#
# git's pager needs a terminal: git runs in `script`'s pty, lazygit and
# delta tui in a private tmux server. DELTA_PAGER=cat: delta's less would
# wait, as git's fallback less (PAGER=cat). delta's line numbers have `⋮` between old and new number; lazygit
# draws its panel borders with `│`, never `⋮`.
#
# Needs delta, git and script; tmux for delta tui, lazygit too for the lazygit
# part.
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

# A home as bootstrap leaves it with devtools: the repo's .gitconfig and,
# as links, delta.gitconfig (its include) and ~/bin/delta-pager. delta tui
# reads ~/.gitconfig, not GIT_CONFIG_GLOBAL.
readonly HOME_DIR="$TMP/home"
mkdir -p "$HOME_DIR/.config/git" "$HOME_DIR/bin"
ln -s "$ROOT/.gitconfig" "$HOME_DIR/.gitconfig"
ln -s "$ROOT/git/delta.gitconfig" "$HOME_DIR/.config/git/delta.gitconfig"
ln -s "$ROOT/bin/delta-pager" "$HOME_DIR/bin/delta-pager"
# Machines bootstrapped before keep this link; without the file it points at
# nothing.
ln -s "$ROOT/git/difftastic.gitconfig" "$HOME_DIR/.config/git/difftastic.gitconfig"

# git_run DIR ENV... -- GIT-ARGS: `git GIT-ARGS` in DIR, in a pty of
# COLS columns (default 100); stdin goes to git.
git_run() {
    local dir="$1"
    shift
    local envs=()
    while [[ "$1" != -- ]]; do envs+=("$1"); shift; done
    shift
    (cd "$dir" && env -u TMUX -u LC_COLOR_SCHEME -u GIT_CONFIG_GLOBAL HOME="$HOME_DIR" \
        DELTA_PAGER=cat PAGER=cat TERM=xterm-256color SHELL=/bin/sh "${envs[@]+"${envs[@]}"}" \
        timeout 30 script -qec "stty cols ${COLS:-100} rows 40; git $*" /dev/null 2>&1 | tr -d '\r') || true
}
# Without colors: syntax highlighting puts escape codes between words.
plain() { sed 's/\x1b\[[0-9;]*m//g'; }

out="$(git_run "$REPO" -- diff </dev/null)"
if [[ "$(plain <<<"$out")" == *"⋮"*"let x = 1"* ]]; then ok "git diff: delta with line numbers"; else fail "git diff: $(printf '%q' "${out:0:300}")"; fi
if [[ "$(plain <<<"$out")" != *"a.rs --- "* ]]; then ok "git diff: not difftastic"; else fail "git diff: difftastic's output"; fi
if [[ "$out" == *"$DARK_TEXT"* ]]; then ok "git diff: dark without a setting"; else fail "git diff: no Solarized dark text color"; fi

out="$(git_run "$REPO" LC_COLOR_SCHEME=light -- diff </dev/null)"
if [[ "$out" == *"$LIGHT_TEXT"* ]]; then ok "git diff: LC_COLOR_SCHEME=light"; else fail "git diff: no Solarized light text color"; fi

out="$(git_run "$REPO" -- show </dev/null)"
if [[ "$(plain <<<"$out")" == *"⋮"*"fn main() {}"* ]]; then ok "git show: delta"; else fail "git show: $(printf '%q' "${out:0:300}")"; fi

out="$(printf 'q\n' | git_run "$REPO" -- add -p)"
if [[ "$(plain <<<"$out")" == *"+fn main() { let x = 1; }"*"Stage this hunk"* && "$out" == *"$DARK_TEXT"* ]]; then
    ok "git add -p: hunk colored by delta, lines kept"
else
    fail "git add -p: $(printf '%q' "${out:0:400}")"
fi

out="$(git_run "$REPO" -- diff </dev/null)"
if [[ "$(plain <<<"$out")" == *"Δ src/a.rs"* ]]; then ok "git diff: navigate (Δ file label)"; else fail "git diff: no Δ file label"; fi

# side-by-side = hunk,140: old and new on one row from 140 columns.
row() { plain <<<"$1" | grep -F 'let x = 1' | head -n 1; }
out="$(COLS=160 git_run "$REPO" -- diff </dev/null)"
if [[ "$(row "$out")" == *"fn main() {}"*"let x = 1"* ]]; then
    ok "git diff, 160 columns: side by side"
else
    fail "git diff, 160 columns: $(printf '%q' "$(row "$out")")"
fi
out="$(COLS=100 git_run "$REPO" -- diff </dev/null)"
if [[ "$(row "$out")" == *"⋮"*"let x = 1"* && "$(row "$out")" != *"fn main() {}"* ]]; then
    ok "git diff, 100 columns: one column with line numbers"
else
    fail "git diff, 100 columns: $(printf '%q' "$(row "$out")")"
fi

# A hunk that only adds lines: one column also at 160.
readonly ADD_REPO="$TMP/add"
git -C "$TMP" init -q add
printf 'one\n' > "$ADD_REPO/f.txt"
git -C "$ADD_REPO" add f.txt
git -C "$ADD_REPO" -c user.name=t -c user.email=t@t commit -qm one
printf 'one\nadded line\n' > "$ADD_REPO/f.txt"
out="$(COLS=160 git_run "$ADD_REPO" -- diff </dev/null)"
line="$(plain <<<"$out" | grep -F 'added line' | head -n 1)"
if [[ "$line" == *"⋮"*"added line"* && "$line" != *"│"*"│"* ]]; then
    ok "git diff, 160 columns: a hunk that only adds in one column"
else
    fail "git diff, 160 columns, add only: $(printf '%q' "$line")"
fi

# Moved lines (git's colorMoved): background of the mode, from delta's
# zebra-dark and zebra-light themes.
readonly MOVE_REPO="$TMP/move"
git -C "$TMP" init -q move
printf 'fn alpha() {\n    first_long_call(argument_one);\n}\n\nfn beta() {\n    other_function_call(value);\n}\n' > "$MOVE_REPO/m.rs"
git -C "$MOVE_REPO" add m.rs
git -C "$MOVE_REPO" -c user.name=t -c user.email=t@t commit -qm one
printf 'fn beta() {\n    other_function_call(value);\n}\n\nfn alpha() {\n    first_long_call(argument_one);\n}\n' > "$MOVE_REPO/m.rs"
out="$(git_run "$MOVE_REPO" -- diff </dev/null)"
if [[ "$out" == *"48;2;51;15;41"* || "$out" == *"48;2;13;53;49"* ]]; then
    ok "git diff: moved lines on the dark moved background"
else
    fail "git diff: no dark moved background"
fi
out="$(git_run "$MOVE_REPO" LC_COLOR_SCHEME=light -- diff </dev/null)"
if [[ "$out" == *"48;2;254;236;247"* || "$out" == *"48;2;216;253;246"* ]]; then
    ok "git diff, light: moved lines on the light moved background"
else
    fail "git diff, light: no light moved background"
fi

if command -v difft >/dev/null; then
    out="$(git_run "$REPO" -- df </dev/null)"
    if [[ "$(plain <<<"$out")" == *"a.rs --- "* ]]; then ok "git df: difftastic"; else fail "git df: $(printf '%q' "${out:0:300}")"; fi
fi

if ! command -v tmux >/dev/null; then
    ok "skip delta tui and lazygit: no tmux"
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

# --- delta tui ---------------------------------------------------------------
printf 'one\n' > "$REPO/b.txt"
git -C "$REPO" add b.txt
git -C "$REPO" -c user.name=t -c user.email=t@t commit -qm two
printf 'changed\n' > "$REPO/b.txt"
t -f /dev/null new-session -d -x 120 -y 60 -c "$REPO" \
    "env -u GIT_CONFIG_GLOBAL HOME='$HOME_DIR' PATH='$PATH' delta tui; sleep 600"
if wait_pane "Unstaged changes"; then
    sleep 1
    # The line with the cursor's bar.
    selected() { t capture-pane -p | grep '▌' | head -n 1; }
    if t capture-pane -p | grep -qi "fix these key bindings"; then
        fail "delta tui: refused key bindings: $(t capture-pane -p | grep -v '^ *$' | head -n 5)"
    else
        ok "delta tui: no refused key binding"
    fi

    # Files are listed by name: b.txt, then src/a.rs.
    first="$(selected)"
    t send-keys n
    sleep 0.5
    second="$(selected)"
    if [[ "$first" == *"b.txt"* && "$second" == *"src/a.rs"* ]]; then
        ok "delta tui n: down a line"
    else
        fail "delta tui n: '$first' to '$second'"
    fi
    t send-keys r
    sleep 0.5
    if [[ "$(selected)" == *"b.txt"* ]]; then ok "delta tui r: up a line"; else fail "delta tui r: $(selected)"; fi
    t send-keys n S
    sleep 0.8
    if t capture-pane -p | grep -q "let x = 1"; then
        ok "delta tui S: unfolds the file"
        t send-keys B
        sleep 0.8
        if ! t capture-pane -p | grep -q "let x = 1"; then ok "delta tui B: folds it"; else fail "delta tui B: diff still shown"; fi
    else
        fail "delta tui S: no diff shown"
    fi

    t send-keys h
    sleep 0.8
    help="$(t capture-pane -p)"
    missing=""
    for want in ' a Rebase' ' A Review' ' C Cherry-pick' ' \| side-by-side' ' t +App' ' W +Bla' \
        ' S +Unf' ' B/left +Back' ' \? +Next match' ' - +Previous match' ' _ +Narrower context' \
        ' \( +Scroll half page down' ' \) +Scroll half page up' ' N +Scroll view down' ' R +Scroll view up'; do
        grep -qE -- "$want" <<<"$help" || missing+=" '$want'"
    done
    if [[ -z "$missing" ]]; then
        ok "delta tui help: the moved actions on their new keys"
    else
        fail "delta tui help: missing$missing"
    fi
else
    fail "delta tui did not start: $(t capture-pane -p | grep -v '^ *$' | head -n 5)"
fi
t kill-server 2>/dev/null || true

# --- lazygit ---------------------------------------------------------------
if ! command -v lazygit >/dev/null; then
    ok "skip lazygit part: no lazygit"
    exit "$FAILED"
fi

# The pane's line that shows the new code.
new_line() { t capture-pane -p | grep -F 'let x = 1' | head -n 1; }

printf 'disableStartupPopups: true\nupdate:\n  method: never\n' > "$TMP/overlay.yml"
t -f /dev/null new-session -d -x 200 -y 40 -c "$REPO" \
    "env -u DISPLAY -u WAYLAND_DISPLAY -u GIT_CONFIG_GLOBAL DBUS_SESSION_BUS_ADDRESS=disabled: \
     HOME='$HOME_DIR' XDG_STATE_HOME='$TMP/state' PATH='$PATH' \
     lazygit --use-config-file '$ROOT/AppData/Roaming/lazygit/config.yml,$TMP/overlay.yml'; sleep 600"
if ! wait_pane "let x = 1"; then
    fail "lazygit: no diff shown"
    exit "$FAILED"
fi
sleep 1

line="$(new_line)"
if [[ "$line" == *"⋮"*"fn main() { let x = 1; }"* && "$line" != *"+fn"* ]]; then
    ok "lazygit: delta first"
else
    fail "lazygit: first view: $(printf '%q' "$line")"
fi

t send-keys '|'
sleep 2
line="$(new_line)"
if [[ "$line" == *"fn main() {}"*"│"*"let x = 1"* ]]; then
    ok "lazygit |: delta side-by-side (old and new on one row)"
else
    fail "lazygit |: $(printf '%q' "$line")"
fi

t send-keys '|'
sleep 2
line="$(new_line)"
if [[ "$line" == *"+fn main() { let x = 1; }"* && "$line" != *"⋮"* ]]; then
    ok "lazygit | |: git's own diff"
else
    fail "lazygit | |: $(printf '%q' "$line")"
fi

t send-keys '|'
sleep 2
line="$(new_line)"
if [[ "$line" == *"⋮"*"let x = 1"* ]]; then ok "lazygit | | |: back to delta"; else fail "lazygit | | |: $(printf '%q' "$line")"; fi

exit "$FAILED"
