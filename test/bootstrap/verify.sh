#!/usr/bin/env bash
#
# Runs inside the container after bootstrap.sh. Asserts pinned versions,
# symlinks, login shell, and that zsh/nvim start cleanly.
#
set -euo pipefail

readonly SRC="${1:-/src}"
FAILED=0

# Pull the pinned versions from the script itself.
eval "$(grep -E '^readonly [A-Z_0-9]+_(VERSION|VERSION_PIN|REF|VERSION_LINUX|VERSION_MACOS|VERSION_AL2_AARCH64|TOOLCHAIN)=' "$SRC/bootstrap.sh")"

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

check_version() {
    local name="$1" want="$2"
    shift 2
    local out
    out="$("$@" 2>&1 | head -n 2 | tr '\n' ' ' || true)"
    if [[ "$out" == *"$want"* ]]; then
        ok "$name $want"
    else
        fail "$name: want '$want', got '$out'"
    fi
}

check_link() {
    local dst="$1" src="$2"
    if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
        ok "link $dst"
    else
        fail "link $dst -> $(readlink "$dst" 2>/dev/null || echo MISSING)"
    fi
}

check_pin() {
    local dir="$1" ref="$2"
    if [[ "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" == "$ref" ]]; then
        ok "pin $dir"
    else
        fail "pin $dir not at $ref"
    fi
}

export PATH="/usr/local/bin:$PATH"
arch="$(uname -m)"
is_al2=0
grep -q 'VERSION_ID="2"' /etc/os-release && is_al2=1

# The categories bootstrap.sh installed: BOOTSTRAP_CATEGORIES from run.sh,
# "all", and the BOOTSTRAP_XORG=1 alias for desktop.
categories=" ${BOOTSTRAP_CATEGORIES:-} "
[[ "$categories" == *" all "* ]] && categories=" devtools desktop desktop-wayland business "
[[ "${BOOTSTRAP_XORG:-0}" == "1" ]] && categories+="desktop "
has_category() { [[ "$categories" == *" $1 "* ]]; }

# For a category that was not selected: its files must not exist.
check_absent() {
    local category="$1" path="$2"
    if [[ -e "$path" || -L "$path" ]]; then
        fail "$path exists without $category"
    else
        ok "no $path without $category"
    fi
}

node_want="$NODE_VERSION"
if [[ $is_al2 -eq 1 && "$arch" == "aarch64" ]]; then
    node_want="$NODE_VERSION_AL2_AARCH64"
fi

check_version zsh     "zsh $ZSH_VERSION_PIN" /usr/local/bin/zsh --version
check_version tmux    "tmux $TMUX_VERSION_LINUX" tmux -V
check_version tmux-fastcopy "tmux-fastcopy version $TMUX_FASTCOPY_VERSION" tmux-fastcopy --version
check_version tmux-flash "tmux-flash $TMUX_FLASH_VERSION" tmux-flash --version
check_version nvim    "NVIM v$NVIM_VERSION" nvim --version
check_version fzf     "$FZF_VERSION" fzf --version
check_version zoxide  "zoxide $ZOXIDE_VERSION" zoxide --version
check_version yazi    "Version: $YAZI_VERSION" yazi --version
# Birth times need the glibc build (Rust's std uses statx only with glibc).
if [[ "$(uname -s)" == Linux ]]; then
    glibc="$(getconf GNU_LIBC_VERSION | awk '{print $2}')"
    yazi_libs="$(ldd "$(command -v yazi)" 2>&1 || true)"
    if [[ "$(printf '%s\n' 2.39 "$glibc" | sort -V | head -n 1)" == 2.39 ]]; then
        if [[ "$yazi_libs" == *libc.so.6* ]]; then ok "yazi: glibc build (btime)"
        else fail "yazi: not the glibc build on glibc $glibc (no btime)"; fi
    elif [[ "$yazi_libs" != *libc.so.6* ]]; then ok "yazi: musl build on glibc $glibc"
    else fail "yazi: glibc build on glibc $glibc"; fi
fi
check_version uv      "uv $UV_VERSION" uv --version
check_version fd      "fd $FD_VERSION" fd --version
check_version dua     "dua $DUA_VERSION" dua --version
check_version rg      "ripgrep $RIPGREP_VERSION" rg --version
check_version bat     "bat $BAT_VERSION" bat --version
check_version mise    "$MISE_VERSION" mise --version
# Not pinned: the latest stable, and the default the rustup proxies
# (rustc, rust-analyzer) run.
check_version rustc   "rustc " "$HOME/.cargo/bin/rustc" --version
check_version "rust default" "stable-" "$HOME/.cargo/bin/rustup" default
check_version tree-sitter "tree-sitter $TREE_SITTER_VERSION" tree-sitter --version
check_version eza     "v$EZA_VERSION" eza --version
check_version node    "v$node_want" node --version
check_version python  "Python $PYTHON_VERSION" "/usr/local/bin/python$PYTHON_VERSION" --version
check_version nnn     "$NNN_VERSION" nnn -V

# Man pages and zsh completions of the tools above, in /usr/local (on
# .zshrc's fpath; man finds /usr/local/share/man next to /usr/local/bin).
# compinit must map each command, so the files are completions zsh reads.
check_docs() {
    local category="$1" pages="$2" completions="$3" page name mapped
    for page in $pages; do
        if [[ -e "/usr/local/share/man/man${page##*.}/$page" ]]; then
            ok "$category man page $page"
        else
            fail "$category man page $page missing"
        fi
    done
    # shellcheck disable=SC2016,SC2086 # zsh code; $completions: names to split
    mapped="$(zsh -fc 'fpath=(/usr/local/share/zsh-completions $fpath)
        autoload -Uz compinit && compinit -u -d "$(mktemp)"
        for name; do print -r -- "$name=${_comps[$name]:-none}"; done' zsh $completions)"
    for name in $completions; do
        if [[ -f "/usr/local/share/zsh-completions/_$name" && "$mapped" == *"$name=_"* ]]; then
            ok "$category zsh completion $name"
        else
            fail "$category zsh completion $name: $(grep "^$name=" <<< "$mapped")"
        fi
    done
}
check_docs basic "nvim.1 fzf.1 zoxide.1 zoxide-query.1 fd.1 rg.1 bat.1 eza.1 eza_colors.5 node.1" \
    "zoxide yazi ya uv uvx fd dua rg bat mise tree-sitter eza rustup cargo"

check_version pynvim  "$PYNVIM_VERSION" \
    "$HOME/.local/share/nvim/python3-venv/bin/python" -c 'import importlib.metadata as m; print(m.version("pynvim"))'
check_version node-neovim "neovim@$NODE_NEOVIM_VERSION" npm ls -g --prefix /usr/local neovim --depth=0 --parseable --long

D="$HOME/.dotfiles"
check_link "$HOME/.zsh" "$D/.zsh"
check_link "$HOME/.gitconfig" "$D/.gitconfig"
check_link "$HOME/.config/nvim/init.lua" "$D/.vim.init.lua"
check_link "$HOME/.config/nvim/lazy-lock.json" "$D/lazy-lock.json"
check_link "$HOME/.tmux.conf" "$D/tmux/tmux_linux_$TMUX_VERSION_LINUX/.tmux.conf"
check_link "$HOME/.tmux/custom" "$D/.tmux/custom"
check_link "$HOME/.config/yazi" "$D/.config/yazi"
check_link "$HOME/bin/fzf-cache" "$D/bin/fzf-cache"
check_link "$HOME/bin/pbcopy" "$D/bin/pbcopy"
check_link "$HOME/bin/pbpaste" "$D/bin/pbpaste"
check_link "$HOME/.vsnip" "$D/.vsnip"
check_link "$HOME/.lesskey" "$D/.lesskey"
# The C-family formatters' defaults (nvim's <C-f>); a project's own wins.
check_link "$HOME/.clang-format" "$D/.clang-format"
check_link "$HOME/.uncrustify.cfg" "$D/.uncrustify.cfg"
# less before 582 reads only the binary ~/.less (install_lesskey compiles it).
less_version="$(less --version 2>/dev/null | sed -n 's/^less \([0-9][0-9]*\).*/\1/p')"
if [[ -z "$less_version" ]]; then
    fail "less not installed"
elif (( less_version >= 582 )); then
    ok "less $less_version reads ~/.lesskey"
elif [[ -s "$HOME/.less" && ! "$HOME/.less" -ot "$D/.lesskey" ]]; then
    ok "less $less_version: ~/.less compiled from .lesskey"
else
    fail "less $less_version: ~/.less missing or older than .lesskey"
fi
vsnip_internal="$HOME/.vsnip-internal"
if [[ -d "$vsnip_internal" && ! -L "$vsnip_internal" && "$(stat -c %a "$vsnip_internal")" == "700" ]]; then
    ok "internal snippet directory $vsnip_internal"
else
    fail "internal snippet directory missing, a link or not owner-only: $vsnip_internal"
fi

# sshd accepts LC_COLOR_SCHEME (light/dark from the ssh wrapper in .zshrc)
# where it reads sshd_config.d. AL2's sshd has no Include.
# sudo: Fedora/EL keep sshd_config at mode 600.
if [[ -d /etc/ssh/sshd_config.d ]] && sudo -n grep -qE '^Include .*sshd_config\.d' /etc/ssh/sshd_config 2>/dev/null; then
    if sudo -n cmp -s "$D/sshd-conf/50-color-scheme.conf" /etc/ssh/sshd_config.d/50-color-scheme.conf; then
        ok "sshd accepts LC_COLOR_SCHEME"
    else
        fail "sshd_config.d/50-color-scheme.conf missing or differs"
    fi
    # sshd -T needs a host key; a throwaway one keeps the system unchanged.
    # Debian/Ubuntu sshd also needs /run/sshd, which ssh.service creates; a
    # container never started the service.
    sshd_bin="$(command -v sshd || echo /usr/sbin/sshd)"
    [[ -d /run/sshd ]] || sudo -n mkdir -p /run/sshd
    key_dir="$(mktemp -d)"
    ssh-keygen -q -t ed25519 -N '' -f "$key_dir/key"
    # Captured first: `| grep -q` exits early, and pipefail would report
    # sshd's SIGPIPE as a failure.
    sshd_config="$(sudo -n "$sshd_bin" -T -h "$key_dir/key" -C user=root,host=x,addr=127.0.0.1 2>/dev/null || true)"
    if grep -qi '^acceptenv.*lc_color_scheme' <<< "$sshd_config"; then
        ok "sshd -T shows AcceptEnv LC_COLOR_SCHEME"
    else
        fail "sshd -T: no AcceptEnv LC_COLOR_SCHEME"
    fi
    rm -rf "$key_dir"
