# Cheat sheet

Letters are keys of the active layout, bone2 after login. `b n r s` (left,
down, up, right) are on the keys labeled `h j k l` on QWERTY. i3, tmux and
Neovim use them the same way.

## Modifiers

In X, xremap swaps the left Alt and Ctrl keys; in sway, the XKB option
`ctrl:swap_lalt_lctl` does. Right modifiers do not change.

| Sheet | Physical key |
|---|---|
| `Mod` | Win |
| `Ctrl` | left Alt, next to Space |
| `Alt` | left Ctrl, in the corner |

## i3

### Programs

| Key | Action |
|---|---|
| `Mod+Return` | Terminal (Alacritty, or wezterm after `term --use wezterm`; a process of its own per window) |
| `Mod+i` | Program menu (i3-dmenu-desktop) |
| `Mod+c` | Clipboard history (CopyQ), at the pointer |
| `Mod+Shift+j` | Close window |

`Mod` is Super; over xrdp from a Mac also right Shift (Karabiner sends it for Cmd; `~/bin/xrdp-keys`).

### Focus and move

| Key | Action |
|---|---|
| `Mod+b` / `n` / `r` / `s` | Focus left / down / up / right |
| `Mod+Shift+b` / `n` / `r` / `s` | Move window left / down / up / right |
| `Mod+Ctrl+b` / `n` / `r` / `s` (or arrows) | Move workspace to the screen left / down / up / right |
| `Mod+Alt+b` / `s` | Focus the screen left / right |
| `Mod+arrow`, `Mod+Shift+arrow` | Same with arrow keys |
| `Mod+m`, then `Mod+Shift+m` on another window | Swap the two windows (`Mod+m` again unmarks) |
| `Mod+h` / `Mod+l` | Focus parent / child container |
| `Mod+space` | Focus between tiling and floating windows |
| `Mod+g` | Label every window; type a label (`n r s g b e i t c o`) to focus it, `Escape` cancels |

### Layout

| Key | Action |
|---|---|
| `Mod+v` | Next window opens to the right |
| `Mod+f` | Next window opens below |
| `Mod+z` | Fullscreen on/off |
| `Mod+d` | Tabbed layout |
| `Mod+u` | Split layout, toggle direction |
| `Mod+Shift+space` | Floating on/off |

### Workspaces

| Key | Action |
|---|---|
| `Mod+1` ... `Mod+0` | Go to workspace 1 ... 10 |
| `Mod+Shift+1` ... `Mod+Shift+0` | Move window to workspace 1 ... 10 |
| `Mod+Tab` | Back to the previous workspace |
| `Mod+,` / `Mod+.` | Previous / next workspace on this screen |
| `Mod+e` | Go to a workspace: type or pick its name or number (fuzzel in sway, dmenu in X); a new name creates it |
| `Mod+Shift+e` | Rename the workspace; a number moves it (and its windows) there |
| `Mod+y` | New workspace: type its name (fuzzel in sway, dmenu in X) |
| Click a workspace in the bar | Go there |

### Scratchpad

| Key | Action |
|---|---|
| `Mod+Shift+k` | Move window to the scratchpad |
| `Mod+k` | Show the last scratchpad window and start scratchpad mode; again: hide it, stop the mode |
| `Mod+b` / `Mod+s` (scratchpad mode) | Previous / next scratchpad window in its place |
| `Mod+Return` (scratchpad mode) | Stop the mode, keep the window (a click elsewhere stops it too) |
| `Mod+Shift+j` (scratchpad mode) | Close the window, stop the mode |
| `Mod+Shift+space` (scratchpad mode) | Take the window out of the scratchpad (tiled here), stop the mode |
| `Mod+Shift+b/n/r/s` (scratchpad mode) | Move the window left / down / up / right (50 px) |
| `Mod+Ctrl+b/n/r/s` (scratchpad mode) | Narrower / taller / shorter / wider (50 px; with Shift 10 px) |
| `Mod+^` (the key left of 1) or `Mod+q` | Show / hide the dropdown terminal (one for all workspaces) |

### Workspace mode

`Mod+w` starts workspace mode; each key below ends it. `Return`, `Escape` or `Mod+w` stops it. While it is on, the bar shows each workspace's key right after its number (`4e`).

| Key | Action |
|---|---|
| The home-row key below the digit: `c` `t` `i` `e` `o` / `b` `n` `r` `s` `g` | Go to workspace 1 ... 5 / 6 ... 10 |
| `Shift` + the same keys | Move window to workspace 1 ... 10 |

### Resize mode

`Mod+a` starts resize mode. `Return` or `Escape` stops it.

| Key | Action |
|---|---|
| `b` / `s` | Width -10 / +10 |
| `r` / `n` | Height -10 / +10 |
| arrows | Same |
| `Shift` + any of these | Larger steps: 50 px or 25 % instead of 10 |

### Session

