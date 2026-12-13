#!/usr/bin/env bash
#
# Runs setup_nvim_plugins from bootstrap.sh on a machine with old plugins.
# The nvim stub does what lazy.nvim does: a start with a missing plugin
# installs it, then writes the installed commits of all plugins into
# lazy-lock.json. "Lazy! restore" in that nvim, or in a later one, then
# restored the old commits: nvim-treesitter stayed on its master branch, and
# the config failed ("attempt to call field 'install'").
#
# Usage: test/nvim-plugins/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly BOOTSTRAP="$HERE/../../bootstrap.sh"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" FUNCS="$TMP/funcs.sh"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }
check() { # description, expected, actual
    if [[ "$2" == "$3" ]]; then ok "$1"; else fail "$1: want '$2', got '$3'"; fi
}

{
    grep --color=never -E '^(log|warn|die)\(\) ' "$BOOTSTRAP"
    for f in reset_lazy_lock pin_lazy_nvim setup_nvim_plugins; do
        sed -n "/^$f() {\$/,/^}\$/p" "$BOOTSTRAP"
    done
} > "$FUNCS"

# Plugin state: $HOME/plugins/<name> holds the installed commit;
# $HOME/parsers appears when a start finds the new nvim-treesitter.
mkdir -p "$STUBS"
cat > "$STUBS/nvim" <<'EOS'
#!/usr/bin/env bash
set -euo pipefail
lock="$HOME/.dotfiles/lazy-lock.json"
commit_of() { sed -nE "s/.*\"$1\": .*\"commit\": \"([^\"]+)\".*/\1/p" "$lock"; }
write_lock() {
    {
        echo '{'
        echo "  \"lazy.nvim\": { \"branch\": \"main\", \"commit\": \"$(git -C "$HOME/.local/share/nvim/lazy/lazy.nvim" rev-parse HEAD)\" },"
        echo "  \"nvim-treesitter\": { \"branch\": \"main\", \"commit\": \"$(cat "$HOME/plugins/nvim-treesitter")\" },"
        echo "  \"render-markdown.nvim\": { \"branch\": \"main\", \"commit\": \"$(cat "$HOME/plugins/render-markdown.nvim")\" }"
        echo '}'
    } > "$lock"
}
if [[ ! -e "$HOME/plugins/render-markdown.nvim" ]]; then
    commit_of render-markdown.nvim > "$HOME/plugins/render-markdown.nvim"
    write_lock
fi
[[ "$(cat "$HOME/plugins/nvim-treesitter")" != new ]] || touch "$HOME/parsers"
if [[ "$*" == *"Lazy! restore"* ]]; then
    commit_of nvim-treesitter > "$HOME/plugins/nvim-treesitter"
    write_lock
fi
EOS
chmod +x "$STUBS/nvim"

git_q() { git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }

# $1: home. Old lazy.nvim and nvim-treesitter, render-markdown.nvim missing.
make_home() {
    local home="$1" lazy="$1/.local/share/nvim/lazy/lazy.nvim" old new
    mkdir -p "$home/plugins" "$lazy" "$home/.dotfiles"
    git init -q "$lazy"
    git_q -C "$lazy" commit -q --allow-empty -m old
    old="$(git -C "$lazy" rev-parse HEAD)"
    git_q -C "$lazy" commit -q --allow-empty -m new
    new="$(git -C "$lazy" rev-parse HEAD)"
    git -C "$lazy" checkout -q "$old"
    echo "$new" > "$home/want-lazy"
    echo old > "$home/plugins/nvim-treesitter"
    cat > "$home/.dotfiles/lazy-lock.json" <<EOL
{
  "lazy.nvim": { "branch": "main", "commit": "$new" },
  "nvim-treesitter": { "branch": "main", "commit": "new" },
  "render-markdown.nvim": { "branch": "main", "commit": "new" }
}
EOL
    git init -q "$home/.dotfiles"
    git -C "$home/.dotfiles" add lazy-lock.json
    git_q -C "$home/.dotfiles" commit -q -m lock
}

run() { # home
    HOME="$1" PATH="$STUBS:$PATH" bash -c "
        set -euo pipefail
        DOTFILES_DIR='$1/.dotfiles' BACKUP_DIR='$1/backup'
        source '$FUNCS'
        setup_nvim_plugins
    " >"$1/log" 2>&1 || fail "setup_nvim_plugins: $(cat "$1/log")"
}

check_home() { # description, home
    check "$1: lazy.nvim" "$(cat "$2/want-lazy")" "$(git -C "$2/.local/share/nvim/lazy/lazy.nvim" rev-parse HEAD)"
    check "$1: nvim-treesitter" new "$(cat "$2/plugins/nvim-treesitter")"
    check "$1: parsers built" yes "$([[ -e "$2/parsers" ]] && echo yes || echo no)"
    check "$1: lockfile clean" "" "$(git -C "$2/.dotfiles" status --porcelain)"
}

make_home "$TMP/missing"
run "$TMP/missing"
check_home "missing plugin" "$TMP/missing"

# nvim started by hand after the link step, before this one.
make_home "$TMP/dirty"
HOME="$TMP/dirty" "$STUBS/nvim"
cp "$TMP/dirty/.dotfiles/lazy-lock.json" "$TMP/dirty/rewritten"
run "$TMP/dirty"
check_home "lockfile rewritten before" "$TMP/dirty"
check "the first local copy is kept" "" "$(diff "$TMP/dirty/rewritten" "$TMP/dirty/backup/lazy-lock.json" 2>&1)"

exit "$FAILED"
