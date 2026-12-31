#!/usr/bin/env bash
#
# lazygit's background fetch (git.autoFetch, on by default: at start, then
# every 60 s) asked 1Password's ssh agent for a key on every round: a prompt
# out of nowhere. The repo's config (AppData/Roaming/lazygit/config.yml)
# turns it off.
#
# lazygit with the repo's config runs in a private tmux server's pane, in a
# throwaway repo whose remote is ssh; GIT_SSH_COMMAND only records the call.
# After 5 s it must not have been called.
#
# Needs lazygit, tmux and git.
#
# Usage: test/lazygit-autofetch/test.sh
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
readonly TMP REPO="$TMP/repo" CALLED="$TMP/ssh-called" SOCK="$TMP/sock"
export TMUX_TMPDIR="$TMP"
t() { tmux -S "$SOCK" "$@"; }
trap 't kill-server 2>/dev/null || true; rm -rf "$TMP"' EXIT

git init -q "$REPO"
git -C "$REPO" -c user.name=t -c user.email=t@t commit -q --allow-empty -m first
git -C "$REPO" remote add origin ssh://git@example.invalid/repo.git
printf 'disableStartupPopups: true\nupdate:\n  method: never\n' > "$TMP/overlay.yml"

# No session bus: gh (lazygit runs `gh auth token`) would start one.
t -f /dev/null new-session -d -x 140 -y 35 -c "$REPO" \
    "env -u DISPLAY -u WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS=disabled: \
     XDG_STATE_HOME='$TMP/state' GH_CONFIG_DIR='$TMP/gh' \
     GIT_SSH_COMMAND=\"touch '$CALLED'; exit 1\" \
     lazygit --use-config-file '$CONFIG,$TMP/overlay.yml'; sleep 600"
started=0
for _ in $(seq 100); do
    t capture-pane -p 2>/dev/null | grep -qF "Commits" && { started=1; break; }
    sleep 0.1
done
[[ "$started" == 1 ]] || { echo "FAIL: lazygit did not start"; exit 1; }
sleep 5

if [[ -e "$CALLED" ]]; then
    echo "FAIL: lazygit fetched over ssh within 5 s"
    exit 1
fi
echo "ok:   lazygit did not fetch within 5 s"
