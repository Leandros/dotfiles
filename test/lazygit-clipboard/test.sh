#!/usr/bin/env bash
#
# lazygit's copy over ssh without a display: its own clipboard library
# finds no xclip, xsel or wl-copy and shows "No clipboard utilities
# available". The repo's config (AppData/Roaming/lazygit/config.yml) copies
# through pbcopy: in tmux tmux's buffer (tmux passes it on), outside tmux
# OSC 52 to the terminal.
#
# A private tmux server (set-clipboard on) is the terminal at the other
# end. lazygit with the repo's config runs in its pane, without DISPLAY, in
# a throwaway repo, with the repo's bin/ first on PATH; it copies the
# commit message (commits panel, y, m), which has quotes, $, a backtick and
# a body. Once with TMUX set in the pane (ssh in tmux), once without and
# with SSH_TTY (ssh outside tmux): each must give one tmux buffer with the
# message, and no error popup.
#
# Needs lazygit, tmux and git.
#
# Usage: test/lazygit-clipboard/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
readonly ROOT
readonly CONFIG="$ROOT/AppData/Roaming/lazygit/config.yml"

for tool in lazygit tmux git; do
    command -v "$tool" >/dev/null || { echo "SKIP: $tool not installed"; exit 0; }
done

TMP="$(mktemp -d)"
readonly TMP SOCK="$TMP/sock"
# Without TMUX a fallback to tmux reaches only servers in TMUX_TMPDIR: never
# the caller's.
export TMUX_TMPDIR="$TMP"
t() { tmux -S "$SOCK" "$@"; }
trap 't kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

# shellcheck disable=SC2016 # literal $ and backtick: lazygit must quote them.
readonly REPO="$TMP/repo" MESSAGE='copy "quotes" $HOME `tick` end'
git init -q "$REPO"
git -C "$REPO" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$MESSAGE" -m "second line"
WANT="$(git -C "$REPO" log -1 --format=%B)"
readonly WANT
printf 'disableStartupPopups: true\nupdate:\n  method: never\n' > "$TMP/overlay.yml"

# Waits up to 10 s until the pane shows $1.
wait_pane() {
    local _
    for _ in $(seq 100); do
        t capture-pane -p 2>/dev/null | grep -qF "$1" && return 0
        sleep 0.1
    done
    return 1
}

# $1: name, $2: env arguments for the pane (TMUX unset or not).
check() {
    local name="$1" envs="$2"
    t kill-server 2>/dev/null || true
    # No session bus: gh (lazygit runs `gh auth token`) would start one.
    t -f /dev/null new-session -d -x 140 -y 35 -c "$REPO" \
        "env -u DISPLAY -u WAYLAND_DISPLAY $envs DBUS_SESSION_BUS_ADDRESS=disabled: \
         XDG_STATE_HOME='$TMP/state' GH_CONFIG_DIR='$TMP/gh' PATH='$ROOT/bin:$PATH' \
         lazygit --use-config-file '$CONFIG,$TMP/overlay.yml'; sleep 600"
    t set -g set-clipboard on
    if ! wait_pane "Commits"; then
        fail "$name: lazygit did not start"
        return
    fi

    t send-keys 4
    sleep 0.5
    t send-keys y
    if ! wait_pane "Commit message (subject and body)"; then
        fail "$name: no copy menu"
        return
    fi
    t send-keys m
    sleep 1.5

    if t capture-pane -p | grep -qF "No clipboard utilities"; then
        fail "$name: lazygit's error popup"
    fi
    local buffers
    buffers="$(t list-buffers -F '#{buffer_name}' 2>/dev/null | wc -l | tr -d ' ')"
    if [[ "$buffers" == 1 && "$(t show-buffer 2>/dev/null)" == "$WANT" ]]; then
        ok "$name: one tmux buffer with the commit message"
    else
        fail "$name: $buffers buffers, newest $(printf '%q' "$(t show-buffer 2>/dev/null || true)")"
    fi
}

check "ssh in tmux" "SSH_TTY=/dev/pts/99"
check "ssh outside tmux" "-u TMUX SSH_TTY=/dev/pts/99"

exit "$FAILED"