| Key | Action |
|---|---|
| `Mod+Shift+w` | Reload config |
| `Mod+Shift+a` | Restart i3, keep the layout |
| `Mod+Shift+u` | Exit i3 (asks first) |
| `Mod+Escape` | Lock the screen |
| `Ctrl+Alt+Backspace` | Kill X at once |

### Mouse

| Input | Action |
|---|---|
| `Mod+left drag` | Move floating window |
| `Mod+right drag` | Resize floating window |
| Bar `KB:` left / right click | Next / previous keyboard layout |
| Bar network block, left click | Network settings (nmrs) |
| Bar `♪` block, left click | Audio devices and app streams (pavucontrol) |
| Bar tray | Bluetooth (blueman), clipboard (CopyQ) |

### Hardware keys

| Key | Action |
|---|---|
| Volume up / down | +5% / -5% |
| Mute | Mute on/off |
| Mic mute | Selected microphone mute on/off |
| Play/Pause, Next, Previous | Media player (playerctl) |
| `Print` / `Shift+Print` | Screenshot of the screen / of an area (drag) or a window (click) to `~/Pictures/Screenshots` and the clipboard |
| `Mod+Print` / `Mod+Shift+Print` | Start a video recording of the screen (sway: the focused output) / of an area or a window to `~/Videos/Screencasts`, no sound; the same key stops it. With sound: `screenshot --video --audio` |
| Display | Monitor layout (arandr) |
| Brightness up / down | Screen brightness |
| Keyboard light up / down | Keyboard backlight |

### Commands without a key

| Command | Action |
|---|---|
| `pwr lock` / `sleep` / `hibernate` | Lock / suspend / hibernate now |
| `pwr performance` / `balanced` / `battery` | Power mode (Fedora/EL) |
| `kb us` / `de` / `bone2` | Keyboard layout of the X session (on a tty: the console) |
| `kb --console us` / `de` / `bone2` | In X: the session and the console |
| `touchpad tap` / `click` / `toggle` | Tap to click / press to click (until logout) |
| `caffeinate` / `caffeinate display` | No idle suspend (and no lock or blanking) until Ctrl-C; the display still blanks without `display` (`display-off` is the same here) |
| `idle-why` / `idle-why input` | What keeps the session from locking or suspending / which input device sends events |
| `smb` | Find SMB shares on the network, pick one, mount it at `~/mnt/<host>-<share>` |
| `remmina` | Remote desktop (RDP, VNC, SSH) with saved connections |
| `btop` | CPU, memory, disks, network, temperatures, battery |
| `dua i` | Disk usage, interactive (like WinDirStat) |
| `charge limit` / `full` / `toggle` | Battery charges to 80% / to 100% |
| `flightmode on` / `off` / `toggle` | All radios off and battery power mode / back |
| `theme dark` / `light` / `toggle` | Solarized dark or light: i3 colors, Firefox, GTK apps (on next start) |
| `arandr`, `autorandr --save NAME` | Arrange and save monitor layouts |
| `rrandr` | Monitor layout with refresh rate; save with `autorandr --save NAME` |

## sway

The Wayland session (login: "Sway (dotfiles)"). Every i3 key above works the
same, except these:

| Key | Action |
|---|---|
| `Mod+i` | Program menu (fuzzel) |
| `Mod+c` | Clipboard history (cliphist in fuzzel); `Escape` keeps the clipboard |
| `Mod+g` | Label every window (sway-easyfocus, `n r s g b e i t c o`); any other key cancels |
| `Mod+t` | Tiling layout of this workspace (swaytiles, in fuzzel); workspaces without one stay sway's own |
| `Mod+Shift+Return` | Swap the focused window with the master (swaytiles layouts) |
| `Mod+Shift+a` | Reload config (sway has no restart) |
| `Mod+Shift+u` | Exit sway (asks first) |
| `Ctrl+Alt+Backspace` | Exit sway at once |
| Display key | Monitor layout (wdisplays) |
| Bar tray | Bluetooth (blueman); the tray is on the first monitor |

| Command | Action |
|---|---|
| `kanshi-save NAME` | Keep the monitor layout for these monitors; kanshi applies it when they connect |
| `kb us` / `de` / `bone2` | Keyboard layout of the sway session (also after a reload) |
| `caffeinate` / `caffeinate display` | No idle suspend (and no lock) until Ctrl-C; `pwr sleep` is refused meanwhile. The display stays on |
| `caffeinate display-off` | No idle suspend, but the screen locks and the display turns off when idle (at the suspend time; on again at the first input) |
| `idle-why` / `idle-why input` | What keeps sway from locking or suspending / which input device sends events |
| `theme dark` / `light` / `toggle` | Also the sway colors and fuzzel, at once |
| `swaytiles master` / `grid` / `default` / ... | Set the focused workspace's layout from a terminal (`default`: sway's own) |
| `wdisplays` | Arrange monitors; save with `kanshi-save NAME` |

Not in sway: xrdp (use the i3 session), CopyQ, mouse keys.

## tmux