fi

# mosh (basic): every distro but AL2023, which has no package.
if grep -q '^ID="amzn"' /etc/os-release && (( ! is_al2 )); then
    if command -v mosh >/dev/null; then fail "mosh installed on AL2023"; else ok "no mosh on AL2023"; fi
else
    for bin in mosh mosh-server mosh-client; do
        if command -v "$bin" >/dev/null; then ok "mosh bin $bin"; else fail "mosh bin missing: $bin"; fi
    done
    # The server starts in the client's locale (mosh passes it) and refuses
    # one that is not UTF-8 or not installed. It detaches and waits for a
    # client: stop it by the port it printed.
    mosh_out="$(LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 mosh-server new -p 60999 -- /bin/true 2>&1 || true)"
    if grep -q '^MOSH CONNECT 60999 ' <<< "$mosh_out"; then
        ok "mosh-server starts"
    else
        fail "mosh-server: $mosh_out"
    fi
    pkill -x mosh-server 2>/dev/null || true
fi

# KVM/libvirt (devtools): distros where bootstrap installs it.
virt_expected=0
grep -qE '^ID="?(debian|ubuntu|fedora|rocky|rhel|almalinux)"?$' /etc/os-release && virt_expected=1

check_virt() {
    local tool group
    for tool in virsh virt-install qemu-img; do
        if command -v "$tool" >/dev/null; then
            ok "virt: $tool"
        else
            fail "virt: $tool missing"
        fi
    done
    for group in libvirt kvm; do
        if id -nG "$USER" | tr ' ' '\n' | grep -qx "$group"; then
            ok "user in group $group"
        else
            fail "user not in group $group: $(id -nG "$USER")"
        fi
    done
}

# gdb and lldb with the repo's init files. AL2 has no lldb package.
check_debuggers() {
    local file out
    check_version gdb "GNU gdb" gdb --version
    for file in .gdbinit .gdbinit.local .gdb.py .lldbinit; do
        check_link "$HOME/$file" "$D/$file"
    done
    # .gdbinit defines `context` and sources .gdbinit.local (startup-with-shell)
    # and .gdb.py (ignore-errors).
    out="$(gdb -batch -ex 'show startup-with-shell' -ex 'help ignore-errors' -ex 'help context' 2>&1 || true)"
    if [[ "$out" == *"shell to start subprocesses is off"* && "$out" == *"Print context window"* \
        && "$out" != *"Undefined command"* && "$out" != *"No such file"* && "$out" != *Warning* ]]; then
        ok "gdb loads .gdbinit, .gdbinit.local, .gdb.py"
    else
        fail "gdb with the init files: $out"
    fi
    if [[ $is_al2 -eq 1 ]]; then
        ok "no lldb package on AL2"
        return
    fi
    check_version lldb "lldb version" lldb --version
    # Debian's and Ubuntu's lldb 14 print a traceback without bootstrap's
    # link to its Python module.
    out="$(lldb -b -o 'settings show target.x86-disassembly-flavor' -o 'script print(40 + 2)' 2>&1 || true)"
    if [[ "$out" == *"flavor (enum) = intel"* && "$out" == *$'\n42'* && "$out" != *Traceback* ]]; then
        ok "lldb loads .lldbinit, its Python works"
    else
        fail "lldb: $out"
    fi
}

# Dev tools: only with the devtools category.
check_devtools() {
    if [[ $virt_expected -eq 1 ]]; then
        check_virt
    elif command -v virsh >/dev/null; then
        fail "virsh installed on a distro without the virt step"
    else
        ok "no virt tools on this distro"
    fi
    check_version lazygit "version=$LAZYGIT_VERSION" lazygit --version
    check_version gh "gh version $GH_VERSION" gh --version
    check_difftastic
    check_delta
    check_uncrustify
    check_cppman
    if grep -q '^#compdef gh' /usr/local/share/zsh-completions/_gh 2>/dev/null; then
        ok "gh zsh completion"
    else
        fail "gh zsh completion missing"
    fi
    if [[ -f /usr/local/share/man/man1/gh.1 && -f /usr/local/share/man/man1/gh-pr-create.1 ]]; then
        ok "gh man pages"
    else
        fail "gh man pages missing"
    fi
    check_version direnv  "$DIRENV_VERSION" direnv version
    check_docs devtools "direnv.1 direnv-stdlib.1 direnv.toml.1 just.1" "just typst delta"
    check_version just    "just $JUST_VERSION" just --version
    check_version typst   "typst $TYPST_VERSION" typst --version
    check_version stylua  "stylua $STYLUA_VERSION" stylua --version
    check_version aws     "aws-cli/$AWS_CLI_VERSION " aws --version
    local aws_dirs
    aws_dirs="$(cd /usr/local/aws-cli/v2 2>/dev/null && printf '%s ' *)"
    if [[ "$aws_dirs" == "$AWS_CLI_VERSION current " ]]; then
        ok "aws-cli holds only $AWS_CLI_VERSION"
    else
        fail "aws-cli versions: '$aws_dirs'"
    fi
    check_version tofu    "OpenTofu v$OPENTOFU_VERSION" tofu --version
    # bash-style completers (bashcompinit in .zshrc), so no fpath files.
    local comps
    # shellcheck disable=SC2016 # zsh code
    comps="$(/usr/local/bin/zsh -i -c 'print -r -- "aws=${_comps[aws]:-none} tofu=${_comps[tofu]:-none}"' 2>/dev/null | tail -n 1)"
    if [[ "$comps" == *"aws=_bash_complete"*"aws_completer"* && "$comps" == *"tofu=_bash_complete"*"tofu"* ]]; then
        ok "aws and tofu zsh completion"
    else
        fail "aws and tofu zsh completion: '$comps'"
    fi
    check_version rust-analyzer "rust-analyzer " "$HOME/.cargo/bin/rust-analyzer" --version
    if "$HOME/.cargo/bin/rustup" component list --installed --toolchain stable 2>/dev/null \
        | grep -q '^llvm-tools'; then
        ok "llvm-tools"
    else
        fail "llvm-tools component missing"
    fi
    if [[ -d "$("$HOME/.cargo/bin/rustc" --print sysroot 2>/dev/null)/lib/rustlib/src/rust/library/std" ]]; then
        ok "rust-src (std sources for rust-analyzer)"
    else
        fail "rust-src missing"
    fi
    check_version lspmux  "lspmux $LSPMUX_VERSION" lspmux --version
    check_link "$HOME/.config/lazygit/config.yml" "$D/AppData/Roaming/lazygit/config.yml"

    local codelldb_dir="$HOME/.local/share/nvim/lazy/vimspector/gadgets/linux/CodeLLDB"
    if [[ -x "$codelldb_dir/adapter/codelldb" && -f "$codelldb_dir/lldb/lib/liblldb.so" ]] \
        && "$codelldb_dir/adapter/codelldb" --help >/dev/null 2>&1; then
        ok "codelldb $CODELLDB_VERSION"
    else
        fail "codelldb missing or not runnable in $codelldb_dir"
    fi
    check_debuggers

    # lspmux: owner-only Unix socket, no TCP port, service enabled.
    local lspmux_dir="$HOME/.local/state/lspmux"
    local lspmux_sock="$lspmux_dir/lspmux.sock"
    local lspmux_conf="$HOME/.config/lspmux/config.toml"
    if grep -qx "listen = \"$lspmux_sock\"" "$lspmux_conf" 2>/dev/null \
        && grep -qx "connect = \"$lspmux_sock\"" "$lspmux_conf"; then
        ok "lspmux config uses $lspmux_sock"
    else
        fail "lspmux config: $(cat "$lspmux_conf" 2>/dev/null || echo MISSING)"
    fi
    if [[ "$(stat -c %a "$lspmux_dir" 2>/dev/null)" == "700" ]]; then
        ok "lspmux socket directory is owner-only"
    else
        fail "lspmux socket directory mode: $(stat -c %a "$lspmux_dir" 2>/dev/null || echo MISSING)"
    fi
    local lspmux_unit="/etc/systemd/system/lspmux.service"
    if grep -qx "User=$USER" "$lspmux_unit" 2>/dev/null && ! grep -qE '##[A-Z_]+##' "$lspmux_unit"; then
        ok "lspmux service runs as $USER"
    else
        fail "lspmux service missing or not filled in: $lspmux_unit"
    fi
    if ! command -v systemctl >/dev/null; then
        ok "lspmux service enable skipped (no systemctl)"
    elif [[ "$(readlink /etc/systemd/system/default.target.wants/lspmux.service)" == "$lspmux_unit" ]]; then
        ok "lspmux service enabled"
    else
        fail "lspmux service not enabled"
    fi
    # No user manager runs in the container; start the server by hand.
    lspmux server >/tmp/lspmux.log 2>&1 &
    local lspmux_pid=$!
    for _ in $(seq 50); do
        [[ -S "$lspmux_sock" ]] && break
        sleep 0.1
    done
    if lspmux status >/tmp/lspmux-status.log 2>&1; then
        ok "lspmux server answers on its socket"
    else
        fail "lspmux status: $(head -n 3 /tmp/lspmux-status.log)"
    fi
    if (exec 3<>/dev/tcp/127.0.0.1/27631) 2>/dev/null; then
        fail "lspmux listens on TCP 127.0.0.1:27631"
    else
        ok "lspmux has no TCP port"
    fi
    kill "$lspmux_pid" 2>/dev/null || true
    wait "$lspmux_pid" 2>/dev/null || true
}

