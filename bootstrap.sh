#!/usr/bin/env bash
#
# bootstrap.sh - install Arvid's environment on a fresh machine.
#
# Supported: Debian 12+, Ubuntu 22.04+, Fedora 41+, RHEL 9+ and clones
#            (Rocky, Alma, CentOS Stream), Amazon Linux 2, Amazon Linux 2023
#            (x86_64 and aarch64), macOS on Apple Silicon.
#
# Usage:
#   curl -fsSLo bootstrap.sh https://raw.githubusercontent.com/Leandros/dotfiles/refs/heads/master/bootstrap.sh
#   bash bootstrap.sh
#
# Do not pipe into bash: prompts (sudo password, dpkg) would read the script.
#
# Re-running is safe: tools whose stamp matches the pinned version are skipped,
# others are updated. Tools go to /usr/local (all users), configs to $HOME.
#
# Env:
#   BOOTSTRAP_SKIP="tmux nnn"        skip steps by name (see run_all)
#   BOOTSTRAP_DOTFILES_REPO=<url>    dotfiles source (default: GitHub)
#   BOOTSTRAP_DOTFILES_REF=<branch>  dotfiles branch (default: master)
#   BOOTSTRAP_NONINTERACTIVE=1       allow a non-tty stdin (CI, tests)
#   BOOTSTRAP_CATEGORIES="devtools desktop desktop-wayland business"|all|""
#                                    optional categories besides basic; prompted
#                                    when unset on a terminal, basic only otherwise.
#                                    desktop: Xorg/i3 (Debian, Ubuntu, Fedora,
#                                    RHEL 9; RHEL 10: the apps, in GNOME);
#                                    desktop-wayland: sway (Fedora 43+);
#                                    business: Zoom, Tailscale (the desktop's distros)
#   BOOTSTRAP_XORG=1                 add desktop, an Xorg/i3 desktop (Debian, Ubuntu,
#                                    Fedora, RHEL 9); the prompt still asks for the rest
#   BOOTSTRAP_DPI_SCALE=1|1.5|1.75|2 display scale for the desktops; prompted when unset
#
set -euo pipefail

# =============================================================================
# Settings
# =============================================================================
# Desktops (Xorg and sway): minutes without input before the screen locks and
# before the machine suspends. Re-run bootstrap.sh and log in again to apply a
# change.
readonly IDLE_LOCK_MINUTES=5
readonly IDLE_SUSPEND_MINUTES=10

# =============================================================================
# Versions
# =============================================================================
# https://github.com/neovim/neovim/releases
readonly NVIM_VERSION="0.12.6"
# https://github.com/tmux/tmux/releases
readonly TMUX_VERSION_LINUX="3.8a"
readonly TMUX_VERSION_MACOS="3.8a"
# https://github.com/abhinav/tmux-fastcopy/releases
readonly TMUX_FASTCOPY_VERSION="0.15.0"
# https://github.com/Leandros/tmux-flash/releases
readonly TMUX_FLASH_VERSION="0.2.0"
# https://www.zsh.org/pub/ (older releases: pub/old/)
readonly ZSH_VERSION_PIN="5.9.2"
# https://github.com/junegunn/fzf/releases
readonly FZF_VERSION="0.74.5"
# https://github.com/ajeetdsouza/zoxide/releases
readonly ZOXIDE_VERSION="0.10.0"
# https://github.com/sxyazi/yazi/releases
readonly YAZI_VERSION="26.9.1"
# https://github.com/jesseduffield/lazygit/releases
readonly LAZYGIT_VERSION="0.66.1"
# https://github.com/cli/cli/releases (devtools)
readonly GH_VERSION="2.106.1"
# https://github.com/Wilfred/difftastic/releases (devtools)
readonly DIFFTASTIC_VERSION="0.72.0"
# https://github.com/dandavison/delta/releases (devtools)
readonly DELTA_VERSION="0.25.0"
# https://github.com/astral-sh/uv/releases
readonly UV_VERSION="0.13.1"
# https://github.com/sharkdp/fd/releases
readonly FD_VERSION="10.5.0"
# https://github.com/Byron/dua-cli/releases (v3 is days old; stay on 2.x)
readonly DUA_VERSION="2.46.0"
# https://github.com/BurntSushi/ripgrep/releases
readonly RIPGREP_VERSION="15.2.0"
# https://github.com/sharkdp/bat/releases
readonly BAT_VERSION="0.26.1"
# https://github.com/vadimcn/codelldb/releases
readonly CODELLDB_VERSION="1.12.3"
# https://github.com/jdx/mise/releases
readonly MISE_VERSION="2026.10.10"
# https://github.com/direnv/direnv/releases
readonly DIRENV_VERSION="2.38.2"
# https://github.com/casey/just/releases
readonly JUST_VERSION="1.59.0"
# https://github.com/typst/typst/releases
readonly TYPST_VERSION="0.15.1"
# https://github.com/JohnnyMorganz/StyLua/releases
readonly STYLUA_VERSION="2.6.0"
# https://github.com/uncrustify/uncrustify/tags (devtools; built from source)
readonly UNCRUSTIFY_VERSION="0.84.0"
# https://pypi.org/project/cppman/ (devtools; a uv tool)
readonly CPPMAN_VERSION="0.6.3"
# https://github.com/aws/aws-cli/tags (v2; devtools)
readonly AWS_CLI_VERSION="2.43.3"
# https://github.com/opentofu/opentofu/releases (devtools)
readonly OPENTOFU_VERSION="1.13.11"
# https://github.com/jarun/nnn/releases (nnn/nnn-keybindings.patch must apply)
readonly NNN_VERSION="5.3"
# https://nodejs.org/dist/index.json (v20.x)
# AL2 x86_64: https://unofficial-builds.nodejs.org/download/release/
readonly NODE_VERSION="20.20.2"
# Newest official node with glibc 2.17 support. AL2 aarch64 has no node 20.
readonly NODE_VERSION_AL2_AARCH64="16.20.2"
# https://www.npmjs.com/package/neovim
readonly NODE_NEOVIM_VERSION="5.5.0"
# https://github.com/astral-sh/python-build-standalone/releases (via uv)
readonly PYTHON_VERSION="3.12"
# https://pypi.org/project/pynvim/
readonly PYNVIM_VERSION="0.6.0"
# https://github.com/libevent/libevent/releases
readonly LIBEVENT_VERSION="2.1.12-stable"
# Desktops only. Rolling nightly, so no version is pinned; the installed
# build is tracked by the package version.
# Debian/Ubuntu: https://github.com/wezterm/wezterm/releases/tag/nightly
readonly WEZTERM_RELEASE="nightly"
# Fedora/RHEL: https://copr.fedorainfracloud.org/coprs/wezfurlong/wezterm-nightly/
readonly WEZTERM_COPR="wezfurlong/wezterm-nightly"
# Desktops on Fedora only (no EL build). Tracks upstream releases.
# https://copr.fedorainfracloud.org/coprs/scottames/ghostty/
readonly GHOSTTY_COPR="scottames/ghostty"
# https://crates.io/crates/alacritty (desktops; cargo, as Debian 12 has
# 0.11, before the TOML config, and Ubuntu 22.04 none; needs Rust 1.85;
# patches/alacritty-touchpad-scroll.patch must apply)
readonly ALACRITTY_VERSION="0.17.0"
# Fedora only (desktops): https://copr.fedorainfracloud.org/coprs/lizardbyte/stable/
readonly SUNSHINE_COPR="lizardbyte/stable"
# business category, x86_64 only (the aarch64 packages are not public).
# https://support.zoom.com/hc/en/article?id=zm_kb&sysparm_article=KB0061222
# (newest: the redirect of https://zoom.us/client/latest/zoom_x86_64.rpm)
readonly ZOOM_VERSION="7.2.5.6661"
# business category; Tailscale's own repositories (rolling, the newest
# release): https://pkgs.tailscale.com/stable/
readonly TAILSCALE_PKGS_URL="https://pkgs.tailscale.com/stable"
# https://github.com/xremap/xremap/releases (Xorg desktop only)
readonly XREMAP_VERSION="0.15.15"
# https://crates.io/crates/nmrs-gui (desktops only; needs Rust 1.95+)
readonly NMRS_GUI_VERSION="2.1.0"
# https://crates.io/crates/wmfocus (Xorg desktop only)
readonly WMFOCUS_VERSION="1.5.0"
# https://github.com/elkowar/eww (desktops only). A commit: release
# 0.6.0 pins Rust 1.76, and its old dependencies do not build with stable.
readonly EWW_REF="48f5aa8b379adf29da0b0bb9ca04164f65d8bdaa"
# https://github.com/sebastian-de/easyeffects-thinkpad-unsuck (desktops,
# ThinkPads only): EasyEffects speaker preset, made for the P14s Gen 2 AMD.
readonly EASYEFFECTS_THINKPAD_REF="a14f11afcba9f1d1d2a75de3155e7de3293dae90"
# https://crates.io/crates/xidlehook (Xorg desktop only; last release 2021)
readonly XIDLEHOOK_VERSION="0.10.0"
# https://github.com/brofi/rrandr (Xorg desktop only; no releases or crate,
# so a commit)
readonly RRANDR_REF="d1677ca9b538d489b75a8760a1848d780733083a"
# https://crates.io/crates/sway-easyfocus (sway desktop only;
# patches/sway-easyfocus-labels.patch must apply)
readonly SWAY_EASYFOCUS_VERSION="1.0.1"
# https://github.com/Supreeeme/xwayland-satellite/releases (sway desktop
# only; patches/xwayland-satellite-clipboard-timestamp.patch must apply)
readonly XWAYLAND_SATELLITE_VERSION="0.8.3"
# https://github.com/Leandros/sway/tree/v1.12 (sway desktop only): sway
# 1.12 with pull request swaywm/sway#8592 (accel_profile custom). Built
# against Fedora's wlroots; drop it once a sway release has the profile.
readonly SWAY_REF="53c055d7fe37e8464049d64e36d4582812a75501"
# What its meson build needs on Fedora (man pages: scdoc; file capability:
# setcap from libcap).
readonly SWAY_BUILD_DEPS="meson gcc scdoc libcap wlroots-devel wayland-devel wayland-protocols-devel libxkbcommon-devel cairo-devel pango-devel gdk-pixbuf2-devel json-c-devel pcre2-devel libinput-devel libevdev-devel systemd-devel pixman-devel libdrm-devel libxcb-devel xcb-util-wm-devel"
# https://github.com/ErikReider/SwayAudioIdleInhibit/releases (sway desktop only)
readonly SWAY_AUDIO_IDLE_INHIBIT_VERSION="0.2.0"
# https://github.com/sertacartun/swaytiles (sway desktop only; no releases:
# a commit, bump with git ls-remote)
readonly SWAYTILES_REF="160c2aa436933301bead3089d469ba669391f4c5"
# https://github.com/sentriz/cliphist/releases (sway desktop only; Fedora 43
# does not package it)
readonly CLIPHIST_VERSION="0.7.0"
# Not pinned: every run installs or updates the latest stable and makes it
# the default, so the rustup proxies (rust-analyzer) find its components.
readonly RUST_TOOLCHAIN="stable"
# https://github.com/tree-sitter/tree-sitter/releases
# Release binaries need glibc 2.39; built with cargo instead.
readonly TREE_SITTER_VERSION="0.27.1"
# https://github.com/eza-community/eza/releases
# No macOS or aarch64 musl release binaries; built with cargo instead.
readonly EZA_VERSION="0.23.5"
# https://crates.io/crates/lspmux
readonly LSPMUX_VERSION="0.3.0"

# Git commits. Bump with: git ls-remote <url> HEAD
# https://github.com/ohmyzsh/ohmyzsh
readonly OHMYZSH_REF="964ddf789b022b6958b27d02d7fa54f552de21e9"
# https://github.com/zsh-users/zsh-autosuggestions
readonly ZSH_AUTOSUGGESTIONS_REF="85919cd1ffa7d2d5412f6d3fe437ebdbeeec4fc5"
# https://github.com/zsh-users/zsh-syntax-highlighting
readonly ZSH_SYNTAX_HIGHLIGHTING_REF="e6683f20e5c38d3e5447f45845d04ddda75d0f23"
# https://github.com/zdharma-continuum/fast-syntax-highlighting
readonly FAST_SYNTAX_HIGHLIGHTING_REF="4672ad5dd9ad68a7effc1476d65afb7c584ce2b3"
# https://github.com/tmux-plugins/tpm
readonly TPM_REF="e261deb1b47614eed3400089ce7197dc68acc4eb"

# Overridable so test/bootstrap can install from a local snapshot.
readonly DOTFILES_REPO="${BOOTSTRAP_DOTFILES_REPO:-https://github.com/Leandros/dotfiles.git}"
readonly DOTFILES_REF="${BOOTSTRAP_DOTFILES_REF:-master}"

# =============================================================================
# Constants
# =============================================================================
readonly PREFIX="/usr/local"
readonly STAMP_DIR="$PREFIX/share/bootstrap"
readonly DOTFILES_DIR="$HOME/.dotfiles"
BACKUP_DIR="$HOME/.dotbackup/$(date +%Y%m%d-%H%M%S)"
readonly BACKUP_DIR
readonly NVIM_VENV="$HOME/.local/share/nvim/python3-venv"
readonly GITHUB="https://github.com"
readonly USER_NAME="${USER:-$(id -un)}"

WORK_DIR=""
SUDO=""
OS=""        # linux | macos
DISTRO=""    # debian | ubuntu | fedora | rhel | amzn2 | amzn2023 | macos
DISTRO_MAJOR=""  # major version number (linux only)
DISTRO_CODENAME=""  # e.g. bookworm, jammy (Debian, Ubuntu)
ARCH=""      # x86_64 | aarch64
GLIBC=""     # e.g. 2.26 (linux only)
GO_ARCH=""   # amd64 | arm64
RUST_TARGET_LINUX_MUSL=""
RUST_TARGET_DARWIN=""
DPI_SCALE=""      # chosen display scale (xorg and wayland steps only)
CATEGORIES=""     # chosen optional categories, space-separated

# =============================================================================
# Helpers
# =============================================================================
log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# brew install without Homebrew's periodic `brew cleanup`, which runs inside
# it (every 30 days, and again on each run until one succeeds) and fails the
# install on a file it cannot remove (2026-12: root-owned files in
# ~/Library/Caches/Homebrew/bootsnap from a `sudo brew` in 2025).
brew_install() {
    HOMEBREW_NO_INSTALL_CLEANUP=1 brew install -q "$@"
}

cleanup() {
    [[ -n "$WORK_DIR" && -d "$WORK_DIR" ]] || return 0
    # Root-owned files appear after "make install" runs in the build tree.
    rm -rf "$WORK_DIR" 2>/dev/null || $SUDO rm -rf "$WORK_DIR"
}
trap cleanup EXIT

nproc_safe() {
    if have nproc; then
        nproc
    else
        sysctl -n hw.ncpu
    fi
}

fetch() {
    local url="$1" out="$2"
    # Retries ride out short GitHub 5xx outages (a debian12 test run failed
    # on 502/503 with 3 retries 2 s apart).
    curl -fsSL --retry 5 --retry-delay 5 -o "$out" "$url" || die "download failed: $url"
}

# Download and unpack an archive into a fresh directory, print the directory.
# Callers run it in $(...), where bash does not apply set -e: every step
# fails explicitly, or tar and the build would run on a missing download.
fetch_unpack() {
    local url="$1" dir
    dir="$(mktemp -d "$WORK_DIR/unpack.XXXXXX")" || die "mktemp failed"
    case "$url" in
        *.zip)
            fetch "$url" "$dir/archive.zip"
            unzip -q "$dir/archive.zip" -d "$dir" || die "unpack failed: $url"
            rm -f "$dir/archive.zip"
            ;;
        *.tar.xz|*.txz)
            fetch "$url" "$dir/archive.tar.xz"
            tar -xJf "$dir/archive.tar.xz" -C "$dir" || die "unpack failed: $url"
            rm -f "$dir/archive.tar.xz"
            ;;
        *)
            fetch "$url" "$dir/archive.tar.gz"
            tar -xzf "$dir/archive.tar.gz" -C "$dir" || die "unpack failed: $url"
            rm -f "$dir/archive.tar.gz"
            ;;
    esac
    echo "$dir"
}

# Find the single top-level directory of an unpacked archive.
unpacked_root() {
    local dir="$1"
    find "$dir" -mindepth 1 -maxdepth 1 -type d | head -n 1
}

# Run a noisy build command; show output only on failure.
quiet() {
    local log="$WORK_DIR/build.log"
    if ! "$@" >"$log" 2>&1; then
        tail -n 40 "$log" >&2
        die "command failed: $*"
    fi
}

install_bin() {
    local src="$1" name="$2"
    $SUDO install -m 0755 "$src" "$PREFIX/bin/$name"
}

# Locate an executable by name inside an unpacked tree and install it.
install_bin_from() {
    local dir="$1" name="$2" src
    src="$(find "$dir" -type f -name "$name" | head -n 1)"
    [[ -n "$src" ]] || die "$name not found in archive"
    install_bin "$src" "$name"
}

# Man pages and zsh completions of the tools in /usr/local: man finds
# $PREFIX/share/man next to $PREFIX/bin, .zshrc puts the completion
# directory on fpath.
readonly MAN_DIR="$PREFIX/share/man"
readonly ZSH_COMPLETION_DIR="$PREFIX/share/zsh-completions"

# Print the one file named $2 in the unpacked tree $1. Callers assign the
# result: set -e applies to an assignment, not to an argument.
archive_file() {
    local f
    f="$(find "$1" -type f -name "$2" | head -n 1)"
    [[ -n "$f" ]] || die "$2 not found in archive"
    echo "$f"
}

# Install man pages into the section their name ends with (eza_colors.5).
# No `install -D`: macOS's install has no -D.
install_man() {
    local page base dir
    for page in "$@"; do
        base="$(basename "$page")"
        dir="$MAN_DIR/man${base##*.}"
        $SUDO install -d "$dir"
        $SUDO install -m 0644 "$page" "$dir/$base"
    done
}

# Install every man page named $2 (a pattern) in the unpacked tree $1.
install_man_from() {
    local page
    while IFS= read -r page; do
        install_man "$page"
    done < <(find "$1" -type f -name "$2")
}

# Install file $2 as the zsh completion of command $1.
install_zsh_compl() {
    local dst="$ZSH_COMPLETION_DIR/_$1"
    cmp -s "$2" "$dst" 2>/dev/null && return
    $SUDO install -d "$ZSH_COMPLETION_DIR"
    $SUDO install -m 0644 "$2" "$dst"
}

# Install the output of command $2... as the zsh completion of command $1.
# Generated on every run, so it follows the installed version.
gen_zsh_compl() {
    local name="$1" out="$WORK_DIR/_$1"
    shift
    "$@" > "$out" || die "zsh completion of $name: $* failed"
    install_zsh_compl "$name" "$out"
}

have_zsh_compl() {
    [[ -f "$ZSH_COMPLETION_DIR/_$1" ]]
}

stamp_path() { echo "$STAMP_DIR/$1"; }

is_current() {
    local name="$1" version="$2" bin="$3" stamp
    stamp="$(stamp_path "$name")"
    [[ -x "$bin" ]] || return 1
    [[ -f "$stamp" ]] || return 1
    [[ "$(cat "$stamp")" == "$version" ]]
}

mark_current() {
    local name="$1" version="$2"
    $SUDO mkdir -p "$STAMP_DIR"
    echo "$version" | $SUDO tee "$(stamp_path "$name")" >/dev/null
}

# Symlink src to dst. Existing non-symlink targets go to BACKUP_DIR.
link() {
    local src="$1" dst="$2"
    [[ -e "$src" ]] || die "link source missing: $src"
    mkdir -p "$(dirname "$dst")"

    if [[ -L "$dst" ]]; then
        ln -sfn "$src" "$dst"
        return
    fi

    if [[ -e "$dst" ]]; then
        mkdir -p "$BACKUP_DIR"
        mv "$dst" "$BACKUP_DIR/$(basename "$dst")"
        log "backed up $dst"
    fi

    ln -s "$src" "$dst"
}

# Group membership applies at the next login.
add_user_to_group() {
    local group="$1"
    id -nG "$USER_NAME" | tr ' ' '\n' | grep -qx "$group" && return
    $SUDO usermod -aG "$group" "$USER_NAME"
    log "added $USER_NAME to group $group; log in again for it to apply"
}

# Check out a repository at a fixed commit. Fetches only that commit.
git_pin() {
    local url="$1" dir="$2" ref="$3"

    if [[ ! -d "$dir/.git" ]]; then
        mkdir -p "$dir"
        git -C "$dir" init -q
    fi
    if ! git -C "$dir" remote get-url origin >/dev/null 2>&1; then
        git -C "$dir" remote add origin "$url"
    fi

    if [[ "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" == "$ref" ]]; then
        return
    fi

    git -C "$dir" fetch -q --depth 1 origin "$ref"
    git -C "$dir" checkout -q --detach FETCH_HEAD
}

run_root_env() {
    # -H: keep root from writing caches into the caller's HOME.
    # sudo resets PATH; pass it explicitly.
    local sudo_h=()
    [[ -n "$SUDO" ]] && sudo_h=("$SUDO" -H)
    "${sudo_h[@]+"${sudo_h[@]}"}" env PATH="$PREFIX/bin:$PATH" "$@"
}

skip_step() {
    local name="$1"
    [[ " ${BOOTSTRAP_SKIP:-} " == *" $name "* ]]
}

step() {
    local name="$1"
    shift
    if skip_step "$name"; then
        log "skip $name"
        return
    fi
    log "$name"
    "$@"
}

# A step of an optional category runs only when the category is selected.
category_step() {
    local category="$1"
    shift
    category_selected "$category" || return 0
    step "$@"
}