The prefix is `Ctrl+e`. `Prefix x` means: press `Ctrl+e`, release, press `x`.
`Prefix Ctrl+e` sends `Ctrl+e` to the program.

### Session

| Key | Action |
|---|---|
| `Prefix d` | Detach |
| `Prefix w` | Tree of sessions and windows |
| `Prefix Shift+Tab` | Session list in a floating pane; pick one to switch |
| `Prefix $` | Rename session |
| `Prefix a` | Reload config |
| `Prefix T` | Dark / light status bar |
| `Prefix :` | Command prompt |
| `Prefix ?` | List all keys |

### Windows

| Key | Action |
|---|---|
| `Prefix c` | New window in the current directory |
| `Prefix Ctrl+b` / `Ctrl+s` | Previous / next window, repeatable |
| `Prefix l` | Last window |
| `Prefix Tab` | Window list in a floating pane; pick one to switch |
| `Prefix 1` ... `9` | Window 1 ... 9 |
| `Prefix >` / `<` | Move window left / right, repeatable |
| `Prefix U` | Swap window with window 1 |
| `Prefix ,` | Rename window |
| `Prefix &` | Close window (asks first) |

### Panes

| Key | Action |
|---|---|
| `Prefix i` | Split, new pane on the right |
| `Prefix t` | Split, new pane below |
| `Prefix b` / `n` / `r` / `s` | Focus left / down / up / right |
| `Prefix arrow` | Same with arrow keys |
| `Prefix B` / `N` / `R` / `S` | Resize by 10 to the left / down / up / right |
| `Prefix q` | Show pane numbers until a key press; a digit selects |
| `Prefix *` | New floating pane |
| `Prefix @` | Floating pane to tiled, tiled to floating |
| `Prefix y` | Move a floating pane, then: `1`–`4` corners, arrows edge centres, `0` fill the window; `M-1`–`M-4` / `M-arrow` the same at half size; `,` / `.` menus |
| `Prefix o` / `;` | Next / last pane (`o` also reaches floating panes) |
| `Prefix m` | Mark the pane; again: clear the mark |
| `Prefix M` | Swap the marked pane with this one (any window) |
| `Prefix z` | Zoom on/off |
| `Prefix {` / `}` | Swap with previous / next pane |
| `Prefix Space` | Next layout |
| `Prefix !` | Move pane to a new window |
| `Prefix x` | Close pane (asks first) |

### Copy mode

`Prefix [`, `Prefix PageUp` or the mouse wheel starts copy mode. `q` stops it.

| Key | Action |
|---|---|
| `b` / `n` / `r` / `s` | Cursor left / down / up / right |
| `N` / `R` | Scroll one line down / up |
| `(` / `)` | Page down / up |
| `B` / `S` | Previous / next word |
| `e` | End of word |
| `g` / `G` | Top / bottom of history |
| `f` | Search down (prompt) |
| `/` | Search up (prompt) |
| `?` / `-` | Next / previous match; no wrap at the end |
| `v` / `V` / `Ctrl+v` | Select characters / lines / block |
| `y` | Copy, stay in copy mode |
| `Y` or `Enter` | Copy and stop copy mode |
| `Prefix ]` | Paste |
| `Prefix f` | Labels on text in the pane (tmux-fastcopy); type a label to copy its text, `Tab` to select more than one |
| `Prefix g` | Jump (tmux-flash, rules of flash.nvim): type any number of characters, then the label of a match; `Enter` takes the next match, `Backspace` removes a character, `Escape` cancels. The cursor goes there in copy mode |
| `Prefix G` | Jump as `Prefix g`, in all panes of the window; a label in another pane makes that pane active. `Enter` takes the next match in the active pane |

Copies also reach the clipboard of the local terminal (OSC 52), through SSH
and mosh too.

### Mouse

| Input | Action |
|---|---|
| Click | Focus pane |
| Drag border | Resize pane |
| Wheel | Scroll (starts copy mode) |
| Drag | Select and copy |

## Neovim

`Space` is the leader key. `Space ff` means: press `Space`, `f`, `f`.
which-key shows the possible next keys after a short wait.

### Motions

| Key | Action |
|---|---|
| `b` / `n` / `r` / `s` | Left / down / up / right |
| `gn` / `gr` | Down / up by screen line |
| `B` / `S` | Previous / next word start |
| `w` | Next word end |
| `(` / `)` | Half page down / up |
| `N` / `R` | Scroll one line down / up |
| `t` | Jump: type characters, then the label (flash) |
| `T` | Search, then select the Treesitter node of a match (flash) |
| `f` / `F` / `;` | Find character forward / backward / again (flash) |
| `z(` / `z)` | Next / previous fold |

### Search and jumps

| Key | Action |
|---|---|
| `?` / `-` | Next / previous match, centered |
| `Ctrl+d` | Clear search highlight |
| `Ctrl+o` | Older cursor position |
| `Space h` / `Space l` | Older / newer cursor position |
| `Space gh` / `Space gl` | Same, in this buffer only |
| `g;` / `g,` | Older / newer change |
| `Space .` | Back in the tag stack |