# uncrustify formats with the linked ~/.uncrustify.cfg: 4-space indents
# (its built-in default is tabs). The config keeps a one-line function on
# one line: the if makes it split.
check_uncrustify() {
    check_version uncrustify "Uncrustify-$UNCRUSTIFY_VERSION" uncrustify --version
    local out
    out="$(printf 'int f(){if(1){return 1;}return 0;}\n' | uncrustify -q -l CPP -c "$HOME/.uncrustify.cfg" 2>/dev/null || true)"
    if [[ "$out" == *$'\n    if (1) {\n        return 1;'* ]]; then
        ok "uncrustify formats with ~/.uncrustify.cfg"
    else
        fail "uncrustify with ~/.uncrustify.cfg: $out"
    fi
}

# cppman shows a cppreference.com page (fetched, rendered with groff):
# nvim's <leader>K in C++ buffers.
check_cppman() {
    check_version cppman "Ver $CPPMAN_VERSION" cppman --version
    local out
    out="$(cppman --force-columns 80 std::vector::push_back 2>&1 || true)"
    if [[ "$out" == *"NAME"*"push_back"*"SYNOPSIS"* ]]; then
        ok "cppman std::vector::push_back"
    else
        fail "cppman std::vector::push_back: $(head -n 3 <<< "$out")"
    fi
}

# git with the user's ~/.gitconfig: run.sh points GIT_CONFIG_GLOBAL at a
# file of its own (safe.directory for /src), which hides it.
user_git() {
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git "$@"
}

# difftastic: `git df` (.gitconfig alias); `git diff` is git's own (delta
# pages it), so no diff.external.
check_difftastic() {
    check_version difft "Difftastic $DIFFTASTIC_VERSION" difft --version
    if [[ -z "$(user_git config --get diff.external || true)" ]]; then
        ok "no diff.external"
    else
        fail "diff.external: $(user_git config --get diff.external)"
    fi
    local repo out
    repo="$(mktemp -d)"
    user_git -C "$repo" init -q
    printf 'fn main() {}\n' > "$repo/a.rs"
    user_git -C "$repo" add a.rs
    printf 'fn main() { let x = 1; }\n' > "$repo/a.rs"
    # difft names the file and its language in the header ("a.rs --- Rust").
    out="$(user_git -C "$repo" df 2>&1 || true)"
    if [[ "$out" == *"a.rs --- "*"Rust"* ]]; then ok "git df: difftastic"; else fail "git df: $out"; fi
    out="$(user_git -C "$repo" diff 2>&1 || true)"
    if [[ "$out" == *"+fn main() { let x = 1; }"* ]]; then ok "git diff: a patch"; else fail "git diff: $out"; fi
    rm -rf "$repo"
}

# delta: git's pager and `git add -p`'s filter through ~/bin/delta-pager
# (git/delta.gitconfig), and delta tui's keys. test/delta/test.sh checks the
# output in a terminal.
check_delta() {
    check_version delta "delta $DELTA_VERSION" delta --version
    check_link "$HOME/bin/delta-pager" "$D/bin/delta-pager"
    check_link "$HOME/.config/git/delta.gitconfig" "$D/git/delta.gitconfig"
    # The literal values in git config: git's shell expands the ~.
    # shellcheck disable=SC2088
    check_version "git core.pager" "~/bin/delta-pager" user_git config --get core.pager
    # shellcheck disable=SC2088
    check_version "git interactive.diffFilter" "~/bin/delta-pager --color-only" \
        user_git config --get interactive.diffFilter
    check_version "delta tui keys" "root.move_down_line n" user_git config --get-all delta.bind
    local repo out
    repo="$(mktemp -d)"
    user_git -C "$repo" init -q
    printf 'fn main() {}\n' > "$repo/a.rs"
    user_git -C "$repo" add a.rs
    printf 'fn main() { let x = 1; }\n' > "$repo/a.rs"
    # delta's line numbers: old and new number with ⋮ between them.
    out="$(user_git -C "$repo" diff | "$HOME/bin/delta-pager" 2>&1 || true)"
    if [[ "$out" == *"⋮"* ]]; then ok "delta-pager renders git's diff"; else fail "delta-pager: $out"; fi
    rm -rf "$repo"
}

check_no_devtools() {
    local path
    if [[ -z "$(user_git config --get diff.external || true)" ]]; then
        ok "no diff.external without devtools"
    else
        fail "diff.external without devtools: $(user_git config --get diff.external)"
    fi
    if [[ -z "$(user_git config --get core.pager || true)" ]]; then
        ok "no core.pager without devtools"
    else
        fail "core.pager without devtools: $(user_git config --get core.pager)"
    fi
    for path in /usr/local/bin/lazygit /usr/local/bin/gh /usr/local/share/zsh-completions/_gh \
        /usr/local/bin/difft \
        /usr/local/bin/delta /usr/local/share/zsh-completions/_delta "$HOME/bin/delta-pager" \
        "$HOME/.config/git/delta.gitconfig" \
        /usr/local/share/man/man1/gh.1 /usr/local/bin/direnv /usr/local/bin/lspmux \
        /usr/local/bin/just /usr/local/bin/typst /usr/local/bin/stylua /usr/local/bin/uncrustify /usr/local/bin/cppman \
        /usr/local/bin/aws /usr/local/aws-cli /usr/local/bin/tofu \
        "$HOME/.config/lazygit/config.yml" "$HOME/.config/lspmux/config.toml" \
        "$HOME/.gdbinit" "$HOME/.gdbinit.local" "$HOME/.gdb.py" "$HOME/.lldbinit" \
        /etc/systemd/system/lspmux.service "$HOME/.local/share/nvim/lazy/vimspector/gadgets/linux/CodeLLDB"; do
        check_absent devtools "$path"
    done
    if command -v virsh >/dev/null; then
        fail "virsh installed without devtools"
    else
        ok "no virsh without devtools"
    fi
    local components
    components="$("$HOME/.cargo/bin/rustup" component list --installed --toolchain stable 2>/dev/null || true)"
    if grep -qE '^(rust-analyzer|llvm-tools)' <<< "$components"; then
        fail "rust-analyzer or llvm-tools component installed without devtools"
    else
        ok "no rust-analyzer or llvm-tools component without devtools"
    fi
}

if has_category devtools; then
    check_devtools
else
    check_no_devtools
fi

# zdiff3 conflicts where git has them (2.35+, through the include
# bootstrap links), else diff3 (.gitconfig), which older git accepts.
check_conflict_style() {
    local version want=diff3
    version="$(git --version | awk '{print $3}')"
    if [[ "$(printf '%s\n%s\n' "$version" "$GIT_ZDIFF3_MIN_VERSION" | sort -V | head -n 1)" == "$GIT_ZDIFF3_MIN_VERSION" ]]; then
        want=zdiff3
        check_link "$HOME/.config/git/merge-zdiff3.gitconfig" "$D/git/merge-zdiff3.gitconfig"
    else
        check_absent "zdiff3 (git $version)" "$HOME/.config/git/merge-zdiff3.gitconfig"
    fi
    check_version "git $version merge.conflictStyle" "$want" user_git config --get merge.conflictStyle
}
check_conflict_style

# Screen locker PAM: password before fingerprint (pam-conf/).
check_lock_pam() {
    local name="$1"
    if cmp -s "$D/pam-conf/$name" "/etc/pam.d/$name" && [[ ! -L "/etc/pam.d/$name" ]]; then
        ok "pam.d/$name installed"
    else
        fail "pam.d/$name missing or differs"
    fi
}

# Desktop checks: distros where bootstrap installs a desktop (Xorg: RHEL only
# up to 9; sway: Fedora 43 and newer). RHEL 10: desktop is the apps alone.
xorg_expected=0
wayland_expected=0
apps_expected=0
eval "$(grep -E '^readonly WAYLAND_FEDORA_MIN_MAJOR=' "$SRC/bootstrap.sh")"
# shellcheck disable=SC1091
os_id="$(. /etc/os-release && echo "$ID")"
# shellcheck disable=SC1091
os_major="$(. /etc/os-release && echo "${VERSION_ID%%.*}")"
if has_category desktop; then
    case "$os_id" in
        debian|ubuntu|fedora) xorg_expected=1 ;;
        rocky|almalinux|centos|rhel)
            if [[ "$os_major" -le 9 ]]; then xorg_expected=1; else apps_expected=1; fi
            ;;
    esac
else
    check_absent desktop "$HOME/.xinitrc"
    check_absent desktop /usr/local/bin/wmfocus
fi
if has_category desktop-wayland; then
    [[ "$os_id" == fedora && "$os_major" -ge "$WAYLAND_FEDORA_MIN_MAJOR" ]] && wayland_expected=1
else
    check_absent desktop-wayland "$HOME/.config/sway"
    check_absent desktop-wayland /usr/local/bin/sway-easyfocus
    check_absent desktop-wayland /usr/local/bin/swaytiles
fi
if ! has_category desktop && ! has_category desktop-wayland; then
    check_absent "desktop or desktop-wayland" /usr/local/bin/alacritty
fi

# business: Zoom (x86_64 only) and Tailscale where desktop is supported.
if has_category business; then
    business_expected=0
    case "$os_id" in
        debian|ubuntu|fedora) business_expected=1 ;;
        rocky|almalinux|centos|rhel) business_expected=1 ;;
    esac
    zoom_expected="$business_expected"
    [[ "$(uname -m)" == x86_64 ]] || zoom_expected=0
    if (( zoom_expected )); then
        check_version zoom "$ZOOM_VERSION" cat /usr/local/share/bootstrap/zoom
        if [[ -x /usr/bin/zoom ]]; then ok "zoom installed"; else fail "/usr/bin/zoom missing"; fi
    else
        check_absent business /usr/bin/zoom
    fi
    if (( business_expected )); then
        if tailscale version >/dev/null 2>&1; then ok "tailscale runs"; else fail "tailscale missing or broken"; fi
        if [[ "$(systemctl is-enabled tailscaled.service 2>/dev/null || true)" == enabled ]]; then
            ok "tailscaled enabled"
        else
            fail "tailscaled not enabled"
        fi
        # The script's format is Tailscale's: check only that it names the command.
        if grep -q tailscale /usr/local/share/zsh-completions/_tailscale 2>/dev/null; then
            ok "tailscale zsh completion"
        else
            fail "tailscale zsh completion missing"
        fi
    else
        check_absent business /usr/bin/tailscale
    fi