version_ge() {
    # Returns 0 when $1 >= $2 (dotted numeric versions).
    [[ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n 1)" == "$2" ]]
}

# =============================================================================
# Detection
# =============================================================================
detect_platform() {
    case "$(uname -s)" in
        Linux)  OS="linux" ;;
        Darwin) OS="macos" ;;
        *)      die "unsupported OS: $(uname -s)" ;;
    esac

    case "$(uname -m)" in
        x86_64|amd64)  ARCH="x86_64"; GO_ARCH="amd64" ;;
        aarch64|arm64) ARCH="aarch64"; GO_ARCH="arm64" ;;
        *)             die "unsupported arch: $(uname -m)" ;;
    esac

    RUST_TARGET_LINUX_MUSL="$ARCH-unknown-linux-musl"
    RUST_TARGET_DARWIN="$ARCH-apple-darwin"

    if [[ "$OS" == "macos" ]]; then
        DISTRO="macos"
        [[ "$ARCH" == "aarch64" ]] || die "macOS: only Apple Silicon is supported"
        return
    fi

    [[ -r /etc/os-release ]] || die "/etc/os-release missing"
    local id id_like version_id
    # shellcheck disable=SC1091
    id="$(. /etc/os-release && echo "$ID")"
    # shellcheck disable=SC1091
    id_like="$(. /etc/os-release && echo "${ID_LIKE:-}")"
    # shellcheck disable=SC1091
    version_id="$(. /etc/os-release && echo "${VERSION_ID:-}")"
    DISTRO_MAJOR="${version_id%%.*}"
    # shellcheck disable=SC1091
    DISTRO_CODENAME="$(. /etc/os-release && echo "${VERSION_CODENAME:-}")"
    case "$id" in
        debian) DISTRO="debian" ;;
        ubuntu) DISTRO="ubuntu" ;;
        fedora) DISTRO="fedora" ;;
        rhel|centos|rocky|almalinux) DISTRO="rhel" ;;
        amzn)
            case "$version_id" in
                2)    DISTRO="amzn2" ;;
                2023) DISTRO="amzn2023" ;;
                *)    die "unsupported Amazon Linux: $version_id" ;;
            esac
            ;;
        *)
            # Other RHEL rebuilds (Oracle, Alibaba) declare their lineage here.
            if [[ " $id_like " == *" rhel "* ]]; then
                DISTRO="rhel"
            else
                die "unsupported distro: $id"
            fi
            ;;
    esac

    GLIBC="$(getconf GNU_LIBC_VERSION | awk '{print $2}')"
}

detect_sudo() {
    if [[ "$(id -u)" -eq 0 ]]; then
        SUDO=""
        return
    fi
    have sudo || die "sudo required"
    SUDO="sudo"
}

# =============================================================================
# Categories
# =============================================================================
# basic is always installed. BOOTSTRAP_CATEGORIES selects the optional ones
# ("devtools desktop desktop-wayland business", "all", or "" for basic only). Without
# it, a terminal gets a prompt and a run without one installs basic only.
# BOOTSTRAP_XORG=1 adds desktop to the choice. A later run with fewer
# categories keeps what an earlier run installed.
readonly OPTIONAL_CATEGORIES=(devtools desktop desktop-wayland business)

category_selected() {
    [[ " $CATEGORIES " == *" $1 "* ]]
}

category_label() {
    case "$1" in
        devtools) echo "dev tools (lazygit, gh, difftastic, delta, direnv, just, typst, rust-analyzer, lspmux, codelldb, gdb, lldb)" ;;
        desktop)
            if desktop_apps_only; then
                echo "desktop apps (GNOME, no X11)"
            else
                echo "desktop environment (Xorg, i3)"
            fi
            ;;
        desktop-wayland) echo "desktop environment (Wayland, sway)" ;;
        business) echo "business (Zoom, Tailscale)" ;;
    esac
}

# Whether this distro can install category $1. business goes with the
# desktop: Zoom ships packages for the same distros. On RHEL 10 desktop is
# the apps alone (desktop_apps_only).
category_supported() {
    case "$1" in
        desktop|business) xorg_supported || desktop_apps_only ;;
        desktop-wayland)  wayland_supported ;;
        *) return 0 ;;
    esac
}

# Why category $1 is not supported here.
category_unsupported_reason() {
    case "$1" in
        desktop)         echo "no i3 packages for $DISTRO" ;;
        desktop-wayland) echo "sway only on Fedora $WAYLAND_FEDORA_MIN_MAJOR and newer" ;;
        business)        echo "only on Debian, Ubuntu, Fedora and RHEL" ;;
    esac
}

# Print the optional categories named in $1, in OPTIONAL_CATEGORIES order.
parse_categories() {
    local words=() word wanted=" " name out=""
    read -r -a words <<< "$1"
    # ${a[@]+...}: bash 4.2 (AL2) rejects an empty array under set -u.
    for word in ${words[@]+"${words[@]}"}; do
        case "$word" in
            basic) ;;
            all)   wanted+="${OPTIONAL_CATEGORIES[*]} " ;;
            *)
                [[ " ${OPTIONAL_CATEGORIES[*]} " == *" $word "* ]] \
                    || die "unknown category: $word (one of: basic ${OPTIONAL_CATEGORIES[*]} all)"
                wanted+="$word "
                ;;
        esac
    done
    for name in "${OPTIONAL_CATEGORIES[@]}"; do
        if [[ "$wanted" == *" $name "* ]]; then
            out+="${out:+ }$name"
        fi
    done
    echo "$out"
}

# Terminal control (ECMA-48) and the keys the category menu reads.
readonly ESC=$'\033'
readonly CLEAR_LINE="${ESC}[2K"
# What follows ESC for the arrow keys, in normal and application cursor mode.
readonly ARROW_UP_CSI="[A" ARROW_UP_SS3="OA"
readonly ARROW_DOWN_CSI="[B" ARROW_DOWN_SS3="OB"
readonly KEY_SPACE=" "
# read -n1 stops at the newline that Enter sends and stores nothing.
readonly KEY_ENTER=""

# Let the user pick from the labels in $@ with Up/Down, Space and Enter.
# Draws on stderr; prints the picked indices on stdout.
menu_select() {
    local n=$# cursor=0 i key rest mark arrow row size cols out="" drawn=0
    local labels=("$@") picked=()
    for ((i = 0; i < n; i++)); do
        picked[i]=0
    done

    echo "Up/Down: move  Space: select  Enter: confirm" >&2
    while true; do
        # Draw over the last list: cursor up n lines, then clear each line.
        # A row wider than the terminal would wrap onto a second line, and
        # the n lines up would leave copies of the rows above: cut each row
        # to the width, read at each draw (a resize). No width: no cut.
        size="$(stty size 2>/dev/null)" || size=""
        cols="${size#* }"
        [[ "$cols" =~ ^[0-9]+$ ]] || cols=0
        if (( drawn )); then
            printf '%s[%dA' "$ESC" "$n" >&2
        fi
        drawn=1
        for ((i = 0; i < n; i++)); do
            mark=" "
            arrow=" "
            if (( picked[i] )); then mark="x"; fi
            if (( i == cursor )); then arrow=">"; fi
            row="$arrow [$mark] ${labels[i]}"
            # One column spare: a full row leaves the cursor in the last
            # column, where some terminals wrap at the newline.
            if (( cols > 4 && ${#row} > cols - 1 )); then
                row="${row:0:cols - 4}..."
            fi
            printf '\r%s%s\n' "$CLEAR_LINE" "$row" >&2
        done

        IFS= read -rsn1 key || break
        case "$key" in
            "$ESC")
                IFS= read -rsn2 -t 1 rest || rest=""
                case "$rest" in
                    "$ARROW_UP_CSI"|"$ARROW_UP_SS3")
                        if (( cursor > 0 )); then cursor=$((cursor - 1)); fi
                        ;;
                    "$ARROW_DOWN_CSI"|"$ARROW_DOWN_SS3")
                        if (( cursor < n - 1 )); then cursor=$((cursor + 1)); fi
                        ;;
                esac
                ;;
            "$KEY_SPACE") picked[cursor]=$((1 - picked[cursor])) ;;
            "$KEY_ENTER") break ;;
        esac
    done

    for ((i = 0; i < n; i++)); do
        if (( picked[i] )); then out+="${out:+ }$i"; fi
    done
    echo "$out"
}

# Ask which optional categories to install; print them. A category is only
# offered where it can be installed.
prompt_categories() {
    local offered=() labels=() name i chosen=""
    for name in "${OPTIONAL_CATEGORIES[@]}"; do
        category_supported "$name" || continue
        offered+=("$name")
        labels+=("$(category_label "$name")")
    done

    echo "Categories (basic is always installed)" >&2
    for i in $(menu_select "${labels[@]}"); do
        chosen+="${offered[i]} "
    done
    parse_categories "$chosen"
}

# Set CATEGORIES from the environment, else from a prompt on a terminal,
# else basic only. BOOTSTRAP_XORG=1 adds desktop to the result.
choose_categories() {
    if [[ -n "${BOOTSTRAP_CATEGORIES+set}" ]]; then
        CATEGORIES="$(parse_categories "$BOOTSTRAP_CATEGORIES")"
    elif [[ -t 0 ]]; then
        CATEGORIES="$(prompt_categories)"
    else
        CATEGORIES=""
    fi

    if [[ "${BOOTSTRAP_XORG:-0}" == "1" ]]; then
        CATEGORIES="$(parse_categories "$CATEGORIES desktop")"
    fi

    local name
    for name in "${OPTIONAL_CATEGORIES[@]}"; do
        if category_selected "$name" && ! category_supported "$name"; then
            warn "$name: $(category_unsupported_reason "$name"), skipping"
            CATEGORIES="$(category_drop "$name")"
        fi
    done
}

# Print CATEGORIES without $1. Whole words only: desktop is a prefix of
# desktop-wayland.
category_drop() {
    local padded=" $CATEGORIES "
    parse_categories "${padded/ $1 / }"
}

# =============================================================================
# System packages
# =============================================================================
install_system_packages() {
    case "$DISTRO" in
        debian|ubuntu)
            # sudo resets the environment, so DEBIAN_FRONTEND must be passed
            # through it. confold keeps existing config files (sshd_config)
            # instead of prompting.
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get update -qq
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                build-essential autoconf automake pkg-config cmake bison \
                git rsync openssh-client tree wget curl ca-certificates \
                file unzip xz-utils patch gettext locales less \
                libevent-dev libncurses-dev libreadline-dev
            ensure_locale
            ;;
        amzn2)
            $SUDO yum install -y -q \
                gcc gcc-c++ make binutils autoconf automake pkgconfig cmake3 bison \
                git rsync openssh-clients tree wget curl \
                file unzip xz tar gzip patch gettext gettext-devel which less \
                ncurses-devel readline-devel
            ;;
        amzn2023|fedora|rhel)
            # curl-minimal is preinstalled and conflicts with curl.
            $SUDO dnf install -y -q \
                gcc gcc-c++ make binutils autoconf automake pkgconf-pkg-config cmake bison \
                git rsync openssh-clients tree wget \
                file unzip xz tar gzip patch gettext gettext-devel which less \
                glibc-langpack-en libevent-devel ncurses-devel readline-devel
            ;;
        macos)
            have brew || die "Homebrew required: https://brew.sh"
            xcode-select -p >/dev/null 2>&1 || die "run: xcode-select --install"
            # Formulae come from Homebrew's API, newer than a Homebrew that
            # does not update itself (.zshrc sets HOMEBREW_NO_AUTO_UPDATE).
            # Homebrew 6.0.2 failed on gnupg's new post-install step
            # ("unknown install step: terminate_process") when brew install
            # upgraded it as a dependent.
            brew update --quiet
            brew_install \
                autoconf automake pkg-config cmake \
                git rsync tree wget curl gettext \
                libevent ncurses readline utf8proc jemalloc
            ;;
    esac
}

ensure_locale() {
    if locale -a 2>/dev/null | grep -qi 'en_US.utf8'; then
        return
    fi
    $SUDO localedef -i en_US -f UTF-8 en_US.UTF-8
}

# =============================================================================
# Home directory
# =============================================================================
# A previous "sudo <tool>" can leave root-owned dirs in HOME.
fix_home_ownership() {
    local dir
    for dir in "$HOME/.local" "$HOME/.config" "$HOME/.cache"; do
        mkdir -p "$dir" 2>/dev/null || true
        [[ -d "$dir" ]] || continue
        if [[ -n "$(find "$dir" -maxdepth 1 ! -user "$USER_NAME" -print -quit)" ]]; then
            log "chown $dir"
            $SUDO chown -R "$USER_NAME" "$dir"
        fi
    done
    mkdir -p "$HOME/.local/bin" "$HOME/.local/share" "$HOME/.config"
}

# =============================================================================
# Dotfiles
# =============================================================================
# Discard local edits to lazy-lock.json, keeping a copy in BACKUP_DIR.
reset_lazy_lock() {
    local lock="$DOTFILES_DIR/lazy-lock.json"
    git -C "$DOTFILES_DIR" diff --quiet HEAD -- lazy-lock.json && return
    mkdir -p "$BACKUP_DIR"
    # Keep the first copy of a run: later ones are only nvim's rewrites.
    [[ -e "$BACKUP_DIR/lazy-lock.json" ]] || cp "$lock" "$BACKUP_DIR/lazy-lock.json"
    git -C "$DOTFILES_DIR" checkout -q HEAD -- lazy-lock.json
    log "reset lazy-lock.json (local copy in $BACKUP_DIR)"
}

clone_dotfiles() {
    if [[ ! -d "$DOTFILES_DIR/.git" ]]; then
        git clone -q --branch "$DOTFILES_REF" "$DOTFILES_REPO" "$DOTFILES_DIR"
        return
    fi

    # nvim rewrites lazy-lock.json on its own (e.g. lazy.nvim bumping
    # hererocks). The repo copy is authoritative, so reset it instead of
    # letting it block the update.
    reset_lazy_lock

    # The clone must match the script that links its files, so local edits
    # are stashed around the update rather than blocking it.
    local changes stashed=0
    changes="$(git -C "$DOTFILES_DIR" status --porcelain)"
    if [[ -n "$changes" ]]; then
        log "dotfiles has local changes, stashing for the update:"
        printf '%s\n' "$changes" >&2
        git -C "$DOTFILES_DIR" stash push -q -u -m "bootstrap $(date -u +%Y-%m-%dT%H:%M:%SZ)"
        stashed=1
    fi

    git -C "$DOTFILES_DIR" fetch -q origin "$DOTFILES_REF"
    git -C "$DOTFILES_DIR" checkout -q "$DOTFILES_REF"
    git -C "$DOTFILES_DIR" merge -q --ff-only "origin/$DOTFILES_REF" \
        || die "dotfiles: $DOTFILES_DIR has commits not on origin/$DOTFILES_REF; rebase or push them first"

    (( stashed )) || return 0
    if git -C "$DOTFILES_DIR" stash pop -q; then
        log "dotfiles: local changes restored"
        return
    fi
    # A failed pop keeps the stash; drop the half-applied merge so the links
    # point at a consistent tree.
    git -C "$DOTFILES_DIR" reset -q --hard
    git -C "$DOTFILES_DIR" clean -fdq
    warn "dotfiles: local changes conflict with the update; kept in 'git -C $DOTFILES_DIR stash list'"
}

# =============================================================================
# Compiled tools
# =============================================================================
# zsh.org keeps only the newest release in pub/ and moves older ones to
# pub/old/ (5.9.2 at 5.9.3's release: a 404 stopped bootstrap). curl
# retries server errors, not a 404.
zsh_url() {
    local url="https://www.zsh.org/pub/zsh-$ZSH_VERSION_PIN.tar.xz"
    if ! curl -fsIL --retry 3 --retry-delay 2 -o /dev/null "$url" 2>/dev/null; then
        url="https://www.zsh.org/pub/old/zsh-$ZSH_VERSION_PIN.tar.xz"
    fi
    echo "$url"
}

install_zsh() {
    if [[ "$OS" == "macos" ]]; then
        # macOS ships zsh 5.9.
        return
    fi
    is_current zsh "$ZSH_VERSION_PIN" "$PREFIX/bin/zsh" && return

    local dir url
    url="$(zsh_url)"
    dir="$(fetch_unpack "$url")"
    (
        cd "$(unpacked_root "$dir")"
        # --with-tcsetpgrp: configure cannot test it without a tty.
        quiet ./configure --prefix="$PREFIX" --with-tcsetpgrp --enable-multibyte
        quiet make -j "$(nproc_safe)"
        quiet $SUDO make install
    )
    mark_current zsh "$ZSH_VERSION_PIN"
}

# AL2 ships libevent 2.0, which tmux 3.5 does not accept.
install_libevent_al2() {
    is_current libevent "$LIBEVENT_VERSION" "$PREFIX/lib/libevent.a" && return

    local dir
    dir="$(fetch_unpack "$GITHUB/libevent/libevent/releases/download/release-$LIBEVENT_VERSION/libevent-$LIBEVENT_VERSION.tar.gz")"
    (
        cd "$(unpacked_root "$dir")"
        quiet ./configure --prefix="$PREFIX" --disable-openssl --disable-shared --with-pic
        quiet make -j "$(nproc_safe)"
        quiet $SUDO make install
    )
    mark_current libevent "$LIBEVENT_VERSION"
}

tmux_version() {
    if [[ "$OS" == "macos" ]]; then
        echo "$TMUX_VERSION_MACOS"
    else
        echo "$TMUX_VERSION_LINUX"
    fi
}

# .zshrc puts /opt/homebrew/bin before /usr/local/bin: a Homebrew tmux runs
# instead of this one, with a config for another version.
warn_brew_tmux() {
    [[ "$OS" == "macos" ]] || return 0
    local brew_tmux
    brew_tmux="$(brew --prefix)/bin/tmux"
    [[ -x "$brew_tmux" ]] || return 0
    warn "tmux: Homebrew's $brew_tmux ($("$brew_tmux" -V)) comes first in PATH, not $PREFIX/bin/tmux ($1); run: brew uninstall tmux"
}

install_tmux() {
    local version
    version="$(tmux_version)"
    warn_brew_tmux "$version"
    is_current tmux "$version" "$PREFIX/bin/tmux" && return

    local configure_flags=() pkg_config_path="${PKG_CONFIG_PATH:-}"
    if [[ "$DISTRO" == "amzn2" ]]; then
        install_libevent_al2
        pkg_config_path="$PREFIX/lib/pkgconfig:$pkg_config_path"
    fi
    if [[ "$OS" == "macos" ]]; then
        pkg_config_path="$(brew --prefix libevent)/lib/pkgconfig:$(brew --prefix ncurses)/lib/pkgconfig:$(brew --prefix utf8proc)/lib/pkgconfig:$(brew --prefix jemalloc)/lib/pkgconfig:$pkg_config_path"
        # jemalloc: tmux 3.7c+ uses it on macOS to avoid a calloc bug (tmux
        # issue 5385); without it configure would quietly build without.
        configure_flags+=(--enable-utf8proc --enable-jemalloc)
    fi

    local dir
    dir="$(fetch_unpack "$GITHUB/tmux/tmux/releases/download/$version/tmux-$version.tar.gz")"
    (
        cd "$(unpacked_root "$dir")"
        export PKG_CONFIG_PATH="$pkg_config_path"
        quiet ./configure --prefix="$PREFIX" "${configure_flags[@]+"${configure_flags[@]}"}"
        quiet make -j "$(nproc_safe)"
        quiet $SUDO make install
    )
    mark_current tmux "$version"
}

# Without a tmux-fastcopy binary on PATH, the tpm plugin builds one with Go
# at every tmux start. The release binary is static.
install_tmux_fastcopy() {
    is_current tmux-fastcopy "$TMUX_FASTCOPY_VERSION" "$PREFIX/bin/tmux-fastcopy" && return
    local os="Linux" arch="$ARCH"
    [[ "$OS" == "macos" ]] && os="Darwin"
    [[ "$ARCH" == "aarch64" ]] && arch="arm64"
    local dir
    dir="$(fetch_unpack "$GITHUB/abhinav/tmux-fastcopy/releases/download/v$TMUX_FASTCOPY_VERSION/tmux-fastcopy_${TMUX_FASTCOPY_VERSION}_${os}_$arch.tar.gz")"
    install_bin_from "$dir" tmux-fastcopy
    mark_current tmux-fastcopy "$TMUX_FASTCOPY_VERSION"
}

