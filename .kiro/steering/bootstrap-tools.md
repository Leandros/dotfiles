---
inclusion: fileMatch
fileMatchPattern: ["bootstrap.sh", "test/bootstrap/**", "lspmux.service", "git/**", "test/mosh/**", "test/rust-analyzer/**", "test/brew-packages/**", "test/just-completion/**", "test/fetch/**", ".gitconfig", "test/debuggers/**", ".gdbinit", ".gdbinit.local", ".gdb.py", ".lldbinit", "test/gdbinit/**"]
paths: ["bootstrap.sh", "test/bootstrap/**", "lspmux.service", "git/**", "test/mosh/**", "test/rust-analyzer/**", "test/brew-packages/**", "test/just-completion/**", "test/fetch/**", ".gitconfig", "test/debuggers/**", ".gdbinit", ".gdbinit.local", ".gdb.py", ".lldbinit", "test/gdbinit/**"]
---

# bootstrap.sh: CLI and dev tools

Topic file of the dotfiles steering; `dotfiles.md` has the workflow, bootstrap and test rules.

## Package quirks

- KVM/libvirt (`install_virt`, step `virt`, devtools; 2026-11-30, for
  local k3s VMs): Fedora/EL9 `libvirt-daemon-kvm` (QEMU driver only, not
  `libvirt`'s Xen/VirtualBox drivers), `libvirt-daemon-config-network`
  (NAT network `default`), `virt-install`, `qemu-img`; Debian/Ubuntu
  `qemu-system-x86` (aarch64: `qemu-system-arm qemu-efi-aarch64`),
  `qemu-utils`, `libvirt-daemon-system`, `libvirt-clients`, `virtinst`;
  `virt-manager` too with a desktop. Not on Amazon Linux (no libvirt in
  AL2023, no nested KVM on EC2) or macOS. The packages enable the daemon
  (Fedora/EL9 the modular `virt*d` sockets, Debian/Ubuntu `libvirtd`), so
  bootstrap enables nothing. The user joins `libvirt` (polkit:
  `qemu:///system` without sudo) and `kvm` (`/dev/kvm` is 0660 on Debian;
  0666 on Fedora) through `add_user_to_group` (also xremap's `input`).
  No k3d/kubectl (the user's choice). verify checks the tools and groups;
  no `virsh` without devtools.
- gdb and lldb (`install_debuggers`, step `debuggers`, devtools;
  2026-12-16): distro packages (Debian/Ubuntu, Fedora, EL9, Alma 10,
  AL2023: gdb 12-18, lldb 14-23). AL2 has no lldb package (gdb 8.0.1
  only, with a warning); macOS: lldb comes with the Command Line Tools,
  Homebrew's gdb does not run on Apple Silicon (a warning, no gdb).
  CodeLLDB bundles its own liblldb, not an `lldb` command. Debian 12's
  and Ubuntu 22.04's lldb 14 look for their Python module in
  `/usr/lib/local/lib/python3.X/dist-packages` (`lldb -P`); the package
  has it in `/usr/lib/llvm-14/lib/python3.X/dist-packages`, so each start
  printed a traceback (`No module named 'lldb.embedded_interpreter'`) and
  `script` failed; `python3-lldb` does not help. `link_lldb_python`
  links the module there (root-owned link). Links `~/.gdbinit` (2013's
  gdbinit 8.0.5, which sources `~/.gdbinit.local` and `~/.gdb.py`),
  `~/.gdbinit.local`, `~/.gdb.py`, `~/.lldbinit`. `.gdbinit`'s defines
  (`step_to_call`, `trace_calls`, `trace_run`, `entry_point`,
  `objc_symbols`) switch logging with `logging-enabled on|off`, a command in
  `.gdb.py`: gdb 12+ warned at each start about `set logging on|off`
  (deprecated for `set logging enabled on|off`; gdb checks define bodies
  when it reads them, also lines in an `if`), and gdb 8 (AL2) has no
  `enabled`. It picks the form once by `gdb.parameter("logging enabled")`
  (Python 2.7 in AL2's gdb). Tests: `test/debuggers/test.sh` (stubs);
  `test/gdbinit/test.sh` (docker: gdb 18, 12.1, 8.0.1; no start output,
  `step_to_call` in `/bin/true`, `set disable-randomization off`: docker
  forbids it); verify.sh `check_debuggers` (gdb runs `context` and
  `ignore-errors` without a warning, lldb reads `.lldbinit` and runs
  `script`).
- mosh (`install_mosh`, step `mosh`, basic; 2026-12-02): client and server
  from distro packages (Debian/Ubuntu, Fedora, EL9 from EPEL, AL2 from
  EPEL 7 through `amazon-linux-extras install epel`, macOS brew). AL2023
  has no package and no EPEL: skipped with a warning (the user's choice
  over a source build). The internal AL2 build (`system-release`
  `amzn2int`, Kingfisher repos, e.g. the dev desktop) has only the docker
  topic in its extras catalog: `install epel` exits 4 ("Topic epel is not
  found.", `ALX_TOPIC_NOT_FOUND`), so mosh is skipped with a warning there
  too; other exit codes stop bootstrap (2026-12-03). Test:
  `test/mosh/test.sh` (stubs). verify.sh on such a host reports mosh
  missing; the AL2 container (public catalog) gets EPEL. `enable_epel` (EPEL and CRB) is shared with the EL9
  desktop packages. mosh-server needs the client's UTF-8 locale installed
  (`ensure_locale`, `glibc-langpack-en`). `enable_sshd_home` allows
  firewalld's `mosh` service (UDP 60000-61000) in the `home` zone next to
  ssh (desktops only, as ssh); EC2 security groups are the user's. verify.sh starts `mosh-server new` and checks its
  `MOSH CONNECT` line.
- zsh (`install_zsh`, basic; not on macOS): built from zsh.org's tarball.
  zsh.org keeps only the newest release in `pub/` and moves older ones to
  `pub/old/`: at 5.9.3's release (2026-12) the pinned 5.9.2 gave a 404 and
  every fresh bootstrap stopped. `zsh_url` asks `pub/` (HEAD; curl retries
  server errors, not a 404), else `pub/old/`. Test: `test/zsh-url/test.sh`
  (curl stub).
- tree-sitter CLI: built with cargo; release binaries need glibc 2.39.
- yazi: the release's glibc build where glibc >= 2.39 (`YAZI_GNU_MIN_GLIBC`,
  Fedora 43+), else musl (Debian 12, Ubuntu 22.04, EL9, AL2, AL2023). Rust's
  std reads birth times with statx only on glibc: in the musl build
  `cha.btime` is nil, so `sort btime` (the config's default) ordered
  nothing and `linemode btime` was empty. Stamp `<version>+<target>`.
  verify.sh checks the build with `ldd`.
- Man pages and zsh completions (2026-12-04): helpers `install_man`
  (section from the name, into `$MAN_DIR` = `$PREFIX/share/man`, which man
  finds next to `$PREFIX/bin`), `install_man_from DIR PATTERN`,
  `install_zsh_compl NAME FILE` (into `$ZSH_COMPLETION_DIR` =
  `$PREFIX/share/zsh-completions`, on `.zshrc`'s fpath; cmp first),
  `gen_zsh_compl NAME CMD...` (a command's output, every run: follows the
  installed version), `archive_file DIR NAME` (assign its result: set -e
  does not apply to an argument). No `install -D`: macOS's install has no
  -D. From the release archive: zoxide (pages, `_zoxide`), yazi (`_yazi`,
  `_ya`), fd, ripgrep, bat (`bat.zsh` as `_bat`), just (`just.1`). Generated:
  uv, uvx, dua, typst, tree-sitter, mise, rustup, cargo (rustup's `_cargo`
  sources the toolchain's through `rustc`). just's completion is dynamic
  (`JUST_COMPLETE=zsh just`: defines a completer, then `compdef`); from
  fpath its first call only registered, so the first Tab completed nothing
  (checked with zpty); `write_just_compl` appends a call of the
  completer. Test: `test/just-completion/test.sh` (zpty; just's own script
  as the red case). fzf's page
  from the source at the tag (`fzf --man` prints it formatted), direnv's
  from its source archive, eza's from the release's `man-` and
  `completions-` archives (own stamp `eza-docs`: no rebuild). nvim and node
  pages stay in `$NVIM_HOME`/`$NODE_HOME` (man does not look there): links
  in `$MAN_DIR/man1`. Archive tools whose stamp is current but lack the
  completion or page download once more. None for: lazygit, stylua, lspmux,
  tmux-fastcopy, tmux-flash, cliphist and the cargo desktop tools. verify.sh
  `check_docs`: the files, and compinit maps each command.
- uncrustify (`install_uncrustify`, step `uncrustify`, devtools;
  2026-12-21): built from the source tag (`UNCRUSTIFY_VERSION`) with
  CMake (`cmake3` first, as nvim) and make, on every OS: no Linux or macOS
  release binaries, and distro packages range from 0.72 (Ubuntu 22.04) to
  none (AL2, AL2023). Needs C++17 and Python 3 at configure time (option
  tables): `install_python`'s, so the step runs after `python`. Installs
  the binary and `uncrustify.1`. `.uncrustify.cfg` is in the 0.66.1
  format: 0.84 warns on stderr about 15 deprecated or retyped options
  (`sp_cpp_lambda_paren`, `indent_shift = false`, ...) and still exits 0.
  verify.sh `check_uncrustify` (version; 4-space indent with
  `~/.uncrustify.cfg`, the built-in default is tabs).
- cppman (`install_cppman`, step `cppman`, devtools; 2026-12-21): a uv
  tool (`CPPMAN_VERSION`, PyPI) on `install_python`'s Python, as root:
  `UV_TOOL_DIR` `$PREFIX/share/uv/tools`, the command in `$PREFIX/bin`.
  0.6.3 follows cppreference.com's move from `/w/cpp/` to `/cpp/` (July
  2026); older versions fetch broken URLs. Pages are fetched on first use
  into `~/.cache/cppman` and rendered by its `pager.sh` with groff:
  `groff-base` (not in the slim images) or Homebrew's `groff` (macOS 13+
  has none) every run. Piped, cppman prints plain text (nvim's
  `<leader>K`, `nvim.md`). verify.sh `check_cppman` (version; fetches
  `std::vector::push_back`: needs the network).
- difftastic (`install_difftastic`, step `difftastic`, devtools;
  2026-12-07): the release's `difft` (`DIFFTASTIC_VERSION`; x86_64 static
  musl, aarch64 glibc 2.18 build, macOS aarch64-apple-darwin; no man page or
  completion upstream). Only `git df` (alias `-c diff.external=difft
  diff`) since 2026-12-22, when delta became git's diff view (the user's
  choice); until then `git/difftastic.gitconfig` set `diff.external`
  (removed; machines keep a link to nothing in `~/.config/git`, which
  nothing includes). `git difftool` stays `diff.tool` (p4merge). lazygit
  has no difft renderer (the user's choice, 2026-12-07: difftastic sizes
  its columns to the content, so the split moved from file to file;
  lazygit gives it the pane's width through a pty, `COLUMNS`). lazygit's
  `rawGit` renderer shows git's diff even with a global `diff.external`
  (checked in tmux). lazygit's `git.autoStageResolvedConflicts: false`
  (2026-12-08): it staged a binary conflict at once (no markers), with the
  new base's version, so the replayed commit's change was dropped.
  verify.sh `check_difftastic` (`git df`: difft's `a.rs --- Rust` header;
  `git diff` a patch, no `diff.external`).
- delta (`install_delta`, step `delta`, devtools; added 2026-12-22 for
  evaluation, the default the same day, the user's choice): the release's
  `delta` (`DELTA_VERSION`; x86_64 static musl, aarch64 glibc 2.18 build,
  macOS aarch64-apple-darwin), zsh completion from `delta
  --generate-completion zsh`, no man page. `git/delta.gitconfig` (linked
  to `~/.config/git/delta.gitconfig`, included from `.gitconfig`; git skips
  it where delta is missing): `core.pager = ~/bin/delta-pager`,
  `interactive.diffFilter = ~/bin/delta-pager --color-only` (`git add -p`;
  --color-only keeps the line count git requires). `bin/delta-pager`
  (`~/bin`; the `~` is expanded by git's shell): delta has no per-mode
  syntax theme, so it picks `--dark|--light` and `--syntax-theme='Solarized
  (<mode>)'` from tmux's `@color-mode`, else `~/bin/theme`, else
  `LC_COLOR_SCHEME`, else dark, and the moved-line colors of that mode
  (`DELTA_FEATURES=+zebra-<mode>`: with `+` it adds to git config's
  features; `--features=+x` does not work, `--features=x` replaces them).
  delta settings in `[delta]` (2026-12-22, the user's choice), also read by
  lazygit's delta: `line-numbers`, `navigate` (file labels start with `Δ`;
  jumps with less's next/previous match, `?`/`-` in `.lesskey`),
  `side-by-side = hunk,140` (from 140 columns a hunk that removes and adds
  is in two columns, a one-sided hunk in one). colorMoved: `.gitconfig`'s
  `diff.colorMoved = zebra` makes git mark moved lines bold purple/blue
  (removed) and bold cyan/yellow (added); delta shows such raw styles as
  they come, so `[delta "zebra-dark"]` and `"zebra-light"` (map-styles from
  delta's themes.gitconfig) put them on faint backgrounds with syntax
  colors; lazygit's entries pass `--features=zebra-{{colorScheme}}`. Find
  the styles git emits with `git diff --color=always | delta --parse-ansi`. It replaced `bin/git-delta` (`git delta <command>`, the
  evaluation's opt-in; a link to nothing stays in `~/bin`). lazygit:
  `git.diffRenderers` (0.66; `|` cycles, the first is the default):
  "delta", "delta side-by-side" (`--width={{width}}`), `rawGit` "git";
  `--{{colorScheme}}` is lazygit's answer from the terminal. Test:
  `test/delta/test.sh` (a home with the repo's `.gitconfig` and the
  links; git in a `script` pty with `DELTA_PAGER=cat PAGER=cat`; `git
  diff`, `show`, `add -p`, `df`, navigate, side by side at 160 and 100
  columns, an add-only hunk, moved-line backgrounds dark and light; lazygit
  in a private tmux server, `|` three times). delta's line numbers put `⋮` between old and new number;
  lazygit's borders are `│`. verify.sh `check_delta`, and no `core.pager`
  without devtools.
  `delta tui` (or `delta` alone in a repository; experimental, gitu-based)
  keys: `git/delta.gitconfig` (`~/.config/git/delta.gitconfig`, linked by
  `install_delta`, included from `.gitconfig`), `[delta]` `bind = <action>
  <key>`, one key per entry, an action's entries replace its defaults;
  `feature-key = <feature> <key>` for the renderer hotkeys. Defaults are
  in the binary's built-in config (`strings`, `[bindings]`; also
  `~/.config/gitu/config.toml`, not used). Bone 2 as nvim (2026-12-22, the
  user's keys): `n`/`r` line, `B`/`S` fold/unfold, `(`/`)` half page,
  `N`/`R` scroll, `Ctrl+n`/`Ctrl+r`, `Alt+n`/`Alt+r`/`Alt+b`, `?`/`-`
  next/previous match; moved: help `h` only, rebase `a` (so `a a` aborts
  a rebase), pull requests `A`, apply `t`, cherry-pick `C`, blame `W`,
  narrower context and smaller image `_`, side-by-side `|`, reword `w` in
  the rebase list. A key already bound at the top level is refused. Menus
  have their own keys (unchanged). It reads `~/.gitconfig`, not
  `GIT_CONFIG_GLOBAL`. Test: `test/delta/test.sh` (tmux: no "Fix these key
  bindings", `n r S B`, the keys in its `h` help).
- zdiff3 conflicts (2026-12-22, the user's choice; basic): git 2.35+.
  git 2.34 (Ubuntu 22.04) fails every merge on the value ("fatal: unknown
  style 'zdiff3' given for 'merge.conflictstyle'"), even when a later
  include sets diff3 (checked in ubuntu:22.04). So `.gitconfig` keeps
  `conflictstyle = diff3`, and `link_merge_zdiff3` (in `link_dotfiles`,
  `GIT_ZDIFF3_MIN_VERSION`) links `git/merge-zdiff3.gitconfig` to
  `~/.config/git/merge-zdiff3.gitconfig` only where `git --version` is
  2.35+; `.gitconfig` includes it after its `[merge]`; an older git drops
  a link it made. Test: `test/git-conflict-style/test.sh` (a conflict
  whose sides both add a line at its start: outside the markers with
  zdiff3; the helper with a stub git; ubuntu:22.04's git 2.34 without the
  link). verify.sh `check_conflict_style`.
- gh (`install_gh`, step `gh`, devtools; 2026-12-04): the release archive
  (`GH_VERSION`; static Go binary, also AL2; `macOS_arm64.zip` on macOS),
  its man pages into `$PREFIX/share/man/man1` (`gh.1` and `gh-*.1` of the
  old version removed first: one page per subcommand; not `gh*.1`, which
  would take `ghostty.1`) and `gh completion -s zsh` into
  `$PREFIX/share/zsh-completions/_gh` (on `.zshrc`'s fpath). The stamp
  check also wants the completion file, so an install without it repeats.
- AWS CLI v2 (`install_aws_cli`, step `aws-cli`, devtools; 2026-12-05):
  AWS's bundled installer zip (`AWS_CLI_VERSION`, newest in
  <https://github.com/aws/aws-cli/tags>; own Python, runs on AL2) into
  `/usr/local/aws-cli/v2/<version>`, `aws` and `aws_completer` linked into
  `/usr/local/bin`; the installer keeps old versions, so others are removed
  after an update. macOS: the `.pkg` with `installer`. OpenTofu
  (`install_tofu`, step `tofu`, devtools): the release zip
  (`OPENTOFU_VERSION`, static Go binary). Both complete through
  bashcompinit in `.zshrc` (`complete -C aws_completer aws`, `complete -C
  tofu tofu`, next to terraform's), not fpath files; aws with `-o default`
  (local paths, see `shell.md`). Downloads from
  `awscli.amazonaws.com` broke off mid-TLS with the VPN connected
  (2026-12-05); without it they work.
- Rust is not pinned: `install_rust` runs `rustup toolchain install stable`
  (installs or updates) and `rustup default stable` on every run. The
  `rust-analyzer` in `~/.cargo/bin` is a rustup proxy that runs the default
  toolchain's component; with another default it failed ("Unknown binary
  'rust-analyzer' in official toolchain").
  `component add` does not bring back a missing proxy (macOS, 2026-12-13:
  component installed, `rust-analyzer` not found), so `install_rust_analyzer`
  links it to `rustup`. Test: `test/rust-analyzer/test.sh` (stub rustup).
- rust-analyzer, rust-src and llvm-tools (devtools): rustup components of
  stable. Their builds need glibc 2.17 at most and run on AL2 (tested: analysis-stats in the
  AL2 image). A toolchain binary copied out of its toolchain fails: it loads
  `librustc_driver` from the toolchain.
- AL2 aarch64: node 16 (`NODE_VERSION_AL2_AARCH64`).
- sudo resets PATH to `secure_path` (`/sbin:/bin:/usr/sbin:/usr/bin` on AL2,
  no `/usr/local/bin`, no `~/bin`). Build as the user; run only the install
  as root (`cmake --install`), never `sudo make install`: make runs again
  and can select other tools. nvim builds from source where glibc < 2.34
  (AL2); its Makefile selects Ninja when `ninja` is in PATH.
- macOS: `.zshrc` puts `/opt/homebrew/bin` before `/usr/local/bin`, so a
  Homebrew neovim shadows bootstrap's. The pinned nvim-treesitter fails on
  0.11 (`config.lua`: "attempt to index field 'list'").
- macOS: `install_system_packages` runs `brew update` before `brew
  install`. `.zshrc` sets `HOMEBREW_NO_AUTO_UPDATE`, but formulae come from
  Homebrew's API: Homebrew 6.0.2 (not updated since 2026-06) failed with
  "unknown install step: terminate_process" when `brew install` upgraded
  gnupg 2.5.24_1 as a dependent (2026-12-14). bootstrap's `brew install`s
  go through `brew_install` (`HOMEBREW_NO_INSTALL_CLEANUP=1`): the periodic
  `brew cleanup` inside `brew install` (due after 30 days; `.cleaned` in
  the cache is touched only on success, so a failing one runs every time)
  failed on root-owned files in `~/Library/Caches/Homebrew/bootsnap`
  (Permission denied, from a `sudo brew` in 2025). Test:
  `test/brew-packages/test.sh` (stub brew).

## Tests

- Fast lspmux check: bootstrap with `BOOTSTRAP_SKIP` for all steps except
  `packages home dotfiles rust lspmux`, then `verify.sh | grep lspmux`.
- `test/fetch/test.sh`: `fetch_unpack` must die on a failed download: it runs
  in `$(...)`, where `set -e` does not apply.