else
    check_absent business /usr/bin/zoom
    check_absent business /usr/bin/tailscale
    check_absent business /usr/local/share/zsh-completions/_tailscale
fi

# What both desktops (Xorg and sway) install.
check_desktop_shared() {
    local name theme_out idle_want idle_have pwr_out enabled pair font_line font_want
    local kmscon_font kmscon_font_want status_line kb_out keymap wezterm_stamp eww_libs bin bt_enabled
    for name in kb i3status-kb pwr theme flightmode touchpad charge caffeinate fan smb bar \
        pkill-display term syncthing-status wm-msg ws-pick dropdown scratchpad idle-timeout idle-why screenshot; do
        check_link "$HOME/bin/$name" "$D/bin/$name"
    done
    theme_out="$("$HOME/bin/theme" show 2>&1 || true)"
    if [[ "$theme_out" == "dark" ]]; then
        ok "theme defaults to dark"
    else
        fail "theme show: $theme_out"
    fi
    eval "$(grep -E '^readonly IDLE_[A-Z_]+_MINUTES=' "$SRC/bootstrap.sh")"
    idle_want="IDLE_LOCK_MINUTES=$IDLE_LOCK_MINUTES IDLE_SUSPEND_MINUTES=$IDLE_SUSPEND_MINUTES "
    idle_have="$(grep -v '^#' "$HOME/.config/idle.conf" 2>/dev/null | tr '\n' ' ')"
    if [[ "$idle_have" == "$idle_want" ]]; then
        ok "idle.conf ($idle_want)"
    else
        fail "idle.conf: want '$idle_want', got '$idle_have'"
    fi
    if cmp -s "$D/logind-conf/50-lid-suspend.conf" /etc/systemd/logind.conf.d/50-lid-suspend.conf; then
        ok "logind.conf.d lid suspend installed"
    else
        fail "logind.conf.d/50-lid-suspend.conf missing or differs"
    fi
    # Containers see the host's PCI devices: the same test as has_nvidia_gpu.
    local dev nvidia=0
    for dev in /sys/bus/pci/devices/*; do
        [[ "$(cat "$dev/vendor" 2>/dev/null)" == 0x10de && "$(cat "$dev/class" 2>/dev/null)" == 0x03* ]] && nvidia=1
    done
    if ((nvidia)); then
        if cmp -s "$D/modprobe-conf/nvidia-power.conf" /etc/modprobe.d/nvidia-power.conf; then
            ok "modprobe.d nvidia-power.conf installed"
        else
            fail "modprobe.d/nvidia-power.conf missing or differs (NVIDIA GPU present)"
        fi
    elif [[ -e /etc/modprobe.d/nvidia-power.conf ]]; then
        fail "modprobe.d/nvidia-power.conf installed without an NVIDIA GPU"
    else
        ok "no NVIDIA GPU: no nvidia-power.conf"
    fi
    # Fan control for ~/bin/fan, on ThinkPads only.
    if grep -qs ThinkPad /sys/class/dmi/id/product_version; then
        if cmp -s "$D/modprobe-conf/thinkpad-fan.conf" /etc/modprobe.d/thinkpad-fan.conf; then
            ok "modprobe.d thinkpad-fan.conf installed"
        else
            fail "modprobe.d/thinkpad-fan.conf missing or differs (ThinkPad)"
        fi
    elif [[ -e /etc/modprobe.d/thinkpad-fan.conf ]]; then
        fail "modprobe.d/thinkpad-fan.conf installed on a laptop that is no ThinkPad"
    else
        ok "no ThinkPad: no thinkpad-fan.conf"
    fi
    local hook
    for hook in power-button-wake vmware-suspend; do
        if cmp -s "$D/system-sleep/$hook" "/usr/lib/systemd/system-sleep/$hook" \
            && [[ -x "/usr/lib/systemd/system-sleep/$hook" ]]; then
            ok "system-sleep $hook hook installed"
        else
            fail "system-sleep/$hook missing, differs or not executable"
        fi
    done
    pwr_out="$("$HOME/bin/pwr" --bogus 2>&1 || true)"
    if [[ "$pwr_out" == "usage: pwr lock [--nofork] | sleep | hibernate | performance | balanced | battery | mode" ]]; then
        ok "pwr rejects an unknown command"
    else
        fail "pwr: $pwr_out"
    fi
    # Power modes: tuned with its power-profiles-daemon API on Fedora and EL.
    case "$os_id" in
        fedora|rocky|almalinux|centos|rhel)
            if rpm -q tuned tuned-ppd >/dev/null; then ok "tuned and tuned-ppd installed"; else fail "tuned or tuned-ppd missing"; fi
            enabled="$(systemctl is-enabled tuned.service tuned-ppd.service power-mode-auto.service 2>&1 | tr '\n' ' ' || true)"
            if [[ "$enabled" == "enabled enabled enabled " ]]; then
                ok "tuned, tuned-ppd and power-mode-auto enabled"
            else
                fail "units not enabled: $enabled"
            fi
            for pair in "power-mode-auto:/usr/local/libexec/power-mode-auto" \
                "power-mode-auto.service:/etc/systemd/system/power-mode-auto.service" \
                "90-power-mode-auto.rules:/etc/udev/rules.d/90-power-mode-auto.rules"; do
                if cmp -s "$D/power-mode/${pair%%:*}" "${pair#*:}"; then
                    ok "installed ${pair#*:}"
                else
                    fail "${pair#*:} missing or differs"
                fi
            done
            if [[ -x /usr/local/libexec/power-mode-auto && ! -L /usr/local/libexec/power-mode-auto ]]; then
                ok "power-mode-auto is a root-owned copy"
            else
                fail "power-mode-auto not an executable copy"
            fi
            ;;
    esac
    # 1.5x -> 24 px Terminus
    case "$os_id" in
        debian|ubuntu) font_line="$(grep -E '^FONT(FACE|SIZE)=' /etc/default/console-setup | tr '\n' ' ')"; font_want='FONTFACE="Terminus" FONTSIZE="12x24" ' ;;
        *)             font_line="$(grep -E '^FONT=' /etc/vconsole.conf)"; font_want='FONT=ter-124n' ;;
    esac
    if [[ "$font_line" == "$font_want" ]]; then
        ok "console font for 1.5x ($font_want)"
    else
        fail "console font: want '$font_want', got '$font_line'"
    fi
    if [[ "$os_id" == fedora ]]; then
        if [[ "$(sed -n 2p /etc/kmscon/kmscon.conf 2>/dev/null)" == "font-size=24" ]]; then
            ok "kmscon.conf font-size=24"
        else
            fail "kmscon.conf: $(cat /etc/kmscon/kmscon.conf 2>&1)"
        fi
        if grep -qx 'palette=solarized' /etc/kmscon/kmscon.conf 2>/dev/null; then
            ok "kmscon.conf palette=solarized"
        else
            fail "kmscon.conf has no palette=solarized"
        fi
        if grep -qx 'no-mouse' /etc/kmscon/kmscon.conf 2>/dev/null; then
            ok "kmscon.conf no-mouse"
        else
            fail "kmscon.conf has no no-mouse"
        fi
        # PragmataPro only where fontconfig finds it (not in the test images).
        kmscon_font="$(grep '^font-name=' /etc/kmscon/kmscon.conf 2>/dev/null || true)"
        if [[ -n "$(fc-list ':family=PragmataPro Mono' 2>/dev/null)" ]]; then
            kmscon_font_want="font-name=PragmataPro Mono"
        else
            kmscon_font_want=""
        fi
        if [[ "$kmscon_font" == "$kmscon_font_want" ]]; then
            ok "kmscon.conf font: '${kmscon_font_want:-default}'"
        else
            fail "kmscon.conf font: want '$kmscon_font_want', got '$kmscon_font'"
        fi
    fi
    # Third line is the first status array; it must start with the kb block.
    status_line="$(timeout 5 "$HOME/bin/i3status-kb" </dev/null 2>/dev/null | sed -n 3p || true)"
    if [[ "$status_line" == '[{"name":"kb","full_text":"KB: '* ]]; then
        ok "i3status-kb emits the keyboard block"
    else
        fail "i3status-kb: ${status_line:-no output}"
    fi
    kb_out="$("$HOME/bin/kb" xx 2>&1 || true)"
    if [[ "$kb_out" == *"unknown layout: xx"* ]]; then
        ok "kb rejects an unknown layout"
    else
        fail "kb: $kb_out"
    fi
    # No console in the container: compile the keymaps instead of loading them.
    for keymap in us de-latin1 "$D/console/bone2.map"; do
        if loadkeys -u -m "$keymap" >/dev/null 2>&1; then
            ok "console keymap compiles: ${keymap##*/}"
        else
            fail "console keymap: $(loadkeys -u -m "$keymap" 2>&1 >/dev/null | head -n 1) (${keymap##*/})"
        fi
    done
    check_link "$HOME/.config/i3status" "$D/.config/i3status"
    check_link "$HOME/.config/eww" "$D/.config/eww"
    check_link "$HOME/.wezterm.lua" "$D/.wezterm.lua"
    check_link "$HOME/.config/rio" "$D/.config/rio"
    check_link "$HOME/.config/feh" "$D/.config/feh"
    # Alacritty (cargo): the shared config, its Linux part and the theme
    # follower, with the first theme link made by bootstrap (dark: no desktop).
    check_version alacritty "alacritty $ALACRITTY_VERSION" alacritty --version
    # Built with patches/alacritty-touchpad-scroll.patch (touchpad scrolling
    # in programs that read the mouse).
    if [[ "$(cat /usr/local/share/bootstrap/alacritty 2>/dev/null)" == "$ALACRITTY_VERSION+touchpad-scroll" ]]; then
        ok "alacritty patched (touchpad scroll)"
    else
        fail "alacritty not built with the touchpad scroll patch"
    fi
    check_link "$HOME/.config/alacritty/alacritty.toml" "$D/.config/alacritty/alacritty.toml"
    check_link "$HOME/.config/alacritty/themes" "$D/.config/alacritty/themes"
    check_link "$HOME/.config/alacritty/linux.toml" "$D/alacritty/linux.toml"
    check_link "$HOME/bin/alacritty-theme" "$D/bin/alacritty-theme"
    check_link "$HOME/.config/systemd/user/alacritty-theme.service" "$D/.config/systemd/user/alacritty-theme.service"
    if [[ "$(readlink "$HOME/.local/state/alacritty/theme.toml" 2>/dev/null)" == "$HOME/.config/alacritty/themes/solarized-dark.toml" ]]; then
        ok "alacritty theme link (dark)"
    else
        fail "alacritty theme link: $(readlink "$HOME/.local/state/alacritty/theme.toml" 2>/dev/null || echo MISSING)"
    fi
    if [[ "$(systemctl --user is-enabled alacritty-theme.service 2>/dev/null || true)" == enabled ]]; then
        ok "alacritty-theme user unit enabled"
    else
        fail "alacritty-theme user unit not enabled"
    fi
    if [[ -f /usr/local/share/applications/Alacritty.desktop ]]; then ok "Alacritty desktop entry"; else fail "Alacritty.desktop missing"; fi
    # ghostty: Fedora only (copr); the config is valid with the Linux part.
    if [[ "$os_id" == fedora ]]; then
        check_version ghostty "Ghostty $(cat /usr/local/share/bootstrap/ghostty 2>/dev/null)" ghostty --version
        check_link "$HOME/.config/ghostty/config" "$D/.config/ghostty/config"
        check_link "$HOME/.config/ghostty/themes" "$D/.config/ghostty/themes"
        check_link "$HOME/.config/ghostty/linux.conf" "$D/ghostty/linux.conf"
        if ghostty +validate-config >/dev/null 2>&1; then
            ok "ghostty config valid"
        else
            fail "ghostty +validate-config: $(ghostty +validate-config 2>&1 | head -n 3)"
        fi
    fi
    wezterm_stamp="$(cat /usr/local/share/bootstrap/wezterm 2>/dev/null || true)"
    check_version wezterm "wezterm $wezterm_stamp" wezterm --version
    if [[ "$wezterm_stamp" == 2026* || "$wezterm_stamp" == 2027* ]]; then
        ok "wezterm is a recent nightly ($wezterm_stamp)"
    else
        fail "wezterm stamp not a nightly build: '$wezterm_stamp'"
    fi
    check_version nmrs-gui "nmrs-gui $NMRS_GUI_VERSION" nmrs-gui --version
    # eww prints its commit: "eww 0.6.0 <commit>".
    check_version eww "$EWW_REF" eww --version
    # One binary for both desktops: the Wayland backend links gtk-layer-shell.
    eww_libs="$(ldd /usr/local/bin/eww 2>&1 || true)"
    if [[ "$eww_libs" == *"libgtk-layer-shell"* && "$eww_libs" != *"not found"* ]]; then
        ok "eww links gtk-layer-shell (X11 and Wayland)"
    else
        fail "eww: no libgtk-layer-shell or libraries missing: $(grep -E 'layer-shell|not found' <<< "$eww_libs" | tr '\n' ' ')"
    fi
    # Syncthing: the distro package's user unit, enabled for the user. EL9
    # has no package (not in EPEL).
    if [[ "$os_id" != rocky ]]; then
        if command -v syncthing >/dev/null; then ok "syncthing installed"; else fail "syncthing missing"; fi
        if [[ "$(systemctl --user is-enabled syncthing.service 2>/dev/null || true)" == enabled ]]; then
            ok "syncthing user unit enabled"
        else
            fail "syncthing user unit not enabled"
        fi
    fi
    # EasyEffects: the distro package (not in EPEL 9 or Ubuntu 22.04); on a
    # ThinkPad the speaker preset where EasyEffects is 7 or newer.
    if [[ "$os_id" != rocky && "$os_id" != ubuntu ]]; then
        local ee_version ee_dir
        if [[ "$os_id" == fedora ]]; then
            ee_version="$(rpm -q --qf '%{VERSION}' easyeffects 2>/dev/null || true)"
        else
            ee_version="$(dpkg-query -W -f='${Version}' easyeffects 2>/dev/null || true)"
        fi
        if [[ -n "$ee_version" ]]; then ok "easyeffects $ee_version installed"; else fail "easyeffects missing"; fi
        if grep -qs ThinkPad /sys/class/dmi/id/product_version && [[ "${ee_version%%.*}" -ge 7 ]] 2>/dev/null; then
            ee_dir="$HOME/.config/easyeffects/output"
            [[ "${ee_version%%.*}" -ge 8 ]] && ee_dir="$HOME/.local/share/easyeffects/output"
            if grep -qs '"output"' "$ee_dir/thinkpad-unsuck.json"; then
                ok "easyeffects ThinkPad preset in $ee_dir"
            else
                fail "easyeffects ThinkPad preset missing in $ee_dir"
            fi
        fi
    fi
    if grep -qx 'Exec=nmrs-gui' /usr/local/share/applications/nmrs.desktop 2>/dev/null; then
        ok "nmrs.desktop installed"
    else
        fail "nmrs.desktop missing in /usr/local/share/applications"
    fi
    # firewalld's GUI and Sunshine (lizardbyte copr): Fedora only.
    if [[ "$os_id" == fedora ]]; then
        for bin in firewall-config sunshine; do
            if command -v "$bin" >/dev/null; then ok "desktop bin $bin"; else fail "desktop bin missing: $bin"; fi
        done
        check_link "$HOME/bin/sunshine-session" "$D/bin/sunshine-session"
        check_link "$HOME/bin/sunshine-pin" "$D/bin/sunshine-pin"
        local dropin=app-dev.lizardbyte.app.Sunshine.service.d/session.conf
        check_link "$HOME/.config/systemd/user/$dropin" "$D/.config/systemd/user/$dropin"
    fi
    # enable_sshd_home: where firewalld is installed (containers: not running).
    if command -v firewall-cmd >/dev/null; then
        if systemctl is-enabled -q sshd.service 2>/dev/null; then ok "sshd enabled"; else fail "sshd not enabled"; fi
        if sudo -n firewall-cmd --permanent --zone=home --query-service=ssh >/dev/null 2>&1 ||
            sudo -n firewall-offline-cmd --zone=home --query-service=ssh >/dev/null 2>&1; then
            ok "firewalld: ssh in zone home"
        else
            fail "firewalld: ssh not in zone home"
        fi
        if sudo -n firewall-cmd --permanent --zone=home --query-service=mosh >/dev/null 2>&1 ||
            sudo -n firewall-offline-cmd --zone=home --query-service=mosh >/dev/null 2>&1; then
            ok "firewalld: mosh in zone home"
        else
            fail "firewalld: mosh not in zone home"
        fi
    fi
    # Not packaged for EL9.
    if grep -qE '^ID=(debian|ubuntu|fedora)$' /etc/os-release; then
        for bin in blueman-applet blueman-manager lxpolkit; do
            if command -v "$bin" >/dev/null; then ok "desktop bin $bin"; else fail "desktop bin missing: $bin"; fi
        done
        # Imports all its GObject libraries; Fedora's package misses one.
        if blueman-applet --help >/dev/null 2>/tmp/blueman.log; then
            ok "blueman-applet starts"
        else
            fail "blueman-applet: $(tail -n 1 /tmp/blueman.log)"
        fi
        bt_enabled="$(systemctl is-enabled bluetooth.service 2>&1 || true)"
        if ! command -v systemctl >/dev/null; then
            ok "bluetooth.service: no systemctl in this image"
        elif [[ "$bt_enabled" == "enabled" ]]; then
            ok "bluetooth.service enabled"
        else
            fail "bluetooth.service: $bt_enabled"
        fi
    fi
}