# tmux-flash (prefix g and G in tmux). Its releases are static on Linux (musl):
# they also run on AL2's old glibc.
install_tmux_flash() {
    is_current tmux-flash "$TMUX_FLASH_VERSION" "$PREFIX/bin/tmux-flash" && return
    local target="$RUST_TARGET_LINUX_MUSL"
    [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
    local dir
    dir="$(fetch_unpack "$GITHUB/Leandros/tmux-flash/releases/download/v$TMUX_FLASH_VERSION/tmux-flash-$target.tar.gz")"
    install_bin_from "$dir" tmux-flash
    mark_current tmux-flash "$TMUX_FLASH_VERSION"
}

install_nnn() {
    [[ "$OS" == "linux" ]] || return 0
    is_current nnn "$NNN_VERSION" "$PREFIX/bin/nnn" && return

    local dir
    dir="$(fetch_unpack "$GITHUB/jarun/nnn/archive/refs/tags/v$NNN_VERSION.tar.gz")"
    (
        cd "$(unpacked_root "$dir")"
        patch -p1 -s < "$DOTFILES_DIR/nnn/nnn-keybindings.patch"
        quiet make -j "$(nproc_safe)" O_NERD=1 PREFIX="$PREFIX"
        quiet $SUDO make install O_NERD=1 PREFIX="$PREFIX"
    )
    mark_current nnn "$NNN_VERSION"
}

# =============================================================================
# Neovim
# =============================================================================
readonly NVIM_HOME="$PREFIX/lib/nvim"
# Release tarballs for 0.11+ need glibc 2.34.
readonly NVIM_TARBALL_MIN_GLIBC="2.34"

install_nvim() {
    if ! is_current nvim "$NVIM_VERSION" "$PREFIX/bin/nvim"; then
        if [[ "$OS" == "linux" ]] && ! version_ge "$GLIBC" "$NVIM_TARBALL_MIN_GLIBC"; then
            build_nvim
        else
            unpack_nvim
        fi

        $SUDO ln -sfn "$NVIM_HOME/bin/nvim" "$PREFIX/bin/nvim"
        mark_current nvim "$NVIM_VERSION"
    fi
    # man looks next to PATH's directories, not in $NVIM_HOME.
    $SUDO install -d "$MAN_DIR/man1"
    $SUDO ln -sfn "$NVIM_HOME/share/man/man1/nvim.1" "$MAN_DIR/man1/nvim.1"
}

unpack_nvim() {
    local asset
    if [[ "$OS" == "macos" ]]; then
        asset="nvim-macos-arm64"
    elif [[ "$ARCH" == "x86_64" ]]; then
        asset="nvim-linux-x86_64"
    else
        asset="nvim-linux-arm64"
    fi

    local dir
    dir="$(fetch_unpack "$GITHUB/neovim/neovim/releases/download/v$NVIM_VERSION/$asset.tar.gz")"
    $SUDO rm -rf "$NVIM_HOME"
    $SUDO mkdir -p "$PREFIX/lib"
    $SUDO mv "$dir/$asset" "$NVIM_HOME"
}

build_nvim() {
    local dir cmake
    dir="$(fetch_unpack "$GITHUB/neovim/neovim/archive/refs/tags/v$NVIM_VERSION.tar.gz")"
    # Same choice as the neovim Makefile: cmake3 (EL, AL2) before cmake.
    cmake="$(command -v cmake3 || command -v cmake)" || die "nvim: cmake not found"
    (
        cd "$(unpacked_root "$dir")"
        quiet make -j "$(nproc_safe)" CMAKE="$cmake" CMAKE_BUILD_TYPE=Release CMAKE_INSTALL_PREFIX="$NVIM_HOME"
        $SUDO rm -rf "$NVIM_HOME"
        # Not `sudo make install`: sudo resets PATH, so make can select a
        # different CMake generator (no ninja in secure_path) and configure
        # the build tree again, which fails. Root only copies the files.
        quiet $SUDO "$cmake" --install build
    )
}

# =============================================================================
# Binary releases
# =============================================================================
install_fzf() {
    is_current fzf "$FZF_VERSION" "$PREFIX/bin/fzf" && [[ -f "$MAN_DIR/man1/fzf.1" ]] && return
    local os="linux"
    [[ "$OS" == "macos" ]] && os="darwin"
    local dir
    dir="$(fetch_unpack "$GITHUB/junegunn/fzf/releases/download/v$FZF_VERSION/fzf-$FZF_VERSION-${os}_$GO_ARCH.tar.gz")"
    install_bin_from "$dir" fzf
    # The release has the binary only; `fzf --man` prints the page formatted.
    fetch "https://raw.githubusercontent.com/junegunn/fzf/v$FZF_VERSION/man/man1/fzf.1" "$WORK_DIR/fzf.1"
    install_man "$WORK_DIR/fzf.1"
    mark_current fzf "$FZF_VERSION"
}

install_zoxide() {
    is_current zoxide "$ZOXIDE_VERSION" "$PREFIX/bin/zoxide" && have_zsh_compl zoxide && return
    local target="$RUST_TARGET_LINUX_MUSL"
    [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
    local dir
    dir="$(fetch_unpack "$GITHUB/ajeetdsouza/zoxide/releases/download/v$ZOXIDE_VERSION/zoxide-$ZOXIDE_VERSION-$target.tar.gz")"
    install_bin_from "$dir" zoxide
    install_man_from "$dir" 'zoxide*.1'
    local compl
    compl="$(archive_file "$dir" _zoxide)"
    install_zsh_compl zoxide "$compl"
    mark_current zoxide "$ZOXIDE_VERSION"
}

# The glibc build needs glibc 2.39. Only it has birth times (btime: sort and
# linemode): Rust's std reads them with statx on glibc only, so the musl
# build (older distros) gets none.
readonly YAZI_GNU_MIN_GLIBC="2.39"

install_yazi() {
    local target="$RUST_TARGET_LINUX_MUSL"
    if [[ "$OS" == "macos" ]]; then
        target="$RUST_TARGET_DARWIN"
    elif version_ge "$GLIBC" "$YAZI_GNU_MIN_GLIBC"; then
        target="$ARCH-unknown-linux-gnu"
    fi
    # The target is in the stamp: machines with the musl build switch once.
    is_current yazi "$YAZI_VERSION+$target" "$PREFIX/bin/yazi" && have_zsh_compl yazi && return
    local dir
    dir="$(fetch_unpack "$GITHUB/sxyazi/yazi/releases/download/v$YAZI_VERSION/yazi-$target.zip")"
    install_bin_from "$dir" yazi
    install_bin_from "$dir" ya
    local name compl
    for name in yazi ya; do
        compl="$(archive_file "$dir" "_$name")"
        install_zsh_compl "$name" "$compl"
    done
    mark_current yazi "$YAZI_VERSION+$target"
}

install_lazygit() {
    is_current lazygit "$LAZYGIT_VERSION" "$PREFIX/bin/lazygit" && return
    local asset
    if [[ "$OS" == "macos" ]]; then
        asset="darwin_arm64"
    else
        asset="linux_$ARCH"
        [[ "$ARCH" == "aarch64" ]] && asset="linux_arm64"
    fi
    local dir
    dir="$(fetch_unpack "$GITHUB/jesseduffield/lazygit/releases/download/v$LAZYGIT_VERSION/lazygit_${LAZYGIT_VERSION}_$asset.tar.gz")"
    install_bin_from "$dir" lazygit
    mark_current lazygit "$LAZYGIT_VERSION"
}

readonly GH_MAN_DIR="$MAN_DIR/man1"

# GitHub CLI: the release's static Go binary (also AL2), its man pages and
# its zsh completion.
install_gh() {
    if is_current gh "$GH_VERSION" "$PREFIX/bin/gh" && have_zsh_compl gh; then
        return
    fi
    local asset="linux_amd64.tar.gz"
    if [[ "$OS" == "macos" ]]; then
        asset="macOS_arm64.zip"
    elif [[ "$ARCH" == "aarch64" ]]; then
        asset="linux_arm64.tar.gz"
    fi
    local dir root
    dir="$(fetch_unpack "$GITHUB/cli/cli/releases/download/v$GH_VERSION/gh_${GH_VERSION}_$asset")"
    root="$(unpacked_root "$dir")"
    install_bin "$root/bin/gh" gh

    # One page per subcommand: the old version's go first, so pages of
    # removed subcommands do not stay. gh.1 and gh-*.1 only (ghostty.1).
    $SUDO rm -f "$GH_MAN_DIR"/gh.1 "$GH_MAN_DIR"/gh-*.1
    $SUDO install -d "$GH_MAN_DIR"
    $SUDO install -m 0644 "$root"/share/man/man1/*.1 "$GH_MAN_DIR/"

    "$PREFIX/bin/gh" completion -s zsh > "$WORK_DIR/_gh" || die "gh completion -s zsh failed"
    install_zsh_compl gh "$WORK_DIR/_gh"
    mark_current gh "$GH_VERSION"
}

# difftastic (difft): structural diffs, as `git df` (.gitconfig); git's
# diffs show in delta. x86_64 has a static musl build, aarch64 only a glibc
# one (glibc 2.18: also AL2).
install_difftastic() {
    if ! is_current difftastic "$DIFFTASTIC_VERSION" "$PREFIX/bin/difft"; then
        local target="$RUST_TARGET_LINUX_MUSL"
        if [[ "$OS" == "macos" ]]; then
            target="aarch64-apple-darwin"
        elif [[ "$ARCH" == aarch64 ]]; then
            target="aarch64-unknown-linux-gnu"
        fi
        local dir
        dir="$(fetch_unpack "$GITHUB/Wilfred/difftastic/releases/download/$DIFFTASTIC_VERSION/difft-$DIFFTASTIC_VERSION-$target.tar.gz")"
        install_bin_from "$dir" difft
        mark_current difftastic "$DIFFTASTIC_VERSION"
    fi
}

# delta: git's diff view. The include (git/delta.gitconfig, linked here)
# makes ~/bin/delta-pager git's pager and `git add -p`'s filter, so git uses
# delta only where it is installed; lazygit shows it first. x86_64 has a
# static musl build, aarch64 only a glibc one (glibc 2.18: also AL2).
install_delta() {
    if ! is_current delta "$DELTA_VERSION" "$PREFIX/bin/delta"; then
        local target="$RUST_TARGET_LINUX_MUSL"
        if [[ "$OS" == "macos" ]]; then
            target="aarch64-apple-darwin"
        elif [[ "$ARCH" == aarch64 ]]; then
            target="aarch64-unknown-linux-gnu"
        fi
        local dir
        dir="$(fetch_unpack "$GITHUB/dandavison/delta/releases/download/$DELTA_VERSION/delta-$DELTA_VERSION-$target.tar.gz")"
        install_bin_from "$dir" delta
        mark_current delta "$DELTA_VERSION"
    fi
    gen_zsh_compl delta "$PREFIX/bin/delta" --generate-completion zsh
    link "$DOTFILES_DIR/bin/delta-pager" "$HOME/bin/delta-pager"
    link "$DOTFILES_DIR/git/delta.gitconfig" "$HOME/.config/git/delta.gitconfig"
}

install_uv() {
    if ! is_current uv "$UV_VERSION" "$PREFIX/bin/uv"; then
        local target="$RUST_TARGET_LINUX_MUSL"
        [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
        local dir
        dir="$(fetch_unpack "$GITHUB/astral-sh/uv/releases/download/$UV_VERSION/uv-$target.tar.gz")"
        install_bin_from "$dir" uv
        install_bin_from "$dir" uvx
        mark_current uv "$UV_VERSION"
    fi
    gen_zsh_compl uv "$PREFIX/bin/uv" generate-shell-completion zsh
    gen_zsh_compl uvx "$PREFIX/bin/uvx" --generate-shell-completion zsh
}

install_fd() {
    is_current fd "$FD_VERSION" "$PREFIX/bin/fd" && have_zsh_compl fd && return
    local target="$RUST_TARGET_LINUX_MUSL"
    [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
    local dir
    dir="$(fetch_unpack "$GITHUB/sharkdp/fd/releases/download/v$FD_VERSION/fd-v$FD_VERSION-$target.tar.gz")"
    install_bin_from "$dir" fd
    local page compl
    page="$(archive_file "$dir" fd.1)"
    compl="$(archive_file "$dir" _fd)"
    install_man "$page"
    install_zsh_compl fd "$compl"
    mark_current fd "$FD_VERSION"
}

# Interactive disk usage (`dua i`), like WinDirStat in a terminal.
install_dua() {
    if ! is_current dua "$DUA_VERSION" "$PREFIX/bin/dua"; then
        local target="$RUST_TARGET_LINUX_MUSL"
        [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
        local dir
        dir="$(fetch_unpack "$GITHUB/Byron/dua-cli/releases/download/v$DUA_VERSION/dua-v$DUA_VERSION-$target.tar.gz")"
        install_bin_from "$dir" dua
        mark_current dua "$DUA_VERSION"
    fi
    gen_zsh_compl dua "$PREFIX/bin/dua" completions zsh
}

install_ripgrep() {
    is_current ripgrep "$RIPGREP_VERSION" "$PREFIX/bin/rg" && have_zsh_compl rg && return
    local target="$RUST_TARGET_LINUX_MUSL"
    [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
    local dir
    dir="$(fetch_unpack "$GITHUB/BurntSushi/ripgrep/releases/download/$RIPGREP_VERSION/ripgrep-$RIPGREP_VERSION-$target.tar.gz")"
    install_bin_from "$dir" rg
    local page compl
    page="$(archive_file "$dir" rg.1)"
    compl="$(archive_file "$dir" _rg)"
    install_man "$page"
    install_zsh_compl rg "$compl"
    mark_current ripgrep "$RIPGREP_VERSION"
}

install_bat() {
    is_current bat "$BAT_VERSION" "$PREFIX/bin/bat" && have_zsh_compl bat && return
    local target="$RUST_TARGET_LINUX_MUSL"
    [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
    local dir
    dir="$(fetch_unpack "$GITHUB/sharkdp/bat/releases/download/v$BAT_VERSION/bat-v$BAT_VERSION-$target.tar.gz")"
    install_bin_from "$dir" bat
    local page compl
    page="$(archive_file "$dir" bat.1)"
    compl="$(archive_file "$dir" bat.zsh)"
    install_man "$page"
    install_zsh_compl bat "$compl"
    mark_current bat "$BAT_VERSION"
}

install_mise() {
    if ! is_current mise "$MISE_VERSION" "$PREFIX/bin/mise"; then
        local asset
        if [[ "$OS" == "macos" ]]; then
            asset="macos-arm64"
        elif [[ "$ARCH" == "x86_64" ]]; then
            asset="linux-x64-musl"
        else
            asset="linux-arm64-musl"
        fi
        fetch "$GITHUB/jdx/mise/releases/download/v$MISE_VERSION/mise-v$MISE_VERSION-$asset" "$WORK_DIR/mise"
        install_bin "$WORK_DIR/mise" mise
        mark_current mise "$MISE_VERSION"
    fi
    gen_zsh_compl mise "$PREFIX/bin/mise" completion zsh

    # .zshrc activates mise only from this path.
    mkdir -p "$HOME/.local/bin"
    ln -sfn "$PREFIX/bin/mise" "$HOME/.local/bin/mise"
}

install_direnv() {
    is_current direnv "$DIRENV_VERSION" "$PREFIX/bin/direnv" && [[ -f "$MAN_DIR/man1/direnv.1" ]] && return
    local os="linux"
    [[ "$OS" == "macos" ]] && os="darwin"
    fetch "$GITHUB/direnv/direnv/releases/download/v$DIRENV_VERSION/direnv.$os-$GO_ARCH" "$WORK_DIR/direnv"
    install_bin "$WORK_DIR/direnv" direnv
    # The man pages are in the source only.
    local src
    src="$(fetch_unpack "$GITHUB/direnv/direnv/archive/refs/tags/v$DIRENV_VERSION.tar.gz")"
    install_man_from "$src" 'direnv*.1'
    mark_current direnv "$DIRENV_VERSION"
}

install_just() {
    is_current just "$JUST_VERSION" "$PREFIX/bin/just" && have_zsh_compl just && return
    local target="$RUST_TARGET_LINUX_MUSL"
    [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
    local dir
    dir="$(fetch_unpack "$GITHUB/casey/just/releases/download/$JUST_VERSION/just-$JUST_VERSION-$target.tar.gz")"
    install_bin_from "$dir" just
    local page
    page="$(archive_file "$dir" just.1)"
    install_man "$page"
    write_just_compl "$PREFIX/bin/just" "$WORK_DIR/_just"
    install_zsh_compl just "$WORK_DIR/_just"
    mark_current just "$JUST_VERSION"
}

# Write the zsh completion of just ($1) to $2. It is dynamic: the script
# defines a completer and registers it with compdef. Run from fpath, its
# first call only registered, so the first Tab completed nothing; the last
# line runs the completer.
write_just_compl() {
    JUST_COMPLETE=zsh "$1" > "$2" || die "just: zsh completion failed"
    printf '\n_clap_dynamic_completer_just "$@"\n' >> "$2"
}

# Lua formatter for .vim.init.lua (.stylua.toml). Linux: the static musl
# build (AL2's glibc 2.26 too); macOS: Apple Silicon.
install_stylua() {
    is_current stylua "$STYLUA_VERSION" "$PREFIX/bin/stylua" && return
    local asset="linux-$ARCH-musl"
    [[ "$OS" == "macos" ]] && asset="macos-aarch64"
    local dir
    dir="$(fetch_unpack "$GITHUB/JohnnyMorganz/StyLua/releases/download/v$STYLUA_VERSION/stylua-$asset.zip")"
    install_bin_from "$dir" stylua
    mark_current stylua "$STYLUA_VERSION"
}

# C-family formatter, nvim's <C-f> (clang-format where it is missing).
# Built from source: no Linux or macOS release binaries, and the distro
# packages differ (Ubuntu 22.04 0.72, none on AL2 and AL2023). Needs CMake
# 3.10, C++17 and, to generate its option tables, Python 3 (install_python's).
install_uncrustify() {
    is_current uncrustify "$UNCRUSTIFY_VERSION" "$PREFIX/bin/uncrustify" && return
    local dir cmake python="$PREFIX/bin/python$PYTHON_VERSION"
    dir="$(fetch_unpack "$GITHUB/uncrustify/uncrustify/archive/refs/tags/uncrustify-$UNCRUSTIFY_VERSION.tar.gz")"
    # cmake3 on EL and AL2, as for nvim.
    cmake="$(command -v cmake3 || command -v cmake)" || die "uncrustify: cmake not found"
    (
        mkdir "$(unpacked_root "$dir")/build"
        cd "$(unpacked_root "$dir")/build"
        # Python3_EXECUTABLE for CMake 3.12+, PYTHON_EXECUTABLE before.
        quiet "$cmake" .. -DCMAKE_BUILD_TYPE=Release \
            -DPython3_EXECUTABLE="$python" -DPYTHON_EXECUTABLE="$python"
        quiet make -j "$(nproc_safe)"
        install_bin uncrustify uncrustify
        install_man uncrustify.1
    )
    mark_current uncrustify "$UNCRUSTIFY_VERSION"
}

readonly AWS_CLI_DIR="$PREFIX/aws-cli"

# AWS CLI v2: AWS's bundled installer (its own Python; also AL2) into
# $AWS_CLI_DIR/v2/<version>, aws and aws_completer linked into $PREFIX/bin.
# The installer keeps old versions: removed after an update. zsh completion:
# aws_completer through bashcompinit in .zshrc.
install_aws_cli() {
    is_current aws-cli "$AWS_CLI_VERSION" "$PREFIX/bin/aws" && return
    if [[ "$OS" == "macos" ]]; then
        fetch "https://awscli.amazonaws.com/AWSCLIV2-$AWS_CLI_VERSION.pkg" "$WORK_DIR/AWSCLIV2.pkg"
        quiet $SUDO installer -pkg "$WORK_DIR/AWSCLIV2.pkg" -target /
    else
        local dir
        dir="$(fetch_unpack "https://awscli.amazonaws.com/awscli-exe-linux-$ARCH-$AWS_CLI_VERSION.zip")"
        quiet $SUDO "$dir/aws/install" -i "$AWS_CLI_DIR" -b "$PREFIX/bin" --update
        $SUDO find "$AWS_CLI_DIR/v2" -mindepth 1 -maxdepth 1 -type d \
            ! -name "$AWS_CLI_VERSION" -exec rm -rf {} +
    fi
    mark_current aws-cli "$AWS_CLI_VERSION"
}

# OpenTofu: the release's static Go binary. zsh completion: tofu itself
# through bashcompinit in .zshrc.
install_tofu() {
    is_current tofu "$OPENTOFU_VERSION" "$PREFIX/bin/tofu" && return
    local asset="linux_amd64"
    if [[ "$OS" == "macos" ]]; then
        asset="darwin_arm64"
    elif [[ "$ARCH" == "aarch64" ]]; then
        asset="linux_arm64"
    fi
    local dir
    dir="$(fetch_unpack "$GITHUB/opentofu/opentofu/releases/download/v$OPENTOFU_VERSION/tofu_${OPENTOFU_VERSION}_$asset.zip")"
    install_bin_from "$dir" tofu
    mark_current tofu "$OPENTOFU_VERSION"
}

install_typst() {
    if ! is_current typst "$TYPST_VERSION" "$PREFIX/bin/typst"; then
        local target="$RUST_TARGET_LINUX_MUSL"
        [[ "$OS" == "macos" ]] && target="$RUST_TARGET_DARWIN"
        local dir
        dir="$(fetch_unpack "$GITHUB/typst/typst/releases/download/v$TYPST_VERSION/typst-$target.tar.xz")"
        install_bin_from "$dir" typst
        mark_current typst "$TYPST_VERSION"
    fi
    gen_zsh_compl typst "$PREFIX/bin/typst" completions zsh
}

# =============================================================================
# Rust
# =============================================================================
readonly CARGO_HOME_DIR="${CARGO_HOME:-$HOME/.cargo}"
readonly RUSTUP_HOME_DIR="${RUSTUP_HOME:-$HOME/.rustup}"

install_rust() {
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    local rustup="$CARGO_HOME_DIR/bin/rustup"

    if [[ ! -x "$rustup" ]]; then
        fetch https://sh.rustup.rs "$WORK_DIR/rustup-init.sh"
        quiet sh "$WORK_DIR/rustup-init.sh" -y -q --no-modify-path \
            --profile minimal --default-toolchain "$RUST_TOOLCHAIN"
    else
        quiet "$rustup" toolchain install --profile minimal "$RUST_TOOLCHAIN"
        quiet "$rustup" default "$RUST_TOOLCHAIN"
    fi
    # cargo's loads the toolchain's own _cargo through rustc.
    gen_zsh_compl rustup "$rustup" completions zsh rustup
    gen_zsh_compl cargo "$rustup" completions zsh cargo
}

# rust-analyzer for nvim, also through lspmux; it reads the std sources from
# rust-src. llvm-tools: llvm-cov, llvm-profdata and llvm-objdump for the
# toolchain. The toolchain builds need glibc 2.17 at most, so they also run
# on AL2.
install_rust_analyzer() {
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/rustup" component add --toolchain "$RUST_TOOLCHAIN" rust-analyzer rust-src llvm-tools
    # rustup makes its proxies only when it installs or updates itself.
    local proxy="$CARGO_HOME_DIR/bin/rust-analyzer"
    [[ -e "$proxy" ]] || ln -sfn rustup "$proxy"
}

# nvim-treesitter (main) needs the CLI to build parsers.
install_tree_sitter() {
    if ! is_current tree-sitter "$TREE_SITTER_VERSION" "$PREFIX/bin/tree-sitter"; then
        export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
        quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
            --root "$WORK_DIR/tree-sitter" "tree-sitter-cli@$TREE_SITTER_VERSION"
        install_bin "$WORK_DIR/tree-sitter/bin/tree-sitter" tree-sitter
        mark_current tree-sitter "$TREE_SITTER_VERSION"
    fi
    gen_zsh_compl tree-sitter "$PREFIX/bin/tree-sitter" complete --shell zsh
}

# ls replacement; .zshrc aliases ls and l to it when it is installed.
install_eza() {
    if ! is_current eza "$EZA_VERSION" "$PREFIX/bin/eza"; then
        export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
        quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
            --root "$WORK_DIR/eza" "eza@$EZA_VERSION"
        install_bin "$WORK_DIR/eza/bin/eza" eza
        mark_current eza "$EZA_VERSION"
    fi

    # Separate release archives (the crate has only their sources: the
    # pages need pandoc). Their own stamp: no rebuild for them.
    [[ "$(cat "$(stamp_path eza-docs)" 2>/dev/null)" == "$EZA_VERSION" ]] && have_zsh_compl eza && return
    local base="$GITHUB/eza-community/eza/releases/download/v$EZA_VERSION" dir compl
    dir="$(fetch_unpack "$base/man-$EZA_VERSION.tar.gz")"
    install_man_from "$dir" 'eza*.[1-9]'
    dir="$(fetch_unpack "$base/completions-$EZA_VERSION.tar.gz")"
    compl="$(archive_file "$dir" _eza)"
    install_zsh_compl eza "$compl"
    mark_current eza-docs "$EZA_VERSION"
}

# lspmux shares one language server per workspace between all editors. It has
# no authentication and spawns any server a client names, so it runs as the
# user, not root, and listens on a Unix socket in an owner-only directory, not
# on TCP, where all local users can connect. .vim.init.lua uses the same path.
readonly LSPMUX_SOCKET_DIR="$HOME/.local/state/lspmux"
readonly LSPMUX_UNIT="lspmux.service"
readonly LSPMUX_UNIT_PATH="/etc/systemd/system/$LSPMUX_UNIT"
# Set when the binary, config or unit changes; the service then restarts.
LSPMUX_CHANGED=0

install_lspmux() {
    is_current lspmux "$LSPMUX_VERSION" "$PREFIX/bin/lspmux" && return

    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
        --root "$WORK_DIR/lspmux" "lspmux@$LSPMUX_VERSION"
    install_bin "$WORK_DIR/lspmux/bin/lspmux" lspmux
    mark_current lspmux "$LSPMUX_VERSION"
    LSPMUX_CHANGED=1
}

lspmux_config_dir() {
    if [[ "$OS" == "macos" ]]; then
        echo "$HOME/Library/Application Support/lspmux"
    else
        echo "${XDG_CONFIG_HOME:-$HOME/.config}/lspmux"
    fi
}

write_lspmux_conf() {
    local sock="$LSPMUX_SOCKET_DIR/lspmux.sock" conf tmp="$WORK_DIR/lspmux.toml"
    conf="$(lspmux_config_dir)/config.toml"
    mkdir -p "$LSPMUX_SOCKET_DIR"
    chmod 0700 "$LSPMUX_SOCKET_DIR"

    printf '# Written by bootstrap.sh.\nlisten = "%s"\nconnect = "%s"\n' "$sock" "$sock" > "$tmp"
    cmp -s "$tmp" "$conf" 2>/dev/null && return
    mkdir -p "$(dirname "$conf")"
    cp "$tmp" "$conf"
    LSPMUX_CHANGED=1
}

install_lspmux_service() {
    [[ "$OS" == "linux" ]] || return 0

    local tmp="$WORK_DIR/$LSPMUX_UNIT"
    sed -e "s|##NEWUSER##|$USER_NAME|g" -e "s|##NEWHOME##|$HOME|g" \
        -e "s|##CARGO_HOME##|$CARGO_HOME_DIR|g" -e "s|##RUSTUP_HOME##|$RUSTUP_HOME_DIR|g" \
        "$DOTFILES_DIR/$LSPMUX_UNIT" > "$tmp"
    if ! cmp -s "$tmp" "$LSPMUX_UNIT_PATH" 2>/dev/null; then
        $SUDO install -D -m 0644 "$tmp" "$LSPMUX_UNIT_PATH"
        if have restorecon; then
            $SUDO restorecon "$LSPMUX_UNIT_PATH"
        fi
        log "installed $LSPMUX_UNIT_PATH"
        LSPMUX_CHANGED=1
    fi

    have systemctl || return 0
    $SUDO systemctl enable -q "$LSPMUX_UNIT"
    # Containers and chroots have no running systemd.
    [[ -d /run/systemd/system ]] || return 0
    $SUDO systemctl daemon-reload
    # A restart stops the running language servers, so only after a change.
    local action=start
    (( LSPMUX_CHANGED )) && action=restart
    $SUDO systemctl "$action" "$LSPMUX_UNIT" \
        || warn "lspmux: service did not $action; see systemctl status $LSPMUX_UNIT"
}

setup_lspmux() {
    install_lspmux
    write_lspmux_conf
    install_lspmux_service
}

# =============================================================================
# Node
# =============================================================================
readonly NODE_HOME="$PREFIX/lib/nodejs"

node_version() {
    if [[ "$DISTRO" == "amzn2" && "$ARCH" == "aarch64" ]]; then
        echo "$NODE_VERSION_AL2_AARCH64"
    else
        echo "$NODE_VERSION"
    fi
}

node_url() {
    local version="$1"
    if [[ "$OS" == "macos" ]]; then
        echo "https://nodejs.org/dist/v$version/node-v$version-darwin-arm64.tar.xz"
    elif [[ "$DISTRO" == "amzn2" && "$ARCH" == "x86_64" ]]; then
        # Official node 20 needs glibc 2.28; this build targets 2.17.
        echo "https://unofficial-builds.nodejs.org/download/release/v$version/node-v$version-linux-x64-glibc-217.tar.xz"
    elif [[ "$ARCH" == "x86_64" ]]; then
        echo "https://nodejs.org/dist/v$version/node-v$version-linux-x64.tar.xz"
    else
        echo "https://nodejs.org/dist/v$version/node-v$version-linux-arm64.tar.xz"
    fi
}

install_node() {
    local version
    version="$(node_version)"
    if ! is_current node "$version" "$PREFIX/bin/node"; then
        local dir
        dir="$(fetch_unpack "$(node_url "$version")")"
        $SUDO rm -rf "$NODE_HOME"
        $SUDO mkdir -p "$PREFIX/lib"
        $SUDO mv "$(unpacked_root "$dir")" "$NODE_HOME"
        local bin
        for bin in node npm npx corepack; do
            $SUDO ln -sfn "$NODE_HOME/bin/$bin" "$PREFIX/bin/$bin"
        done
        mark_current node "$version"
    fi
    # man looks next to PATH's directories, not in $NODE_HOME.
    $SUDO install -d "$MAN_DIR/man1"
    $SUDO ln -sfn "$NODE_HOME/share/man/man1/node.1" "$MAN_DIR/man1/node.1"

    is_current node-neovim "$NODE_NEOVIM_VERSION" "$PREFIX/bin/neovim-node-host" && return
    quiet run_root_env npm_config_update_notifier=false \
        "$PREFIX/bin/npm" install -g --quiet --no-fund --no-audit \
        --prefix "$PREFIX" "neovim@$NODE_NEOVIM_VERSION"
    mark_current node-neovim "$NODE_NEOVIM_VERSION"
}

# =============================================================================
# CodeLLDB
# =============================================================================
# Debug adapter for rustaceanvim/vimspector. The nvim config expects the
# unpacked vsix "extension" directory at this per-user path, inside the
# vimspector plugin checkout (vimspector's own gadget directory).
codelldb_dir() {
    local os="linux"
    [[ "$OS" == "macos" ]] && os="macos"
    echo "$HOME/.local/share/nvim/lazy/vimspector/gadgets/$os/CodeLLDB"
}

install_codelldb() {
    local dir version_file
    dir="$(codelldb_dir)"
    version_file="$dir/.bootstrap-version"
    if [[ -x "$dir/adapter/codelldb" && -f "$version_file" \
        && "$(cat "$version_file")" == "$CODELLDB_VERSION" ]]; then
        return
    fi

    local asset
    if [[ "$OS" == "macos" ]]; then
        asset="darwin-arm64"
    elif [[ "$ARCH" == "x86_64" ]]; then
        asset="linux-x64"
    else
        asset="linux-arm64"
    fi

    local vsix="$WORK_DIR/codelldb.vsix" unpack="$WORK_DIR/codelldb"
    fetch "$GITHUB/vadimcn/codelldb/releases/download/v$CODELLDB_VERSION/codelldb-$asset.vsix" "$vsix"
    mkdir -p "$unpack"
    unzip -q "$vsix" -d "$unpack"

    rm -rf "$dir"
    mkdir -p "$(dirname "$dir")"
    mv "$unpack/extension" "$dir"
    echo "$CODELLDB_VERSION" > "$version_file"
}

# =============================================================================
# Debuggers
# =============================================================================
# Debian's and Ubuntu's lldb 14 look for their Python module in
# /usr/lib/local/lib/python3.X/dist-packages (`lldb -P`); the package puts
# it in /usr/lib/llvm-14/lib/python3.X/dist-packages. Without a link, each
# start prints a traceback and `script` fails.
link_lldb_python() {
    local want major real
    want="$(lldb -P 2>/dev/null)" || return 0
    [[ -e "$want/lldb" ]] && return
    major="$(lldb --version 2>/dev/null | sed -n 's/.*lldb version \([0-9]*\).*/\1/p')"
    real="/usr/lib/llvm-$major/lib/${want##*/lib/}/lldb"
    if [[ ! -d "$real" ]]; then
        warn "lldb: no Python module in $real"
        return 0
    fi
    $SUDO mkdir -p "$want"
    $SUDO ln -sfn "$real" "$want/lldb"
}

# gdb and lldb with the repo's init files (.gdbinit sources .gdbinit.local
# and .gdb.py). AL2 has no lldb package. macOS: lldb comes with the Command
# Line Tools, which Homebrew needs; Homebrew's gdb does not run on Apple
# Silicon.
install_debuggers() {
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends gdb lldb
            link_lldb_python
            ;;
        fedora|rhel|amzn2023)
            $SUDO dnf install -y -q gdb lldb
            ;;
        amzn2)
            $SUDO yum install -y -q gdb
            warn "lldb: no package for Amazon Linux 2, skipping"
            ;;
        macos)
            warn "gdb: Homebrew's gdb does not run on Apple Silicon, skipping"
            ;;
    esac

    local file
    for file in .gdbinit .gdbinit.local .gdb.py .lldbinit; do
        link "$DOTFILES_DIR/$file" "$HOME/$file"
    done
}