### Editing

| Key | Action |
|---|---|
| `u` / `j` | Undo / redo |
| `d` `D` `c` `C` | Delete / change; registers and clipboard do not change |
| `xx` | Cut the line (old `dd`; count: `3xx`) |
| `X` | Cut to end of line (old `D`) |
| `x` (visual) | Cut |
| `y` / `Y` | Copy / copy to end of line |
| `Alt+p` / `Alt+P` | After a paste: use the older / newer copy instead (Normal mode only) |
| `"` / `@` | Show registers before use (peekaboo) |
| `<` / `>` (visual) | Indent, keep the selection |
| `Ctrl+a` / `Ctrl+x` | Increment / decrement number or date |
| `ga` + motion | Align (EasyAlign) |
| `gc` + motion, `gcc` | Comment on/off; `gcc` for one line |
| `ys` + motion + char, `yss` + char | Add surround; `yss` for the line |
| `cs` + old + new, `ds` + char | Change / delete surround |
| `gS` + char (visual) | Surround the selection |
| `ge` + `c` `p` `s` `d` `n` `l` `u` | Word to camelCase / PascalCase / snake_case / dash-case / CONSTANT_CASE / lower / UPPER |
| `geo` + letter + motion | Same, as an operator |
| `ge` + upper-case letter | Same, as an LSP rename |
| `ge.` | Pick the case from a list |
| `Ctrl+a` (insert) | Insert a register (`Ctrl+r`) |
| `Ctrl+f` | Format the file (C family: uncrustify, else clang-format) |
| `:w!!` | Write with sudo |

### Multiple cursors

| Key | Action |
|---|---|
| `Ctrl+g` | Select word under cursor; again: add next match |
| `Ctrl+g` (visual) | Select the selected text, also inside words; again: add next match |
| `Ctrl+h` / `Ctrl+l` | Add cursor down / up |

With cursors active:

| Key | Action |
|---|---|
| `h` / `l` | Add next / previous match |
| `]` / `[` | Go to next / previous cursor |
| `Ctrl+f` / `Ctrl+b` | Go to the next / previous cursor a page away |
| `q` / `Q` | Skip / remove current cursor |
| `Tab` | Cursors / selections (extend mode) |
| `b n r s`, `w`, ... | Move every cursor; in extend mode: grow every selection |
| `Shift+arrow` | Start or grow a selection at every cursor |
| `Alt+Shift+Left` / `Right` | Move every selection left / right |
| `M` | Selections across lines on/off |
| `g/` | Move or extend every cursor to a search match |
| `i` `a` `I` `A` | Insert at every cursor |
| `c` / `d` / `y` / `p` | Change / delete / copy / paste at every selection |
| `u` / `j` | Undo / redo |
| `Ctrl+a` / `Ctrl+x` | Sequence: first cursor stays, next +1, +2, ... |
| `g Ctrl+a` / `g Ctrl+x` | Same increment at every cursor |
| `Enter` | Multi-cursor keys on/off |
| `Ctrl+c` | Stop |

Commands with the multi-cursor leader `,`. which-key shows them after `,`
and waits for the key. The floaterm `,` keys are off until the cursors stop.
Without a selection, a command takes the word at each cursor.

| Key | Action |
|---|---|
| `,C` + letter | Case (which-key lists them): `S` SNAKE_UPPERCASE, `s` snake_case, `c` camelCase, `P` PascalCase, `-` dash-case, `.` dot.case, `Space` space case, `t` Title Case, `C` Capitalized, `U` UPPER, `u` lower |
| `,a` | Align the cursors |
| `,<` + char / `,>` + pattern | Align by a character / a pattern |
| `,N` / `,n` | Prepend / append numbers; prompt `start/step/separator`, e.g. `2/2/, ` |
| `,0N` / `,0n` | Same, starting at 0 |
| `,t` | Rotate the texts of the selections |
| `,d` | Duplicate the selections |
| `,s` / `,f` | Split the selections at / keep the ones that match a pattern |
| `,e` | Change the selections with a Vim expression |
| `,m` | Merge overlapping selections |
| `,L` | At most one cursor per line |
| `,g` / `,G` + chars | Move every cursor to the typed text on its line / same, remove cursors without a match |
| `,q` / `,R` | Remove the last cursor / every n-th cursor |
| `,-` / `,+` | Shrink / grow the selections on both sides |
| `,z` / `,x` / `,@` | Run a Normal-mode command / Ex command / macro at every cursor |
| `,v` / `,.` | Run a Visual-mode command / repeat the last change at every cursor |
| `,Z` / `,X` / `,V` | Run the last Normal / Ex / Visual command again |
| `,w` / `,c` | Whole-word search on/off / cycle case sensitivity |
| `,r` | Rewrite the search to match the current selection |
| `,r` / `,s` (visual) | Remove the cursors outside / inside the visual selection |
| `,S` / `` ,` `` | Search menu / tools menu |
| `,"` | Show the multi-cursor registers |
| `,Enter` | Work on one selection only, on/off |

