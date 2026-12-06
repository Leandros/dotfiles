#!/usr/bin/env bash
#
# The sway config (.config/sway) in headless sway: it validates (with the
# machine-local includes), the bindings run their commands (stubs on
# sway's PATH record the calls), $mod+m / $mod+Shift+m swap two windows,
# only $mod+digit switches workspaces (Ctrl+digit, the physical Alt key
# after ctrl:swap_lalt_lctl, reaches the application), window rules float by Wayland app_id, X11 programs run on
# xwayland-satellite (Wayland windows, output pixels, Xft.dpi of the
# scale), the config's switch back to sway's Xwayland works (class and
# instance rules), the session wrapper and ~/bin/sway-autostart start
# xwayland-satellite for X11 programs that sway starts, a theme.conf in
# ~/.config/sway.d changes the colors after a reload, and swaybar runs
# only with the include bootstrap.sh links where eww is missing. Also
# checks the fuzzel and sway-easyfocus configs.
#
# Usage: test/sway/test.sh   (needs docker; skips without it)
#
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
readonly ROOT
readonly IMAGE="fedora:45"

if ! command -v docker >/dev/null || ! docker info >/dev/null 2>&1; then
    echo "SKIP: docker not available"
    exit 0
fi

# Runs inside the container. Prints ok/FAIL lines; exits non-zero on a FAIL.
read -r -d '' INNER <<'EOF' || true
set -uo pipefail
dnf install -y -q --setopt=install_weak_deps=False sway wtype foot fuzzel xterm patch xorg-x11-server-Xwayland \
    xwayland-satellite xrdb xdpyinfo libxkbcommon-utils python3 python3-pyyaml util-linux procps-ng >/dev/null 2>&1 ||
    { echo "FAIL: dnf install"; exit 1; }
# sway of the fork (custom pointer acceleration), built as bootstrap.sh
# does (install_sway): /usr/local/bin comes first in PATH (/usr/local/sbin
# for root: a link to it).
dnf install -y -q --setopt=install_weak_deps=False $SWAY_BUILD_DEPS >/dev/null 2>&1 ||
    { echo "FAIL: dnf install of the sway build dependencies"; exit 1; }
curl -fsSL "https://github.com/Leandros/sway/archive/$SWAY_REF.tar.gz" | tar -xz -C /tmp &&
    (cd "/tmp/sway-$SWAY_REF" && meson setup build --prefix=/usr/local --buildtype=release -Dwerror=false -Dman-pages=disabled &&
        meson compile -C build && meson install -C build --no-rebuild) >/tmp/sway-build.log 2>&1 ||
    { echo "FAIL: sway build: $(tail -n 5 /tmp/sway-build.log)"; exit 1; }
[ "$(readlink -f "$(command -v sway)")" = /usr/local/bin/sway ] && echo "ok:   sway of the fork ($(sway --version))" ||
    { echo "FAIL: sway is $(command -v sway)"; exit 1; }

# swaytiles at SWAYTILES_REF, as bootstrap.sh installs it (install_swaytiles).
[[ -n "${SWAYTILES_REF:-}" ]] || { echo "FAIL: SWAYTILES_REF missing in bootstrap.sh"; exit 1; }
curl -fsSL "https://github.com/sertacartun/swaytiles/archive/$SWAYTILES_REF.tar.gz" | tar -xz -C /tmp &&
    patch -d "/tmp/swaytiles-$SWAYTILES_REF" -p1 -s < /src/swaytiles-master-right-tabs.patch &&
    install -D -m 0644 "/tmp/swaytiles-$SWAYTILES_REF/swaytiles.py" /usr/local/lib/swaytiles/swaytiles.py &&
    python3 -m py_compile /usr/local/lib/swaytiles/swaytiles.py &&
    install -m 0755 /src/swaytiles /usr/local/bin/swaytiles ||
    { echo "FAIL: swaytiles install"; exit 1; }

FAILED=0
ok()   { echo "ok:   $*"; }
fail() { echo "FAIL: $*"; FAILED=1; }
expect() { if [ "$3" = "$2" ]; then ok "$1"; else fail "$1: want '$2', got '$3'"; fi; }

readonly H=/home/t RUN=/tmp/xdg-t CALLS=/tmp/calls
readonly CONFIG="$H/.config/sway/config"
useradd -m t
install -d -m 0700 -o t "$RUN"
mkdir -p "$H/.config/sway.d" "$H/.config/sway-bar.d" "$H/bin" "$H/stubs" "$H/.local/state/theme"
cp -r /src/sway /src/fuzzel /src/sway-easyfocus "$H/.config/"
: > "$CALLS"
chmod 0666 "$CALLS"

# Stubs record "name|arg|arg" in one write: some run at the same time.
# sway runs bindings with its own PATH ($H/stubs first) or from ~/bin.
stub() {
    cat > "$1" <<S
#!/bin/sh
line="$(basename "$1")"
for a in "\$@"; do line="\$line|\$a"; done
printf '%s\n' "\$line" >> $CALLS
S
    chmod +x "$1"
}
for c in fuzzel sway-easyfocus swaytiles wdisplays amixer brightnessctl pkill swaynag systemctl kanshictl; do
    stub "$H/stubs/$c"