# =============================================================================
# KVM / libvirt
# =============================================================================
# Local VMs (k3s and the like) with virsh, virt-install and qemu-img. The
# packages enable the daemon: Fedora and EL9 the modular sockets
# (virtqemud, virtnetworkd, ...), Debian and Ubuntu libvirtd. Group libvirt:
# qemu:///system without sudo (polkit rule); kvm: /dev/kvm, 0660 on Debian.
# Amazon Linux: no libvirt in AL2023, EC2 has no nested KVM; macOS: no KVM.
install_virt() {
    local gui=""
    { desktop_requested || desktop_apps_requested; } && gui="virt-manager"
    case "$DISTRO" in
        debian|ubuntu)
            local qemu="qemu-system-x86"
            [[ "$ARCH" == aarch64 ]] && qemu="qemu-system-arm qemu-efi-aarch64"
            # shellcheck disable=SC2086 # $qemu, $gui: words to split
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                $qemu qemu-utils libvirt-daemon-system libvirt-clients virtinst $gui
            ;;
        fedora|rhel)
            # libvirt-daemon-kvm: the QEMU driver only (libvirt adds Xen,
            # VirtualBox, ...); config-network: the NAT network "default".
            # shellcheck disable=SC2086 # $gui: may be empty
            $SUDO dnf install -y -q \
                libvirt-daemon-kvm libvirt-daemon-config-network virt-install qemu-img $gui
            ;;
        *)
            log "no KVM/libvirt on $DISTRO"
            return
            ;;
    esac
    add_user_to_group libvirt
    add_user_to_group kvm
}

# =============================================================================
# Python
# =============================================================================
readonly UV_SYSTEM_PYTHON_DIR="$PREFIX/share/uv/python"
readonly UV_SYSTEM_TOOL_DIR="$PREFIX/share/uv/tools"

install_python() {
    # Installs python3.X into PREFIX/bin for all users. System python untouched.
    run_root_env \
        UV_PYTHON_INSTALL_DIR="$UV_SYSTEM_PYTHON_DIR" \
        UV_PYTHON_BIN_DIR="$PREFIX/bin" \
        "$PREFIX/bin/uv" python install -q --no-cache "$PYTHON_VERSION"
}

# C++ reference pages from cppreference.com (nvim's <leader>K in C++
# buffers): a uv tool on install_python's Python, its command in
# $PREFIX/bin for all users. Pages are fetched on first use into
# ~/.cache/cppman (`cppman -c` caches all) and rendered with groff, which
# the slim images and macOS 13+ lack.
install_cppman() {
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends groff-base
            ;;
        amzn2)
            $SUDO yum install -y -q groff-base
            ;;
        amzn2023|fedora|rhel)
            $SUDO dnf install -y -q groff-base
            ;;
        macos)
            brew_install groff
            ;;
    esac
    is_current cppman "$CPPMAN_VERSION" "$PREFIX/bin/cppman" && return
    run_root_env \
        UV_TOOL_DIR="$UV_SYSTEM_TOOL_DIR" \
        UV_TOOL_BIN_DIR="$PREFIX/bin" \
        UV_PYTHON_INSTALL_DIR="$UV_SYSTEM_PYTHON_DIR" \
        "$PREFIX/bin/uv" tool install -q --no-cache --python "$PREFIX/bin/python$PYTHON_VERSION" "cppman==$CPPMAN_VERSION"
    mark_current cppman "$CPPMAN_VERSION"
}

setup_nvim_python() {
    local python="$PREFIX/bin/python$PYTHON_VERSION"
    [[ -x "$python" ]] || die "missing $python"
    uv venv -q --allow-existing --python "$python" "$NVIM_VENV"
    uv pip install -q --python "$NVIM_VENV/bin/python" "pynvim==$PYNVIM_VERSION"
}

# =============================================================================
# Configuration
# =============================================================================
lazygit_config_dir() {
    if [[ "$OS" == "macos" ]]; then
        echo "$HOME/Library/Application Support/lazygit"
    else
        echo "${XDG_CONFIG_HOME:-$HOME/.config}/lazygit"
    fi
}

tmux_conf_dir() {
    if [[ "$OS" == "macos" ]]; then
        echo "$DOTFILES_DIR/tmux/tmux_macOS_$TMUX_VERSION_MACOS"
    else
        echo "$DOTFILES_DIR/tmux/tmux_linux_$TMUX_VERSION_LINUX"
    fi
}

readonly VSNIP_INTERNAL_DIR="$HOME/.vsnip-internal"

# git's zdiff3 conflict style came in 2.35; older git (Ubuntu 22.04: 2.34)
# fails every merge on the value, even when a later one overrides it. So
# .gitconfig keeps diff3, and git/merge-zdiff3.gitconfig, which it includes
# after its [merge], is linked only where git has zdiff3; an older git
# drops the link again.
readonly GIT_ZDIFF3_MIN_VERSION="2.35"
readonly MERGE_ZDIFF3_LINK="$HOME/.config/git/merge-zdiff3.gitconfig"

link_merge_zdiff3() {
    local version
    version="$(git --version | awk '{print $3}')"
    if version_ge "$version" "$GIT_ZDIFF3_MIN_VERSION"; then
        link "$DOTFILES_DIR/git/merge-zdiff3.gitconfig" "$MERGE_ZDIFF3_LINK"
        return
    fi

    if [[ "$(readlink "$MERGE_ZDIFF3_LINK" 2>/dev/null || true)" == "$DOTFILES_DIR/git/merge-zdiff3.gitconfig" ]]; then
        rm -f "$MERGE_ZDIFF3_LINK"
    fi
}

# less key bindings (Bone 2). less 582+ reads the source file ~/.lesskey
# (and then ignores ~/.less); older less (AL2: 458) reads only the binary
# ~/.less, which lesskey compiles from the source. Fedora's less 6xx+ has
# no lesskey program.
readonly LESSKEY_SOURCE_MIN_VERSION=582

install_lesskey() {
    link "$DOTFILES_DIR/.lesskey" "$HOME/.lesskey"
    local version
    version="$(less --version 2>/dev/null | sed -n 's/^less \([0-9][0-9]*\).*/\1/p')"
    [[ -n "$version" ]] || { warn "less not found: key bindings not installed"; return 0; }
    if (( version < LESSKEY_SOURCE_MIN_VERSION )); then
        lesskey -o "$HOME/.less" "$HOME/.lesskey" >/dev/null \
            || warn "lesskey failed: less $version keeps its default keys"
    fi
}

link_dotfiles() {
    local d="$DOTFILES_DIR"

    link "$d/.zsh" "$HOME/.zsh"
    link "$d/.gitconfig" "$HOME/.gitconfig"
    link_merge_zdiff3
    link "$d/.gitignore_global" "$HOME/.gitignore_global"
    link "$d/.committemplate.txt" "$HOME/.committemplate.txt"

    # Only init.lua and the lockfile; the repo's .config/nvim holds legacy vim files.
    link "$d/.vim.init.lua" "$HOME/.config/nvim/init.lua"
    link "$d/lazy-lock.json" "$HOME/.config/nvim/lazy-lock.json"
    link "$d/.vsnip" "$HOME/.vsnip"
    # Snippets with internal code go here, outside the public repo. nvim
    # reads both directories; :VsnipOpen writes here.
    mkdir -p "$VSNIP_INTERNAL_DIR"
    chmod 0700 "$VSNIP_INTERNAL_DIR"

    link "$(tmux_conf_dir)/.tmux.conf" "$HOME/.tmux.conf"
    link "$d/.tmux/custom" "$HOME/.tmux/custom"

    link "$d/.config/yazi" "$HOME/.config/yazi"
    install_lesskey
    # The C-family formatters' defaults (nvim's <C-f>). A project's own
    # config is nearer and wins.
    link "$d/.clang-format" "$HOME/.clang-format"
    link "$d/.uncrustify.cfg" "$HOME/.uncrustify.cfg"
    if category_selected devtools; then
        link "$d/AppData/Roaming/lazygit/config.yml" "$(lazygit_config_dir)/config.yml"
    fi
    # fzf CTRL-T list cache, used by .zshrc.
    link "$d/bin/fzf-cache" "$HOME/bin/fzf-cache"
    # Clipboard for zsh (vi mode y/p, fzf's CTRL-Y): Wayland, X or tmux.
    # macOS has its own pbcopy and pbpaste.
    if [[ "$OS" == linux ]]; then
        link "$d/bin/pbcopy" "$HOME/bin/pbcopy"
        link "$d/bin/pbpaste" "$HOME/bin/pbpaste"
    fi
}

# =============================================================================
# Xorg / i3 desktop (opt-in)
# =============================================================================
# Fedora has everything. RHEL 9 gets i3 and friends from EPEL; RHEL 10
# ships no Xorg server or i3 at all.
readonly XORG_DISTROS=" debian ubuntu fedora rhel "
readonly RHEL_XORG_MAX_MAJOR=9

xorg_requested() {
    category_selected desktop
}

xorg_supported() {
    [[ "$XORG_DISTROS" == *" $DISTRO "* ]] || return 1
    if [[ "$DISTRO" == "rhel" && "$DISTRO_MAJOR" -gt "$RHEL_XORG_MAX_MAJOR" ]]; then
        return 1
    fi
}

# RHEL 10 and newer: no Xorg, i3 or sway in EL10 and EPEL 10 (2026-12), so
# desktop installs the apps only (setup_desktop_apps).
desktop_apps_only() {
    [[ "$DISTRO" == "rhel" && "$DISTRO_MAJOR" -gt "$RHEL_XORG_MAX_MAJOR" ]]
}

# Tools referenced by .xprofile and the i3 config. Versions
# matter little here, so the distro repositories are fine.
install_xorg_packages() {
    case "$DISTRO" in
        debian|ubuntu)
            # Debian only: Firefox (the ESR; Ubuntu 22.04's firefox package
            # installs the snap, which bootstrap leaves out) and EasyEffects
            # (not in Ubuntu 22.04, which has only PulseEffects).
            local debian_only=""
            [[ "$DISTRO" == "debian" ]] && debian_only="firefox-esr easyeffects"
            # shellcheck disable=SC2086 # $debian_only: words to split
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                xorg xinit x11-xserver-utils \
                i3 i3status suckless-tools i3lock xss-lock blueman arandr autorandr \
                alsa-utils pavucontrol brightnessctl xclip xinput rfkill cifs-utils smbclient btop remmina remmina-plugin-rdp picom lxpolkit jq \
                maim dunst playerctl libnotify-bin ffmpeg slop pulseaudio-utils \
                feh vlc okular $debian_only \
                xrdp xorgxrdp syncthing \
                kbd console-data console-setup
            ;;
        fedora)
            # firewall-config (Fedora only) is the GUI for firewalld, its
            # default firewall; on Debian/Ubuntu it would pull in and start
            # firewalld in place of their own setup.
            # gobject-introspection has the xlib typelib blueman-applet
            # imports; the blueman package does not depend on it. arandr
            # imports GTK 3 but does not depend on gtk3 either. ffmpeg,
            # slop and pactl: ~/bin/screenshot --video; ffmpeg by path, as
            # in install_wayland_packages.
            $SUDO dnf install -y -q \
                xorg-x11-server-Xorg xorg-x11-xinit xset xsetroot setxkbmap xmodmap xrandr \
                i3 i3status dmenu i3lock xss-lock blueman gobject-introspection copyq \
                arandr autorandr gtk3 \
                alsa-utils pavucontrol brightnessctl xclip xinput picom cifs-utils samba-client btop remmina remmina-plugins-rdp firewall-config lxpolkit jq xrdp xorgxrdp-glamor syncthing easyeffects kbd terminus-fonts-console \
                maim dunst playerctl libnotify /usr/bin/ffmpeg slop /usr/bin/pactl \
                feh vlc okular firefox
            ;;
        rhel)
            enable_epel
            # xss-lock, blueman, arandr, autorandr, picom, lxpolkit,
            # syncthing and easyeffects are not packaged for EL9; .xprofile
            # tolerates their absence. Without them there is no lock before
            # suspend, no Bluetooth GUI, no saved monitor layouts, no polkit
            # password prompt, no file sync and no speaker preset; ~/bin/pwr
            # still locks. feh is not in EPEL 9 either, nor ffmpeg (no screen
            # recording: ~/bin/screenshot --video).
            $SUDO dnf install -y -q \
                xorg-x11-server-Xorg xorg-x11-xinit xset xsetroot setxkbmap xmodmap \
                i3 i3status dmenu i3lock copyq \
                alsa-utils pavucontrol brightnessctl xclip xorg-x11-server-utils cifs-utils samba-client btop remmina remmina-plugins-rdp jq xrdp xorgxrdp-glamor kbd terminus-fonts-console \
                maim playerctl libnotify \
                vlc okular firefox
            ;;
    esac
    install_copyq_deb
}