### Windows and tabs

| Key | Action |
|---|---|
| `Ctrl+i` / `Ctrl+t` | Split side by side / one above the other |
| `Ctrl+b` / `n` / `r` / `s` | Focus left / down / up / right |
| `Ctrl+p` | Focus next window |
| `Ctrl+w B` / `N` / `R` / `S` | Move window to the far left / bottom / top / right |
| `!` / `=` | Width -5 / +5 |
| `<` / `>` | Height +5 / -5 |
| `Ctrl+y w` | All windows equal size |
| `Ctrl+y m` | Maximum height |
| `Ctrl+y t` | Move window to a new tab |
| `Space ,` / `Ctrl+y l` | Zoom on/off |
| `Space m`, then `Space u` | Swap two windows: mark one, swap from the other |
| `Ctrl+q` | Close buffer, keep window |
| `Space w` | Close all other buffers |
| `Ctrl+u n` / `Ctrl+u c` | New / close tab |
| `Ctrl+u b` / `Ctrl+u s` | Previous / next tab |
| `Space 1` ... `9` | Tab 1 ... 9 |

### Files

| Key | Action |
|---|---|
| `Space e` | File tree on/off |
| `Space ff` / `Space o` | Find files (Telescope / LeaderF) |
| `Space z` | Recent files in this directory |
| `Space fb` / `Space bb` | Open buffers (Telescope / LeaderF) |
| `Space fg` | Grep; the prompt takes rg arguments |
| `Space fs` | Search in this buffer |
| `Space fh` | Help |
| `Space fm` | Marks |
| `Space fn` | Open the last picker again |
| `Space p` | Clipboard history |
| `,cd` | Change directory to the file's directory |

### File tree

Opening a file closes the tree. With more than one window, letters mark the
windows and their borders: a window letter opens the file there, a border
letter opens a new split at that border.

| Key | Action |
|---|---|
| `Enter` / `o` | Open |
| `Tab` | Preview |
| `Ctrl+v` / `Ctrl+x` / `Ctrl+t` | Open in vertical split / horizontal split / tab |
| `e` | Show the file of the last buffer |
| `C` / `u` | Directory as root / root one level up |
| `P` / `Backspace` | Go to parent / close directory |
| `a` | Create (end with `/` for a directory) |
| `R` | Rename |
| `d` / `D` | Delete / move to trash |
| `x` / `c` / `p` | Cut / copy / paste |
| `y` / `Y` / `gy` | Copy name / relative path / absolute path |
| `H` / `I` | Dotfiles / gitignored files on/off |
| `f` / `F` | Filter / clear filter |
| `W` / `E` | Collapse / expand all |
| `[c` / `]c` | Previous / next Git change |
| `Ctrl+a` | Refresh |
| `s` | Open with the system program |
| `q` | Close |
| `g?` | All keys |

### LSP

| Key | Action |
|---|---|
| `K` | Documentation (Rust: with actions) |
| `Space K` | Reference of the symbol under the cursor. C/C++: cppreference page (cppman; `q` closes). Rust: its docs in the default browser (local docs if installed, else docs.rs); over ssh/mosh the web URL is copied to the local clipboard |
| `Ctrl+k` | Signature (normal and insert mode) |
| `Ctrl+]` | Go to definition |
| `Space ca` | Code actions (visual: for the selection; select the `use` lines for "Remove all unused imports"). Rust, unsaved edits: saves, waits for cargo check (statusline), then the list; press again to skip the wait |
| `Space cr` | Run the code lens on the line (Run test, implementations); a list if there are several |
| `Space re` | Rename |
| `Space gr` / `Space gi` / `Space gt` | List references / implementations / type definitions |
| `Space gg` / `Space ge` | Symbols in file / workspace |
| `Space v` | Treesitter symbols |
| `Space sP` | Highlight groups under the cursor |
| `Space dv` | Documentation in a split; follows the cursor |
| `Space do` | Rust: documentation in the browser (local docs if built) |
| `Space t` | Symbol tree (Navbuddy) |
| `Space dd` / `dy` / `di` / `dg` / `dr` | Preview definition / type / implementation / declaration / references |
| `Space dq` | Close all previews |
| `Space gs` | Switch source / header (C, C++) |

### Diagnostics and quickfix

| Key | Action |
|---|---|
| `Space k` | Diagnostics of this line |
| `[e` / `]e` | Next / previous diagnostic |
| `]d` / `[d` | Next / previous diagnostic |
| `Space gn` / `Space gd` | List diagnostics of file / workspace |
| `Space xd` | Diagnostics list on/off (Trouble) |
| `Space dt` | Diagnostics on/off |
| `Space q` | Quickfix list on/off |
| `>` / `<` (quickfix) | More / less context lines |
| `]q` / `[q` | Next / previous quickfix entry |