# What only the sway desktop installs.
check_wayland() {
    local name path pair mode scale_line bin sway_rt sway_bin saii_libs sway_libs
    for name in sway-autostart kanshi-save clip-pick vmware-ungrab; do
        check_link "$HOME/bin/$name" "$D/bin/$name"
    done
    check_link "$HOME/.config/sway" "$D/.config/sway"
    check_link "$HOME/.config/fuzzel" "$D/.config/fuzzel"
    check_link "$HOME/.config/sway-easyfocus" "$D/.config/sway-easyfocus"
    check_link "$HOME/.config/systemd/user/sway-session.target" "$D/.config/systemd/user/sway-session.target"
    check_link "$HOME/.config/xkb" "$D/xkb"
    check_link "$HOME/.local/share/applications/proton-mail.desktop" "$D/applications/proton-mail.desktop"
    check_lock_pam swaylock
    # lightdm runs these, so they are root copies, not links into the home.
    for pair in "sway-session:/usr/local/bin/sway-session:755" \
        "sway-dotfiles.desktop:/usr/share/wayland-sessions/sway-dotfiles.desktop:644"; do
        IFS=: read -r name path mode <<< "$pair"
        if cmp -s "$D/wayland-session/$name" "$path" && [[ ! -L "$path" && "$(stat -c %a "$path")" == "$mode" ]]; then
            ok "installed $path ($mode)"
        else
            fail "$path missing, differs, a link or not mode $mode"
        fi
    done
    # Firefox's sway prefs: root copies next to Firefox, no profile touched.
    for pair in "autoconfig.js:/usr/lib64/firefox/defaults/pref/dotfiles-autoconfig.js" \
        "dotfiles.cfg:/usr/lib64/firefox/dotfiles.cfg"; do
        IFS=: read -r name path <<< "$pair"
        if cmp -s "$D/firefox/$name" "$path" && [[ ! -L "$path" ]]; then
            ok "installed $path"
        else
            fail "$path missing, differs or a link"
        fi
    done
    # run.sh sets BOOTSTRAP_DPI_SCALE=1.5. ~/bin/theme writes into the same
    # directory, so it must not be a link into the repo.
    scale_line="$(grep -v '^#' "$HOME/.config/sway.d/output.conf" 2>/dev/null || true)"
    if [[ "$scale_line" == "output * scale 1.5" ]]; then
        ok "sway output scale 1.5"
    else
        fail "sway.d/output.conf: want 'output * scale 1.5', got '$scale_line'"
    fi
    if [[ -d "$HOME/.config/sway.d" && ! -L "$HOME/.config/sway.d" ]]; then
        ok "sway.d is a real directory"
    else
        fail "sway.d missing or a link"
    fi
    if command -v eww >/dev/null; then
        if [[ -e "$HOME/.config/sway-bar.d/swaybar.conf" || -L "$HOME/.config/sway-bar.d/swaybar.conf" ]]; then
            fail "swaybar still included although eww is installed"
        else
            ok "no swaybar (eww is the bar)"
        fi
    fi
    for bin in sway swaybg swayidle swaylock swaymsg xrdb grim slurp wf-recorder ffmpeg pactl dunst playerctl notify-send kanshi wdisplays fuzzel cliphist wl-copy wl-paste \
        sway-easyfocus sway-audio-idle-inhibit Xwayland xwayland-satellite i3status jq amixer brightnessctl pavucontrol \
        rfkill smbclient mount.cifs btop remmina feh; do
        if command -v "$bin" >/dev/null; then ok "wayland bin $bin"; else fail "wayland bin missing: $bin"; fi
    done
    # ~/bin/vmware-ungrab releases VMware's grab with XTest.
    if /usr/bin/python3 -I -c 'from Xlib.ext import xtest' 2>/dev/null; then
        ok "python3-xlib (vmware-ungrab)"
    else
        fail "python3-xlib missing: vmware-ungrab cannot release VMware's grab"
    fi
    if rpm -q xdg-desktop-portal-wlr xdg-desktop-portal-gtk >/dev/null; then
        ok "xdg-desktop-portal-wlr and -gtk installed"
    else
        fail "xdg-desktop-portal-wlr or -gtk missing"
    fi
    check_version sway-easyfocus "sway-easyfocus $SWAY_EASYFOCUS_VERSION" sway-easyfocus --version
    # Built with patches/sway-easyfocus-labels.patch (labels off-screen or on each other).
    if [[ "$(cat /usr/local/share/bootstrap/sway-easyfocus 2>/dev/null)" == "$SWAY_EASYFOCUS_VERSION+labels" ]]; then
        ok "sway-easyfocus patched (labels)"
    else
        fail "sway-easyfocus not built with the labels patch"
    fi
    # Built with patches/xwayland-satellite-clipboard-timestamp.patch (VMware
    # took the highlighted text instead of the clipboard), ahead of Fedora's.
    if [[ "$(cat /usr/local/share/bootstrap/xwayland-satellite 2>/dev/null)" == "$XWAYLAND_SATELLITE_VERSION+clipboard-timestamp" ]] &&
        [[ "$(command -v xwayland-satellite)" == /usr/local/bin/xwayland-satellite ]]; then
        ok "xwayland-satellite patched (clipboard timestamp)"
    else
        fail "xwayland-satellite not built with the clipboard timestamp patch, or not first in PATH"
    fi
    check_version xwayland-satellite "$XWAYLAND_SATELLITE_VERSION" xwayland-satellite -version
    if [[ "$(uname -m)" == x86_64 ]]; then
        check_version cliphist "$CLIPHIST_VERSION" cliphist version
    fi
    # sway-audio-idle-inhibit has no --version: the stamp holds the pinned
    # release and its patch (patches/sway-audio-idle-inhibit-bus-per-inhibit.patch),
    # and every library it links must resolve.
    if [[ "$(cat /usr/local/share/bootstrap/sway-audio-idle-inhibit 2>/dev/null)" == "$SWAY_AUDIO_IDLE_INHIBIT_VERSION+bus-per-inhibit" ]]; then
        ok "sway-audio-idle-inhibit $SWAY_AUDIO_IDLE_INHIBIT_VERSION+bus-per-inhibit"
    else
        fail "sway-audio-idle-inhibit: stamp not $SWAY_AUDIO_IDLE_INHIBIT_VERSION+bus-per-inhibit"
    fi
    saii_libs="$(ldd /usr/local/bin/sway-audio-idle-inhibit 2>&1 || true)"
    if [[ "$saii_libs" == *"libpulse"* && "$saii_libs" != *"not found"* ]]; then
        ok "sway-audio-idle-inhibit libraries resolve"
    else
        fail "sway-audio-idle-inhibit libraries: $(grep -E 'pulse|not found' <<< "$saii_libs" | tr '\n' ' ')"
    fi
    # swaytiles at SWAYTILES_REF with the master-right-tabs patch (no
    # --version), precompiled, its launcher the repo's, and the user unit
    # linked and enabled.
    if [[ "$(cat /usr/local/share/bootstrap/swaytiles 2>/dev/null)" == "$SWAYTILES_REF+master-right-tabs" ]] &&
        cmp -s "$D/wayland-session/swaytiles" /usr/local/bin/swaytiles &&
        compgen -G '/usr/local/lib/swaytiles/__pycache__/swaytiles.*.pyc' >/dev/null; then
        ok "swaytiles $SWAYTILES_REF+master-right-tabs"
    else
        fail "swaytiles: stamp, launcher or compiled module missing"
    fi
    # --help prints the usage and the layouts and exits 2: captured first,
    # as pipefail would fail the pipe on that status.
    local help
    help="$(/usr/local/bin/swaytiles --help 2>&1 || true)"
    if grep -q 'tabbed-master-right' <<< "$help"; then
        ok "swaytiles starts, with the patch's layouts"
    else
        fail "swaytiles: $(head -n 2 <<< "$help")"
    fi
    check_link "$HOME/.config/systemd/user/swaytiles.service" "$D/.config/systemd/user/swaytiles.service"
    if [[ "$(systemctl --user is-enabled swaytiles.service 2>/dev/null || true)" == enabled ]]; then
        ok "swaytiles user unit enabled"
    else
        fail "swaytiles user unit not enabled"
    fi
    # sway of the fork (custom pointer acceleration) in /usr/local, built
    # against the installed wlroots, with the file capability of Fedora's.
    if [[ "$(cat /usr/local/share/bootstrap/sway 2>/dev/null)" == "$SWAY_REF+wlroots-$(rpm -q --qf '%{VERSION}' wlroots)" ]]; then
        ok "sway built from the fork at SWAY_REF"
    else
        fail "sway stamp: $(cat /usr/local/share/bootstrap/sway 2>/dev/null)"
    fi
    if [[ "$(readlink -f "$(command -v sway)")" == /usr/local/bin/sway ]] && getcap /usr/local/bin/sway | grep -q 'cap_sys_nice=ep'; then
        ok "sway: /usr/local/bin first, cap_sys_nice"
    else
        fail "sway: $(command -v sway), $(getcap /usr/local/bin/sway 2>&1)"
    fi
    sway_libs="$(ldd /usr/local/bin/sway 2>&1 || true)"
    if [[ "$sway_libs" == *"libwlroots"* && "$sway_libs" != *"not found"* ]]; then
        ok "sway libraries resolve"
    else
        fail "sway libraries: $(grep -E 'wlroots|not found' <<< "$sway_libs" | tr '\n' ' ')"
    fi
    # sway validates its config without a seat on the headless backend.
    # XDG_RUNTIME_DIR: an owner-only directory as logind makes it. Fedora's
    # sway has the file capability cap_sys_nice, which is not in docker's
    # bounding set: execve fails ("Operation not permitted"). A copy has no
    # file capabilities.
    sway_rt="$(mktemp -d)"
    chmod 0700 "$sway_rt"
    sway_bin="$(command -v sway || echo sway)"
    cp "$sway_bin" "$sway_rt/sway" 2>/dev/null || true
    if XDG_RUNTIME_DIR="$sway_rt" WLR_BACKENDS=headless WLR_RENDERER=pixman \
        "$sway_rt/sway" -C -c "$HOME/.config/sway/config" >/tmp/sway.log 2>&1; then
        ok "sway config valid"
    else
        fail "sway config: $(grep -vE '^\s*$' /tmp/sway.log | tail -n 3 | tr '\n' ' ')"
    fi
    rm -rf "$sway_rt"
}