# CopyQ ignores clipboard data marked secret by password managers
# (x-kde-passwordManagerHint, KeePassXC) only since 8.0.0. Older releases
# (Debian 12, Ubuntu 22.04) would keep passwords in their history.
readonly COPYQ_MIN_VERSION="8.0.0"

install_copyq_deb() {
    [[ "$DISTRO" == "debian" || "$DISTRO" == "ubuntu" ]] || return 0
    local version
    version="$(apt-cache policy copyq | sed -n 's/^ *Candidate: \([0-9.]*\).*/\1/p')"
    if [[ -z "$version" ]] || ! version_ge "$version" "$COPYQ_MIN_VERSION"; then
        warn "copyq: ${version:-no} package older than $COPYQ_MIN_VERSION, skipping (it would store passwords)"
        return
    fi
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
        -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold copyq
}

# One nightly .deb serves Debian 12 and Ubuntu 22.04 and newer releases of
# the same family, since glibc only grows.
wezterm_deb_asset() {
    local arch_suffix=""
    [[ "$ARCH" == "aarch64" ]] && arch_suffix=".arm64"
    case "$DISTRO" in
        debian) echo "wezterm-$WEZTERM_RELEASE.Debian12$arch_suffix.deb" ;;
        ubuntu) echo "wezterm-$WEZTERM_RELEASE.Ubuntu22.04$arch_suffix.deb" ;;
        *)      die "wezterm: no .deb for $DISTRO" ;;
    esac
}

install_wezterm_deb() {
    local asset pkg version
    asset="$(wezterm_deb_asset)"
    pkg="$WORK_DIR/$asset"
    fetch "$GITHUB/wezterm/wezterm/releases/download/$WEZTERM_RELEASE/$asset" "$pkg"
    version="$(dpkg-deb -f "$pkg" Version)"
    is_current wezterm "$version" "/usr/bin/wezterm" && return

    # apt resolves the file's dependencies; dpkg -i would not.
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
        -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold --allow-downgrades "$pkg"
    mark_current wezterm "$version"
}

# Fedora resolves its copr chroot itself. RHEL clones report their own name
# (rocky, almalinux) and must be told the rhel-<major> chroot explicitly.
install_wezterm_copr() {
    local chroot=()
    [[ "$DISTRO" == "rhel" ]] && chroot=("rhel-$DISTRO_MAJOR-$ARCH")

    $SUDO dnf install -y -q dnf-plugins-core
    quiet $SUDO dnf copr enable -y "$WEZTERM_COPR" "${chroot[@]+"${chroot[@]}"}"
    # The copr tracks upstream; dnf upgrades in place when a newer build exists.
    quiet $SUDO dnf install -y -q --allowerasing wezterm
    quiet $SUDO dnf upgrade -y -q --allowerasing wezterm

    # The copr build reports the rpm version verbatim (underscores).
    mark_current wezterm "$(rpm -q --qf '%{VERSION}' wezterm)"
}

# Second terminal next to wezterm (wezterm stays $mod+Return). The config
# is shared with macOS (linked by hand there); ghostty/linux.conf, linked
# next to it only here, sets wezterm's keys and the window settings.
install_ghostty() {
    if [[ "$DISTRO" != fedora ]]; then
        warn "ghostty: no package for $DISTRO, skipping"
        return
    fi
    $SUDO dnf install -y -q dnf-plugins-core
    quiet $SUDO dnf copr enable -y "$GHOSTTY_COPR"
    quiet $SUDO dnf install -y -q ghostty
    quiet $SUDO dnf upgrade -y -q ghostty
    mark_current ghostty "$(rpm -q --qf '%{VERSION}' ghostty)"

    local d="$DOTFILES_DIR" dir="${XDG_CONFIG_HOME:-$HOME/.config}/ghostty"
    mkdir -p "$dir"
    link "$d/.config/ghostty/config" "$dir/config"
    link "$d/.config/ghostty/themes" "$dir/themes"
    link "$d/ghostty/linux.conf" "$dir/linux.conf"
}

# Third terminal (Alacritty), being evaluated next to wezterm, which stays
# $mod+Return. The build needs the font and xcb headers (alacritty's
# INSTALL.md); one binary has both the X11 and the Wayland backend.
install_alacritty_deps() {
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                cmake g++ pkg-config libfontconfig1-dev libxcb-xfixes0-dev libxkbcommon-dev python3
            ;;
        fedora|rhel)
            $SUDO dnf install -y -q \
                cmake gcc-c++ freetype-devel fontconfig-devel libxcb-devel libxkbcommon-devel
            ;;
    esac
}

# The config: .config/alacritty/alacritty.toml is shared with macOS, so the
# directory is not linked as a whole: alacritty/linux.toml goes next to it
# only here. ~/bin/alacritty-theme (user unit alacritty-theme.service, in
# every graphical session) points the imported theme link at the desktop's
# light or dark scheme; the first link is made here, so Alacritty watches
# it from its first start.
# Built from the crate with patches/alacritty-touchpad-scroll.patch: 0.17
# drops scrolling.multiplier for programs that read the mouse (Claude Code,
# nvim, less), and with sway's touchpad scroll_factor 0.1 a swipe there was
# a report or two. The patch keeps it for touchpad (pixel) deltas; a wheel
# notch stays one report. The stamp names the patch, so a machine with the
# plain build rebuilds once.
readonly ALACRITTY_PATCH="touchpad-scroll"

install_alacritty() {
    local stamp="$ALACRITTY_VERSION+$ALACRITTY_PATCH"
    if ! is_current alacritty "$stamp" "$PREFIX/bin/alacritty"; then
        install_alacritty_deps
        local src
        src="$(fetch_unpack "https://static.crates.io/crates/alacritty/alacritty-$ALACRITTY_VERSION.crate")"
        src="$(unpacked_root "$src")"
        patch -d "$src" -p1 -s < "$DOTFILES_DIR/patches/alacritty-$ALACRITTY_PATCH.patch" ||
            die "alacritty: patch does not apply to $ALACRITTY_VERSION"
        export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
        quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
            --root "$WORK_DIR/alacritty" --path "$src"
        install_bin "$WORK_DIR/alacritty/bin/alacritty" alacritty

        # Desktop entry and icon (Icon=Alacritty) from the crate.
        $SUDO install -D -m 0644 "$src/extra/linux/Alacritty.desktop" "$PREFIX/share/applications/Alacritty.desktop"
        $SUDO install -D -m 0644 "$src/extra/logo/alacritty-term.svg" "$PREFIX/share/icons/hicolor/scalable/apps/Alacritty.svg"
        mark_current alacritty "$stamp"
    fi

    local d="$DOTFILES_DIR" dir="${XDG_CONFIG_HOME:-$HOME/.config}/alacritty"
    mkdir -p "$dir"
    link "$d/.config/alacritty/alacritty.toml" "$dir/alacritty.toml"
    link "$d/.config/alacritty/themes" "$dir/themes"
    link "$d/alacritty/linux.toml" "$dir/linux.toml"
    link "$d/bin/alacritty-theme" "$HOME/bin/alacritty-theme"
    link "$d/.config/systemd/user/alacritty-theme.service" "$HOME/.config/systemd/user/alacritty-theme.service"
    "$HOME/bin/alacritty-theme" apply
    if have systemctl; then
        systemctl --user enable -q alacritty-theme.service
        if systemctl --user show-environment >/dev/null 2>&1; then
            systemctl --user daemon-reload
        fi
    fi
}

# Game-stream host for remote desktop with Moonlight (VA-API/NVENC encoding).
# Not started or opened in the firewall: start it from the launcher (its
# systemd user unit), pair in its web UI. The unit runs ~/bin/sunshine-session,
# which picks the capture settings of the session (sway or X).
install_sunshine() {
    local d="$DOTFILES_DIR" dropin=app-dev.lizardbyte.app.Sunshine.service.d/session.conf
    $SUDO dnf install -y -q dnf-plugins-core
    quiet $SUDO dnf copr enable -y "$SUNSHINE_COPR"
    quiet $SUDO dnf install -y -q Sunshine
    quiet $SUDO dnf upgrade -y -q Sunshine
    link "$d/bin/sunshine-session" "$HOME/bin/sunshine-session"
    link "$d/bin/sunshine-pin" "$HOME/bin/sunshine-pin"
    link "$d/.config/systemd/user/$dropin" "$HOME/.config/systemd/user/$dropin"
    if systemctl --user show-environment >/dev/null 2>&1; then
        systemctl --user daemon-reload
    fi
}

# Key remapper below the keymap; the config swaps left Alt and Ctrl. Runs as
# the user from ~/.xprofile, which needs read access to the event devices
# and write access to uinput.
readonly XREMAP_UDEV_RULE="/etc/udev/rules.d/99-xremap-uinput.rules"
readonly XREMAP_INPUT_GROUP="input"

install_xremap() {
    if ! is_current xremap "$XREMAP_VERSION" "$PREFIX/bin/xremap"; then
        local dir
        dir="$(fetch_unpack "$GITHUB/xremap/xremap/releases/download/v$XREMAP_VERSION/xremap-linux-$ARCH-x11.zip")"
        install_bin_from "$dir" xremap
        mark_current xremap "$XREMAP_VERSION"
    fi

    local rule='KERNEL=="uinput", GROUP="input", TAG+="uaccess", MODE:="0660", OPTIONS+="static_node=uinput"'
    if [[ "$(cat "$XREMAP_UDEV_RULE" 2>/dev/null)" != "$rule" ]]; then
        $SUDO install -d /etc/udev/rules.d /etc/modules-load.d
        echo "$rule" | $SUDO tee "$XREMAP_UDEV_RULE" >/dev/null
        echo uinput | $SUDO tee /etc/modules-load.d/uinput.conf >/dev/null
        # Best effort without a reboot; udev may be absent in containers.
        $SUDO modprobe uinput 2>/dev/null || true
        $SUDO udevadm control --reload-rules 2>/dev/null || true
        $SUDO udevadm trigger 2>/dev/null || true
    fi
    add_user_to_group "$XREMAP_INPUT_GROUP"
}

# NetworkManager GUI; no distro packages it, so cargo builds it. Build needs
# the fontconfig and xkbcommon headers. At start it loads Vulkan for
# rendering; mesa has the Intel and AMD drivers and a CPU fallback.
readonly NMRS_GUI_DESKTOP="$PREFIX/share/applications/nmrs.desktop"

install_nmrs_gui_deps() {
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                libfontconfig-dev libxkbcommon-dev libxkbcommon-x11-dev libvulkan1 mesa-vulkan-drivers
            ;;
        fedora|rhel)
            $SUDO dnf install -y -q \
                fontconfig-devel libxkbcommon-devel libxkbcommon-x11-devel vulkan-loader mesa-vulkan-drivers
            ;;
    esac
}

install_nmrs_gui() {
    is_current nmrs-gui "$NMRS_GUI_VERSION" "$PREFIX/bin/nmrs-gui" && return

    install_nmrs_gui_deps
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
        --root "$WORK_DIR/nmrs-gui" "nmrs-gui@$NMRS_GUI_VERSION"
    install_bin "$WORK_DIR/nmrs-gui/bin/nmrs-gui" nmrs-gui

    # The desktop entry lets i3-dmenu-desktop list it. cargo keeps the
    # unpacked crate in its registry.
    local src
    src="$(find "$CARGO_HOME_DIR/registry/src" -mindepth 2 -maxdepth 2 -type d \
        -name "nmrs-gui-$NMRS_GUI_VERSION" | head -n 1)"
    [[ -f "$src/nmrs.desktop" ]] || die "nmrs-gui: nmrs.desktop not found in the cargo registry"
    $SUDO install -D -m 0644 "$src/nmrs.desktop" "$NMRS_GUI_DESKTOP"
    mark_current nmrs-gui "$NMRS_GUI_VERSION"
}

# Window hints for $mod+q in i3. No distro packages it, so cargo builds it.
# cairo-rs links cairo-gobject. With the expat and freetype headers, the font
# crates do not build their own copies with cmake.
install_wmfocus_deps() {
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                libcairo2-dev libfontconfig-dev libfreetype-dev libexpat1-dev
            ;;
        fedora|rhel)
            $SUDO dnf install -y -q \
                cairo-gobject-devel fontconfig-devel freetype-devel expat-devel
            ;;
    esac
}

install_wmfocus() {
    is_current wmfocus "$WMFOCUS_VERSION" "$PREFIX/bin/wmfocus" && return

    install_wmfocus_deps
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked --features i3 \
        --root "$WORK_DIR/wmfocus" "wmfocus@$WMFOCUS_VERSION"
    install_bin "$WORK_DIR/wmfocus/bin/wmfocus" wmfocus
    mark_current wmfocus "$WMFOCUS_VERSION"
}

# eww: the status bar in place of i3bar and swaybar (~/bin/bar,
# ~/.config/eww), with tooltips on hover. One binary for X11 and Wayland
# (gtk-layer-shell >= 0.6); libdbusmenu-gtk3 for its tray. jq (packages)
# for the bar scripts.
install_eww_deps() {
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                libgtk-3-dev libdbusmenu-gtk3-dev libgtk-layer-shell-dev
            ;;
        fedora|rhel)
            $SUDO dnf install -y -q gtk3-devel libdbusmenu-gtk3-devel gtk-layer-shell-devel
            ;;
    esac
}

# Names the backends: an earlier X11-only build is rebuilt.
readonly EWW_STAMP="$EWW_REF+wayland"

install_eww() {
    is_current eww "$EWW_STAMP" "$PREFIX/bin/eww" && return

    install_eww_deps
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
        --git "$GITHUB/elkowar/eww" --rev "$EWW_REF" \
        --root "$WORK_DIR/eww" eww
    install_bin "$WORK_DIR/eww/bin/eww" eww
    mark_current eww "$EWW_STAMP"
}

# Idle lock and suspend (.xprofile), except while audio plays or a window
# is fullscreen: Firefox's idle inhibit reaches nothing in i3. Links libxcb
# (screensaver extension) and libpulse (--not-when-audio). caffeinate stops
# its timers through xidlehook-client.
install_xidlehook_deps() {
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                libxcb1-dev libxcb-screensaver0-dev libpulse-dev
            ;;
        fedora|rhel)
            $SUDO dnf install -y -q libxcb-devel pulseaudio-libs-devel
            ;;
    esac
}

install_xidlehook() {
    # One crate, two binaries: a missing client installs both again.
    [[ -x "$PREFIX/bin/xidlehook-client" ]] &&
        is_current xidlehook "$XIDLEHOOK_VERSION" "$PREFIX/bin/xidlehook" && return

    install_xidlehook_deps
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
        --root "$WORK_DIR/xidlehook" "xidlehook@$XIDLEHOOK_VERSION"
    install_bin "$WORK_DIR/xidlehook/bin/xidlehook" xidlehook
    install_bin "$WORK_DIR/xidlehook/bin/xidlehook-client" xidlehook-client
    mark_current xidlehook "$XIDLEHOOK_VERSION"
}

# RRandR: monitor layout GUI like arandr, plus the refresh rate. Needs GTK
# >= 4.6 and pango >= 1.50 (EL9 has 1.48: not built there); the build
# compiles its resources (glib-compile-resources) and
# translations (msgfmt).
install_rrandr_deps() {
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
                libgtk-4-dev libglib2.0-dev-bin gettext
            ;;
        fedora)
            $SUDO dnf install -y -q gtk4-devel glib2-devel gettext
            ;;
    esac
}

install_rrandr() {
    is_current rrandr "$RRANDR_REF" "$PREFIX/bin/rrandr" && return

    install_rrandr_deps
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
        --git "$GITHUB/brofi/rrandr" --rev "$RRANDR_REF" \
        --root "$WORK_DIR/rrandr" rrandr
    install_bin "$WORK_DIR/rrandr/bin/rrandr" rrandr
    mark_current rrandr "$RRANDR_REF"
}

# Console font matching the display scale, applied at boot. The Terminus
# console fonts come in the four sizes the scales need.
readonly CONSOLE_FONT_BASE_PX=16
readonly KMSCON_CONF="/etc/kmscon/kmscon.conf"
readonly KMSCON_CONF_MARKER="# Written by bootstrap.sh; edit the dotfiles instead."
# kmscon's colors (libtsm's built-in Solarized; solarized-white is light) and
# font. PragmataPro is commercial: used only where fontconfig finds it. The
# Mono variant: the console does no shaping, so ligatures cannot render.
readonly KMSCON_PALETTE="solarized"
readonly KMSCON_FONT="PragmataPro Mono"

# The managed kmscon.conf for a font size in pixels. no-mouse: no mouse
# pointer or selection on the console (the user's choice).
kmscon_conf() {
    printf '%s\nfont-size=%s\npalette=%s\nno-mouse\n' "$KMSCON_CONF_MARKER" "$1" "$KMSCON_PALETTE"
    if [[ -n "$(fc-list ":family=$KMSCON_FONT" 2>/dev/null)" ]]; then
        printf 'font-name=%s\n' "$KMSCON_FONT"
    fi
}

# The consoles swap left Ctrl and Alt, as the sessions do (xremap in X,
# xkb_options in sway). kmscon takes its whole keymap from localed (bin/kb
# sets the layout there, with the same option) and none of it when
# kmscon.conf sets any xkb- option, so the option goes into localed's X11
# options, keeping its layout, model and variant. They are also the X
# server's defaults: .xprofile and kb replace them in X sessions.
readonly CONSOLE_XKB_OPTIONS="ctrl:swap_lalt_lctl"

kmscon_swap_ctrl_alt() {
    have localectl || return 0
    local status layout model variant options
    status="$(localectl status 2>/dev/null)" || { warn "kmscon: localed not reachable, Ctrl/Alt not swapped"; return 0; }
    layout="$(sed -n 's/^ *X11 Layout: //p' <<<"$status")"
    model="$(sed -n 's/^ *X11 Model: //p' <<<"$status")"
    variant="$(sed -n 's/^ *X11 Variant: //p' <<<"$status")"
    options="$(sed -n 's/^ *X11 Options: //p' <<<"$status")"
    if [[ -z "$layout" || "$layout" == n/a ]]; then
        warn "kmscon: no X11 layout in localed (run kb --console bone2), Ctrl/Alt not swapped"
        return 0
    fi
    [[ "$options" == "$CONSOLE_XKB_OPTIONS" ]] && return 0
    $SUDO localectl --no-convert set-x11-keymap "$layout" "$model" "$variant" "$CONSOLE_XKB_OPTIONS" \
        || { warn "kmscon: localectl failed, Ctrl/Alt not swapped"; return 0; }
    log "console: left Ctrl and Alt swapped ($layout${variant:+($variant)})"
}

# xrdp: a remote desktop session of its own next to the local one
# (~/.xsession starts i3; .xprofile handles XRDP_SESSION). Firewall ports
# are left closed, as for Sunshine. xrdp parses network input before any
# login: xrdp 0.10 (Fedora, EPEL) runs it as root unless runtime_user and
# runtime_group are set in xrdp.ini ("You are running xrdp as uid=0"); the
# packages ship them commented out, with the xrdp user, the key readable by
# group xrdp and sesman's SessionSockdirGroup=xrdp already in place.
# Debian and Ubuntu (0.9) run it as User=xrdp from the unit.
readonly XRDP_RUNTIME_USER="xrdp"
readonly XRDP_INI="/etc/xrdp/xrdp.ini"

# Sets runtime_user and runtime_group in [Globals] of the xrdp.ini at $1.
# Returns 0 when it changed the file.
xrdp_drop_privileges() {
    local ini="$1" key changed=1
    # Group first: a missing key goes right after [Globals], user above it.
    for key in runtime_group runtime_user; do
        $SUDO grep -qx "$key=$XRDP_RUNTIME_USER" "$ini" && continue
        if $SUDO grep -qE "^#?[[:space:]]*$key=" "$ini"; then
            $SUDO sed -i -E "s|^#?[[:space:]]*$key=.*|$key=$XRDP_RUNTIME_USER|" "$ini"
        else
            $SUDO sed -i "/^\[Globals\]/a $key=$XRDP_RUNTIME_USER" "$ini"
        fi
        changed=0
    done
    return "$changed"
}

install_xrdp() {
    local changed=0
    case "$DISTRO" in
        fedora|rhel)
            if xrdp_drop_privileges "$XRDP_INI"; then
                changed=1
                if have restorecon; then
                    $SUDO restorecon "$XRDP_INI"
                fi
                log "xrdp runs as $XRDP_RUNTIME_USER"
            fi
            ;;
    esac
    $SUDO systemctl enable -q xrdp.service
    if [[ -d /run/systemd/system ]]; then
        if [[ "$changed" -eq 1 ]]; then
            $SUDO systemctl restart xrdp.service
        else
            $SUDO systemctl start xrdp.service
        fi
    fi
}

# Set KEY=value in a shell-style config file, replacing or appending.
set_config_var() {
    local file="$1" key="$2" value="$3"
    if $SUDO grep -q "^$key=" "$file" 2>/dev/null; then
        $SUDO sed -i "s|^$key=.*|$key=$value|" "$file"
    else
        echo "$key=$value" | $SUDO tee -a "$file" >/dev/null
    fi
}

configure_console_font() {
    local scale="$1" px
    px="$(awk "BEGIN { print int($CONSOLE_FONT_BASE_PX * $scale) }")"

    case "$DISTRO" in
        debian|ubuntu)
            # console-setup.service renders this on boot; Terminus is bundled.
            set_config_var /etc/default/console-setup FONTFACE '"Terminus"'
            set_config_var /etc/default/console-setup FONTSIZE "\"$((px / 2))x$px\""
            ;;
        fedora|rhel)
            # systemd-vconsole-setup applies FONT on boot; ter-1NNn is Terminus
            # normal weight at NN pixels.
            set_config_var /etc/vconsole.conf FONT "ter-1${px}n"
            ;;
    esac
    log "console font: Terminus ${px}px (${scale}x)"

    # kmscon (Fedora 45+) renders with freetype and takes a pixel size; it
    # also gets the palette and font (kmscon_conf). Only a file written by
    # this script is replaced.
    [[ -d "$(dirname "$KMSCON_CONF")" ]] || return 0
    kmscon_swap_ctrl_alt
    if [[ -f "$KMSCON_CONF" ]] && ! head -n 1 "$KMSCON_CONF" | grep -qxF "$KMSCON_CONF_MARKER"; then
        warn "kmscon: $KMSCON_CONF exists and is not managed; set font-size=$px yourself"
        return
    fi
    kmscon_conf "$px" | $SUDO tee "$KMSCON_CONF" >/dev/null
    log "kmscon font-size=$px palette=$KMSCON_PALETTE"
}