In the Trouble list:

| Key | Action |
|---|---|
| `n` / `r` | Next / previous item |
| `Enter` | Go to item / fold file |
| `o` | Go to item, close the list |
| `Ctrl+i` / `Ctrl+t` | Open item side by side / one above the other |
| `p` / `P` | Preview / automatic preview on/off |
| `s` | Severity filter |
| `A` | Refresh |
| `?` | All keys |
| `q` | Close |

### Completion and snippets

Insert mode.

| Key | Action |
|---|---|
| `Ctrl+n` | Open menu / next item |
| `Ctrl+r` | Previous item |
| `Tab` / `Shift+Tab` | Next / previous item or snippet field |
| `Enter` | Accept the selected item |
| `Ctrl+j` | Close menu |
| `Ctrl+,` / `Ctrl+.` | Scroll documentation |
| `Ctrl+s` | Expand snippet or go to next field |

### Git

Signs: `│` unstaged, `▌` staged.

| Key | Action |
|---|---|
| `Space sn` / `Space sr` | Next / previous hunk |
| `Space sp` | Preview hunk |
| `Space ss` | Stage hunk (visual: lines) |
| `Space su` | Undo last stage |
| `Space sa` | Reset hunk (visual: lines) |
| `Space sS` / `Space sU` | Stage / unstage file |
| `Space sA` | Reset file |
| `Space sb` | Blame line |
| `Space sB` / `Space sH` | Blame file / file at HEAD |
| `Space sd` | Panel of changed files |
| `Space sg` | All gitsigns actions |
| `:Neogit` | Git status buffer |

Panel of changed files (`Space sd`):

| Key | Action |
|---|---|
| `Enter` | Open file / fold directory |
| `Shift+Enter` | Open file, stay in the panel |
| `]f` / `[f` | Next / previous file, also from the file window |
| `-` / `s` / `u` | Toggle / stage / unstage file or directory |
| `o` / `O` | Show file / base version in a tab |
| `gu` | Unified diff on/off |
| `g?` | All keys |
| `q` | Close |

In the blame window, `Ctrl+r` blames again at the commit of the line.

Neogit status buffer:

| Key | Action |
|---|---|
| `n` / `r` | Down / up |
| `Tab` | Fold on/off |
| `s` / `u` | Stage / unstage |
| `S` / `U` | Stage all unstaged / unstage all staged |
| `x` | Discard |
| `Enter` | Open file |
| `c` / `P` / `p` / `f` | Commit / push / pull / fetch |
| `b` / `m` / `Z` | Branch / merge / stash |
| `l` / `d` | Log / diff |
| `?` | All keys |
| `q` | Close |

In the Neogit rebase editor, `gr` / `gn` move a commit up / down.

### Debugger

| Key | Action |
|---|---|
| `Space bl` | Launch |
| `Space bc` / `F5` | Continue (`F5` also launches) |
| `F6` | Pause |
| `Space bd` / `F3` | Stop |
| `Space bz` / `F4` | Restart |
| `Space bq` | Reset, close the debugger windows |
| `Space br` / `F9` | Breakpoint on/off |
| `Space F9` | Conditional breakpoint |
| `F8` | Function breakpoint |
| `Space bt` / `Space F8` | Run to cursor |
| `Space bn` / `F10` | Step over |
| `Space bsi` / `F11` | Step into |
| `Space bso` / `F12` | Step out |
| `Space be` / `Space bw` | Evaluate / watch an expression |
| `Space bi` | Value under cursor (visual: selection) |
| `Space bo` | Output |
| `Space ab` | All debugger actions |

### Tests

| Key | Action |
|---|---|
| `Space xx` / `Space xa` | Run nearest test / file |
| `Space xw` | Attach to the running test |
| `Space xo` | Output of the test |
| `Space xp` / `Space xq` | Output panel on/off / clear |

### Terminal

These also work in a terminal window, except `,t` and `,i`. Off while
multiple cursors are active (`,` is their leader then).

| Key | Action |
|---|---|
| `,a` | New floating terminal |
| `,n` | Show / hide terminal |
| `,b` / `,s` | Previous / next terminal |
| `,q` / `,Q` | Hide / close terminal |
| `,t` / `,i` | New terminal in a horizontal / vertical split |
| `,e` | Go to the next window |
| `,d` | Normal mode (terminal only) |
| `,,` | Type `,` (terminal only) |

### Bookmarks

| Key | Action |
|---|---|
| `mm` / `mi` | Bookmark on/off / with a note |
| `mn` / `mr` | Next / previous |
| `ma` | List all bookmarks |
| `mA` | List Vim marks (Telescope) |
| `md` / `mx` | Clear in buffer / everywhere |
| `mh` / `ml` / `mg` | Move bookmark up / down / to line |

### Comments