done
for c in term clip-pick dropdown sway-autostart touchpad; do stub "$H/bin/$c"; done
cp /src/theme /src/wm-msg "$H/bin/"
printf '#!/bin/sh\nexec sleep 600\n' > "$H/bin/i3status-kb"
chmod +x "$H/bin/i3status-kb"
chown -R t "$H"

as_t() {
    runuser -u t -- env HOME="$H" XDG_RUNTIME_DIR="$RUN" PATH="$H/stubs:/usr/local/bin:/usr/bin" \
        WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 \
        ${SWAYSOCK:+SWAYSOCK=$SWAYSOCK} ${WAYLAND_DISPLAY:+WAYLAND_DISPLAY=$WAYLAND_DISPLAY} \
        ${DISPLAY:+DISPLAY=$DISPLAY} "$@"
}
msg() { as_t swaymsg "$@"; }
key() { as_t wtype "$@"; sleep 0.4; }
called() { grep -qxF "$1" "$CALLS"; }
call_of() { grep -m 1 "^$1|" "$CALLS"; }
py() { python3 -c "$@"; }

# Light Solarized, as ~/bin/theme writes it.
light_theme() {
    local names="baseA3 baseA2 baseA1 baseA0 baseB0 baseB1 baseB2 baseB3 custom"
    local colors="#fdf6e3 #eee8d5 #93a1a1 #839496 #657b83 #586e75 #073642 #002b36 #bcd1d4"
    set -- $colors
    for n in $names; do echo "set \$$n $1"; shift; done > "$H/.config/sway.d/theme.conf"
}

# --- validation -----------------------------------------------------------
check() { as_t sway -C -c "$1" >/tmp/check.log 2>&1; }
check "$CONFIG" && ok "sway -C: config with empty sway.d" || fail "sway -C: $(grep -i error /tmp/check.log | head -3)"
light_theme
echo 'output * scale 1.5' > "$H/.config/sway.d/output.conf"
chown -R t "$H/.config"
check "$CONFIG" && ok "sway -C: with theme.conf and output.conf" || fail "sway -C with includes: $(grep -i error /tmp/check.log | head -3)"
rm "$H/.config/sway.d/theme.conf" "$H/.config/sway.d/output.conf"
# -C checks the input blocks too: the config passes above only with the
# custom curve of the fork's sway; an unknown profile fails.
sed 's/accel_profile custom/accel_profile bogus/' "$CONFIG" > /tmp/bad.config
chmod 0644 /tmp/bad.config
check /tmp/bad.config && fail "sway -C accepts accel_profile bogus" || ok "sway -C checks the input blocks"
touchpad="$(sed -n '/^input type:touchpad {/,/^}/p' "$CONFIG")"
if grep -qx '    accel_profile custom' <<< "$touchpad" && grep -qE '^    pointer_accel_custom 0\.5 0\.0 ' <<< "$touchpad"; then
    ok "touchpad: a custom curve"
else
    fail "touchpad block: $touchpad"
fi
if grep -qE '^\s*xkb_options ctrl:swap_lalt_lctl$' "$CONFIG" && grep -qE '^\s*(tap|drag) disabled$' "$CONFIG"; then
    ok "keyboard and touchpad blocks"
else
    fail "input blocks: $(grep -nE 'xkb_|tap|drag' "$CONFIG")"
fi
# Pointer and scroll speeds, set on the laptop (ThinkPad P14s Gen 6). The
# touchpad has the custom curve: pointer_accel would not apply.
block() { sed -n "/^input type:$1 {/,/^}/s/^\s*$2 //p" "$CONFIG"; }
expect "touchpad: no pointer_accel" "" "$(block touchpad pointer_accel)"
expect "touchpad scroll_factor" "0.1" "$(block touchpad scroll_factor)"
# Mice: a custom curve (test/mouse-accel/test.sh checks its points).
expect "pointer accel_profile" "custom" "$(block pointer accel_profile)"
expect "pointer scroll_factor" "0.5" "$(block pointer scroll_factor)"
# The laptop's TrackPoint: its own block by identifier, adaptive.
expect "TrackPoint accel_profile" "adaptive" \
    "$(sed -n '/^input "2:10:TPPS\/2_Elan_TrackPoint" {/,/^}/s/^\s*accel_profile //p' "$CONFIG")"
expect "TrackPoint pointer_accel" "-0.36" \
    "$(sed -n '/^input "2:10:TPPS\/2_Elan_TrackPoint" {/,/^}/s/^\s*pointer_accel //p' "$CONFIG")"