# Server-side input defaults; they also cover devices added after login.
readonly XORG_CONF_DIR="/etc/X11/xorg.conf.d"

install_xorg_conf() {
    local src dst
    for src in "$DOTFILES_DIR"/xorg-conf/*.conf; do
        dst="$XORG_CONF_DIR/$(basename "$src")"
        cmp -s "$src" "$dst" 2>/dev/null && continue
        $SUDO install -D -m 0644 "$src" "$dst"
        log "installed $dst"
    done
}

# Lid close suspends. logind reads the file only at start.
readonly LOGIND_CONF_NAME="50-lid-suspend.conf"
readonly LOGIND_CONF_DIR="/etc/systemd/logind.conf.d"

# sshd accepts LC_COLOR_SCHEME, the light/dark setting the ssh wrapper in
# .zshrc sends; tmux and nvim on this machine follow it. Only where sshd
# reads sshd_config.d (not AL2) and sshd is installed.
readonly SSHD_CONF_NAME="50-color-scheme.conf"
readonly SSHD_CONF_DIR="/etc/ssh/sshd_config.d"

install_sshd_conf() {
    [[ "$OS" == "linux" ]] || return 0
    # Root only: Fedora/EL keep sshd_config at mode 600.
    if ! $SUDO grep -qE "^Include .*sshd_config\.d" /etc/ssh/sshd_config 2>/dev/null; then
        log "sshd: no sshd_config.d; LC_COLOR_SCHEME not accepted"
        return
    fi
    local src="$DOTFILES_DIR/sshd-conf/$SSHD_CONF_NAME" dst="$SSHD_CONF_DIR/$SSHD_CONF_NAME"
    # sshd_config.d is root-only (0700) on Fedora/EL.
    $SUDO cmp -s "$src" "$dst" 2>/dev/null && return
    $SUDO install -D -m 0644 "$src" "$dst"
    if have restorecon; then
        $SUDO restorecon "$dst"
    fi
    # sshd is sshd.service on Fedora/EL, ssh.service on Debian/Ubuntu.
    if [[ -d /run/systemd/system ]]; then
        $SUDO systemctl try-reload-or-restart sshd.service ssh.service 2>/dev/null || true
    fi
    log "installed $dst"
}

# EPEL and CRB (EL9): mosh (basic) and the desktop packages.
enable_epel() {
    $SUDO dnf install -y -q epel-release
    $SUDO dnf config-manager --set-enabled crb
}

# amazon-linux-extras exit code of `install` for a topic not in the catalog.
readonly ALX_TOPIC_NOT_FOUND=4

# mosh client and server. Distro packages: EPEL on EL9, EPEL 7 through
# amazon-linux-extras on AL2. AL2023 has neither a package nor EPEL.
install_mosh() {
    local rc=0
    case "$DISTRO" in
        debian|ubuntu)
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends mosh
            ;;
        fedora)
            $SUDO dnf install -y -q mosh
            ;;
        rhel)
            enable_epel
            $SUDO dnf install -y -q mosh
            ;;
        amzn2)
            have amazon-linux-extras || $SUDO yum install -y -q amazon-linux-extras
            # The internal AL2 build's catalog has no epel topic.
            $SUDO amazon-linux-extras install -y -q epel >/dev/null || rc=$?
            if (( rc == ALX_TOPIC_NOT_FOUND )); then
                warn "mosh: no epel topic in amazon-linux-extras, skipping"
                return 0
            fi
            (( rc == 0 )) || die "amazon-linux-extras install epel failed (exit $rc)"
            $SUDO yum install -y -q mosh
            ;;
        amzn2023)
            warn "mosh: no package for Amazon Linux 2023, skipping"
            ;;
        macos)
            brew_install mosh
            ;;
    esac
}

# ssh and mosh logins on trusted networks: sshd enabled, the ssh and mosh
# services allowed in firewalld's home zone. Only where firewalld manages zones (Fedora, EL).
enable_sshd_home() {
    have firewall-cmd || return 0
    if [[ ! -x /usr/sbin/sshd ]]; then
        $SUDO dnf install -y -q openssh-server
    fi
    $SUDO systemctl enable -q sshd.service
    if [[ -d /run/systemd/system ]]; then
        $SUDO systemctl start sshd.service
    fi
    # mosh: firewalld's service, UDP 60000-61000.
    local service
    for service in ssh mosh; do
        if $SUDO firewall-cmd --state >/dev/null 2>&1; then
            if ! $SUDO firewall-cmd --permanent --zone=home --query-service="$service" >/dev/null; then
                $SUDO firewall-cmd -q --permanent --zone=home --add-service="$service"
                $SUDO firewall-cmd -q --zone=home --add-service="$service"
                log "firewalld: $service allowed in zone home"
            fi
        elif ! $SUDO firewall-offline-cmd --zone=home --query-service="$service" >/dev/null 2>&1; then
            $SUDO firewall-offline-cmd --zone=home --add-service="$service" >/dev/null
            log "firewalld: $service allowed in zone home"
        fi
    done
}

install_logind_conf() {
    local src="$DOTFILES_DIR/logind-conf/$LOGIND_CONF_NAME" dst="$LOGIND_CONF_DIR/$LOGIND_CONF_NAME"
    cmp -s "$src" "$dst" 2>/dev/null && return
    $SUDO install -D -m 0644 "$src" "$dst"
    log "installed $dst; applies after a reboot"
}

# Screen locker PAM (pam-conf/<locker>): the password before the
# fingerprint. The packages' "auth include login" reaches system-auth, which
# runs pam_fprintd first, so a typed password waited up to 30 s for a finger.
readonly PAM_CONF_DIR="/etc/pam.d"

install_lock_pam() {
    local name="$1"
    local src="$DOTFILES_DIR/pam-conf/$name" dst="$PAM_CONF_DIR/$name"
    cmp -s "$src" "$dst" 2>/dev/null && return
    $SUDO install -D -m 0644 "$src" "$dst"
    if have restorecon; then
        $SUDO restorecon "$dst"
    fi
    log "installed $dst"
}

# NVIDIA power options (modprobe-conf/nvidia-power.conf): S0ix and saved
# video memory, so the GPU powers off in suspend. Only where an NVIDIA
# display controller (PCI class 0x03xxxx) exists. The saved video memory
# needs the driver's suspend units: enabled where the driver ships them
# (RPM Fusion: xorg-x11-drv-nvidia-power).
readonly NVIDIA_MODPROBE_CONF_NAME="nvidia-power.conf"
readonly MODPROBE_CONF_DIR="/etc/modprobe.d"
readonly PCI_DEVICES_DIR="/sys/bus/pci/devices"
readonly SYSTEMD_UNIT_DIR="/usr/lib/systemd/system"

has_nvidia_gpu() {
    local dev
    for dev in "$PCI_DEVICES_DIR"/*; do
        [[ "$(cat "$dev/vendor" 2>/dev/null)" == 0x10de ]] || continue
        [[ "$(cat "$dev/class" 2>/dev/null)" == 0x03* ]] && return 0
    done
    return 1
}

# A modprobe-conf/ file as a root copy in modprobe.d; it applies when its
# module loads next (after a reboot).
install_modprobe_conf() {
    local name="$1" src="$DOTFILES_DIR/modprobe-conf/$1" dst="$MODPROBE_CONF_DIR/$1"
    if ! cmp -s "$src" "$dst" 2>/dev/null; then
        $SUDO install -D -m 0644 "$src" "$dst"
        log "installed $dst; applies after a reboot"
    fi
    # Also for a current file: one made by hand (cp or mv from $HOME) keeps
    # user_home_t, which systemd-modules-load may not read.
    if have restorecon; then
        $SUDO restorecon "$dst"
    fi
}

install_nvidia_power() {
    has_nvidia_gpu || return 0
    install_modprobe_conf "$NVIDIA_MODPROBE_CONF_NAME"
    local unit units=()
    for unit in nvidia-suspend.service nvidia-resume.service nvidia-hibernate.service; do
        [[ -e "$SYSTEMD_UNIT_DIR/$unit" ]] && units+=("$unit")
    done
    if ((${#units[@]})); then
        $SUDO systemctl enable "${units[@]}"
    fi
}

# systemd-sleep runs the hooks in this directory before and after every sleep.
# power-button-wake: only the power button wakes from suspend or hibernation.
# vmware-suspend: suspends running VMware VMs, which run slow after a resume.
readonly SLEEP_HOOK_NAMES=(power-button-wake vmware-suspend)
readonly SLEEP_HOOK_DIR="/usr/lib/systemd/system-sleep"

install_sleep_hook() {
    local name src dst
    for name in "${SLEEP_HOOK_NAMES[@]}"; do
        src="$DOTFILES_DIR/system-sleep/$name"
        dst="$SLEEP_HOOK_DIR/$name"
        cmp -s "$src" "$dst" 2>/dev/null && continue
        $SUDO install -D -m 0755 "$src" "$dst"
        # SELinux: label for the target path, not the home directory source.
        if have restorecon; then
            $SUDO restorecon "$dst"
        fi
        log "installed $dst"
    done
}

# lightdm on Fedora and EL runs the session through /etc/X11/xinit/Xsession,
# which sources xinitrc.d but not ~/.xprofile, so the idle lock, xremap and
# the rest of .xprofile never start. This drop-in sources it.
readonly XPROFILE_HOOK_NAME="90-xprofile.sh"
readonly XPROFILE_HOOK_DIR="/etc/X11/xinit/xinitrc.d"

install_xprofile_hook() {
    [[ "$DISTRO" == "fedora" || "$DISTRO" == "rhel" ]] || return 0
    local src="$DOTFILES_DIR/xinitrc-d/$XPROFILE_HOOK_NAME" dst="$XPROFILE_HOOK_DIR/$XPROFILE_HOOK_NAME"
    cmp -s "$src" "$dst" 2>/dev/null && return
    $SUDO install -D -m 0755 "$src" "$dst"
    if have restorecon; then
        $SUDO restorecon "$dst"
    fi
    log "installed $dst; applies at the next login"
}

# Power modes for `pwr performance|balanced|battery` and the i3 bar: tuned
# with its power-profiles-daemon API (tuned-ppd), Fedora's default since 41.
# power-mode-auto picks performance on AC and battery mode on battery. It
# runs as root, so it is a root-owned copy, not a link into the home.
readonly POWER_MODE_FILES=(
    "power-mode-auto:/usr/local/libexec/power-mode-auto:0755"
    "power-mode-auto.service:/etc/systemd/system/power-mode-auto.service:0644"
    "90-power-mode-auto.rules:/etc/udev/rules.d/90-power-mode-auto.rules:0644"
)
readonly POWER_MODE_UNITS=(tuned.service tuned-ppd.service power-mode-auto.service)

install_power_modes() {
    [[ "$DISTRO" == "fedora" || "$DISTRO" == "rhel" ]] || return 0
    if rpm -q tlp >/dev/null 2>&1; then
        warn "power modes: tlp is installed and conflicts with tuned, skipping"
        return
    fi
    # --allowerasing swaps out power-profiles-daemon, which tuned-ppd replaces.
    $SUDO dnf install -y -q --allowerasing tuned tuned-ppd

    local entry src dst mode
    for entry in "${POWER_MODE_FILES[@]}"; do
        IFS=: read -r src dst mode <<< "$entry"
        src="$DOTFILES_DIR/power-mode/$src"
        cmp -s "$src" "$dst" 2>/dev/null && continue
        $SUDO install -D -m "$mode" "$src" "$dst"
        if have restorecon; then
            $SUDO restorecon "$dst"
        fi
        log "installed $dst"
    done

    $SUDO systemctl enable -q "${POWER_MODE_UNITS[@]}"
    # Containers and chroots have no running systemd.
    if [[ -d /run/systemd/system ]]; then
        $SUDO systemctl daemon-reload
        $SUDO udevadm control --reload-rules
        $SUDO systemctl start "${POWER_MODE_UNITS[@]}"
    fi
}

# blueman needs bluetoothd. Package presets usually enable it already.
enable_bluetooth() {
    have blueman-applet || return 0
    have systemctl || return 0
    $SUDO systemctl enable -q bluetooth.service
    if [[ -d /run/systemd/system ]]; then
        $SUDO systemctl start bluetooth.service
    fi
}

# autorandr's udev rule starts autorandr.service when a monitor is plugged in
# or out, whether enabled or not. Enabled, it also runs after resume, when the
# monitors may have changed. Fedora ships it disabled, Debian enabled.
enable_autorandr() {
    have autorandr || return 0
    have systemctl || return 0
    $SUDO systemctl enable -q autorandr.service
}

# Syncthing as the user's systemd unit (the package's, WantedBy
# default.target): runs from login on, in no X session, so a second
# session (xrdp) shares it. enable needs no running user manager; start
# only where one answers (not in containers). Web UI on 127.0.0.1:8384.
readonly DMI_ID_DIR="/sys/class/dmi/id"

is_thinkpad() {
    grep -qs ThinkPad "$DMI_ID_DIR/product_version"
}

# Fan control for ~/bin/fan (modprobe-conf/thinkpad-fan.conf): without
# fan_control=1 thinkpad_acpi only reports the fan speed. ThinkPads only.
readonly THINKPAD_FAN_MODPROBE_CONF_NAME="thinkpad-fan.conf"

install_thinkpad_fan() {
    is_thinkpad || return 0
    install_modprobe_conf "$THINKPAD_FAN_MODPROBE_CONF_NAME"
}

# Version of the installed EasyEffects package; fails without one.
easyeffects_version() {
    case "$DISTRO" in
        debian|ubuntu) dpkg-query -W -f='${Version}' easyeffects 2>/dev/null ;;
        *) rpm -q --qf '%{VERSION}' easyeffects 2>/dev/null ;;
    esac
}

# EasyEffects preset for ThinkPad speakers (`thinkpad-unsuck` in its output
# presets; not loaded automatically). The preset format is EasyEffects 7's;
# 6 (Ubuntu 22.04) gets none. 7 reads ~/.config/easyeffects/output, 8 the XDG
# data directory (it moves the old directory there). Written once per ref,
# so changes made in EasyEffects stay until the ref changes.
install_easyeffects_preset() {
    is_thinkpad || return 0
    local major dir stamp
    major="$(easyeffects_version || true)"
    major="${major%%.*}"
    [[ -n "$major" && "$major" -ge 7 ]] || return 0
    if [[ "$major" -ge 8 ]]; then
        dir="${XDG_DATA_HOME:-$HOME/.local/share}/easyeffects/output"
    else
        dir="$HOME/.config/easyeffects/output"
    fi
    stamp="$(stamp_path easyeffects-thinkpad)"
    if [[ -f "$dir/thinkpad-unsuck.json" && "$(cat "$stamp" 2>/dev/null)" == "$EASYEFFECTS_THINKPAD_REF" ]]; then
        return 0
    fi
    fetch "https://raw.githubusercontent.com/sebastian-de/easyeffects-thinkpad-unsuck/$EASYEFFECTS_THINKPAD_REF/thinkpad-unsuck.json" \
        "$WORK_DIR/thinkpad-unsuck.json"
    install -D -m 0644 "$WORK_DIR/thinkpad-unsuck.json" "$dir/thinkpad-unsuck.json"
    mark_current easyeffects-thinkpad "$EASYEFFECTS_THINKPAD_REF"
}

enable_syncthing() {
    have syncthing || return 0
    have systemctl || return 0
    systemctl --user enable -q syncthing.service
    if systemctl --user show-environment >/dev/null 2>&1; then
        systemctl --user start syncthing.service
    fi
}

# Idle timeouts for ~/bin/idle-timeout (the defaults; `idle-timeout set`
# overrides them in $XDG_STATE_HOME, which bootstrap leaves alone). Settings are static,
# so check them before minutes of installs.
readonly IDLE_CONF="$HOME/.config/idle.conf"
readonly IDLE_CONF_MARKER="# Written by bootstrap.sh from its IDLE_* settings; \`idle-timeout set\` overrides them."

check_idle_settings() {
    local name
    for name in IDLE_LOCK_MINUTES IDLE_SUSPEND_MINUTES; do
        [[ "${!name}" =~ ^[1-9][0-9]*$ ]] || die "$name must be a positive number of minutes: ${!name}"
    done
    # xidlehook's suspend timer starts when the lock timer fires.
    [[ "$IDLE_SUSPEND_MINUTES" -gt "$IDLE_LOCK_MINUTES" ]] ||
        die "IDLE_SUSPEND_MINUTES ($IDLE_SUSPEND_MINUTES) must be after IDLE_LOCK_MINUTES ($IDLE_LOCK_MINUTES)"
}

write_idle_conf() {
    local tmp="$WORK_DIR/idle.conf"
    printf '%s\nIDLE_LOCK_MINUTES=%s\nIDLE_SUSPEND_MINUTES=%s\n' \
        "$IDLE_CONF_MARKER" "$IDLE_LOCK_MINUTES" "$IDLE_SUSPEND_MINUTES" > "$tmp"
    cmp -s "$tmp" "$IDLE_CONF" 2>/dev/null && return

    mkdir -p "$(dirname "$IDLE_CONF")"
    cp "$tmp" "$IDLE_CONF"
    log "lock after $IDLE_LOCK_MINUTES min idle, suspend after $IDLE_SUSPEND_MINUTES min"
}

install_wezterm() {
    case "$DISTRO" in
        debian|ubuntu) install_wezterm_deb ;;
        fedora|rhel)   install_wezterm_copr ;;
        *)             die "wezterm: no build for $DISTRO" ;;
    esac
}

# Xft.dpi for the chosen scale, relative to the X default of 96.
readonly BASE_DPI=96
readonly DPI_SCALES=(1 1.5 1.75 2)

choose_dpi_scale() {
    local scale="${BOOTSTRAP_DPI_SCALE:-}"
    if [[ -z "$scale" ]]; then
        local i
        echo "Display scale for the desktop:" >&2
        for i in "${!DPI_SCALES[@]}"; do
            printf '  %d) %sx (%s dpi)\n' "$((i + 1))" "${DPI_SCALES[$i]}" \
                "$(awk "BEGIN { print $BASE_DPI * ${DPI_SCALES[$i]} }")" >&2
        done
        local reply
        read -r -p "scale [1-${#DPI_SCALES[@]}]: " reply
        [[ "$reply" =~ ^[0-9]+$ && "$reply" -ge 1 && "$reply" -le "${#DPI_SCALES[@]}" ]] \
            || die "invalid scale choice: $reply"
        scale="${DPI_SCALES[$((reply - 1))]}"
    fi
    [[ " ${DPI_SCALES[*]} " == *" $scale "* ]] || die "unsupported DPI scale: $scale (one of: ${DPI_SCALES[*]})"
    echo "$scale"
}

# ~/.Xresources is rendered from the repo template; the DPI is machine specific.
write_xresources() {
    local scale="$1" dpi tmp="$WORK_DIR/Xresources"
    dpi="$(awk "BEGIN { print $BASE_DPI * $scale }")"
    sed -e "s|##XFT_DPI##|$dpi|g" "$DOTFILES_DIR/.Xresources" > "$tmp"

    if [[ -f "$HOME/.Xresources" ]] && cmp -s "$tmp" "$HOME/.Xresources"; then
        return
    fi
    if [[ -e "$HOME/.Xresources" && ! -L "$HOME/.Xresources" ]]; then
        mkdir -p "$BACKUP_DIR"
        mv "$HOME/.Xresources" "$BACKUP_DIR/.Xresources"
        log "backed up $HOME/.Xresources"
    fi
    rm -f "$HOME/.Xresources"
    cp "$tmp" "$HOME/.Xresources"
    log "Xft.dpi set to $dpi (${scale}x)"
}

link_xorg_dotfiles() {
    local d="$DOTFILES_DIR"
    link "$d/.wezterm.lua" "$HOME/.wezterm.lua"
    # Rio is installed by hand (no Fedora package); its config is ready.
    link "$d/.config/rio" "$HOME/.config/rio"
    # feh: images fit the window.
    link "$d/.config/feh" "$HOME/.config/feh"
    # Layout switcher: `kb` (us, de, bone2) for X and the console; ~/bin is on
    # PATH in .zshrc. The bone2 console map is read from the clone.
    link "$d/bin/kb" "$HOME/bin/kb"
    link "$d/bin/i3status-kb" "$HOME/bin/i3status-kb"
    link "$d/bin/pwr" "$HOME/bin/pwr"
    link "$d/bin/theme" "$HOME/bin/theme"
    link "$d/bin/flightmode" "$HOME/bin/flightmode"
    link "$d/bin/touchpad" "$HOME/bin/touchpad"
    link "$d/bin/charge" "$HOME/bin/charge"
    link "$d/bin/caffeinate" "$HOME/bin/caffeinate"
    link "$d/bin/fan" "$HOME/bin/fan"
    link "$d/bin/smb" "$HOME/bin/smb"
    link "$d/bin/input-restore" "$HOME/bin/input-restore"
    link "$d/bin/bar" "$HOME/bin/bar"
    link "$d/bin/pkill-display" "$HOME/bin/pkill-display"
    link "$d/bin/term" "$HOME/bin/term"
    link "$d/bin/xrdp-keys" "$HOME/bin/xrdp-keys"
    link "$d/bin/syncthing-status" "$HOME/bin/syncthing-status"
    link "$d/bin/wm-msg" "$HOME/bin/wm-msg"
    link "$d/bin/ws-pick" "$HOME/bin/ws-pick"
    link "$d/bin/dropdown" "$HOME/bin/dropdown"
    link "$d/bin/scratchpad" "$HOME/bin/scratchpad"
    link "$d/bin/idle-timeout" "$HOME/bin/idle-timeout"
    link "$d/bin/idle-why" "$HOME/bin/idle-why"
    link "$d/bin/screenshot" "$HOME/bin/screenshot"
    link "$d/.xinitrc" "$HOME/.xinitrc"
    link "$d/.xprofile" "$HOME/.xprofile"
    link "$d/.xsession" "$HOME/.xsession"
    link "$d/.Xmodmap" "$HOME/.Xmodmap"
    link "$d/.config/i3" "$HOME/.config/i3"
    link "$d/.config/xremap" "$HOME/.config/xremap"
    # A file, not the directory: the profiles there are this machine's.
    link "$d/.config/autorandr/postswitch" "$HOME/.config/autorandr/postswitch"
    link "$d/.config/i3status" "$HOME/.config/i3status"
    link "$d/.config/picom" "$HOME/.config/picom"
    link "$d/.config/eww" "$HOME/.config/eww"
    link "$d/.config/systemd/user/i3-session.target" "$HOME/.config/systemd/user/i3-session.target"
}

# The bar: eww (~/bin/bar) where it is installed, else i3bar. The i3
# config includes ~/.config/i3-bar.d/*.conf; only without eww does the
# i3bar config go there.
readonly I3BAR_INCLUDE="$HOME/.config/i3-bar.d/i3bar.conf"

select_bar() {
    if [[ -x "$PREFIX/bin/eww" ]]; then
        if [[ -L "$I3BAR_INCLUDE" ]]; then
            rm -f "$I3BAR_INCLUDE"
            log "i3bar replaced by eww"
        fi
    else
        link "$DOTFILES_DIR/.config/i3/i3bar.conf" "$I3BAR_INCLUDE"
        warn "eww missing: i3bar is the bar"
    fi
}

setup_xorg() {
    if ! xorg_requested; then
        return
    fi
    if ! xorg_supported; then
        # RHEL 10: setup_desktop_apps installs desktop.
        desktop_apps_only && return
        warn "xorg: no i3 packages for $DISTRO, skipping"
        return
    fi
    install_xorg_packages
    install_wezterm
    install_ghostty
    install_alacritty
    if [[ "$DISTRO" == fedora ]]; then
        install_sunshine
    fi
    install_xremap
    install_nmrs_gui
    install_wmfocus
    install_xidlehook
    install_eww
    if [[ "$DISTRO" != rhel ]]; then
        install_rrandr
    fi
    install_xorg_conf
    install_logind_conf
    install_lock_pam i3lock
    enable_sshd_home
    install_sleep_hook
    install_nvidia_power
    install_thinkpad_fan
    install_xprofile_hook
    install_power_modes
    enable_bluetooth
    enable_autorandr
    enable_syncthing
    install_easyeffects_preset
    link_xorg_dotfiles
    select_bar
    install_xrdp
    write_xresources "$DPI_SCALE"
    write_idle_conf
    configure_console_font "$DPI_SCALE"
}

# =============================================================================
# Desktop apps on RHEL 10+ (opt-in)
# =============================================================================
# The desktop's apps in RHEL's own GNOME session, which bootstrap leaves as
# shipped (the user's choice: the default window manager is the most
# stable). So no window manager, bar, key remapping, idle, lock, power,
# sleep or console settings. No wezterm (its copr has no EL10 chroot) or
# ghostty (Fedora only); no EasyEffects, feh or mpv in EPEL 10.
desktop_apps_requested() {
    category_selected desktop && desktop_apps_only
}

setup_desktop_apps() {
    desktop_apps_requested || return 0
    enable_epel
    # gsettings-desktop-schemas and dbus-daemon (dbus-run-session): for
    # setup_gnome_keyboard; GNOME has them, a minimal install may not.
    $SUDO dnf install -y -q \
        firefox vlc okular remmina remmina-plugins-rdp syncthing \
        btop pavucontrol cifs-utils samba-client firewall-config \
        gsettings-desktop-schemas dbus-daemon
    install_alacritty
    enable_syncthing
    setup_gnome_keyboard
}

# GNOME's keyboard settings, the only change to its session: Bone 2 as an
# input source and the left Alt/Ctrl swap of the other desktops.
readonly GNOME_INPUT_SCHEMA="org.gnome.desktop.input-sources"

# gsettings on the session bus. Without one (bootstrap over ssh; .zshrc
# then sets "disabled:") in a private bus: its dconf service writes the same
# user database, read at the next login.
gnome_gsettings() {
    if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" && "$DBUS_SESSION_BUS_ADDRESS" != disabled:* ]]; then
        gsettings "$@"
    else
        dbus-run-session -- gsettings "$@"
    fi
}

# localed's X11 layouts ("de", "us,de"); empty without localed.
localed_layouts() {
    have localectl || return 0
    localectl status 2>/dev/null | sed -n 's/^ *X11 Layout: *//p'
}

