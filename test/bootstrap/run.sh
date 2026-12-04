#!/usr/bin/env bash
#
# Runs bootstrap.sh inside Docker for each supported Linux distro, twice
# (fresh install, then re-run), then runs verify.sh.
#
# Usage:
#   test/bootstrap/run.sh                 all distros
#   test/bootstrap/run.sh al2 debian12    subset (debian12 ubuntu2204 fedora43 fedora44 fedora45 rocky9 alma10 al2 al2023)
#   BOOTSTRAP_CATEGORIES= test/bootstrap/run.sh al2
#                                         basic only; default "devtools desktop"
#   BOOTSTRAP_CATEGORIES="devtools desktop desktop-wayland" test/bootstrap/run.sh fedora45
#                                         both desktops (sway: Fedora 43+); log
#                                         fedora45-devtools-desktop-desktop-wayland.log
#
# The working tree (including uncommitted changes) is snapshotted into a
# temporary git repository that bootstrap.sh clones from, so the test covers
# exactly the files on disk.
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
readonly HERE REPO
readonly LOG_DIR="$HERE/logs"
readonly ALL_DISTROS="debian12 ubuntu2204 fedora43 fedora44 fedora45 rocky9 alma10 al2 al2023"
# Optional categories for both runs and verify.sh; empty: basic only.
readonly CATEGORIES="${BOOTSTRAP_CATEGORIES-devtools desktop}"
readonly IMAGE_PREFIX="dotfiles-bootstrap"

base_image() {
    case "$1" in
        debian12)   echo "debian:12" ;;
        ubuntu2204) echo "ubuntu:22.04" ;;
        fedora43)   echo "fedora:43" ;;
        fedora44)   echo "fedora:44" ;;
        fedora45)   echo "fedora:45" ;;
        rocky9)     echo "rockylinux:9" ;;
        # RHEL 10: desktop is the apps alone (no Xorg or sway in EL10).
        alma10)     echo "almalinux:10" ;;
        al2)        echo "amazonlinux:2" ;;
        al2023)     echo "amazonlinux:2023" ;;
        *) echo "unknown distro: $1" >&2; exit 1 ;;
    esac
}

# Only what a minimal VM image is expected to have: sudo, user tooling and
# sshd.
pkg_cmd() {
    case "$1" in
        debian12|ubuntu2204) echo "apt-get update -q && apt-get install -y -q --no-install-recommends sudo openssh-server && rm -rf /var/lib/apt/lists/*" ;;
        al2)                 echo "yum install -y -q sudo shadow-utils openssh-server && yum clean all" ;;
        # kmscon is the Fedora 45 console; on 43 and 44 it stands in for it.
        # Container images leave it out either way.
        fedora43|fedora44|fedora45) echo "dnf install -y -q sudo shadow-utils kmscon openssh-server && dnf clean all" ;;
        al2023|rocky9|alma10) echo "dnf install -y -q sudo shadow-utils openssh-server && dnf clean all" ;;
    esac
}

snapshot_repo() {
    local snap="$1"
    rm -rf "$snap"
    mkdir -p "$snap"
    # The container user must be able to read it.
    chmod 755 "$snap"
    # --ignore-missing-args: tracked files deleted in the working tree are
    # not on disk and must not be in the snapshot.
    git -C "$REPO" ls-files -co --exclude-standard -z \
        | rsync -a --ignore-missing-args --files-from=- --from0 "$REPO/" "$snap/"
    git -C "$snap" init -q -b master
    git -C "$snap" -c user.name=test -c user.email=test@localhost add -A
    git -C "$snap" -c user.name=test -c user.email=test@localhost commit -q -m snapshot
}

run_distro() {
    local distro="$1" snap="$2"
    local suffix="${CATEGORIES:-basic}"
    local image="$IMAGE_PREFIX-$distro" log="$LOG_DIR/$distro-${suffix// /-}.log"
    local base
    base="$(base_image "$distro")"

    echo "== $distro: build image"
    docker build -q -t "$image" \
        --build-arg BASE="$base" \
        --build-arg PKG_CMD="$(pkg_cmd "$distro")" \
        "$HERE" >/dev/null

    echo "== $distro: bootstrap (log: $log)"
    # z: SELinux hosts (Fedora) relabel the throwaway snapshot so the
    # container may read it; without it bootstrap.sh is "Permission denied".
    if docker run --rm \
        -v "$snap:/src:ro,z" \
        -e BOOTSTRAP_DOTFILES_REPO=/src \
        -e BOOTSTRAP_DOTFILES_REF=master \
        -e BOOTSTRAP_NONINTERACTIVE=1 \
        -e BOOTSTRAP_CATEGORIES="$CATEGORIES" \
        -e BOOTSTRAP_DPI_SCALE=1.5 \
        "$image" bash -c '
            set -euo pipefail
            # /src is owned by the host user; git refuses it otherwise.
            printf "[safe]\n\tdirectory = *\n" > /tmp/gitconfig
            export GIT_CONFIG_GLOBAL=/tmp/gitconfig
            echo "##### run 1"; time bash /src/bootstrap.sh
            echo "##### run 2"; time bash /src/bootstrap.sh
            echo "##### verify"; bash /src/test/bootstrap/verify.sh /src
        ' >"$log" 2>&1; then
        echo "== $distro: PASS"
    else
        echo "== $distro: FAIL (see $log)"
        return 1
    fi
}

main() {
    local distros="${*:-$ALL_DISTROS}" snap failed=0
    mkdir -p "$LOG_DIR"
    snap="$(mktemp -d)"
    trap 'rm -rf "$snap"' EXIT
    snapshot_repo "$snap"

    local d
    for d in $distros; do
        run_distro "$d" "$snap" || failed=1
    done
    exit "$failed"
}

main "$@"
