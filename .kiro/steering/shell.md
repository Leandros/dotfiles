---
inclusion: fileMatch
fileMatchPattern: [".zshrc", ".lesskey", "bin/fzf-cache", "bin/pbcopy", "bin/pbpaste", "test/fzf-cache/**", "test/zsh-clipboard/**", "test/lesskey/**"]
paths: [".zshrc", ".lesskey", "bin/fzf-cache", "bin/pbcopy", "bin/pbpaste", "test/fzf-cache/**", "test/zsh-clipboard/**", "test/lesskey/**"]
---

# Shell

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

- fzf CTRL-T: `.zshrc` sets `FZF_CTRL_T_COMMAND` to `fzf-cache show` and binds
  `load:unbind(load)+reload-sync(fzf-cache update ...)`. `fzf-cache` refreshes
  in its own process group (fzf kills the reload group), locks per directory
  and command, and prunes caches older than `MAX_AGE_DAYS`.
- Clipboard in zsh (vi mode `y`/`Y`/`p`, fzf's CTRL-Y): `bin/pbcopy` and
  `bin/pbpaste` (`--primary`), scripts, not zsh functions or aliases: fzf
  runs CTRL-Y with `$SHELL -c`, which reads no .zshrc. They decide at each
  call, `WAYLAND_DISPLAY` (wl-copy/wl-paste) before `DISPLAY` (xclip),
  else tmux's buffer; `.zshrc` keeps `_clip_paste` (p). Under sway `DISPLAY` is
  xwayland-satellite's, whose X clipboard did not hold what Wayland
  programs copied: xclip printed nothing and succeeded, so `p` pasted
  nothing. An empty clipboard falls back to the primary selection, then
  zsh's CUTBUFFER. Test: `test/zsh-clipboard/test.sh` (stubs). `~/.zshrc`
  is a rendered copy: changes need bootstrap (`write_zshrc`).
- less keys: `.lesskey` (source format; Bone 2: `b`/`s` scroll left/right,
  `n`/`r` a line, `(`/`)` a page, `?`/`-` next/previous match), linked on
  every machine (`install_lesskey`). less 582+ reads `~/.lesskey`
  (`$XDG_CONFIG_HOME/lesskey` or `~/.config/lesskey` first) and ignores
  `~/.less`; older less (AL2: 458) reads only the binary `~/.less`, so
  `install_lesskey` runs `lesskey` there (`LESSKEY_SOURCE_MIN_VERSION`).
  Fedora's less has no `lesskey` program. `less` is in every distro's
  package list (minimal images lack it). Test: `test/lesskey/test.sh` (less
  in a pseudo terminal in fedora:45, debian:12, amazonlinux:2).
- `.zshrc` loads the oh-my-zsh `direnv` plugin only when `direnv` is on
  PATH (`${commands[direnv]:+direnv}` in `plugins`): without the devtools
  category the plugin printed a warning in every shell. `verify.sh` checks
  `zsh -i` for it.

## Tests

- `test/fzf-cache/test.sh`.