if [[ $xorg_expected -eq 1 || $wayland_expected -eq 1 ]]; then
    check_desktop_shared
fi
if [[ $xorg_expected -eq 1 ]]; then
    check_link "$HOME/.xinitrc" "$D/.xinitrc"
    check_link "$HOME/.xprofile" "$D/.xprofile"
    check_link "$HOME/bin/input-restore" "$D/bin/input-restore"
    check_link "$HOME/bin/xrdp-keys" "$D/bin/xrdp-keys"
    check_link "$HOME/.config/xremap" "$D/.config/xremap"
    check_link "$HOME/.config/autorandr/postswitch" "$D/.config/autorandr/postswitch"
    check_lock_pam i3lock
    case "$os_id" in
        fedora|rocky|almalinux|centos|rhel)
            if cmp -s "$D/xinitrc-d/90-xprofile.sh" /etc/X11/xinit/xinitrc.d/90-xprofile.sh \
                && [[ -x /etc/X11/xinit/xinitrc.d/90-xprofile.sh ]]; then
                ok "xinitrc.d sources ~/.xprofile"
            else
                fail "xinitrc.d/90-xprofile.sh missing, differs or not executable"
            fi
            ;;
    esac
    if cmp -s "$D/xorg-conf/40-touchpad.conf" /etc/X11/xorg.conf.d/40-touchpad.conf; then
        ok "xorg.conf.d touchpad installed"
    else
        fail "xorg.conf.d/40-touchpad.conf missing or differs"
    fi
    if cmp -s "$D/xorg-conf/45-mouse.conf" /etc/X11/xorg.conf.d/45-mouse.conf; then
        ok "xorg.conf.d mouse curve installed"
    else
        fail "xorg.conf.d/45-mouse.conf missing or differs"
    fi
    if cmp -s "$D/xorg-conf/50-keyboard-repeat.conf" /etc/X11/xorg.conf.d/50-keyboard-repeat.conf; then
        ok "xorg.conf.d keyboard repeat installed"
    else
        fail "xorg.conf.d/50-keyboard-repeat.conf missing or differs"
    fi
    check_version xremap "xremap $XREMAP_VERSION" xremap --version
    if [[ -f /etc/udev/rules.d/99-xremap-uinput.rules ]] && grep -q uinput /etc/modules-load.d/uinput.conf 2>/dev/null; then
        ok "xremap udev rule and uinput module config"
    else
        fail "xremap udev/uinput config missing"
    fi
    if id -nG "$USER" | tr ' ' '\n' | grep -qx input; then
        ok "user in input group"
    else
        fail "user not in input group: $(id -nG "$USER")"
    fi
    if [[ -f "$HOME/.Xresources" && ! -L "$HOME/.Xresources" ]] && grep -qE '^Xft\.dpi:\s+144$' "$HOME/.Xresources" \
        && ! grep -q '##XFT_DPI##' "$HOME/.Xresources"; then
        ok ".Xresources rendered with Xft.dpi 144 (1.5x)"
    else
        fail ".Xresources: $(grep -E '^Xft\.dpi' "$HOME/.Xresources" 2>/dev/null || echo missing)"
    fi
    check_link "$HOME/.Xmodmap" "$D/.Xmodmap"
    check_link "$HOME/.config/i3" "$D/.config/i3"
    check_link "$HOME/.config/picom" "$D/.config/picom"
    check_link "$HOME/.config/systemd/user/i3-session.target" "$D/.config/systemd/user/i3-session.target"
    check_version wmfocus "wmfocus $WMFOCUS_VERSION" wmfocus --version
    check_version xidlehook "xidlehook $XIDLEHOOK_VERSION" xidlehook --version
    # xrdp: the Xorg backend's config (without it the session's Xorg fails
    # on the real GPU), enabled, and on Fedora/EL not running as root.
    if command -v xrdp >/dev/null && [[ -f /etc/X11/xrdp/xorg.conf ]]; then
        ok "xrdp with xorgxrdp"
    else
        fail "xrdp or xorgxrdp (/etc/X11/xrdp/xorg.conf) missing"
    fi
    if [[ "$(systemctl is-enabled xrdp.service 2>/dev/null || true)" == enabled ]]; then
        ok "xrdp enabled"
    else
        fail "xrdp not enabled"
    fi
    if [[ "$os_id" == fedora || "$os_id" == rocky ]]; then
        xrdp_ini="$(sudo -n cat /etc/xrdp/xrdp.ini 2>/dev/null || true)"
        if grep -qx 'runtime_user=xrdp' <<< "$xrdp_ini" && grep -qx 'runtime_group=xrdp' <<< "$xrdp_ini"; then
            ok "xrdp drops root (runtime_user/runtime_group xrdp)"
        else
            fail "xrdp runs as root: no runtime_user/runtime_group in xrdp.ini"
        fi
    fi
    check_link "$HOME/.xsession" "$D/.xsession"
    # eww is the bar: no i3bar include (bootstrap links it only without eww).
    if command -v eww >/dev/null; then
        if [[ -e "$HOME/.config/i3-bar.d/i3bar.conf" || -L "$HOME/.config/i3-bar.d/i3bar.conf" ]]; then
            fail "i3bar still included although eww is installed"
        else
            ok "no i3bar (eww is the bar)"
        fi
    fi
    # The client prints the crate name: "xidlehook 0.10.0". Running it also
    # checks that it is installed.
    check_version xidlehook-client "$XIDLEHOOK_VERSION" xidlehook-client --version
    # rrandr has no --version: the stamp holds the pinned commit, and every
    # library it links must resolve. Not on EL9 (pango 1.48 < 1.50).
    if [[ "$os_id" != rocky ]]; then
        if [[ -x /usr/local/bin/rrandr && "$(cat /usr/local/share/bootstrap/rrandr 2>/dev/null)" == "$RRANDR_REF" ]]; then
            ok "rrandr $RRANDR_REF"
        else
            fail "rrandr: want /usr/local/bin/rrandr at $RRANDR_REF"
        fi
        rrandr_libs="$(ldd /usr/local/bin/rrandr 2>&1 || true)"
        if [[ "$rrandr_libs" == *"not found"* ]]; then
            fail "rrandr libraries missing: $(grep 'not found' <<< "$rrandr_libs" | tr '\n' ' ')"
        else
            ok "rrandr libraries resolve"
        fi
    fi
    for bin in i3 i3status dmenu xsetroot xset setxkbmap xmodmap amixer pavucontrol brightnessctl xinput rfkill smbclient mount.cifs btop remmina startx xclip i3lock jq maim playerctl notify-send; do
        if command -v "$bin" >/dev/null; then ok "xorg bin $bin"; else fail "xorg bin missing: $bin"; fi
    done
    # Desktop apps. Debian has only Firefox ESR, Ubuntu 22.04 only the snap
    # (not installed), EL9 no feh.
    desktop_apps="vlc okular"
    case "$os_id" in
        debian) desktop_apps+=" feh firefox-esr" ;;
        ubuntu) desktop_apps+=" feh" ;;
        fedora) desktop_apps+=" feh firefox" ;;
        *)      desktop_apps+=" firefox" ;;
    esac
    for bin in $desktop_apps; do
        if command -v "$bin" >/dev/null; then ok "desktop app $bin"; else fail "desktop app missing: $bin"; fi
    done
    # Not packaged for EL9.
    if grep -qE '^ID=(debian|ubuntu|fedora)$' /etc/os-release; then
        # ffmpeg (screen recording, ~/bin/screenshot --video): not in EPEL 9.
        for bin in xss-lock picom dunst ffmpeg slop pactl; do
            if command -v "$bin" >/dev/null; then ok "xorg bin $bin"; else fail "xorg bin missing: $bin"; fi
        done
        # The tray needs no primary output; arandr and autorandr use xrandr.
        if command -v xrandr >/dev/null; then ok "xorg bin xrandr"; else fail "xorg bin missing: xrandr"; fi
        # Monitor layout: arandr to arrange, autorandr to store and reapply.
        for bin in arandr autorandr; do
            if command -v "$bin" >/dev/null; then ok "xorg bin $bin"; else fail "xorg bin missing: $bin"; fi
        done
        # Imports GTK 3; Fedora's arandr package does not depend on it.
        if arandr --help 2>/dev/null | grep -q '^Usage: arandr'; then
            ok "arandr starts"
        else
            fail "arandr: $(arandr --help 2>&1 | tail -n 1)"
        fi
        ar_enabled="$(systemctl is-enabled autorandr.service 2>&1 || true)"
        if ! command -v systemctl >/dev/null; then
            ok "autorandr.service: no systemctl in this image"
        elif [[ "$ar_enabled" == "enabled" ]]; then
            ok "autorandr.service enabled (runs after resume)"
        else
            fail "autorandr.service: $ar_enabled"
        fi
    fi
    # CopyQ keeps password-manager copies out of its history only since 8.0.0;
    # bootstrap skips older Debian/Ubuntu packages. CopyQ 8 (EL9) needs a
    # Qt platform even for --version.
    copyq_version="$(QT_QPA_PLATFORM=offscreen copyq --version 2>/dev/null | sed -n 's/^CopyQ Clipboard Manager v\{0,1\}\([0-9.]*\).*/\1/p' | head -n 1 || true)"
    case "$os_id" in
        fedora|rocky|almalinux|centos|rhel)
            if [[ -n "$copyq_version" ]]; then ok "copyq $copyq_version"; else fail "copyq missing"; fi ;;
        *)
            if [[ -z "$copyq_version" ]]; then ok "copyq skipped (distro package too old)"; else ok "copyq $copyq_version"; fi ;;
    esac
    if [[ -n "$copyq_version" ]] && [[ "$(printf '%s\n8.0.0\n' "$copyq_version" | sort -V | head -n 1)" != "8.0.0" ]]; then
        fail "copyq $copyq_version is older than 8.0.0"
    fi
    if grep -qE '^\s*tray_output' "$HOME/.config/i3/config"; then
        fail "i3 bar sets tray_output; the tray vanishes without a primary output"
    else
        ok "i3 bar shows the tray on the first active output"
    fi
    # i3 validates its config without a display.
    if i3 -C -c "$HOME/.config/i3/config" >/tmp/i3.log 2>&1; then
        ok "i3 config valid"
    else
        fail "i3 config: $(head -n 2 /tmp/i3.log)"
    fi