# ~/bin/kb writes the session's layout into sway.d/kb.conf, so a reload
# keeps it: the keyboard block must come before the include.
kbd_line="$(grep -n -m 1 '^input type:keyboard' "$CONFIG" | cut -d: -f1)"
inc_line="$(grep -n -m 1 '^include ~/.config/sway.d/' "$CONFIG" | cut -d: -f1)"
if [ -n "$kbd_line" ] && [ -n "$inc_line" ] && [ "$kbd_line" -lt "$inc_line" ]; then
    ok "keyboard block before the sway.d include (kb.conf wins)"
else
    fail "keyboard block at line $kbd_line, sway.d include at line $inc_line"
fi
# X11 programs run on xwayland-satellite; one line switches back to sway's
# own Xwayland (blurry at a fractional scale).
expect "sway's Xwayland disabled in one line" "1" "$(grep -cx 'xwayland disable' "$CONFIG")"

# The physical left Alt key (<LALT>) gives Control with the config's
# layout and options (macOS layout of the left modifiers).
layout="$(sed -n 's/^\s*xkb_layout //p' "$CONFIG")"
options="$(sed -n 's/^\s*xkb_options //p' "$CONFIG")"
xkbcli compile-keymap --layout "$layout" --options "$options" > /tmp/keymap
if grep -qE 'key <LALT>.*Control_L' /tmp/keymap && grep -E 'modifier_map Control' /tmp/keymap | grep -q '<LALT>'; then
    ok "physical Alt gives Control ($layout, $options)"
else
    fail "LALT: $(grep -E 'key <LALT>|modifier_map Control' /tmp/keymap)"
fi

# --- running sway ---------------------------------------------------------
# As wayland-session/sway-session starts it: DISPLAY is the display of
# xwayland-satellite (WLR_BACKENDS keeps wlroots from opening it).
readonly X_DISPLAY=:5
# Runs the command (sway or the session wrapper); LOG gets its output.
start_sway() {
    local log="$1"
    shift
    unset SWAYSOCK WAYLAND_DISPLAY
    as_t "$@" >"$log" 2>&1 &
    for _ in $(seq 1 50); do ls "$RUN"/sway-ipc.*.sock >/dev/null 2>&1 && break; sleep 0.1; done
    SWAYSOCK="$(ls "$RUN"/sway-ipc.*.sock)"
    WAYLAND_DISPLAY="$(cd "$RUN" && ls wayland-? | head -n 1)"
    export SWAYSOCK WAYLAND_DISPLAY
    sleep 1
}
# sway is not readable in /proc (file capabilities): ask a child.
sway_display() {
    rm -f /tmp/display
    msg -q exec 'echo "$DISPLAY" > /tmp/display'
    sleep 0.5
    cat /tmp/display
}
export DISPLAY="$X_DISPLAY"
start_sway /tmp/sway.log sway -c "$CONFIG"
# With Xwayland disabled sway keeps the variable and runs no X server.
expect "sway keeps the session's DISPLAY" "$X_DISPLAY" "$(sway_display)"
ls /tmp/.X11-unix/X* >/dev/null 2>&1 && fail "an X server runs before xwayland-satellite: $(ls /tmp/.X11-unix)" ||
    ok "no X server of sway"

called "sway-autostart" && ok "exec ~/bin/sway-autostart" || fail "sway-autostart not run"
expect "no swaybar without the include" "[]" "$(msg -t get_bar_config | tr -d ' \n')"
pgrep -u t -a swaybg | grep -q -- '#073642' && ok "background baseA2 (dark)" || fail "swaybg: $(pgrep -u t -a swaybg)"

key -M logo -k Return -m logo
called "term" && ok "Mod+Return: ~/bin/term" || fail "Mod+Return"
key -M logo i -m logo
called "fuzzel" && ok "Mod+i: fuzzel" || fail "Mod+i"
key -M logo c -m logo
called "clip-pick" && ok "Mod+c: ~/bin/clip-pick" || fail "Mod+c"
# By letter: the ErgoDox has no key left of 1 (bindcode 49; wtype's own
# keymap gives its keys other codes, so that one is not pressed here).
key -M logo q -m logo
called "dropdown" && ok "Mod+q: ~/bin/dropdown" || fail "Mod+q"
key -k XF86Display
called "wdisplays" && ok "XF86Display: wdisplays" || fail "XF86Display"
key -k XF86AudioMute
called "amixer|set|Master|toggle" && ok "XF86AudioMute: amixer" || fail "XF86AudioMute"
key -k XF86MonBrightnessUp
if called "brightnessctl|set|+5%" && called "pkill|-USR1|-x|i3status"; then
    ok "XF86MonBrightnessUp: brightnessctl, then i3status redraws"
else
    fail "XF86MonBrightnessUp: $(tr '\n' ';' < "$CALLS")"
fi

# Window hints: the title colors of the config's variables.
key -M logo g -m logo
expect "Mod+g: sway-easyfocus, dark colors" \
    "sway-easyfocus|--label-background-color=#073642|--label-text-color=#93a1a1|--focused-background-color=#859900|--focused-text-color=#fdf6e3|focus" \
    "$(call_of sway-easyfocus)"