| Key | Action |
|---|---|
| `Space ng` / `nf` / `nc` | Doc comment for function / file / class |
| `Space cb` / `cbl` / `cbs` | Title box: heavy / left / light |
| `Space ct` / `ctl` | Title line: centered / left |
| `Space cl` | Line |
| `Space cm` | Box around the text |
| `Space cx` | Remove box |

### Cargo.toml

| Key | Action |
|---|---|
| `Space cv` / `cf` / `cd` | Crate versions / features / dependencies |

In the popup: `Enter` selects or toggles, `Ctrl+n` / `Ctrl+r` go forward /
back, `yy` copies, `q` closes.

### Pickers

Telescope:

| Key | Action |
|---|---|
| `Ctrl+n` / `Ctrl+r` | Next / previous |
| `Enter` | Open |
| `Ctrl+x` / `Ctrl+v` / `Ctrl+t` | Open in split / vertical split / tab |
| `Ctrl+q` | All results to quickfix |
| `Ctrl+k` / `Ctrl+i` (grep) | Quote the prompt / quote and add `--iglob` |
| `Esc` | Close |

LeaderF:

| Key | Action |
|---|---|
| `Ctrl+n` / `Ctrl+r` | Next / previous |
| `Ctrl+e` | Fuzzy / regex search |
| `Ctrl+t` / `Ctrl+i` / `Ctrl+x` | Open in split / vertical split / tab |
| `Ctrl+d` | Clear selections |
| `Ctrl+z` | Refresh file list |
| `Esc` | Close |

Navbuddy (`Space t`):

| Key | Action |
|---|---|
| `n` / `r` | Next / previous symbol |
| `b` / `s` | Parent / children |
| `Enter` / `o` | Go to symbol |
| `v` / `V` | Select name / scope |
| `y` / `Y` | Copy name / scope |
| `i` / `a` | Insert at start / end of name |
| `x` / `d` / `c` | Rename / delete / comment scope |
| `N` / `R` | Move symbol down / up |
| `t` | Search |
| `g?` | All keys |
| `q` / `Esc` | Close |

### Commands

| Command | Action |
|---|---|
| `:StripWhitespace` / `:StripAnsi` | Remove trailing spaces / ANSI colors |
| `:JsonMinify` | Remove spaces and line breaks |
| `:Shell cmd` / `:Make args` | Output of `cmd` / `make` in a split |
| `:EnableDarkMode` / `:EnableLightMode` | Color mode |
| `:MarkWindowSwap`, then `:DoWindowSwap` | Swap two windows |
| `:CloseAllFloatingWindows` | Close popups |
| `:RefreshLSP` / `:LspStopAll` | Restart / stop all language servers |
| `:CargoReload` | Reload the Cargo workspace (rust-analyzer) |
| `:RebuildRustWorkspace` | Reload the Cargo workspace and rebuild proc macros (Rust buffers) |
| `:NvimTreeKeepLayoutToggle` | Keep the split sizes around the tree on/off |
| `:Lazy` | Plugins; `gr` resets a plugin to the lock file |

## zsh

Vi mode (`.zshrc`): `Esc` goes to normal mode. Normal-mode keys that differ
from vi:

| Key | Action |
|---|---|
| `b` / `s` | Left / right |
| `r` / `n` | Up / down a line, else the previous / next history entry with the same start |
| `R` / `N` | Up / down one screen row of a long line |
| `B` / `S` / `w` | Word back / forward / to its end |
| `t` | Flash jump: type the start of the target, then its label; `Enter` nearest match, `Esc` cancel; also after `d` / `c` and in `v` |
| `j` | Redo |
| `y` / `Y` / `p` | Copy / cut the selection to the clipboard / paste the clipboard |
| `?` / `:` | Next / previous match of the last `/` history search |
| `f` | Edit the line in nvim |

Insert mode:

| Key | Action |
|---|---|
| `Ctrl+s` | Accept the suggestion |
| `Ctrl+r` | History (fzf; `Ctrl+n` / `Ctrl+r` down / up, `Ctrl+y` copy the command) |
| `Ctrl+t` / `Alt+c` | Insert a file / cd into a directory (fzf) |
| `Ctrl+t`, then `Ctrl+o` | Also list the files git ignores; again: without them |
| `Ctrl+z` | Bring back the suspended nvim |

## yazi

File manager (`.config/yazi/keymap.toml`). `b n r s` go left / down / up /
right as in the rest: `b` leaves a directory, `s` enters it. `, b` means:
press `,`, then `b`; yazi shows the possible next keys after the first. `~`
or `F1` lists every key.

### Moving

| Key | Action |
|---|---|
| `r` / `n` or `Up` / `Down` | Previous / next file |
| `b` / `s` or `Left` / `Right` | Parent directory / enter directory |
| `B` / `S` | Back / forward in the directory history |
| `)` / `(` | Half page up / down (also `Shift+PageUp` / `Shift+PageDown`) |
| `Ctrl+b` / `Ctrl+f` | Page up / down (also `PageUp` / `PageDown`) |
| `g g` / `G` | Top / bottom |
| `g h` / `g c` / `g d` | `~` / `~/.config` / `~/Downloads` |
| `g Space` | Type a directory to go to |
| `g f` | Follow the symlink under the cursor |
| `z` / `Z` | Jump with fzf / zoxide |