fi
if [[ $wayland_expected -eq 1 ]]; then
    check_wayland
fi
# RHEL 10: the apps in RHEL's GNOME; nothing of the window manager setups.
if [[ $apps_expected -eq 1 ]]; then
    for bin in alacritty firefox vlc okular remmina syncthing btop pavucontrol virt-manager; do
        if [[ "$bin" == virt-manager ]] && ! has_category devtools; then continue; fi
        if command -v "$bin" >/dev/null; then ok "desktop apps: $bin"; else fail "desktop apps: $bin missing"; fi
    done
    check_link "$HOME/.config/alacritty/alacritty.toml" "$D/.config/alacritty/alacritty.toml"
    if [[ "$(systemctl --user is-enabled syncthing.service 2>/dev/null || true)" == enabled ]]; then
        ok "desktop apps: syncthing enabled"
    else
        fail "desktop apps: syncthing not enabled"
    fi
    # GNOME keyboard: Bone 2 from ~/.config/xkb and the left Alt/Ctrl swap.
    check_link "$HOME/.config/xkb" "$D/xkb"
    gnome_sources="$(dbus-run-session -- gsettings get org.gnome.desktop.input-sources sources 2>/dev/null || true)"
    if [[ "$gnome_sources" == *"('xkb', 'bone2')"* ]]; then
        ok "desktop apps: bone2 in GNOME's input sources"
    else
        fail "desktop apps: GNOME input sources: $gnome_sources"
    fi
    gnome_options="$(dbus-run-session -- gsettings get org.gnome.desktop.input-sources xkb-options 2>/dev/null || true)"
    if [[ "$gnome_options" == *"'ctrl:swap_lalt_lctl'"* ]]; then
        ok "desktop apps: Alt/Ctrl swap in GNOME's xkb options"
    else
        fail "desktop apps: GNOME xkb options: $gnome_options"
    fi
    check_absent "an X11 desktop" "$HOME/.xinitrc"
    check_absent "an X11 desktop" "$HOME/.xprofile"
    check_absent "a window manager setup" /usr/local/bin/eww
    check_absent "a window manager setup" "$HOME/.config/i3"
