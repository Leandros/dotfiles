#!/usr/bin/env bash
#
# Runs install_tailscale from bootstrap.sh with stubs for curl, dnf, apt-get
# and systemctl, and the repository files in a temporary directory: which
# repository each distro gets, the package install, tailscaled enabled, the
# zsh completion from `tailscale completion zsh`, no second install when
# nothing changed, and no install on Amazon Linux.
#
# Usage: test/tailscale/test.sh
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly BOOTSTRAP="$HERE/../../bootstrap.sh"
TMP="$(mktemp -d)"
readonly TMP
trap 'rm -rf "$TMP"' EXIT
readonly STUBS="$TMP/stubs" FUNCS="$TMP/funcs.sh" CALLS="$TMP/calls" ROOT="$TMP/root"
# Where the package stubs put the tailscale command they "install".
readonly PKG_BIN="$TMP/pkgbin"
readonly COMPLETION="#compdef tailscale"
readonly PKGS_URL="https://pkgs.tailscale.com/stable"
FAILED=0

fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
ok()   { printf 'ok:   %s\n' "$*"; }

expect() {
    local name="$1" want="$2" got="$3"
    if [[ "$got" == "$want" ]]; then ok "$name"; else fail "$name: want '$want', got '$got'"; fi
}

# install_tailscale and what it uses, as defined in bootstrap.sh; the root
# paths point into $ROOT.
{
    grep -E '^(log|warn|die|have)\(\) ' "$BOOTSTRAP"
    grep -E '^readonly TAILSCALE_PKGS_URL=' "$BOOTSTRAP"
    sed -n '/^fetch() {$/,/^}$/p; /^install_repo_file() {$/,/^}$/p; /^install_tailscale() {$/,/^}$/p' "$BOOTSTRAP"
    echo "TAILSCALE_YUM_REPO='$ROOT/etc/yum.repos.d/tailscale.repo'"
    echo "TAILSCALE_APT_LIST='$ROOT/etc/apt/sources.list.d/tailscale.list'"
    echo "TAILSCALE_APT_KEYRING='$ROOT/usr/share/keyrings/tailscale-archive-keyring.gpg'"
    echo "TAILSCALE_ZSH_COMPLETION='$ROOT/usr/local/share/zsh-completions/_tailscale'"
} > "$FUNCS"

mkdir -p "$STUBS"
# curl -fsSL ... -o OUT URL: the file holds its URL.
cat > "$STUBS/curl" <<EOF
#!/usr/bin/env bash
out="" url=""
while [[ \$# -gt 0 ]]; do
    case "\$1" in
        -o) out="\$2"; shift 2 ;;
        --retry|--retry-delay) shift 2 ;;
        -*) shift ;;
        *) url="\$1"; shift ;;
    esac
done
echo "\$url" > "\$out"
echo "curl \$url" >> '$CALLS'
EOF
mkdir -p "$PKG_BIN"
# The installed tailscale prints its zsh completion.
cat > "$TMP/tailscale" <<EOF
#!/bin/sh
[ "\$*" = "completion zsh" ] && echo '$COMPLETION'
EOF
chmod +x "$TMP/tailscale"
# dnf and apt-get "install" it.
for cmd in dnf apt-get; do
    cat > "$STUBS/$cmd" <<EOF
#!/bin/sh
echo "$cmd \$*" >> '$CALLS'
case "\$*" in *install*tailscale) cp '$TMP/tailscale' '$PKG_BIN/' ;; esac
EOF
done
printf '#!/bin/sh\necho "systemctl $*" >> %q\n' "$CALLS" > "$STUBS/systemctl"
chmod +x "$STUBS"/*

# $1: distro, $2: major, $3: codename. Prints the output; the calls go to
# $CALLS.
run() {
    : > "$CALLS"
    PATH="$STUBS:$PKG_BIN:$PATH" bash -c "
        set -euo pipefail
        DISTRO='$1' DISTRO_MAJOR='$2' DISTRO_CODENAME='$3' SUDO='' WORK_DIR='$TMP/work'
        mkdir -p \"\$WORK_DIR\"
        source '$FUNCS'
        install_tailscale
    " 2>&1
}

calls() { grep -E "^$1" "$CALLS" | tr '\n' ';' || true; }

# $1: case name. The completion file must hold tailscale's output.
expect_completion() {
    expect "$1: zsh completion" "$COMPLETION" \
        "$(cat "$ROOT/usr/local/share/zsh-completions/_tailscale" 2>/dev/null)"
}

# A fresh machine: no repository files, no tailscale.
fresh() { rm -rf "$ROOT" "${PKG_BIN:?}"/*; }

# Fedora and EL9: the .repo file, then dnf.
for entry in fedora:45::fedora rhel:9::rhel/9; do
    IFS=: read -r distro major codename path <<< "$entry"
    fresh
    out="$(run "$distro" "$major" "$codename")" || fail "$distro: $out"
    expect "$distro: repo file from $path" "$PKGS_URL/$path/tailscale.repo" \
        "$(cat "$ROOT/etc/yum.repos.d/tailscale.repo" 2>/dev/null)"
    expect "$distro: dnf installs tailscale" "dnf install -y -q tailscale;" "$(calls dnf)"
    expect "$distro: tailscaled enabled" "systemctl enable -q tailscaled.service;" "$(calls 'systemctl enable')"
    expect_completion "$distro"
done

# Debian and Ubuntu: keyring and list, then apt.
for entry in debian:12:bookworm ubuntu:22:jammy; do
    IFS=: read -r distro major codename <<< "$entry"
    fresh
    out="$(run "$distro" "$major" "$codename")" || fail "$distro: $out"
    expect "$distro: keyring" "$PKGS_URL/$distro/$codename.noarmor.gpg" \
        "$(cat "$ROOT/usr/share/keyrings/tailscale-archive-keyring.gpg" 2>/dev/null)"
    expect "$distro: apt list" "$PKGS_URL/$distro/$codename.tailscale-keyring.list" \
        "$(cat "$ROOT/etc/apt/sources.list.d/tailscale.list" 2>/dev/null)"
    expect "$distro: apt installs tailscale" \
        "apt-get update -qq;apt-get install -y -qq --no-install-recommends tailscale;" "$(calls apt-get)"
    expect "$distro: tailscaled enabled" "systemctl enable -q tailscaled.service;" "$(calls 'systemctl enable')"
    expect_completion "$distro"
done

# Second run, tailscale installed, repository unchanged: no install. A
# newer tailscale's completion replaces the old one.
fresh
run fedora 45 "" >/dev/null
echo "# old" > "$ROOT/usr/local/share/zsh-completions/_tailscale"
out="$(run fedora 45 "")" || fail "fedora rerun: $out"
expect "fedora rerun: no dnf" "" "$(calls dnf)"
expect "fedora rerun: tailscaled still enabled" "systemctl enable -q tailscaled.service;" "$(calls 'systemctl enable')"
expect_completion "fedora rerun"

# Amazon Linux: skipped with a warning (the user's choice).
for distro in amzn2 amzn2023; do
    fresh
    out="$(run "$distro" 2 "")" || fail "$distro: $out"
    if [[ "$out" == *"WARN:"*"tailscale"* && ! -s "$CALLS" && ! -e "$ROOT" ]]; then
        ok "$distro: warns, installs nothing"
    else
        fail "$distro: out='$out' calls='$(tr '\n' ';' < "$CALLS")'"
    fi
done

exit "$FAILED"