### Selecting and files

| Key | Action |
|---|---|
| `Space` | Select / unselect, then next file |
| `Ctrl+a` / `Ctrl+r` | Select all / invert the selection |
| `v` / `V` | Visual mode: select / unselect a range |
| `o` or `Enter` | Open (`O` or `Shift+Enter`: choose the program) |
| `y` / `x` | Copy / cut the selection |
| `p` / `P` | Paste / paste and overwrite |
| `Y` or `X` | Forget the copy or cut |
| `L` / `_` / `Ctrl+-` | Symlink (absolute / relative) / hard link the copied files here |
| `d` / `D` | Move to the trash / delete permanently |
| `a` | New file; a name ending in `/` makes a directory |
| `A` | Rename (the cursor stops before the extension) |
| `c c` / `c d` / `c f` / `c n` | Copy path / directory / file name / name without extension |
| `;` / `:` | Shell command (`:` waits until it ends) |
| `.` | Show / hide hidden files |
| `Escape` or `Ctrl+[` | Leave visual mode, clear the selection, cancel a search |
| `q` / `Q` | Quit / quit without changing the shell's directory |
| `Ctrl+c` | Close the tab, quit on the last one |
| `Ctrl+z` | Suspend |

### Search and view

| Key | Action |
|---|---|
| `t` / `T` | Search file names (fd) / file contents (ripgrep) |
| `Ctrl+t` | Cancel the search |
| `f` | Filter the list |
| `/` / `F` | Find a name as you type, downwards / upwards |
| `?` / `-` | Next / previous match of the last find |
| `R` / `N` | Scroll the preview up / down |
| `Tab` | Details of the file under the cursor (`Tab` or `Escape` closes) |
| `, b` / `, B` | Sort by date created, oldest / newest first (the default is newest first) |
| `, m` / `, M` | Sort by date modified / reversed |
| `, n` / `, N` | Sort by name, numbers in order / reversed |
| `, a` / `, A` | Sort alphabetically / reversed |
| `, s` / `, S` | Sort by size / reversed |
| `, e` / `, E` | Sort by extension / reversed |
| `, r` | Random order |
| `m g` | Right column: size and date modified (the default) |
| `m s` / `m b` / `m m` / `m p` / `m o` / `m n` | Right column: size / date created / date modified / permissions / owner / nothing |

### Tabs and tasks

| Key | Action |
|---|---|
| `C` | New tab in the current directory |
| `1` ... `9` | Tab 1 ... 9 |
| `[` / `]` | Previous / next tab |
| `{` / `}` | Move the tab left / right |
| `w` | Tasks (copies, deletes); `Enter` shows one, `x` cancels it, `w` closes |

## ThinkPad Fn keys

The firmware or the kernel's `thinkpad_acpi` handles these, in both
desktops; the i3 and sway configs do not bind them. `Fn` is between left
Ctrl and Super (the BIOS can swap Fn and Ctrl). Letters here are the key
labels: labeled `H` and `L` are `b` and `s` in bone2, so `Fn` instead of
`Mod` changes the power mode.

| Key | Action |
|---|---|
| `Fn+Esc` | FnLock: F1–F12 as F keys (Esc LED on) or as their icons (LED off) |
| `Fn+L` / `Fn+M` / `Fn+H` | Power mode `pwr battery` / `balanced` / `performance` (firmware profile; tuned-ppd follows, the bar shows it; not in Lenovo's guide) |
| `Fn+U`, then `Fn+S` | USB-C Restricted Mode on/off: the USB-C ports only charge, no data (an LED blinks when a USB device is plugged in) |
| `Fn+G` | TrackPoint tap gesture on/off (a double tap is a key event, unbound) |
| `Fn+4` | Sleep (logind suspends) |
| `Fn+Space` | Keyboard backlight |
| `Fn+Left` / `Fn+Right` | Home / End |
| `Fn+B` / `Fn+K` / `Fn+P` / `Fn+S` | Break / Scroll Lock / Pause / SysRq (magic SysRq: only `Alt+SysRq+s`, sync, is allowed: `kernel.sysrq = 16`) |
| `Fn+N` | System information in Windows; on Linux probably the unbound `KEY_VENDOR` |
| `Fn+Tab` | Magnifier in Windows; nothing on Linux |
| At the Lenovo logo: `F1` / `F12` / `Enter` | BIOS setup / boot menu / startup interrupt menu |

F keys with FnLock off (with it on: `Fn+F1` ...): F1 mute, F2 / F3
volume, F4 mic mute, F5 / F6 brightness, F7 display layout, F8 cycle
the power mode (`thinkpad_acpi`, tuned-ppd follows), F9 Print (screenshot),
F10 snipping, F11 phone link, F12 star (F10 to F12 unbound).