# Exit asks first; yes stops the session target, then sway.
key -M logo -M shift u -m shift -m logo
call_of swaynag | grep -qF '|systemctl --user stop sway-session.target; swaymsg exit' &&
    ok "Mod+Shift+u: swaynag, then stop the target and exit" || fail "Mod+Shift+u: $(call_of swaynag)"

# sway has no restart: Mod+Shift+a reloads. A reload drops runtime output
# and input settings; the config applies kanshi's layout and the touchpad
# tap choice again.
count_calls() { grep -c "^$1\$" "$CALLS" || true; }
kanshi_before="$(count_calls 'kanshictl|reload')"
touchpad_before="$(count_calls 'touchpad|restore')"
as_t swaymsg -t subscribe -m '["binding"]' > /tmp/bindings 2>&1 &
sleep 0.3
key -M logo -M shift a -m shift -m logo
grep -q '"command": "reload"' /tmp/bindings && ok "Mod+Shift+a: reload" || fail "Mod+Shift+a: $(head -c 300 /tmp/bindings)"
sleep 0.5
expect "reload: kanshictl reload" "$((kanshi_before + 1))" "$(count_calls 'kanshictl|reload')"
expect "reload: touchpad restore" "$((touchpad_before + 1))" "$(count_calls 'touchpad|restore')"

# Two windows, left to right.
order() {
    msg -t get_tree | py '
import json, sys
def leaves(n):
    if n.get("pid") and n.get("name"): yield n["name"]
    for c in n.get("nodes", []): yield from leaves(c)
tree = json.load(sys.stdin)
ws = [w for o in tree["nodes"] for w in o["nodes"] if w.get("type") == "workspace" and w["name"] == "1"]
print(" ".join(t for w in ws for t in leaves(w) if t in ("A", "B")))'
}
marks() { msg -t get_marks | tr -d '[]" \n'; }
as_t foot -T A sleep 600 >/dev/null 2>&1 & sleep 1
as_t foot -T B sleep 600 >/dev/null 2>&1 & sleep 1
expect "start: A B" "A B" "$(order)"
msg -q '[title="^A$"] focus'
key -M logo m -m logo
expect "Mod+m marks the focused window" "swap" "$(marks)"
msg -q '[title="^B$"] focus'
key -M logo -M shift m -m shift -m logo
expect "Mod+Shift+m swaps the windows" "B A" "$(order)"
expect "the mark is gone after the swap" "" "$(marks)"
msg -q '[title="^A$"] focus'
key -M logo m -m logo
key -M logo m -m logo
expect "Mod+m again removes the mark" "" "$(marks)"