fi

check_pin "$HOME/.oh-my-zsh" "$OHMYZSH_REF"
check_pin "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions" "$ZSH_AUTOSUGGESTIONS_REF"
check_pin "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting" "$ZSH_SYNTAX_HIGHLIGHTING_REF"
check_pin "$HOME/.oh-my-zsh/custom/plugins/fast-syntax-highlighting" "$FAST_SYNTAX_HIGHLIGHTING_REF"
check_pin "$HOME/.tmux/plugins/tpm" "$TPM_REF"

# tpm installed the plugins, and a new tmux server loads them.
for plugin in tmux-scroll-copy-mode tmux-fastcopy; do
    if [[ -d "$HOME/.tmux/plugins/$plugin/.git" ]]; then
        ok "tmux plugin $plugin"
    else
        fail "tmux plugin $plugin missing"
    fi
done
tmux_sock_dir="$(mktemp -d)"
vtmux() { env -u TMUX TMUX_TMPDIR="$tmux_sock_dir" tmux "$@"; }
vtmux new-session -d -s verify || true
prefix_f="$(vtmux list-keys -T prefix f 2>&1 || true)"

# prefix g: tmux-flash; "alpi" has one match, Enter jumps to it. Its popup
# needs a client: a second tmux server runs one in its pane and gets the keys
# (no script(1) on Fedora, TERM=dumb in containers).
vtmux new-session -d -s jump -x 80 -y 24 "printf 'alpha beta alpine zulu\n'; sleep 60" || true
client_sock_dir="$(mktemp -d)"
ctmux() { env -u TMUX TMUX_TMPDIR="$client_sock_dir" tmux -f /dev/null "$@"; }
ctmux new-session -d -x 80 -y 24 "env -u TMUX TERM=screen TMUX_TMPDIR=$tmux_sock_dir tmux attach -t jump" || true
sleep 2
ctmux send-keys C-e g || true
sleep 1
ctmux send-keys -l alpi || true
sleep 1
ctmux send-keys Enter || true
sleep 2
jump="$(vtmux display-message -p -t jump '#{pane_mode} #{copy_cursor_x} #{copy_cursor_y}' 2>&1 || true)"
prefix_g="$(vtmux list-keys -T prefix g 2>&1 || true)"

# prefix G: tmux-flash over all panes of the window. "om" is in the right
# pane only; its label, on the e after it, jumps there.
vtmux new-session -d -s multi -x 80 -y 24 "printf 'alpha beta alpine zulu\n'; sleep 60" || true
right="$(vtmux split-window -d -h -t multi -P -F '#{pane_id}' "printf 'gamma omega alps\n'; sleep 60" 2>&1 || true)"
client="$(vtmux list-clients -F '#{client_name}' 2>&1 | sed -n 1p || true)"
vtmux switch-client -c "$client" -t multi || true
sleep 1
ctmux send-keys C-e G || true
sleep 1
ctmux send-keys -l om || true
sleep 1
label="$(ctmux capture-pane -p 2>&1 | grep -o 'gamma om.' | sed -n 1p || true)"
label="${label: -1}"
if [[ -n "$label" ]]; then
    ctmux send-keys -l "$label" || true
fi
sleep 2
multi="$(vtmux display-message -p -t multi '#{pane_id} #{pane_mode} #{copy_cursor_x} #{copy_cursor_y}' 2>&1 || true)"
ctmux kill-server >/dev/null 2>&1 || true
rm -rf "$client_sock_dir"

vtmux kill-server >/dev/null 2>&1 || true
rm -rf "$tmux_sock_dir"
if [[ "$prefix_f" == *"run-shell -b tmux-fastcopy"* ]]; then
    ok "tmux prefix f runs tmux-fastcopy"
else
    fail "tmux prefix f: $prefix_f"
fi
if [[ "$jump" == "copy-mode 11 0" ]]; then
    ok "tmux prefix g jumps (tmux-flash)"
else
    fail "tmux prefix g: want 'copy-mode 11 0', got '$jump'"
fi
if [[ "$prefix_g" == *"--multi-pane off"* ]]; then
    ok "tmux prefix g searches one pane"
else
    fail "tmux prefix g: no '--multi-pane off' in: $prefix_g"
fi
if [[ "$multi" == "$right copy-mode 6 0" ]]; then
    ok "tmux prefix G jumps into another pane (tmux-flash)"
else
    fail "tmux prefix G: want '$right copy-mode 6 0', got '$multi'"
fi

if grep -q '##NEW' "$HOME/.zshrc"; then
    fail ".zshrc still has placeholders"
else
    ok ".zshrc placeholders replaced"
fi
if grep -q "^export HOME=$HOME\$" "$HOME/.zshrc"; then
    ok ".zshrc HOME"
else
    fail ".zshrc HOME not set to $HOME"
fi

if [[ "$(getent passwd "$USER" | cut -d: -f7)" == "/usr/local/bin/zsh" ]]; then
    ok "login shell"
else
    fail "login shell is $(getent passwd "$USER" | cut -d: -f7)"
fi

if /usr/local/bin/zsh -i -c 'exit 0' >/tmp/zsh.log 2>&1; then
    ok "zsh -i starts"
else
    fail "zsh -i: $(head -n 3 /tmp/zsh.log)"
fi
# .zshrc loads the oh-my-zsh direnv plugin only when direnv (devtools) exists.
if grep -q 'direnv not found' /tmp/zsh.log; then
    fail "zsh -i warns: $(grep 'direnv not found' /tmp/zsh.log | head -n 1)"
else
    ok "zsh -i: no direnv warning"
fi

if nvim --headless -c 'lua if vim.fn.filereadable(vim.g.python3_host_prog) == 0 then os.exit(1) end' +qa >/tmp/nvim.log 2>&1; then
    ok "nvim python3_host_prog"
else
    fail "nvim python3_host_prog: $(head -n 3 /tmp/nvim.log)"
fi

if [[ -d "$HOME/.local/share/nvim/lazy/lazy.nvim" ]]; then
    ok "lazy.nvim installed"
else
    fail "lazy.nvim missing"
fi

# lazy.nvim may leave the checkout detached; compare against the lockfile pin.
ts_want="$(sed -nE 's/.*"nvim-treesitter": \{ "branch": "main", "commit": "([0-9a-f]+)".*/\1/p' "$SRC/lazy-lock.json")"
ts_have="$(git -C "$HOME/.local/share/nvim/lazy/nvim-treesitter" rev-parse HEAD 2>/dev/null || true)"
if [[ -n "$ts_want" && "$ts_have" == "$ts_want" ]]; then
    ok "nvim-treesitter at main pin $ts_want"
else
    fail "nvim-treesitter: want main@$ts_want got $ts_have"
fi

# lazy.nvim before v11.17.5 misreads "lua==5.1" in rockspecs (rustaceanvim)
# as a rock and then needs luarocks, which Fedora does not ship.
lazy_want="$(sed -nE 's/.*"lazy.nvim": \{ "branch": "[^"]+", "commit": "([0-9a-f]+)".*/\1/p' "$SRC/lazy-lock.json")"
lazy_have="$(git -C "$HOME/.local/share/nvim/lazy/lazy.nvim" rev-parse HEAD 2>/dev/null || true)"
if [[ -n "$lazy_want" && "$lazy_have" == "$lazy_want" ]]; then
    ok "lazy.nvim at pin $lazy_want"
else
    fail "lazy.nvim: want $lazy_want got $lazy_have"
fi
# shellcheck disable=SC2016
rocks_out="$(nvim --headless -c 'lua
  local names = {}
  for name, plugin in pairs(require("lazy.core.config").plugins) do
    if plugin.build == "rockspec" then names[#names + 1] = name end
  end
  table.sort(names)
  io.stdout:write("rockspec=" .. table.concat(names, ",") .. "\n")' +qa 2>&1 | grep -ao 'rockspec=.*' || true)"
if [[ "$rocks_out" == "rockspec=" ]]; then
    ok "no plugin needs luarocks"
else
    fail "plugins built with luarocks: ${rocks_out:-no output}"
fi

parser_dir="$HOME/.local/share/nvim/site/parser"
missing_parsers=""
for lang in c cpp cmake rust json json5 javascript typescript tsx vim lua go haskell bash markdown markdown_inline python html regex yaml zig; do
    [[ -f "$parser_dir/$lang.so" ]] || missing_parsers="$missing_parsers $lang"
done
if [[ -z "$missing_parsers" ]]; then
    ok "treesitter parsers built"
else
    fail "treesitter parsers missing:$missing_parsers"
fi

# The hover window renders markdown with injections; this is what broke on master.
# shellcheck disable=SC2016
if nvim --headless -c 'set ft=markdown' -c 'call setline(1, ["```rust", "fn main() {}", "```"])' \
    -c 'lua vim.treesitter.get_parser(0):parse(true)' +qa! >/tmp/ts.log 2>&1; then
    ok "markdown injection parse"
else
    fail "markdown injection parse: $(head -n 2 /tmp/ts.log)"
fi

# checkhealth probes providers asynchronously; retry if the report came back empty.
python_section=""
for _ in 1 2 3; do
    rm -f /tmp/health.txt
    nvim --headless -c 'checkhealth vim.provider' -c 'w! /tmp/health.txt' +qa >/dev/null 2>&1 || true
    python_section="$(awk '/Python 3 provider/{p=1} /Ruby provider/{p=0} p' /tmp/health.txt 2>/dev/null)"
    [[ -n "$python_section" ]] && break
    sleep 2
done
if [[ "$python_section" == *"OK"* && "$python_section" != *"ERROR"* ]]; then
    ok "nvim :checkhealth python3 provider"
else
    fail "nvim python3 provider: $(printf '%s' "$python_section" | grep -E 'ERROR|WARNING' | head -n 2)"
fi

exit "$FAILED"