# Bone 2 from ~/.config/xkb: mutter compiles it from symbols/bone2 (default
# include paths) and GNOME lists it from rules/evdev.xml (checked in
# almalinux:10, mutter 49.4, gnome-desktop 3 and 4). Appended after the
# user's sources; a fresh user has none (GNOME then uses localed's layout),
# so localed's layouts, else us, come first.
setup_gnome_keyboard() {
    link "$DOTFILES_DIR/xkb" "$HOME/.config/xkb"

    local current merged
    current="$(gnome_gsettings get "$GNOME_INPUT_SCHEMA" sources)"
    merged="$(python3 - "$current" "$(localed_layouts)" <<'EOF'
import ast, re, sys
# An empty array prints with its type: "@a(ss) []".
sources = ast.literal_eval(re.sub(r"^@\S+ ", "", sys.argv[1]))
if ("xkb", "bone2") in sources:
    sys.exit(0)
if not sources:
    sources = [("xkb", layout) for layout in (sys.argv[2] or "us").split(",") if layout]
print(sources + [("xkb", "bone2")])
EOF
)" || die "gnome keyboard: cannot read input sources: $current"
    if [[ -n "$merged" ]]; then
        gnome_gsettings set "$GNOME_INPUT_SCHEMA" sources "$merged"
    fi

    current="$(gnome_gsettings get "$GNOME_INPUT_SCHEMA" xkb-options)"
    merged="$(python3 - "$current" "$CONSOLE_XKB_OPTIONS" <<'EOF'
import ast, re, sys
options = ast.literal_eval(re.sub(r"^@\S+ ", "", sys.argv[1]))
if sys.argv[2] in options:
    sys.exit(0)
print(options + [sys.argv[2]])
EOF
)" || die "gnome keyboard: cannot read xkb options: $current"
    if [[ -n "$merged" ]]; then
        gnome_gsettings set "$GNOME_INPUT_SCHEMA" xkb-options "$merged"
    fi
}

# =============================================================================
# Business (opt-in)
# =============================================================================
# Zoom's own package from its CDN; the distros have none. apt and dnf resolve
# its dependencies.
install_zoom() {
    if [[ "$ARCH" != x86_64 ]]; then
        warn "zoom: no package for $ARCH, skipping"
        return
    fi
    is_current zoom "$ZOOM_VERSION" /usr/bin/zoom && return

    local pkg
    case "$DISTRO" in
        debian|ubuntu)
            pkg="$WORK_DIR/zoom_amd64.deb"
            fetch "https://zoom.us/client/$ZOOM_VERSION/zoom_amd64.deb" "$pkg"
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
                -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold --allow-downgrades "$pkg"
            ;;
        fedora|rhel)
            pkg="$WORK_DIR/zoom_x86_64.rpm"
            fetch "https://zoom.us/client/$ZOOM_VERSION/zoom_x86_64.rpm" "$pkg"
            quiet $SUDO dnf install -y -q "$pkg"
            ;;
        *) die "zoom: no package for $DISTRO" ;;
    esac
    mark_current zoom "$ZOOM_VERSION"
}

readonly TAILSCALE_YUM_REPO="/etc/yum.repos.d/tailscale.repo"
readonly TAILSCALE_APT_LIST="/etc/apt/sources.list.d/tailscale.list"
readonly TAILSCALE_APT_KEYRING="/usr/share/keyrings/tailscale-archive-keyring.gpg"
# .zshrc puts the directory on fpath.
readonly TAILSCALE_ZSH_COMPLETION="/usr/local/share/zsh-completions/_tailscale"

# Download $1 and install it as the root file $2 (0644). Returns 1 when $2
# was already current. Callers test the result, where set -e does not
# apply: every step fails explicitly.
install_repo_file() {
    local url="$1" dst="$2" tmp
    tmp="$(mktemp "$WORK_DIR/repo.XXXXXX")" || die "mktemp failed"
    fetch "$url" "$tmp"
    if cmp -s "$tmp" "$dst" 2>/dev/null; then
        return 1
    fi
    $SUDO install -D -m 0644 "$tmp" "$dst" || die "install failed: $dst"
    if have restorecon; then
        $SUDO restorecon "$dst" || die "restorecon failed: $dst"
    fi
    return 0
}

# Tailscale from its own repository; updates come with the system's. Joining
# a tailnet (`sudo tailscale up`) is the user's step. Not on Amazon Linux
# (the user's choice); business is not offered there anyway.
install_tailscale() {
    local changed=0
    case "$DISTRO" in
        fedora)
            install_repo_file "$TAILSCALE_PKGS_URL/fedora/tailscale.repo" "$TAILSCALE_YUM_REPO" && changed=1
            ;;
        rhel)
            install_repo_file "$TAILSCALE_PKGS_URL/rhel/$DISTRO_MAJOR/tailscale.repo" "$TAILSCALE_YUM_REPO" && changed=1
            ;;
        debian|ubuntu)
            local base="$TAILSCALE_PKGS_URL/$DISTRO/$DISTRO_CODENAME"
            install_repo_file "$base.noarmor.gpg" "$TAILSCALE_APT_KEYRING" && changed=1
            install_repo_file "$base.tailscale-keyring.list" "$TAILSCALE_APT_LIST" && changed=1
            ;;
        amzn2|amzn2023)
            warn "tailscale: not installed on Amazon Linux, skipping"
            return 0
            ;;
        *) die "tailscale: no package for $DISTRO" ;;
    esac

    if (( changed )) || ! have tailscale; then
        case "$DISTRO" in
            fedora|rhel)
                $SUDO dnf install -y -q tailscale
                ;;
            debian|ubuntu)
                $SUDO env DEBIAN_FRONTEND=noninteractive apt-get update -qq
                $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends tailscale
                ;;
        esac
    fi

    # From the installed version: an update brings its new subcommands.
    local completion="$WORK_DIR/_tailscale"
    tailscale completion zsh > "$completion" || die "tailscale completion zsh failed"
    if ! cmp -s "$completion" "$TAILSCALE_ZSH_COMPLETION" 2>/dev/null; then
        $SUDO install -D -m 0644 "$completion" "$TAILSCALE_ZSH_COMPLETION"
    fi

    $SUDO systemctl enable -q tailscaled.service
    if [[ -d /run/systemd/system ]]; then
        $SUDO systemctl start tailscaled.service
    fi
}

# =============================================================================
# Wayland / sway desktop (opt-in)
# =============================================================================
# sway next to i3; lightdm offers both sessions. Fedora only, tested on 43 to
# 45 (sway 1.11 and 1.12).
readonly WAYLAND_FEDORA_MIN_MAJOR=43

wayland_requested() {
    category_selected desktop-wayland
}

wayland_supported() {
    [[ "$DISTRO" == fedora ]] || return 1
    [[ "$DISTRO_MAJOR" -ge "$WAYLAND_FEDORA_MIN_MAJOR" ]]
}

# An Xorg or sway desktop that this distro can install.
desktop_requested() {
    { xorg_requested && xorg_supported; } || { wayland_requested && wayland_supported; }
}

# Tools referenced by the sway config, ~/bin/sway-autostart and the ~/bin
# scripts of both desktops. The rest as in install_xorg_packages.
install_wayland_packages() {
    # xdg-desktop-portal-wlr: screen sharing and screenshots; -gtk: file
    # chooser and the color-scheme setting Firefox follows. The sway
    # package's sway-portals.conf selects them.
    # xwayland-satellite: X11 programs (it starts Xwayland); sway's own
    # Xwayland, started on demand, where the sway config enables it.
    # util-linux: rfkill (flightmode); the container images have only
    # util-linux-core. python3-xlib: XTest for ~/bin/vmware-ungrab.
    # wf-recorder, ffmpeg (its encoder test) and pactl (the sound source):
    # ~/bin/screenshot --video. ffmpeg and pactl by path: Fedora's
    # ffmpeg-free or RPM Fusion's ffmpeg (they conflict) provides it.
    $SUDO dnf install -y -q \
        sway swaybg swayidle swaylock xwayland-satellite xorg-x11-server-Xwayland xrdb \
        xdg-desktop-portal-wlr xdg-desktop-portal-gtk \
        kanshi wdisplays wl-clipboard fuzzel i3status blueman gobject-introspection \
        grim slurp wf-recorder /usr/bin/ffmpeg /usr/bin/pactl dunst playerctl libnotify \
        alsa-utils pavucontrol brightnessctl util-linux python3-xlib cifs-utils samba-client btop remmina remmina-plugins-rdp feh firewall-config lxpolkit jq syncthing easyeffects kbd terminus-fonts-console
}

# Clipboard history (~/bin/clip-pick). Fedora packages it only from 44 on, so
# all releases get the pinned release binary. It has no arm64 build: there
# Fedora's package only.
install_cliphist() {
    if [[ "$ARCH" != x86_64 ]]; then
        $SUDO dnf install -y -q cliphist || warn "cliphist: no package for Fedora $DISTRO_MAJOR $ARCH; no clipboard history"
        return
    fi
    is_current cliphist "$CLIPHIST_VERSION" "$PREFIX/bin/cliphist" && return

    fetch "$GITHUB/sentriz/cliphist/releases/download/v$CLIPHIST_VERSION/v$CLIPHIST_VERSION-linux-amd64" "$WORK_DIR/cliphist"
    install_bin "$WORK_DIR/cliphist" cliphist
    mark_current cliphist "$CLIPHIST_VERSION"
}

# Window hints for $mod+q in sway (wmfocus in i3). No distro packages it, so
# cargo builds it. It draws with GTK 4 on a layer-shell surface.
# Built from the crate with patches/sway-easyfocus-labels.patch: 1.0.1
# adds sway's deco_rect.x, which is relative to the parent, to the absolute
# rect.x, and labels of windows right of x = 0 land too far right, often off
# the output (upstream issue 24); labels of windows in a tab, one title row
# below the tab bar, covered the tab labels. The stamp names the patch, so a
# machine with another build rebuilds once.
readonly SWAY_EASYFOCUS_PATCH="labels"

install_sway_easyfocus() {
    local stamp="$SWAY_EASYFOCUS_VERSION+$SWAY_EASYFOCUS_PATCH" dir
    is_current sway-easyfocus "$stamp" "$PREFIX/bin/sway-easyfocus" && return

    $SUDO dnf install -y -q gtk4-devel gtk4-layer-shell-devel
    dir="$(fetch_unpack "https://static.crates.io/crates/sway-easyfocus/sway-easyfocus-$SWAY_EASYFOCUS_VERSION.crate")"
    dir="$(unpacked_root "$dir")"
    patch -d "$dir" -p1 -s < "$DOTFILES_DIR/patches/sway-easyfocus-$SWAY_EASYFOCUS_PATCH.patch" ||
        die "sway-easyfocus: patch does not apply to $SWAY_EASYFOCUS_VERSION"
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
        --root "$WORK_DIR/sway-easyfocus" --path "$dir"
    install_bin "$WORK_DIR/sway-easyfocus/bin/sway-easyfocus" sway-easyfocus
    mark_current sway-easyfocus "$stamp"
}

# X11 programs under sway (sway-autostart starts it), built from the
# release with patches/xwayland-satellite-clipboard-timestamp.patch into
# /usr/local, which comes first in PATH; Fedora's package stays (Xwayland,
# the fallback). VMware Workstation copies the host clipboard into the
# guest from the newer of CLIPBOARD and PRIMARY by their TIMESTAMP, and
# from PRIMARY when it gets none (open-vm-tools, copyPasteUIX11.cpp);
# satellite answered no TIMESTAMP, so the guest got the highlighted text.
# The patch answers it for CLIPBOARD only (satellite takes both selections
# at once on every focus) and takes a selection at the current time, not
# the last X owner's. Drop it once a release does this.
readonly XWAYLAND_SATELLITE_PATCH="clipboard-timestamp"

install_xwayland_satellite() {
    local stamp="$XWAYLAND_SATELLITE_VERSION+$XWAYLAND_SATELLITE_PATCH" dir
    is_current xwayland-satellite "$stamp" "$PREFIX/bin/xwayland-satellite" && return

    # clang-devel: bindgen of xcb-util-cursor-sys.
    $SUDO dnf install -y -q libxcb-devel xcb-util-cursor-devel clang-devel
    dir="$(fetch_unpack "$GITHUB/Supreeeme/xwayland-satellite/archive/refs/tags/v$XWAYLAND_SATELLITE_VERSION.tar.gz")"
    dir="$(unpacked_root "$dir")"
    patch -d "$dir" -p1 -s < "$DOTFILES_DIR/patches/xwayland-satellite-$XWAYLAND_SATELLITE_PATCH.patch" ||
        die "xwayland-satellite: patch does not apply to $XWAYLAND_SATELLITE_VERSION"
    export CARGO_HOME="$CARGO_HOME_DIR" RUSTUP_HOME="$RUSTUP_HOME_DIR"
    quiet "$CARGO_HOME_DIR/bin/cargo" "+$RUST_TOOLCHAIN" install -q --locked \
        --root "$WORK_DIR/xwayland-satellite" --path "$dir"
    install_bin "$WORK_DIR/xwayland-satellite/bin/xwayland-satellite" xwayland-satellite
    mark_current xwayland-satellite "$stamp"
}

# sway with the custom pointer acceleration profile (the touchpad curve of
# X; sway 1.12 has only adaptive and flat), built from the fork at
# SWAY_REF into /usr/local, which comes first in PATH. Fedora's sway
# package stays: it brings wlroots, the portal config and the fallback
# that sway-session starts when this build does not load. The stamp names
# the wlroots version: a wlroots update rebuilds. A failed build (a
# wlroots that 1.12 does not support) warns and keeps Fedora's sway.
install_sway() {
    local stamp dir
    stamp="$SWAY_REF+wlroots-$(rpm -q --qf '%{VERSION}' wlroots)"
    is_current sway "$stamp" "$PREFIX/bin/sway" && return

    # shellcheck disable=SC2086 # a list of package names
    $SUDO dnf install -y -q $SWAY_BUILD_DEPS
    dir="$(fetch_unpack "$GITHUB/Leandros/sway/archive/$SWAY_REF.tar.gz")"
    dir="$(unpacked_root "$dir")"
    # Upstream sets werror (see install_sway_audio_idle_inhibit). Built as
    # the user; root only copies (see build_nvim).
    if ! (cd "$dir" &&
        quiet meson setup build --prefix="$PREFIX" --buildtype=release -Dwerror=false &&
        quiet meson compile -C build); then
        warn "sway: the fork at $SWAY_REF does not build here; Fedora's sway (no custom acceleration) stays"
        return
    fi
    quiet $SUDO meson install -C "$dir/build" --no-rebuild
    # As Fedora's binary: sway raises its scheduling priority, then drops
    # the capability for its children.
    $SUDO setcap cap_sys_nice=ep "$PREFIX/bin/sway"
    mark_current sway "$stamp"
}

# Holds a logind idle inhibitor while audio plays or records, so swayidle
# does not lock or suspend during a call. No distro packages it. It has no
# systemd unit: ~/bin/sway-autostart starts it.
# patches/sway-audio-idle-inhibit-bus-per-inhibit.patch (upstream pull
# request #49): 0.2.0 aborted when the first stream came a minute or more
# after its start (its idle system bus connection was gone). The stamp
# names the patch, so a machine with the plain build rebuilds once.
readonly SWAY_AUDIO_IDLE_INHIBIT_PATCH="bus-per-inhibit"

install_sway_audio_idle_inhibit() {
    local version="$SWAY_AUDIO_IDLE_INHIBIT_VERSION" dir
    local stamp="$version+$SWAY_AUDIO_IDLE_INHIBIT_PATCH"
    is_current sway-audio-idle-inhibit "$stamp" "$PREFIX/bin/sway-audio-idle-inhibit" && return

    $SUDO dnf install -y -q meson gcc-c++ pulseaudio-libs-devel systemd-devel
    dir="$(unpacked_root "$(fetch_unpack "$GITHUB/ErikReider/SwayAudioIdleInhibit/archive/refs/tags/v$version.tar.gz")")"
    patch -d "$dir" -p1 -s < "$DOTFILES_DIR/patches/sway-audio-idle-inhibit-$SWAY_AUDIO_IDLE_INHIBIT_PATCH.patch" ||
        die "sway-audio-idle-inhibit: patch does not apply to $version"
    (
        cd "$dir"
        # Upstream sets werror: new warnings of a newer compiler must not
        # stop the build.
        quiet meson setup build --prefix="$PREFIX" --buildtype=release -Dwerror=false
        quiet meson compile -C build
        # Built as the user; root only copies (see build_nvim).
        quiet $SUDO meson install -C build --no-rebuild
    )
    mark_current sway-audio-idle-inhibit "$stamp"
}

# Per-workspace tiling layouts for sway: one Python file (standard library,
# Python 3.10+) in $PREFIX/lib/swaytiles, precompiled, started by
# wayland-session/swaytiles. The user unit runs it with --no-keys for the
# sway session; layouts only on workspaces where one is picked.
# patches/swaytiles-master-right-tabs.patch adds tabbed-master-right and
# stacked-master-right (the master on the right, the stack as tabs or
# stacked titles), offered upstream as a pull request; drop it once a
# pinned commit has them. The stamp names the patch, so a machine with the
# plain install updates once.
readonly SWAYTILES_PATCH="master-right-tabs"