# Resize mode: s grows the width by 10 %, Shift+s by 25 % (tiled: ppt).
pct() { msg -t get_tree | py '
import json, sys
def find(n):
    if n.get("name") == "A" and n.get("pid"): print(round(n["percent"] * 100))
    for c in n.get("nodes", []): find(c)
find(json.load(sys.stdin))'; }
p0="$(pct)"
key -M logo a -m logo
key s
p1="$(pct)"
key -M shift s -m shift
p2="$(pct)"
key -k Escape
expect "resize mode: s grows by 10 %, Shift+s by 25 %" "10 25" "$((p1 - p0)) $((p2 - p1))"

# Only $mod+digit switches workspaces; Ctrl+digit is the application's.
focused_ws() { msg -t get_workspaces | py 'import json,sys; print(*[w["name"] for w in json.load(sys.stdin) if w["focused"]])'; }
msg -q workspace number 3
key -M ctrl 1 -m ctrl
expect "Ctrl+1: no workspace switch" "3" "$(focused_ws)"
key -M logo 1 -m logo
expect "Mod+1: workspace 1" "1" "$(focused_ws)"

# Workspace mode: Mod+w, then the home-row key below a digit
# (c t i e o b n r s g = 1 ... 0); the mode's name is that key map.
binding_mode() { msg -t get_binding_state | py 'import json,sys; print(json.load(sys.stdin)["name"])'; }
key -M logo w -m logo
expect "Mod+w: workspace mode, named by its keys" "1c 2t 3i 4e 5o 6b 7n 8r 9s 0g" "$(binding_mode)"
key g
expect "workspace mode: g goes to workspace 10" "10" "$(focused_ws)"
expect "workspace mode: ends after the jump" "default" "$(binding_mode)"
key -M logo w -m logo
key e
expect "workspace mode: e goes to workspace 4" "4" "$(focused_ws)"
key -M logo w -m logo
key -k Escape
expect "workspace mode: Escape ends it" "default" "$(binding_mode)"
expect "workspace mode: Escape stays" "4" "$(focused_ws)"
msg -q workspace number 1
msg -q '[title="^A$"] focus'
key -M ctrl -M shift 2 -m shift -m ctrl
ws_of() { msg -t get_tree | py "
import json,sys
def find(n, ws):
    if n.get('type') == 'workspace': ws = n['name']
    if n.get('name') == '$1' and n.get('pid'): print(ws)
    for c in n.get('nodes', []) + n.get('floating_nodes', []): find(c, ws)
find(json.load(sys.stdin), None)"; }
expect "Ctrl+Shift+2: window stays on workspace 1" "1" "$(ws_of A)"
key -M logo -M shift 2 -m shift -m logo
expect "Mod+Shift+2: window to workspace 2" "2" "$(ws_of A)"

# Window rules: Wayland app_id. X11 windows on xwayland-satellite are
# Wayland windows with the WM_CLASS class as app_id.
floats() { msg -t get_tree | py "
import json,sys
def find(n):
    if n.get('name') == '$1' and n.get('pid'): print(n['type'])
    for c in n.get('nodes', []) + n.get('floating_nodes', []): find(c)
find(json.load(sys.stdin))"; }
app_of() { msg -t get_tree | py "
import json,sys
def find(n):
    if n.get('name') == '$1' and n.get('pid'): print(n.get('shell'), n.get('app_id'))
    for c in n.get('nodes', []) + n.get('floating_nodes', []): find(c)
find(json.load(sys.stdin))"; }
for id in nmrs blueman-manager blueman-services org.pulseaudio.pavucontrol wdisplays landrop-v2-electron LANDrop \
    com.onepassword.OnePassword 1Password Thunar; do
    as_t foot --app-id "$id" -T "W-$id" sleep 600 >/dev/null 2>&1 &
done
as_t foot --app-id other -T W-other sleep 600 >/dev/null 2>&1 &
# An xterm that connects while its X server starts can fail: one after
# the other, each until it maps.
mapped() { msg -t get_tree | grep -qF "\"name\": \"$1\""; }
start_x() {
    local title="$1" try
    shift
    for try in 1 2; do
        as_t xterm "$@" -T "$title" -e sleep 600 >/dev/null 2>&1 &
        for _ in $(seq 1 50); do
            mapped "$title" && return 0
            sleep 0.2
        done
    done
}
xft_dpi() { as_t xrdb -query 2>/dev/null | sed -n 's/^Xft\.dpi:\s*//p'; }

# xwayland-satellite on the session's display, as ~/bin/sway-autostart
# starts it. At scale 1.5 X11 windows get the output's pixels; sway's
# Xwayland draws them at 1x and sway scales them up (blurry).
msg -q output '*' scale 1.5
as_t xwayland-satellite "$DISPLAY" >/tmp/satellite.log 2>&1 &
for _ in $(seq 1 50); do [ -e "/tmp/.X11-unix/X${DISPLAY#:}" ] && break; sleep 0.1; done
start_x X-nmrs -class nmrs
expect "satellite: X11 window is a Wayland window, app_id = class" "xdg_shell nmrs" "$(app_of X-nmrs)"
# install4j installers (JDownloader 2): a fixed-size wizard, cut off when
# tiled; the class ends in a number that changes per run.
start_x X-install4j -class install4j-Installer378667612
# 1Password (Electron) on X11: the class of its desktop file.
start_x X-1password -class com.onepassword.OnePassword
start_x X-thunar -class Thunar
mode="$(msg -t get_outputs | py 'import json,sys; m=json.load(sys.stdin)[0]["current_mode"]; print("%dx%d" % (m["width"], m["height"]))')"
expect "satellite: X screen in output pixels" "$mode" "$(as_t xdpyinfo 2>/dev/null | awk '/dimensions:/ { print $2 }')"
# Text size: satellite sets Xft.dpi when a window gets the fractional scale.
for _ in $(seq 1 20); do [ "$(xft_dpi)" = 144 ] && break; sleep 0.2; done
expect "satellite: Xft.dpi of scale 1.5" "144" "$(xft_dpi)"

for _ in $(seq 1 50); do
    [ "$(msg -t get_tree | grep -cE '"name": "W-')" -ge 11 ] && break
    sleep 0.2
done
for t in W-nmrs W-blueman-manager W-blueman-services W-org.pulseaudio.pavucontrol W-wdisplays W-landrop-v2-electron W-LANDrop X-nmrs \
    X-install4j W-com.onepassword.OnePassword W-1Password X-1password W-Thunar X-thunar; do
    expect "$t floats" "floating_con" "$(floats "$t")"
done
expect "other windows tile" "con" "$(floats W-other)"

# Full-screen windows (video) inhibit idle: swayidle neither locks nor
# suspends.
idle() { msg -t get_tree | py "
import json,sys
def find(n):
    if n.get('name') == 'B' and n.get('pid'): print(n['idle_inhibitors']['user'])
    for c in n.get('nodes', []) + n.get('floating_nodes', []): find(c)
find(json.load(sys.stdin))"; }
expect "inhibit idle when full screen" "fullscreen" "$(idle)"

# --- swaytiles --------------------------------------------------------------
# The daemon as its user unit starts it (ExecStart), with --no-keys: the
# move, kill and float keys stay sway's own. Layouts only where picked: a
# workspace without one is left to sway. The bindings: $mod+t the layout
# menu (a stub on sway's PATH records it), $mod+Shift+Return swaps with the
# master through a nop binding the daemon reads.
key -M logo t -m logo
expect "Mod+t: swaytiles layout menu in fuzzel" "swaytiles|menu|--launcher|fuzzel" "$(call_of swaytiles)"
exec_start="$(sed -n 's/^ExecStart=//p' /src/swaytiles.service)"
expect "unit: swaytiles without key takeover" "/usr/local/bin/swaytiles --no-keys" "$exec_start"
# shellcheck disable=SC2086 # the unit's command line, split as systemd does
as_t $exec_start > /tmp/swaytiles.log 2>&1 &
sleep 1.5
pgrep -u t -f '/usr/local/bin/swaytiles --no-keys' >/dev/null && ok "swaytiles daemon runs" ||
    fail "swaytiles daemon: $(cat /tmp/swaytiles.log)"
msg -q workspace number 7
tiles() { msg -t get_tree | py '
import json, sys
def leaves(n):
    if n.get("pid") and n.get("name"): yield n["name"]
    for c in n.get("nodes", []): yield from leaves(c)
tree = json.load(sys.stdin)
ws = [w for o in tree["nodes"] for w in o["nodes"] if w.get("type") == "workspace" and w.get("num") == 7]
print(" ".join(t for w in ws for t in leaves(w)))'; }
as_t /usr/local/bin/swaytiles master
as_t foot -T C sleep 600 >/dev/null 2>&1 & sleep 1
as_t foot -T D sleep 600 >/dev/null 2>&1 & sleep 1
expect "master layout: C master, D in the stack" "C D" "$(tiles)"
msg -q '[title="^D$"] focus'
key -M logo -M shift -k Return -m shift -m logo
sleep 0.5
expect "Mod+Shift+Return: D swaps with the master" "D C" "$(tiles)"
as_t swaymsg -t subscribe -m '["binding"]' > /tmp/move-bindings 2>&1 &
sleep 0.3
key -M logo -M shift s -m shift -m logo
grep -q '"command": "move right"' /tmp/move-bindings && ok "--no-keys: Mod+Shift+s is sway's move right" ||
    fail "move key taken over: $(grep -o '"command": "[^"]*"' /tmp/move-bindings | head -3)"
# The patch's layouts: the master on the right, the stack as tabs (and as
# stacked titles) on the left.
msg -q workspace number 8
shape() { msg -t get_tree | py '
import json, sys
def show(n):
    if n.get("pid"): return n["name"]
    kids = " ".join(show(c) for c in n.get("nodes", []))
    return {"splith": "H", "splitv": "V", "tabbed": "T", "stacked": "S"}.get(n["layout"], "?") + "[" + kids + "]"
tree = json.load(sys.stdin)
ws = [w for o in tree["nodes"] for w in o["nodes"] if w.get("type") == "workspace" and w.get("num") == 8]
print(" ".join(show(c) for w in ws for c in w["nodes"]))'; }
as_t /usr/local/bin/swaytiles tabbed-master-right
as_t foot -T E sleep 600 >/dev/null 2>&1 & sleep 1
as_t foot -T F sleep 600 >/dev/null 2>&1 & sleep 1
as_t foot -T G sleep 600 >/dev/null 2>&1 & sleep 1
expect "tabbed-master-right: tabs left, master E right" "T[F G] E" "$(shape)"
as_t /usr/local/bin/swaytiles stacked-master-right
sleep 0.5
expect "stacked-master-right: stacked titles left, master E right" "S[F G] E" "$(shape)"
pkill -u t -f '/usr/local/bin/swaytiles --no-keys' || true
msg -q '[title="^(C|D|E|F|G)$"] kill'

# bin/theme writes theme.conf, which sway reads at login and on reload;
# bootstrap links the swaybar block where eww is missing.
light_theme
ln -s "$H/.config/sway/swaybar.conf" "$H/.config/sway-bar.d/swaybar.conf"
chown -h -R t "$H/.config"
msg -q reload
sleep 1
bar_id="$(msg -t get_bar_config | py 'import json,sys; print(json.load(sys.stdin)[0])')"
bar="$(msg -t get_bar_config "$bar_id")"
field() { py "import json,sys; d=json.loads(sys.argv[1]); print($1)" "$bar"; }
expect "swaybar runs i3status-kb" "~/bin/i3status-kb" "$(field 'd["status_command"]')"
expect "swaybar colors from the variables" "#859900ff" "$(field 'd["colors"]["focused_workspace_bg"]')"
expect "theme.conf reaches the bar" "#fdf6e3ff" "$(field 'd["colors"]["background"]')"
pgrep -u t -a swaybg | grep -q -- '#eee8d5' && ok "theme.conf reaches the background" || fail "swaybg: $(pgrep -u t -a swaybg)"
sed -i '/^sway-easyfocus/d' "$CALLS"
key -M logo g -m logo
expect "theme.conf reaches Mod+g" \
    "sway-easyfocus|--label-background-color=#eee8d5|--label-text-color=#586e75|--focused-background-color=#859900|--focused-text-color=#002b36|focus" \
    "$(call_of sway-easyfocus)"
# ~/bin/theme (also at every login: sway-autostart runs theme restore) sends
# the lines that use the colors again over IPC, where sway strips the
# quotes of bindsym arguments: a color must not start a shell word, or #
# starts a comment.
sed -i '/^sway-easyfocus/d' "$CALLS"
as_t "$H/bin/theme" dark >/tmp/theme.log 2>&1 || fail "theme dark: $(cat /tmp/theme.log)"
key -M logo g -m logo
expect "theme dark at runtime reaches Mod+g" \
    "sway-easyfocus|--label-background-color=#073642|--label-text-color=#93a1a1|--focused-background-color=#859900|--focused-text-color=#fdf6e3|focus" \
    "$(call_of sway-easyfocus)"

# fuzzel runs Terminal=true programs in ~/bin/term. Without exit on focus
# loss: wtype's virtual keyboard takes the keyboard focus.
mkdir -p "$H/.local/share/applications"
printf '[Desktop Entry]\nType=Application\nName=Termtest\nExec=termtest-prog --flag "a b"\nTerminal=true\n' \
    > "$H/.local/share/applications/termtest.desktop"
chown -R t "$H/.local"
as_t /usr/bin/fuzzel --no-exit-on-keyboard-focus-loss >/tmp/fuzzel-run.log 2>&1 &
sleep 1
key -s 500 termtest
key -k Return
sleep 1
expect "fuzzel: terminal programs in ~/bin/term" "term|-e|termtest-prog|--flag|a b" "$(grep '^term|' "$CALLS")"

# Mod+Alt+b / Mod+Alt+s: focus the screen left / right. Last before the
# exit: the second output could disturb the tests after it.
focused_output() { msg -t get_outputs | py 'import json,sys; print(*[o["name"] for o in json.load(sys.stdin) if o["focused"]])'; }
first_output="$(focused_output)"
msg -q create_output
second_output="$(msg -t get_outputs | py "import json,sys; print(*[o['name'] for o in json.load(sys.stdin) if o['name'] != '$first_output'])")"
msg -q output "$first_output" pos 0 0
msg -q output "$second_output" pos 4000 0
msg -q focus output "$first_output"
key -M logo -M alt s -m alt -m logo
expect "Mod+Alt+s: screen right" "$second_output" "$(focused_output)"
key -M logo -M alt b -m alt -m logo
expect "Mod+Alt+b: screen left" "$first_output" "$(focused_output)"

# The X session's Ctrl+Alt+Backspace (terminate:ctrl_alt_bksp).
pid="$(pgrep -u t -x sway)"
key -M ctrl -M alt -k BackSpace -m alt -m ctrl
for _ in $(seq 1 30); do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
kill -0 "$pid" 2>/dev/null && fail "Ctrl+Alt+BackSpace: sway still runs" || ok "Ctrl+Alt+BackSpace exits sway"
called "systemctl|--user|stop|sway-session.target" && ok "Ctrl+Alt+BackSpace stops the session target" || fail "no stop of the target"

grep -iE '\[ERROR\]' /tmp/sway.log | grep -viE 'swaybar|xwayland|status|drm|libinput|seat' | head -3 | sed 's/^/sway: /'

# --- sway's own Xwayland --------------------------------------------------
# The switch the config describes: a # before `xwayland disable`. sway
# then replaces the session's DISPLAY with its Xwayland, and the class and
# instance rules match X11 windows.
sed 's/^xwayland disable$/#&/' "$CONFIG" > /tmp/xwayland.config
chmod 0644 /tmp/xwayland.config
export DISPLAY="$X_DISPLAY"
start_sway /tmp/sway-xwayland.log sway -c /tmp/xwayland.config
DISPLAY="$(sway_display)"
if [ -n "$DISPLAY" ] && [ "$DISPLAY" != "$X_DISPLAY" ] && [ -e "/tmp/.X11-unix/X${DISPLAY#:}" ]; then
    ok "switch: sway's Xwayland listens on DISPLAY ($DISPLAY)"
else
    fail "switch: DISPLAY '$DISPLAY', sockets: $(ls /tmp/.X11-unix 2>&1)"
fi
start_x X-nmrs -class nmrs
start_x X-blueman -name blueman-manager
start_x X-pavucontrol -name pavucontrol
start_x X-landrop -class LANDrop
start_x X-install4j -class install4j-Installer378667612
start_x X-1password -class com.onepassword.OnePassword
start_x X-thunar -class Thunar
for t in X-nmrs X-blueman X-pavucontrol X-landrop X-install4j X-1password X-thunar; do
    expect "switch: $t floats" "floating_con" "$(floats "$t")"
done
expect "switch: X11 window on Xwayland" "xwayland" "$(app_of X-nmrs | cut -d' ' -f1)"
# sway exits before it answers.
msg -q exit 2>/dev/null
sleep 1

# --- the whole session ----------------------------------------------------
# wayland-session/sway-session starts sway (the caller's WLR_BACKENDS
# stays), sway runs ~/bin/sway-autostart, which starts xwayland-satellite
# on the wrapper's display. X11 programs that sway starts (bindings,
# fuzzel) open there.
install -m 0755 /src/sway-session /usr/local/bin/sway-session
install -m 0755 -o t /src/sway-autostart "$H/bin/sway-autostart"
unset DISPLAY
start_sway /tmp/sway-session.log /usr/local/bin/sway-session -c "$CONFIG"
DISPLAY="$(sway_display)"
pgrep -u t -f "xwayland-satellite $DISPLAY\$" >/dev/null && ok "session: xwayland-satellite on $DISPLAY" ||
    fail "session: no xwayland-satellite on '$DISPLAY': $(pgrep -u t -a -f xwayland)"
msg -q exec 'xterm -T X-session -e sleep 600'
for _ in $(seq 1 50); do mapped X-session && break; sleep 0.2; done
expect "session: an X11 program from sway opens on satellite" "xdg_shell XTerm" "$(app_of X-session)"
msg -q exit 2>/dev/null
sleep 1

# --- fuzzel ---------------------------------------------------------------
# The colors come from a file bin/theme writes (include=).
printf '[colors]\nbackground=fdf6e3ff\ntext=586e75ff\n' > "$H/.local/state/theme/fuzzel.ini"
chown -R t "$H/.local"
as_t fuzzel --check-config >/tmp/fuzzel.log 2>&1 && ok "fuzzel --check-config" || fail "fuzzel: $(cat /tmp/fuzzel.log)"
grep -qx 'include=~/.local/state/theme/fuzzel.ini' "$H/.config/fuzzel/fuzzel.ini" &&
    ok "fuzzel includes the theme colors" || fail "no theme include in fuzzel.ini"

# --- sway-easyfocus -------------------------------------------------------
# sway-easyfocus 1.0.1 reads the file into its CLI arguments; with an
# unknown key or without show_confirmation (a plain bool there) it
# ignores the whole file.
py '
import sys, yaml
known = {"chars", "window_background_color", "window_background_opacity", "label_background_color",
         "label_background_opacity", "label_text_color", "focused_background_color",
         "focused_background_opacity", "focused_text_color", "font_family", "font_weight", "font_size",
         "label_padding_x", "label_padding_y", "label_margin_x", "label_margin_y", "show_confirmation"}
d = yaml.safe_load(open("/home/t/.config/sway-easyfocus/config.yaml"))
bad = set(d) - known
if bad: print("FAIL: sway-easyfocus: unknown keys", sorted(bad)); sys.exit(1)
if not isinstance(d.get("show_confirmation"), bool): print("FAIL: sway-easyfocus: no show_confirmation"); sys.exit(1)
if d.get("chars") != "nrsgbeitco": print("FAIL: sway-easyfocus chars", d.get("chars")); sys.exit(1)
print("ok:   sway-easyfocus config.yaml")' || FAILED=1

exit "$FAILED"
EOF

TMP="$(mktemp -d)"
# The fork's commit and build dependencies, as bootstrap.sh pins them.
sway_ref="$(sed -n 's/^readonly SWAY_REF="\(.*\)"$/\1/p' "$ROOT/bootstrap.sh")"
sway_deps="$(sed -n 's/^readonly SWAY_BUILD_DEPS="\(.*\)"$/\1/p' "$ROOT/bootstrap.sh")"
swaytiles_ref="$(sed -n 's/^readonly SWAYTILES_REF="\(.*\)"$/\1/p' "$ROOT/bootstrap.sh")"
if [[ -z "$sway_ref" || -z "$sway_deps" ]]; then
    echo "FAIL: SWAY_REF or SWAY_BUILD_DEPS missing in bootstrap.sh"
    exit 1
fi
container="$(docker create --cap-add SYS_NICE -e SWAY_REF="$sway_ref" -e SWAY_BUILD_DEPS="$sway_deps" \
    -e SWAYTILES_REF="$swaytiles_ref" "$IMAGE" bash -c "$INNER")"
trap 'docker rm -f "$container" >/dev/null 2>&1 || true; rm -rf "$TMP"' EXIT
mkdir -p "$TMP/src"
for dir in sway fuzzel sway-easyfocus; do
    if [[ ! -d "$ROOT/.config/$dir" ]]; then
        echo "FAIL: .config/$dir is missing"
        exit 1
    fi
    cp -r "$ROOT/.config/$dir" "$TMP/src/"
done
cp "$ROOT/wayland-session/sway-session" "$ROOT/bin/sway-autostart" "$ROOT/bin/theme" "$ROOT/bin/wm-msg" \
    "$ROOT/wayland-session/swaytiles" "$ROOT/.config/systemd/user/swaytiles.service" \
    "$ROOT/patches/swaytiles-master-right-tabs.patch" "$TMP/src/"
# docker cp, not a bind mount: SELinux hosts would deny the container.
docker cp "$TMP/src" "$container:/src"
docker start -a "$container"
