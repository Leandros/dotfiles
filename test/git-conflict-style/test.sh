#!/usr/bin/env bash
#
# zdiff3 conflicts (git 2.35+): lines both sides add at the start or end of
# a conflict move out of it. Older git (Ubuntu 22.04: 2.34) fails every
# merge on the value "unknown style 'zdiff3'", even when a later one
# overrides it. So .gitconfig keeps diff3, and bootstrap's link_merge_zdiff3
# links git/merge-zdiff3.gitconfig (included after .gitconfig's [merge])
# only where git has zdiff3.
#
# - The repo's .gitconfig in a throwaway home with this git and the link: a
#   conflict in zdiff3 form.
# - link_merge_zdiff3 from bootstrap.sh with a stub git: links for 2.35;
#   for 2.34 removes a link it made before.
# - In docker (ubuntu:22.04, its git 2.34; needs the network), where
#   present: without the link the merge stops at a diff3 conflict.
#
# Usage: test/git-conflict-style/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
readonly ROOT

TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

# In directory $1: a repo whose two sides both add "shared" at the start of
# a conflict; prints merge's exit status and the merged file.
# shellcheck disable=SC2016 # bash code, run by `bash -c`.
readonly CONFLICT_SCRIPT='
set -u
cd "$1"
git init -q r && cd r
git config user.name t && git config user.email t@t
printf "1\n2\n3\n" > f && git add f && git commit -qm base
git checkout -qb theirs
printf "1\nshared\ntheirs\n3\n" > f && git commit -qam theirs
git checkout -q -
printf "1\nshared\nours\n3\n" > f && git commit -qam ours
git merge theirs >/dev/null 2>&1
echo "merge exit=$?"
cat f
'

# zdiff3: "shared" before the markers. diff3: inside them, on both sides.
readonly ZDIFF3=$'1\nshared\n<<<<<<<' DIFF3=$'1\n<<<<<<<'

home="$TMP/home"
mkdir -p "$home/.config/git" "$TMP/work"
ln -s "$ROOT/.gitconfig" "$home/.gitconfig"
ln -s "$ROOT/git/merge-zdiff3.gitconfig" "$home/.config/git/merge-zdiff3.gitconfig"
out="$(env -u GIT_CONFIG_GLOBAL HOME="$home" bash -c "$CONFLICT_SCRIPT" bash "$TMP/work" 2>&1)"
if [[ "$out" == *"merge exit=1"* && "$out" == *"$ZDIFF3"*"|||||||"* ]]; then
    ok "git $(git --version | cut -d' ' -f3) with the link: zdiff3 conflict"
else
    fail "git with the link: not zdiff3: $(printf '%q' "$out")"
fi

# link_merge_zdiff3 with a stub git.
{
    sed -n '/^version_ge() {$/,/^}$/p; /^readonly GIT_ZDIFF3_MIN_VERSION=/p; /^readonly MERGE_ZDIFF3_LINK=/p; /^link_merge_zdiff3() {$/,/^}$/p' "$ROOT/bootstrap.sh"
} > "$TMP/funcs.sh"
if ! grep -q '^link_merge_zdiff3() {$' "$TMP/funcs.sh"; then
    fail "no link_merge_zdiff3 in bootstrap.sh"
    exit 1
fi
mkdir -p "$TMP/stub"
for version in 2.34.1 2.35.0; do
    printf '#!/bin/sh\necho "git version %s"\n' "$version" > "$TMP/stub/git"
    chmod +x "$TMP/stub/git"
    home="$TMP/link-$version"
    mkdir -p "$home/.config/git"
    if [[ "$version" == 2.34.1 ]]; then
        ln -s "$ROOT/git/merge-zdiff3.gitconfig" "$home/.config/git/merge-zdiff3.gitconfig"
    fi
    PATH="$TMP/stub:$PATH" HOME="$home" bash -c "
        set -euo pipefail
        DOTFILES_DIR='$ROOT'
        link() { mkdir -p \"\$(dirname \"\$2\")\"; ln -sfn \"\$1\" \"\$2\"; }
        source '$TMP/funcs.sh'
        link_merge_zdiff3
    "
    linked=no
    [[ -L "$home/.config/git/merge-zdiff3.gitconfig" ]] && linked=yes
    want=yes
    [[ "$version" == 2.34.1 ]] && want=no
    if [[ "$linked" == "$want" ]]; then ok "git $version: zdiff3 link $linked"; else fail "git $version: zdiff3 link $linked"; fi
done

# git 2.34 for real, as bootstrap leaves it there: no link.
if ! command -v docker >/dev/null; then
    ok "skip git 2.34: no docker"
    exit "$FAILED"
fi
out="$(docker run --rm -v "$ROOT:/dots:ro,z" ubuntu:22.04 bash -c '
    apt-get -qq update >/dev/null && apt-get -qq install -y git >/dev/null 2>&1
    home=/tmp/home
    mkdir -p $home/.config/git /tmp/work
    ln -s /dots/.gitconfig $home/.gitconfig
    git --version
    HOME=$home bash -c "$1" bash /tmp/work
' bash "$CONFLICT_SCRIPT" 2>&1)"
if [[ "$out" == *"git version 2.34"* && "$out" == *"merge exit=1"* && "$out" == *"$DIFF3"*"|||||||"* && "$out" != *"unknown style"* ]]; then
    ok "git 2.34 without the link: the merge stops at a diff3 conflict"
else
    fail "git 2.34: $(printf '%q' "$out")"
fi

exit "$FAILED"