install_swaytiles() {
    local d="$DOTFILES_DIR" dir lib="$PREFIX/lib/swaytiles" changed=0
    local stamp="$SWAYTILES_REF+$SWAYTILES_PATCH"
    if ! is_current swaytiles "$stamp" "$PREFIX/bin/swaytiles" ||
        ! cmp -s "$d/wayland-session/swaytiles" "$PREFIX/bin/swaytiles"; then
        dir="$(unpacked_root "$(fetch_unpack "$GITHUB/sertacartun/swaytiles/archive/$SWAYTILES_REF.tar.gz")")"
        patch -d "$dir" -p1 -s < "$d/patches/swaytiles-$SWAYTILES_PATCH.patch" ||
            die "swaytiles: patch does not apply to $SWAYTILES_REF"
        $SUDO install -D -m 0644 "$dir/swaytiles.py" "$lib/swaytiles.py"
        $SUDO python3 -m py_compile "$lib/swaytiles.py"
        $SUDO install -D -m 0755 "$d/wayland-session/swaytiles" "$PREFIX/bin/swaytiles"
        if have restorecon; then
            $SUDO restorecon -R "$lib" "$PREFIX/bin/swaytiles"
        fi
        mark_current swaytiles "$stamp"
        changed=1
    fi
    link "$d/.config/systemd/user/swaytiles.service" "$HOME/.config/systemd/user/swaytiles.service"
    if have systemctl; then
        systemctl --user enable -q swaytiles.service
        if systemctl --user show-environment >/dev/null 2>&1; then
            systemctl --user daemon-reload
            # In a running sway session the enabled unit would wait for the
            # next login, and without the daemon the layout picked in the
            # $mod+t menu goes nowhere. After an install or update a
            # restart runs the new version.
            if systemctl --user is-active -q sway-session.target; then
                if [[ "$changed" == 1 ]]; then
                    systemctl --user restart swaytiles.service
                else
                    systemctl --user start swaytiles.service
                fi
            fi
        fi
    fi
}

link_wayland_dotfiles() {
    local d="$DOTFILES_DIR" name
    link "$d/.wezterm.lua" "$HOME/.wezterm.lua"
    # Rio is installed by hand (no Fedora package); its config is ready.
    link "$d/.config/rio" "$HOME/.config/rio"
    # feh: images fit the window.
    link "$d/.config/feh" "$HOME/.config/feh"
    # Proton Mail (installed by hand) through X11: Chromium's Wayland
    # touchpad scrolling is far too fast. TryExec hides it without the app.
    link "$d/applications/proton-mail.desktop" "$HOME/.local/share/applications/proton-mail.desktop"
    for name in kb i3status-kb pwr theme flightmode touchpad charge caffeinate fan smb bar \
        pkill-display term syncthing-status wm-msg ws-pick dropdown scratchpad idle-timeout idle-why screenshot sway-autostart kanshi-save clip-pick \
        vmware-ungrab; do
        link "$d/bin/$name" "$HOME/bin/$name"
    done
    link "$d/.config/sway" "$HOME/.config/sway"
    link "$d/.config/i3status" "$HOME/.config/i3status"
    link "$d/.config/eww" "$HOME/.config/eww"
    link "$d/.config/fuzzel" "$HOME/.config/fuzzel"
    link "$d/.config/sway-easyfocus" "$HOME/.config/sway-easyfocus"
    link "$d/.config/systemd/user/sway-session.target" "$HOME/.config/systemd/user/sway-session.target"
    # libxkbcommon finds the bone2 layout in ~/.config/xkb/symbols.
    link "$d/xkb" "$HOME/.config/xkb"
}

# The bar: eww where it is installed, else swaybar. The sway config
# includes ~/.config/sway-bar.d/*.conf; only without eww does the swaybar
# block go there.
readonly SWAYBAR_INCLUDE="$HOME/.config/sway-bar.d/swaybar.conf"

select_sway_bar() {
    if [[ ! -x "$PREFIX/bin/eww" ]]; then
        link "$DOTFILES_DIR/.config/sway/swaybar.conf" "$SWAYBAR_INCLUDE"
        warn "eww missing: swaybar is the bar"
        return
    fi
    [[ -L "$SWAYBAR_INCLUDE" ]] || return 0
    rm -f "$SWAYBAR_INCLUDE"
    log "swaybar replaced by eww"
}

# sway has no global DPI: the scale goes to every output. The sway config
# includes this machine-local directory (a real one; ~/bin/theme writes
# there too). kanshi profiles set the scale per output over it.
readonly SWAY_LOCAL_DIR="$HOME/.config/sway.d"
readonly SWAY_OUTPUT_CONF="$SWAY_LOCAL_DIR/output.conf"
readonly SWAY_OUTPUT_CONF_MARKER="# Written by bootstrap.sh; run it again to change the scale."

write_sway_output_conf() {
    local scale="$1" tmp="$WORK_DIR/sway-output.conf"
    printf '%s\noutput * scale %s\n' "$SWAY_OUTPUT_CONF_MARKER" "$scale" > "$tmp"
    cmp -s "$tmp" "$SWAY_OUTPUT_CONF" 2>/dev/null && return

    mkdir -p "$SWAY_LOCAL_DIR"
    cp "$tmp" "$SWAY_OUTPUT_CONF"
    log "sway output scale $scale"
}

# The session for lightdm, which reads /usr/share/wayland-sessions only. The
# wrapper sets the environment, then starts sway. lightdm runs them, so they
# are root-owned copies, not links into the home.
readonly SWAY_SESSION_FILES=(
    "sway-session:/usr/local/bin/sway-session:0755"
    "sway-dotfiles.desktop:/usr/share/wayland-sessions/sway-dotfiles.desktop:0644"
)

install_sway_session() {
    local entry src dst mode
    for entry in "${SWAY_SESSION_FILES[@]}"; do
        IFS=: read -r src dst mode <<< "$entry"
        src="$DOTFILES_DIR/wayland-session/$src"
        cmp -s "$src" "$dst" 2>/dev/null && continue
        $SUDO install -D -m "$mode" "$src" "$dst"
        if have restorecon; then
            $SUDO restorecon "$dst"
        fi
        log "installed $dst"
    done
}

# Firefox prefs for the touchpad's scroll_factor in sway: an autoconfig
# file that sets them only when Firefox starts in sway. Both files go into
# Firefox's install directory (Fedora's /etc/firefox/pref is not read;
# files the package does not own survive its updates). Root copies, so no
# Firefox profile (it holds personal data) is touched.
readonly FIREFOX_PREF_FILES=(
    "autoconfig.js:/usr/lib64/firefox/defaults/pref/dotfiles-autoconfig.js:0644"
    "dotfiles.cfg:/usr/lib64/firefox/dotfiles.cfg:0644"
)

install_firefox_prefs() {
    local entry src dst mode
    for entry in "${FIREFOX_PREF_FILES[@]}"; do
        IFS=: read -r src dst mode <<< "$entry"
        src="$DOTFILES_DIR/firefox/$src"
        cmp -s "$src" "$dst" 2>/dev/null && continue
        $SUDO install -D -m "$mode" "$src" "$dst"
        if have restorecon; then
            $SUDO restorecon "$dst"
        fi
        log "installed $dst; applies at Firefox's next start"
    done
}

setup_wayland() {
    if ! wayland_requested; then
        return
    fi
    if ! wayland_supported; then
        warn "wayland: sway only on Fedora $WAYLAND_FEDORA_MIN_MAJOR and newer, skipping"
        return
    fi
    install_wayland_packages
    install_sway
    install_cliphist
    install_wezterm
    install_ghostty
    install_alacritty
    install_sunshine
    install_nmrs_gui
    install_sway_easyfocus
    install_xwayland_satellite
    install_sway_audio_idle_inhibit
    install_swaytiles
    install_eww
    install_logind_conf
    install_lock_pam swaylock
    enable_sshd_home
    install_sleep_hook
    install_nvidia_power
    install_thinkpad_fan
    install_power_modes
    install_sway_session
    install_firefox_prefs
    enable_bluetooth
    enable_syncthing
    install_easyeffects_preset
    link_wayland_dotfiles
    select_sway_bar
    write_sway_output_conf "$DPI_SCALE"
    write_idle_conf
    configure_console_font "$DPI_SCALE"
}

write_zshrc() {
    local tmp="$WORK_DIR/zshrc"
    sed -e "s|##NEWHOME##|$HOME|g" -e "s|##NEWUSER##|$USER_NAME|g" \
        "$DOTFILES_DIR/.zshrc" > "$tmp"

    if [[ -f "$HOME/.zshrc" ]] && cmp -s "$tmp" "$HOME/.zshrc"; then
        return
    fi
    if [[ -e "$HOME/.zshrc" && ! -L "$HOME/.zshrc" ]]; then
        mkdir -p "$BACKUP_DIR"
        mv "$HOME/.zshrc" "$BACKUP_DIR/.zshrc"
        log "backed up $HOME/.zshrc"
    fi
    rm -f "$HOME/.zshrc"
    cp "$tmp" "$HOME/.zshrc"
}

setup_ohmyzsh() {
    local zsh_dir="$HOME/.oh-my-zsh" plugins="$HOME/.oh-my-zsh/custom/plugins"
    git_pin "$GITHUB/ohmyzsh/ohmyzsh.git" "$zsh_dir" "$OHMYZSH_REF"
    git_pin "$GITHUB/zsh-users/zsh-autosuggestions.git" "$plugins/zsh-autosuggestions" "$ZSH_AUTOSUGGESTIONS_REF"
    git_pin "$GITHUB/zsh-users/zsh-syntax-highlighting.git" "$plugins/zsh-syntax-highlighting" "$ZSH_SYNTAX_HIGHLIGHTING_REF"
    git_pin "$GITHUB/zdharma-continuum/fast-syntax-highlighting.git" "$plugins/fast-syntax-highlighting" "$FAST_SYNTAX_HIGHLIGHTING_REF"

    link "$DOTFILES_DIR/.oh-my-zsh/custom/git-flow-completion.zsh" "$zsh_dir/custom/git-flow-completion.zsh"
    link "$DOTFILES_DIR/.oh-my-zsh/custom/plugins/git-machete" "$plugins/git-machete"
}

zsh_path() {
    if [[ "$OS" == "macos" ]]; then
        echo "/bin/zsh"
    else
        echo "$PREFIX/bin/zsh"
    fi
}

current_shell() {
    if [[ "$OS" == "macos" ]]; then
        dscl . -read "/Users/$USER_NAME" UserShell | awk '{print $2}'
    else
        getent passwd "$USER_NAME" | cut -d: -f7
    fi
}

set_login_shell() {
    local shell
    shell="$(zsh_path)"

    if [[ "$OS" == "linux" ]] && ! grep -qx "$shell" /etc/shells; then
        echo "$shell" | $SUDO tee -a /etc/shells >/dev/null
    fi

    [[ "$(current_shell)" == "$shell" ]] && return

    if [[ "$OS" == "linux" ]]; then
        $SUDO usermod -s "$shell" "$USER_NAME"
    else
        chsh -s "$shell"
    fi
}

setup_tmux_plugins() {
    local tpm="$HOME/.tmux/plugins/tpm"
    git_pin "$GITHUB/tmux-plugins/tpm.git" "$tpm" "$TPM_REF"
    install_tmux_plugins "$tpm"
    reload_tmux_conf
}

# tmux without the caller's server: sockets in a directory of its own.
private_tmux() {
    local sock_dir="$1"
    shift
    env -u TMUX -u TMUX_PANE -u TMUX_PLUGIN_MANAGER_PATH TMUX_TMPDIR="$sock_dir" "$@"
}

# tpm gets its plugin directory from the tmux server. A server that did not
# load tpm (bootstrap run in a tmux started before tpm existed) makes
# install_plugins abort. A private server reads the current ~/.tmux.conf.
install_tmux_plugins() {
    local tpm="$1" sock_dir log="$WORK_DIR/tpm.log"
    sock_dir="$(mktemp -d "$WORK_DIR/tmux.XXXXXX")" || die "mktemp failed"
    if ! private_tmux "$sock_dir" "$tpm/bin/install_plugins" >"$log" 2>&1; then
        warn "tpm: plugin install failed: $(tail -n 20 "$log")"
    fi
    private_tmux "$sock_dir" tmux kill-server >/dev/null 2>&1 || true
}

# A running server loads plugins only when it reads the config. Reload the
# caller's server, so new plugins work without a tmux restart.
reload_tmux_conf() {
    tmux has-session >/dev/null 2>&1 || return 0
    # After an upgrade the old server still runs (same protocol, so the new
    # tmux reaches it), and the new config can set options it does not know.
    local running
    running="$(tmux display-message -p '#{version}' 2>/dev/null || true)"
    if [[ -n "$running" && "$running" != "$(tmux_version)" ]]; then
        warn "tmux: the running server is tmux $running, the config is for $(tmux_version): restart it (tmux kill-server) to use the new tmux and config"
        return 0
    fi
    tmux source-file "$HOME/.tmux.conf" >/dev/null 2>&1 ||
        warn "tmux: config reload failed, run: tmux source-file ~/.tmux.conf"
}

# lazy.nvim first, by hand: when nvim starts, lazy.nvim installs missing
# plugins and writes its own commit into lazy-lock.json, so a restore run
# by an older lazy.nvim keeps that older lazy.nvim.
pin_lazy_nvim() {
    local dir="$HOME/.local/share/nvim/lazy/lazy.nvim" commit
    [[ -d "$dir/.git" ]] || return 0
    commit="$(sed -nE 's/.*"lazy\.nvim": \{ "branch": "[^"]+", "commit": "([0-9a-f]+)".*/\1/p' "$DOTFILES_DIR/lazy-lock.json")"
    [[ -n "$commit" ]] || die "lazy-lock.json has no lazy.nvim commit"
    [[ "$(git -C "$dir" rev-parse HEAD)" == "$commit" ]] && return
    git -C "$dir" cat-file -e "$commit^{commit}" 2>/dev/null || git -C "$dir" fetch -q origin "$commit"
    git -C "$dir" checkout -q "$commit"
    log "lazy.nvim at ${commit:0:7}"
}

setup_nvim_plugins() {
    # An nvim started since the link step has rewritten the lockfile.
    reset_lazy_lock
    pin_lazy_nvim
    # A start that installs missing plugins writes the installed commits of
    # all plugins into the lockfile, and a restore in the same nvim then keeps
    # the old ones. So install first, reset the lockfile, then restore. This
    # start can fail: the config expects the new plugins.
    nvim --headless +qa >/dev/null 2>&1 || true
    reset_lazy_lock
    nvim --headless "+Lazy! restore" +qa >/dev/null 2>&1 || warn "nvim: plugin restore failed, run :Lazy restore"
    # The treesitter config blocks until all parsers are built when running
    # headless. In the nvim above it ran with the old nvim-treesitter.
    nvim --headless +qa >/dev/null 2>&1 || warn "nvim: start failed, run nvim"
    # Keep the repo clean so the next run is not blocked by "local changes".
    reset_lazy_lock
}

# =============================================================================
# Report
# =============================================================================
print_version() {
    local name="$1"
    shift
    local out
    if out="$("$@" 2>&1 | head -n 1)"; then
        printf '  %-12s %s\n' "$name" "$out"
    else
        printf '  %-12s MISSING\n' "$name"
    fi
}

report() {
    log "installed"
    print_version zsh "$(zsh_path)" --version
    print_version tmux tmux -V
    # sed reads all lines: with head, a SIGPIPE fails the pipe at random.
    print_version tmux-fastcopy bash -c 'tmux-fastcopy --version | sed -n 1p'
    print_version tmux-flash tmux-flash --version
    print_version nvim nvim --version
    print_version fzf fzf --version
    print_version zoxide zoxide --version
    print_version yazi bash -c 'yazi --version | sed -n "2s/^ *//p"'
    print_version uv uv --version
    print_version fd fd --version
    print_version dua dua --version
    print_version rg rg --version
    print_version bat bat --version
    print_version mosh bash -c 'mosh --version | sed -n 1p'
    print_version mise mise --version
    print_version rustc "$CARGO_HOME_DIR/bin/rustc" --version
    print_version tree-sitter tree-sitter --version
    print_version eza bash -c 'eza --version | sed -n 2p'
    print_version node node --version
    print_version python "$PREFIX/bin/python$PYTHON_VERSION" --version
    if [[ "$OS" == "linux" ]]; then
        print_version nnn nnn -V
    fi
    if category_selected devtools; then
        print_version lazygit lazygit --version
        # sed reads all lines: with head, a SIGPIPE fails the pipe.
        print_version gh bash -c 'gh --version | sed -n 1p'
        print_version difft bash -c 'difft --version | sed -n 1p'
        print_version delta delta --version
        print_version direnv direnv version
        print_version just just --version
        print_version typst typst --version
        print_version stylua stylua --version
        print_version uncrustify uncrustify --version
        print_version cppman bash -c 'cppman --version | sed -n "1s/.* Ver /cppman /p"'
        print_version aws-cli aws --version
        print_version tofu bash -c 'tofu --version | sed -n 1p'
        print_version rust-analyzer "$CARGO_HOME_DIR/bin/rust-analyzer" --version
        print_version lspmux lspmux --version
        print_version codelldb cat "$(codelldb_dir)/.bootstrap-version"
        if [[ "$OS" != macos ]]; then
            print_version gdb bash -c 'gdb --version | sed -n 1p'
        fi
        if [[ "$DISTRO" != amzn2 ]]; then
            print_version lldb bash -c 'lldb --version | sed -n 1p'
        fi
        if command -v virsh >/dev/null; then
            print_version libvirt virsh --version
        fi
    fi
    if desktop_requested; then
        print_version wezterm wezterm --version
        print_version nmrs-gui nmrs-gui --version
        print_version eww eww --version
        print_version alacritty alacritty --version
        if [[ "$DISTRO" == fedora ]]; then
            print_version ghostty cat "$(stamp_path ghostty)"
            print_version sunshine rpm -q Sunshine
        fi
        if [[ "$DISTRO" != rhel ]]; then
            print_version syncthing syncthing --version
            print_version easyeffects easyeffects_version
        fi
    fi
    if desktop_apps_requested; then
        print_version alacritty alacritty --version
        print_version firefox firefox --version
        print_version syncthing syncthing --version
    fi
    if xorg_requested && xorg_supported; then
        print_version wmfocus wmfocus --version
        print_version xidlehook xidlehook --version
        if [[ "$DISTRO" != rhel ]]; then
            print_version rrandr cat "$(stamp_path rrandr)"
        fi
    fi
    if wayland_requested && wayland_supported; then
        # The stamp, not sway --version: docker's bounding set lacks the
        # cap_sys_nice of the binary, so it does not start in the test images.
        print_version sway cat "$(stamp_path sway)"
        print_version sway-easyfocus sway-easyfocus --version
        print_version sway-audio-idle-inhibit cat "$(stamp_path sway-audio-idle-inhibit)"
        print_version swaytiles cat "$(stamp_path swaytiles)"
        print_version fuzzel fuzzel --version
        # The stamp names the patch; -version prints only the version.
        print_version xwayland-satellite cat "$(stamp_path xwayland-satellite)"
        # kanshi has no --version.
        print_version kanshi rpm -q kanshi
        # sed reads all lines: with head, a SIGPIPE fails the pipe.
        print_version cliphist bash -c 'cliphist version | sed -n 1p'
    fi
    if category_selected business; then
        print_version zoom cat "$(stamp_path zoom)"
        print_version tailscale bash -c 'tailscale version | sed -n 1p'
    fi
    if [[ -d "$BACKUP_DIR" ]]; then
        log "backups in $BACKUP_DIR"
    fi
}

# =============================================================================
# Main
# =============================================================================
run_all() {
    step packages install_system_packages
    step home fix_home_ownership
    step dotfiles clone_dotfiles

    step zsh install_zsh
    step tmux install_tmux
    step tmux-fastcopy install_tmux_fastcopy
    step tmux-flash install_tmux_flash
    step nvim install_nvim
    step fzf install_fzf
    step zoxide install_zoxide
    step yazi install_yazi
    category_step devtools lazygit install_lazygit
    category_step devtools gh install_gh
    category_step devtools difftastic install_difftastic
    category_step devtools delta install_delta
    step uv install_uv
    step fd install_fd
    step dua install_dua
    step ripgrep install_ripgrep
    step bat install_bat
    step mise install_mise
    category_step devtools direnv install_direnv
    category_step devtools just install_just
    category_step devtools typst install_typst
    category_step devtools stylua install_stylua
    category_step devtools aws-cli install_aws_cli
    category_step devtools tofu install_tofu
    step rust install_rust
    category_step devtools rust-analyzer install_rust_analyzer
    step tree-sitter install_tree_sitter
    step eza install_eza
    category_step devtools lspmux setup_lspmux
    category_step devtools virt install_virt
    category_step devtools debuggers install_debuggers
    step sshd install_sshd_conf
    step mosh install_mosh
    step node install_node
    step python install_python
    # After python: uncrustify's build and cppman run it.
    category_step devtools uncrustify install_uncrustify
    category_step devtools cppman install_cppman
    step nnn install_nnn

    step link link_dotfiles
    step xorg setup_xorg
    step wayland setup_wayland
    step desktop-apps setup_desktop_apps
    category_step business zoom install_zoom
    category_step business tailscale install_tailscale
    step zshrc write_zshrc
    step ohmyzsh setup_ohmyzsh
    step shell set_login_shell
    step nvim-python setup_nvim_python
    step nvim-plugins setup_nvim_plugins
    # After nvim-plugins: lazy.nvim replaces the vimspector checkout it lives in.
    category_step devtools codelldb install_codelldb
    step tmux-plugins setup_tmux_plugins

    report
}

# With "curl ... | bash" the script arrives on stdin, so every prompt (sudo
# password, dpkg dialog) would consume script text and hang. Refuse that;
# README shows the download-then-run form.
require_tty_stdin() {
    [[ -t 0 || "${BOOTSTRAP_NONINTERACTIVE:-0}" == "1" ]] && return
    die "stdin is not a terminal. Run: curl -fsSLo bootstrap.sh <url> && bash bootstrap.sh"
}

main() {
    require_tty_stdin
    detect_platform
    detect_sudo
    # Ask up front so the run does not stall on a prompt after minutes of installs.
    choose_categories
    if desktop_requested; then
        check_idle_settings
        DPI_SCALE="$(choose_dpi_scale)"
    fi
    WORK_DIR="$(mktemp -d)"
    export PATH="$PREFIX/bin:$PATH"
    log "platform: $DISTRO $ARCH${GLIBC:+ glibc $GLIBC}"
    log "categories: basic${CATEGORIES:+ $CATEGORIES}"
    run_all
}

main "$@"
