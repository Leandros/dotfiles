# Lines configured by zsh-newuser-install
HISTFILE=~/.histfile
HISTSIZE=1000000
SAVEHIST=100000
setopt HIST_IGNORE_SPACE
setopt HIST_IGNORE_DUPS
setopt SHARE_HISTORY
setopt AUTO_PUSHD

# This needs to be run earlier than compinit
bindkey -v

# =============================================================================
# Config
# =============================================================================
export HOME=##NEWHOME##
export EDITOR=nvim
export VISUAL=nvim
export CC=gcc
export CXX=g++
export DEFAULT_USER=##NEWUSER##
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"
export LC_CTYPE="en_US.UTF-8"
export HOMEBREW_NO_AUTO_UPDATE=1
export AWS_DEFAULT_REGION="us-east-1"
export AWS_PAGER=""
# if you wish to use IMDS set AWS_EC2_METADATA_DISABLED=false
export AWS_EC2_METADATA_DISABLED=true
export VIRTUAL_ENV_DISABLE_PROMPT=1
# Claude Code: the classic renderer keeps the conversation in the
# terminal's scrollback (tmux copy mode and search); fullscreen does not.
export CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN=1
export TERRAFORM_BINARY_NAME=tofu
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DISABLE_TELEMETRY=1
export GOPATH="$HOME/gopath"

# >>> no session bus
# Without a session bus (ssh to a server), D-Bus clients start one with
# dbus-launch and leave it running. gh's keyring lookup (lazygit runs `gh
# auth token` at each start) left thousands, and they used up the user's
# inotify instances (rust-analyzer got no file watcher). "disabled:" makes
# them fail at once.
if [[ $OSTYPE == linux* && -z ${DBUS_SESSION_BUS_ADDRESS:-} && ! -S ${XDG_RUNTIME_DIR:-/nonexistent}/bus ]]; then
    export DBUS_SESSION_BUS_ADDRESS=disabled:
fi
# <<< no session bus

# Profiling
PROFILE_STARTUP=false
if [[ "$PROFILE_STARTUP" == true ]]; then
    # http://zsh.sourceforge.net/Doc/Release/Prompt-Expansion.html
    PS4=$'%D{%M%S%.} %N:%i> '
    exec 3>&2 2>$HOME/tmp/startlog.$$
    setopt xtrace prompt_subst
fi

# =============================================================================
# OS X
# =============================================================================
if [[ "Darwin" == "`uname`" ]]; then
    bindkey "^[[7~" beginning-of-line
    bindkey "^[[8~" end-of-line

    # LOL! Free C-s
    stty -ixon -ixoff

    # Homebrew
    if [[ $(uname -m) == "arm64" ]]; then
	    eval "$(/opt/homebrew/bin/brew shellenv)"
    else
        HOMEBREW_PREFIX="/usr/local"
    fi

    # Mac specificts.
    export BROWSER="/Applications/Firefox.app/Contents/MacOS/firefox"
    export FLAGS_GETOPT_CMD="$HOMEBREW_PREFIX/opt/gnu-getopt/bin/getopt"
    export GREP_OPTIONS='--color=always'
    export GREP_COLOR='1;35;40'
    export PNPM_HOME="$HOME/Library/pnpm"

# =============================================================================
# Linux
# =============================================================================
elif [[ "Linux" == "`uname`" ]]; then
    alias startx='startx -- -dpi 144'
    # Clipboard: pbcopy and pbpaste are scripts in ~/bin (bin/pbcopy,
    # bin/pbpaste): Wayland first, then X, else tmux's buffer, decided at
    # each call. Not functions, so fzf's CTRL-Y below (`$SHELL -c`) finds
    # them too. test/zsh-clipboard/test.sh.
    # The clipboard, else the primary selection (vi mode's p). An empty
    # clipboard counts as none: xclip prints nothing and succeeds when no
    # program owns it.
    _clip_paste() {
        local text
        text="$(pbpaste 2>/dev/null)"
        [[ -z $text ]] && text="$(pbpaste --primary 2>/dev/null)"
        print -rn -- "$text"
    }

    # LOL! Free C-s
    stty -ixon -ixoff

    n ()
    {
        # Block nesting of nnn in subshells
        if [ -n $NNNLVL ] && [ "${NNNLVL:-0}" -ge 1 ]; then
            echo "nnn is already running"
            return
        fi

        # The behaviour is set to cd on quit (nnn checks if NNN_TMPFILE is set)
        # If NNN_TMPFILE is set to a custom path, it must be exported for nnn to
        # see. To cd on quit only on ^G, remove the "export" and make sure not to
        # use a custom path, i.e. set NNN_TMPFILE *exactly* as follows:
        #     NNN_TMPFILE="${XDG_CONFIG_HOME:-$HOME/.config}/nnn/.lastd"
        export NNN_TMPFILE="${XDG_CONFIG_HOME:-$HOME/.config}/nnn/.lastd"
        export NNN_OPTS="dH"

        # Unmask ^Q (, ^V etc.) (if required, see `stty -a`) to Quit nnn
        # stty start undef
        # stty stop undef
        # stty lwrap undef
        # stty lnext undef

        nnn "$@"

        if [ -f "$NNN_TMPFILE" ]; then
                . "$NNN_TMPFILE"
                rm -f "$NNN_TMPFILE" > /dev/null
        fi
    }

    function y() {
        local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
        command yazi "$@" --cwd-file="$tmp"
        IFS= read -r -d '' cwd < "$tmp"
        [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
        rm -f -- "$tmp"
    }

    function logout() {
        echo "logging out in 5 s ... (ctrl-c to cancel)"
        sleep 5
        pkill -KILL -u $(whoami)
    }

    # Linux specifics.
    export BROWSER="firefox"
    export PNPM_HOME="$HOME/.local/share/pnpm"

    if [[ "$TERM" == "rxvt-unicode" ]]; then
        export TERM="xterm-256color"
    fi

# =============================================================================
# Cygwin
# =============================================================================
elif [[ "Cygwin" == "`uname -o`" ]]; then
    export TERM="xterm-256color"

    _pbcopy() { read data; echo "$data" > /dev/clipboard }
    _pbpaste() { cat /dev/clipboard }
    alias pbcopy="_pbcopy"
    alias pbpaste="_pbpaste"
fi

# =============================================================================
# ZSH
# =============================================================================
zstyle :compinstall filename $HOME'/.zshrc'
zmodload zsh/complist
zmodload zsh/mathfunc
autoload -Uz compinit && compinit
autoload -U zmv
autoload -U zcalc

zstyle ':completion:*' squeeze-slashes true
zstyle ':completion:*' special-dirs ..
zstyle ':completion:*' use-ip true
zstyle ':completion::complete:*' use-cache on
zstyle ':completion::complete:*' rehash true

# ls(1) like colors
export LS_COLORS='rs=0:di=01;34:ln=01;36:mh=00:pi=40;33:so=01;35:do=01;35:bd=40;33;01:cd=40;33;01:or=40;31;01:su=37;41:sg=30;43:ca=30;41:tw=30;42:ow=34:st=37;44:ex=01;32'
zstyle ':completion:*' list-colors ''
zstyle ':completion:*:default' list-colors ${(s.:.)LS_COLORS}

fpath=(/usr/local/share/zsh-completions $fpath)
fpath=(/opt/homebrew/share/zsh/site-functions $fpath)
fpath=($HOME/.zsh/compl $fpath)

# zmv is awesome
alias zmv='noglob zmv'
alias zcp='noglob zmv -C'
alias zln='noglob zmv -L'
alias zsy='noglob zmv -Ls'
alias mmv='noglob zmv -W'

# =============================================================================
# FZF
export FZF_DEFAULT_COMMAND='fd --strip-cwd-prefix --hidden --follow --exclude .git'

export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"

# Preview file content using bat (https://github.com/sharkdp/bat)
export FZF_CTRL_T_OPTS="
  --no-height
  --preview 'bat -n --color=always {}'
  --bind 'ctrl-t:change-preview-window(down|hidden|)'"

# CTRL-T shows the list from its last run in this directory at once, then
# swaps in the fresh list when fd is done.
if [ -x "$HOME/bin/fzf-cache" ]; then
    export FZF_CTRL_T_COMMAND="$HOME/bin/fzf-cache show $FZF_DEFAULT_COMMAND"
    FZF_CTRL_T_OPTS+="
  --bind 'load:unbind(load)+reload-sync($HOME/bin/fzf-cache update $FZF_DEFAULT_COMMAND)'"
fi

# Ctrl-O adds the files git ignores (.ignore and .fdignore still apply);
# again, it goes back to CTRL-T's list. The prompt shows which list it is.
# Not readonly: `source ~/.zshrc` would fail on it.
_FZF_IGNORED_PROMPT='+ignored> '
FZF_CTRL_T_OPTS+="
  --bind 'ctrl-o:transform:[ \"\$FZF_PROMPT\" = \"$_FZF_IGNORED_PROMPT\" ] &&
    echo \"change-prompt(> )+reload($FZF_CTRL_T_COMMAND)\" ||
    echo \"change-prompt($_FZF_IGNORED_PROMPT)+reload($FZF_DEFAULT_COMMAND --no-ignore-vcs)\"'"

export FZF_DEFAULT_OPTS="--bind=ctrl-n:down,ctrl-r:up,ctrl-b:backward-char,ctrl-s:forward-char"

# Inline mode scrolls the output above the prompt away. A tmux popup draws
# over it; outside tmux, --no-height uses the alternate screen.
export FZF_CTRL_R_OPTS="
  --tmux bottom,50%,60% --no-height
  --preview 'echo {}' --preview-window up:3:hidden:wrap
  --bind 'ctrl-p:toggle-preview'
  --bind 'ctrl-y:execute-silent(echo -n {2..} | pbcopy)+abort'
  --bind=ctrl-n:down,ctrl-r:up,ctrl-b:backward-char,ctrl-s:forward-char
  --bind=ctrl-t:toggle-sort
  --color header:italic
  --header 'Press CTRL-Y to copy command into clipboard'"

# Init fzf
if [ -x "$(command -v fzf)" ]; then
    source <(fzf --zsh)
else
    # Old way of init.
    [ -f "$HOME/.fzf.zsh" ] && source "$HOME/.fzf.zsh"
    # Init for debian
    [ -f "/usr/share/doc/fzf/examples/key-bindings.zsh" ] && . "/usr/share/doc/fzf/examples/key-bindings.zsh"
    [ -f "/usr/share/doc/fzf/examples/completion.zsh" ] && . "/usr/share/doc/fzf/examples/completion.zsh"
fi

function f {
    fzf $*
}

# -- GIT CR
# This has to happen before compinit.
if [ -x "$(command -v git-cr)" ]; then
    source <(git-cr generate-shell-compl zsh)
fi

# =============================================================================
# Atuin
# if [ -x "$(command -v atuin)" ]; then
#     eval "$(atuin init zsh)"
# fi

# =============================================================================
# OH-MY-ZSH
# =============================================================================
ZSH=$HOME/.oh-my-zsh
ENABLE_CORRECTION="false"
COMPLETION_WAITING_DOTS=false
# bracketed-paste-magic feeds pastes through zle one character at a time;
# with autosuggestions and syntax highlighting a long URL takes >10s and
# url-quote-magic backslash-escapes ? & = in it.
DISABLE_MAGIC_FUNCTIONS=true
export ZSH_THEME=""
export UPDATE_ZSH_DAYS=7

# Autosuggestion config
export ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=243"
export ZSH_AUTOSUGGEST_HISTORY_IGNORE="z *"
export ZSH_AUTOSUGGEST_COMPLETION_IGNORE="z *"

# Installation instructions:
# $ git clone https://github.com/zsh-users/zsh-autosuggestions ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions
# $ git clone https://github.com/zsh-users/zsh-syntax-highlighting.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting
# $ git clone https://github.com/zdharma-continuum/fast-syntax-highlighting.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/fast-syntax-highlighting

# Order is important. direnv only when installed (a bootstrap dev tool): its
# plugin prints a warning in every shell otherwise.
plugins=(git ${commands[direnv]:+direnv} git-prompt zsh-autosuggestions fast-syntax-highlighting)
source $ZSH/oh-my-zsh.sh


# Whole-line copies end with a newline; pasted literally it becomes an empty
# second line and the cursor sits at its start. Drop trailing newlines.
# With a selection (vi visual mode) the paste replaces it, as zsh's own
# widget does; in line mode the lines' text, so the line breaks around them
# stay.
_paste_cut_region() {
    local -i lo=$(( MARK < CURSOR ? MARK : CURSOR )) hi=$(( MARK < CURSOR ? CURSOR : MARK ))
    local -i start=lo end=hi
    if (( REGION_ACTIVE == 2 )); then
        local head=${BUFFER[1,lo]} tail=${BUFFER[hi+1,-1]}
        start=0
        if [[ $head == *$'\n'* ]]; then
            start=$(( ${#${head%$'\n'*}} + 1 ))
        fi
        end=$(( hi + ${#${tail%%$'\n'*}} ))
    elif [[ $KEYMAP != (viins|main|emacs) ]]; then
        # Vi visual mode includes the character under the cursor.
        end=$(( hi + 1 ))
    fi

    BUFFER=${BUFFER[1,start]}${BUFFER[end+1,-1]}
    CURSOR=start
    REGION_ACTIVE=0
}

_paste_strip_newline() {
    local content
    zle .bracketed-paste -N content
    while [[ $content == *$'\n' ]]; do
        content=${content%$'\n'}
    done

    if (( REGION_ACTIVE )); then
        _paste_cut_region
    fi
    LBUFFER+=$content
}
zle -N bracketed-paste _paste_strip_newline

function __git_prompt {
    # local ref=$(command git symbolic-ref HEAD 2>/dev/null || command git rev-parse --short HEAD 2>/dev/null)
    # if [ "$ref" != "" ]; then
    #     echo "%{$fg[green]%}[${ref#refs/heads/}]%{$reset_color%}"
    # fi

    ZSH_THEME_GIT_PROMPT_PREFIX="["
    ZSH_THEME_GIT_PROMPT_SUFFIX="]"
    # • ⦁   
    ZSH_THEME_GIT_PROMPT_BRANCH="%{$fg[green]%}"
    ZSH_THEME_GIT_PROMPT_STAGED="%{$fg[red]%}%{%G%}"
    ZSH_THEME_GIT_PROMPT_CONFLICTS="%{$fg[red]%}%{⚠%G%}"
    ZSH_THEME_GIT_PROMPT_CHANGED="%{$fg[blue]%}%{+%G%}"
    ZSH_THEME_GIT_PROMPT_DELETED="%{$fg[blue]%}%{-%G%}"
    ZSH_THEME_GIT_PROMPT_BEHIND="%{↓%G%}"
    ZSH_THEME_GIT_PROMPT_AHEAD="%{↑%G%}"
    ZSH_THEME_GIT_PROMPT_UNTRACKED="%{$fg[cyan]%}%{⚐%G%}"
    ZSH_THEME_GIT_PROMPT_STASHED="%{$fg_bold[blue]%}%{⚑%G%}"
    ZSH_THEME_GIT_PROMPT_CLEAN="%{$fg_bold[green]%}%{✔%G%}"
    ZSH_THEME_GIT_PROMPT_UPSTREAM_SEPARATOR="→"
    git_super_status
}

function __pyvenv_prompt {
    if [ -x "$VIRTUAL_ENV" ]; then
        venv_name=$(basename "$VIRTUAL_ENV")
        echo " 🐍(${venv_name})"
    fi
}

if [ "$EUID" = "0" ]; then
    promptchar="%{$fg[red]%}#%{$reset_color%}"
elif [ -n "$SSH_CLIENT" ] || [ -n "$SSH_TTY" ] || [ -n "$SSH_CONNECTION" ]; then
    promptchar="%{$fg[magenta]%}%%%%%{$reset_color%}"
else
    promptchar="%{$fg[magenta]%}%%%{$reset_color%}"
fi

if [ "$EUID" = "0" ]; then
    colorprefix="%{$fg[red]%}"
else
    colorprefix="%{$fg[magenta]%}"
fi
usrprefix="${colorprefix}[%n@${HOST:0:16}]%{$reset_color%} "

export PS1=$'
$usrprefix%{$fg[blue]%}%~%{$reset_color%} $(__git_prompt)$(__pyvenv_prompt)%(?..%F{red} [%?]%f)
$promptchar '
export PS2="%{$fg_blod[black]%}%_> %{$reset_color%}"

# This disables the prompt on the right.
unset RPROMPT

# Uncomment this, and the lines below using it to re-enable the RPROMPT.
# export _RPS1="%(?.%{$fg[green]%}✓%{$reset_color%}.%{$fg[red]%}✗ %?%{$reset_color%})"

# Insert mode cursor: a beam (DECSCUSR 6). kmscon (TERM=kmscon, the
# console) draws its beam in place of the character under it, so there an
# underline (4), which keeps the character. Inside tmux, tmux's override
# for kmscon clients does the same.
if [[ $TERM == kmscon ]]; then
    _cursor_ins='\e[4 q'
else
    _cursor_ins='\e[6 q'
fi

function zle-line-init {
    # local insert="%{$fg[blue]%}INSERT%{$reset_color%}"
    # RPS1="${${KEYMAP/vicmd/NORMAL}/(main|viins)/$insert} $_RPS1"
    # zle reset-prompt

    # Use beam shape cursor.
    # https://vt100.net/docs/vt510-rm/DECSCUSR
    echo -ne "$_cursor_ins"
}
zle -N zle-line-init

function zle-keymap-select {
    # local insert="%{$fg[blue]%}INSERT%{$reset_color%}"
    # RPS1="${${KEYMAP/vicmd/NORMAL}/(main|viins)/$insert} $_RPS1"
    # zle reset-prompt

    case $KEYMAP in
        vicmd) echo -ne '\e[2 q';; # block
        viins|main) echo -ne "$_cursor_ins";; # beam
    esac
}
zle -N zle-keymap-select

echo -ne "$_cursor_ins" # Use beam shape cursor on startup.
preexec() { echo -ne "$_cursor_ins" ;} # Use beam shape cursor for each new prompt.

# =============================================================================
# General Config
# =============================================================================
# Make use of the dirstack
DIRSTACKSIZE=9
DIRSTACKFILE=~/.zdirs
if [[ -f $DIRSTACKFILE ]] && [[ $#dirstack -eq 0 ]]; then
  dirstack=( ${(f)"$(< $DIRSTACKFILE)"} )
  [[ -d $dirstack[1] ]] && cd $dirstack[1] && cd $OLDPWD
fi
# Tools that copy functions from this shell but not its variables (Claude
# Code's shell snapshot) call chpwd without DIRSTACKFILE.
chpwd() {
  [[ -n $DIRSTACKFILE ]] || return 0
  print -l $PWD ${(u)dirstack} >$DIRSTACKFILE
}

# >>> ssh theme
# Send the light/dark setting along, so tmux and nvim on the server follow
# it: ~/bin/theme on the desktop, else one received over ssh (servers pass it
# on). The server needs `AcceptEnv LC_COLOR_SCHEME` (bootstrap.sh). Fixed at
# connect time; tmux applies a newer one on the next attach.
_color_scheme() {
  local scheme=${LC_COLOR_SCHEME:-}
  [[ -x ~/bin/theme ]] && scheme=$(~/bin/theme show 2>/dev/null)
  # Only these two: mosh puts the value into a remote shell command.
  [[ $scheme == (dark|light) ]] && print -r -- $scheme
}
ssh() {
  local scheme=$(_color_scheme)
  if [[ -n $scheme ]]; then
    LC_COLOR_SCHEME=$scheme command ssh -o SendEnv=LC_COLOR_SCHEME "$@"
  else
    command ssh "$@"
  fi
}
# mosh runs the ssh binary, not the function above, and forwards only the
# standard locale variables: the remote shell sets the variable for
# mosh-server, whose login shell inherits it. Needs no AcceptEnv (AL2).
mosh() {
  local scheme=$(_color_scheme)
  if [[ -n $scheme ]]; then
    command mosh --server="LC_COLOR_SCHEME=$scheme mosh-server" "$@"
  else
    command mosh "$@"
  fi
}
# <<< ssh theme

# =============================================================================
# Vi Mode
# =============================================================================
# Enable Vi mode
bindkey -v

# Just if dots appear again
# bindkey "^I" expand-or-complete

# Normal bindings
bindkey -M vicmd "s" forward-char
bindkey -M vicmd "b" backward-char
bindkey -M vicmd "n" down-line-or-beginning-search
bindkey -M vicmd "r" up-line-or-beginning-search
bindkey -M vicmd "B" backward-word
bindkey -M vicmd "S" forward-word
bindkey -M vicmd "w" vi-forward-word-end
bindkey -M vicmd "$" end-of-line
bindkey -M vicmd "0" beginning-of-line
bindkey -M vicmd "u" undo
bindkey -M vicmd "j" redo
bindkey -M vicmd "gg" beginning-of-buffer-or-history
bindkey -M vicmd "G" end-of-buffer-or-history
bindkey -M vicmd "v" visual-mode
bindkey -M vicmd "f" edit-command-line
bindkey -M vicmd "?" vi-repeat-search
bindkey -M vicmd ":" vi-rev-repeat-search # was execute-named-cmd
#bindkey -M vicmd "y" yank
#bindkey -M vicmd " " magic-space

# Bindings for zsh-autosuggestions
bindkey -M viins "" autosuggest-accept

# Search on steroids.
# Replaced by fzf
# bindkey "^R" history-incremental-pattern-search-backward
# bindkey "^S" history-incremental-pattern-search-forward

# Bind Up and Down keys again
bindkey -M vicmd "OA" up-line-or-beginning-search
bindkey -M vicmd "OB" down-line-or-beginning-search
bindkey -M viins "OA" up-line-or-beginning-search
bindkey -M viins "OB" down-line-or-beginning-search

# Move physical line up and down
_physical_up_line()   { zle backward-char -n $COLUMNS }
_physical_down_line() { zle forward-char  -n $COLUMNS }
zle -N physical-up-line _physical_up_line
zle -N physical-down-line _physical_down_line
bindkey -M vicmd "R" physical-up-line
bindkey -M vicmd "N" physical-down-line

# >>> flash jump
# t in vi normal mode: flash.nvim's jump for the command line. Type the start
# of the target, then the label shown after its match; Enter takes the
# nearest match, Escape cancels. Also a motion (d t, c t) and in visual mode.
# Labels, smartcase and colors as nvim's flash and tmux-flash.
typeset -g _FLASH_LABELS=ctieobnrsgjduaxphlmwfvyz
typeset -gA _FLASH_DARK=(
    backdrop 'fg=#586e75'
    match 'fg=#002b36,bg=#b58900'
    label 'fg=#002731,bg=#ffffff,bold'
)
typeset -gA _FLASH_LIGHT=(
    backdrop 'fg=#93a1a1'
    match 'fg=#fdf6e3,bg=#b58900'
    label 'fg=#fdf6e3,bg=#d33682,bold'
)

# tmux's setting follows the desktop live; outside tmux, ~/bin/theme's or
# the one ssh brought.
_flash_scheme() {
    local scheme
    if [[ -n ${TMUX:-} ]]; then
        scheme=$(tmux show-options -gqv @color-mode 2>/dev/null)
    elif (( $+functions[_color_scheme] )); then
        scheme=$(_color_scheme)
    fi
    print -r -- ${scheme:-dark}
}

# The helpers share _flash_jump's fl_* locals: fl_text and fl_cursor (the
# line), fl_pat (typed), fl_starts (0-based match starts, nearest first),
# fl_labels (free labels, in fl_starts order).

# Smartcase: an upper-case letter makes the search exact.
_flash_nocase() {
    [[ $fl_pat != *[[:upper:]]* ]]
}

_flash_matches() {
    local text=$fl_text pat=$fl_pat
    if _flash_nocase; then
        text=${(L)text}
        pat=${(L)pat}
    fi

    # (b): the typed characters are literal, not a pattern.
    local quoted=${(b)pat}
    local -a keyed
    local -i i=1 start dist dir
    while (( (i = ${text[(ib:i:)$quoted]}) <= $#text )); do
        start=$(( i - 1 ))
        if (( start >= fl_cursor )); then
            dist=$(( start - fl_cursor )) dir=0
        else
            dist=$(( fl_cursor - start )) dir=1
        fi

        # Zero-padded: a string sort orders by distance, then forward first.
        keyed+=("${(l:7::0:)dist}$dir:$start")
        (( i++ ))
    done
    fl_starts=(${${(o)keyed}##*:})
}

# A label must not be the character after a match: typed, it continues the
# pattern.
_flash_labels() {
    local text=$fl_text free=$_FLASH_LABELS next start
    if _flash_nocase; then
        text=${(L)text}
    fi

    for start in $fl_starts; do
        next=${text[start + $#fl_pat + 1]}
        free=${free/${(b)next}}
    done
    fl_labels=(${(s::)free})
}

# REPLY: where fl_text's character $1 is in fl_shown. Reads _flash_render's
# inserted and padded.
_flash_disp() {
    local -i q=$1 p
    REPLY=$q
    for p in ${(k)inserted}; do
        if (( p <= q )); then
            (( REPLY += 1 ))
        fi
    done
    for p in ${(k)padded}; do
        if (( p < q )); then
            (( REPLY += ${padded[$p]} ))
        fi
    done
}

# Sets fl_shown (fl_text with the labels), fl_shown_cursor and fl_hl
# (region_highlight). A label overlays the character after its match, padded
# to a wide character's width, so the text does not move; before a line
# break, a tab or at the end it is inserted.
_flash_render() {
    local -A label_at inserted padded
    local -i k p prev=0 w
    for (( k = 1; k <= $#fl_labels && k <= $#fl_starts; k++ )); do
        label_at[$(( fl_starts[k] + $#fl_pat ))]=$fl_labels[k]
    done

    local -a cuts=(${(on)${(k)label_at}})
    local c pad
    fl_shown=
    for p in $cuts; do
        fl_shown+=${fl_text[prev + 1, p]}
        c=${fl_text[p + 1]}
        w=${(m)#c}
        if [[ -z $c || $c == [[:cntrl:]] ]] || (( w < 1 )); then
            fl_shown+=${label_at[$p]}$c
            inserted[$p]=1
        else
            printf -v pad '%*s' $(( w - 1 )) ''
            fl_shown+=${label_at[$p]}$pad
            padded[$p]=$(( w - 1 ))
        fi
        prev=$(( p + 1 ))
    done
    fl_shown+=${fl_text[prev + 1, -1]}

    fl_hl=("0 $#fl_shown ${fl_style[backdrop]}")
    local -i start from
    for start in $fl_starts; do
        _flash_disp $start
        from=$REPLY
        _flash_disp $(( start + $#fl_pat - 1 ))
        fl_hl+=("$from $(( REPLY + 1 )) ${fl_style[match]}")
    done
    for p in $cuts; do
        _flash_disp $p
        if (( ${inserted[$p]:-0} )); then
            fl_hl+=("$(( REPLY - 1 )) $REPLY ${fl_style[label]}")
        else
            fl_hl+=("$REPLY $(( REPLY + 1 + ${padded[$p]} )) ${fl_style[label]}")
        fi
    done

    _flash_disp $fl_cursor
    fl_shown_cursor=$REPLY
}

_flash_search() {
    fl_starts=()
    fl_labels=()
    if [[ -z $fl_pat ]]; then
        return
    fi

    _flash_matches
    _flash_labels
}

_flash_show() {
    _flash_render
    BUFFER=$fl_shown
    CURSOR=$fl_shown_cursor
    region_highlight=("${fl_hl[@]}")
    zle -R "flash: $fl_pat"
}

# Reads keys until a jump or a cancel; sets fl_target to the chosen start.
_flash_loop() {
    local key
    local -i k
    while true; do
        _flash_show
        if ! read -k 1 key; then
            return
        fi

        case $key in
            ($'\e'|$'\C-c'|$'\C-g')
                return
                ;;
            ($'\r'|$'\n')
                fl_target=${fl_starts[1]-}
                return
                ;;
            ($'\C-?'|$'\C-h')
                if [[ -z $fl_pat ]]; then
                    return
                fi
                fl_pat=${fl_pat%?}
                _flash_search
                continue
                ;;
        esac

        k=${fl_labels[(Ie)$key]}
        if (( k && k <= $#fl_starts )); then
            fl_target=${fl_starts[k]}
            return
        fi

        # As flash.nvim: a pattern without a match ends the jump.
        fl_pat+=$key
        _flash_search
        if (( ! $#fl_starts )); then
            return
        fi
    done
}

_flash_jump() {
    emulate -L zsh
    local fl_text=$BUFFER fl_pat= fl_shown fl_target=
    local -i fl_cursor=$CURSOR fl_shown_cursor
    local -i mark=$MARK region=$REGION_ACTIVE undo=$UNDO_CHANGE_NO
    local -a fl_starts fl_labels fl_hl highlights=("${region_highlight[@]}")
    local -A fl_style
    if [[ $(_flash_scheme) == light ]]; then
        fl_style=("${(@kv)_FLASH_LIGHT}")
    else
        fl_style=("${(@kv)_FLASH_DARK}")
    fi

    # The labels are edits of the line: take them back also after Ctrl-C,
    # and drop them from the undo history.
    {
        _flash_loop
    } always {
        BUFFER=$fl_text
        zle undo $undo
        region_highlight=("${highlights[@]}")
        MARK=$mark
        REGION_ACTIVE=$region
        CURSOR=${fl_target:-$fl_cursor}
    }
}
zle -N flash-jump _flash_jump
bindkey -M vicmd "t" flash-jump
# <<< flash jump

# Insert mode bindings
bindkey -M viins "" backward-delete-char

# Copy & Paste
x-copy() {
    zle copy-region-as-kill
    print -rn -- $CUTBUFFER | pbcopy
    zle visual-mode
}
zle -N x-copy

x-cut() {
    zle kill-region
    print -rn -- $CUTBUFFER | pbcopy
}
zle -N x-cut

x-paste() {
    # The clipboard, then the primary selection, then zsh's own kill buffer.
    local PASTE
    if (( $+functions[_clip_paste] )); then
        PASTE=$(_clip_paste)
    else
        PASTE=$(pbpaste 2>/dev/null)
    fi
    [[ -z $PASTE ]] && PASTE=$CUTBUFFER
    LBUFFER="$LBUFFER${RBUFFER:0:1}"
    RBUFFER="$PASTE${RBUFFER:1:${#RBUFFER}}"
}
zle -N x-paste

bindkey -M vicmd "y" x-copy
bindkey -M vicmd "Y" x-cut
bindkey -M vicmd "p" x-paste

autoload -Uz narrow-to-region
function _history-incremental-preserving-pattern-search-backward {
    local state
    MARK=CURSOR  # magick, else multiple ^R don't work
    narrow-to-region -p "$LBUFFER${BUFFER:+>>}" -P "${BUFFER:+<<}$RBUFFER" -S state
    zle end-of-history
    zle history-incremental-pattern-search-backward
    narrow-to-region -R state
}
zle -N _history-incremental-preserving-pattern-search-backward

# Only overwrite ^R when `fzf` doesn't exist
if [ -z "$(command -v fzf)" ]; then
    bindkey -M viins "" _history-incremental-preserving-pattern-search-backward
    bindkey -M vicmd "" _history-incremental-preserving-pattern-search-backward
    bindkey -M isearch "" history-incremental-pattern-search-backward
fi

# Also bounds bracketed-paste: zsh ends the paste at the first pause longer
# than this, and a paste over ssh arrives in chunks. 10ms (=1) truncated
# long URLs; 50ms is still instant for Esc in vi mode.
export KEYTIMEOUT=5

# This will put (n)vim in the background and revive it back.
# It's triggered with ^Z.
foreground-vim() {
    fg %nvim 2>/dev/null >/dev/null || fg %vim 2>/dev/null >/dev/null
}
zle -N foreground-vim
bindkey '^Z' foreground-vim


# =============================================================================
# Aliases
# =============================================================================
alias g=git
alias ti='tig status'
alias tigs='tig status'
alias copy='noeol | pbcopy'
alias fuck='sudo $(history -p \!\!)'
alias lsfiles='for f in *; do [[ -f "$f" ]] && ls -- "$f"; done'
alias lsfilesrec="tree -if --noreport . | sed 's/^\.\///g'"
alias untargz='tar -xzf'
alias untarbz='tar -xjf'
alias targz='tar -czf'
alias tarbz='tar -cjf'
alias m='mutt -F ~/.mutt/muttrc1'
alias m1='mutt -F ~/.mutt/muttrc1'
alias m2='mutt -F ~/.mutt/muttrc2'
alias m3='mutt -F ~/.mutt/muttrc3'
alias gb1='goobook -c ~/.mutt/goobook/goobookrc_private'
alias gb2='goobook -c ~/.mutt/goobook/goobookrc_appico'
alias gb3='goobook -c ~/.mutt/goobook/goobookrc_arvidio'
alias ccp='rsync -ah --progress'
alias ytdl="yt-dlp -f 'bestvideo[ext=mp4]+bestaudio[ext=m4a]/best[ext=mp4]/best'"
alias vim='nvim'
alias tf='tofu'
alias p='pnpm'
alias pnx="pnpm nx"
alias bc='bc -l'

# Less modes
export LESS="-R"
export LESSOPEN="|~/.lessfilter %s"

# Difft
export DFT_SORT_PATHS="true"
export DFT_SKIP_UNCHANGED="true"

# Ignore these commands in history
alias cd=' cd'

# Amazon
if [ -d "$HOME/.brazil_completion" ]; then
    alias bb='brazil-build'
    alias b='brazil'
    alias bws='brazil ws'
    alias bre='brazil-runtime-exec'
    alias brc='brazil-recursive-cmd'
    alias bbr='brc brazil-build'
    alias bball='brc --allPackages'
    alias bbb='brc --allPackages brazil-build'

    brazil() {
        unfunction "$0"
        source "$HOME/.brazil_completion/zsh_completion"
        $0 "$@"
    }

    if [ -d "$HOME/.toolbox" ]; then
        alias tb='toolbox'
    fi
fi

# ls replacements.
if [ -x "$(command -v eza)" ]; then
    alias ls=' eza'
    alias l=' eza -lah --sort=created --time=created'
elif [[ "Linux" == "`uname`" ]]; then
    alias ls=' ls'
    alias l=' ls -lah'
else
    alias ls=' ls --color=auto'
    alias l=' ls -lah'
fi

# Highlight current day
cal() {
    /usr/bin/cal $* | grep --color -EC6 "\b$(date +%e | sed "s/ //g")\b"
}

# Print the current week of the year (with Monday as first day of week).
week() {
    /usr/bin/date +"Week %V of %Y"
}

# Easyily convert between hex and decimal
h2d() { echo "ibase=16; $@" | bc }
d2h() { echo "obase=16; $@" | bc }

# Objdump shortcut
function dump {
    if [ -x "$(command -v gobjdump)" ]; then
        command gobjdump -Mintel -S $@
    else
        command objdump -Mintel -S $@
    fi
}

# Mutt command
mutt() {
    local cwd=$(pwd)
    cd ~/
    command mutt $@
    cd $cwd
}

# GN with python3
if [[ "$OSTYPE" =~ darwin* ]]; then
    gn() {
        command gn $@ --script-executable=python3
    }
fi

# up x -- move up x levels
up() {
  local op=print
  [[ -t 1 ]] && op=cd
  case "$1" in
    '') up 1;;
    -*|+*) $op ~$1;;
    <->) $op $(printf '../%.0s' {1..$1});;
    *) local -a seg; seg=(${(s:/:)PWD%/*})
       local n=${(j:/:)seg[1,(I)$1*]}
       if [[ -n $n ]]; then
         $op /$n
       else
         print -u2 up: could not find prefix $1 in $PWD
         return 1
       fi
  esac
}

# Short of learning how to actually configure OSX, here's a hacky way to use
# GNU manpages for programs that are GNU ones, and fallback to OSX manpages
# otherwise oh, and colorized
alias gnuman='_() { echo $1; man -M $(brew --prefix)/opt/coreutils/libexec/gnuman $1 1>/dev/null 2>&1;  if [ "$?" -eq 0  ]; then man -M $(brew --prefix)/opt/coreutils/libexec/gnuman $1; else man $1; fi  }; _'

man() {
    env \
        LESS_TERMCAP_mb=$(printf "\e[1;31m") \
        LESS_TERMCAP_md=$(printf "\e[1;31m") \
        LESS_TERMCAP_me=$(printf "\e[0m") \
        LESS_TERMCAP_se=$(printf "\e[0m") \
        LESS_TERMCAP_so=$(printf "\e[1;44;33m") \
        LESS_TERMCAP_ue=$(printf "\e[0m") \
        LESS_TERMCAP_us=$(printf "\e[1;32m") \
            command man "$@"
}

# Convert man page to pdf
man-pdf () {
    man -t "$@" | pstopdf -i -o "$@.pdf"
}

countdown() {
    local target=$(($(date +%s) + $1))
    while [ "$target" -ge `date +%s` ]; do
        echo -ne "$(date -u --date @$(($target - `date +%s`)) +%H:%M:%S)\r"
        sleep 0.1
    done
    echo -e "Countdown Over!"
}

stopwatch() {
  date1=`date +%s`;
   while true; do
    echo -ne "$(date -u --date @$((`date +%s` - $date1)) +%H:%M:%S)\r";
    sleep 0.1
   done
}

install-rust-analyzer() {
    local archive_name
    if [[ "Darwin" == "`uname`" ]]; then
        if [[ $(uname -m) == "arm64" ]]; then
            archive_name="rust-analyzer-aarch64-apple-darwin.gz"
        else
            archive_name="rust-analyzer-x86_64-apple-darwin.gz"
        fi
    elif [[ "Linux" == "`uname`" ]]; then
        archive_name="rust-analyzer-x86_64-unknown-linux-gnu.gz"
    fi

    curl -L https://github.com/rust-analyzer/rust-analyzer/releases/latest/download/$archive_name | \
        gunzip -c - > ~/bin/rust-analyzer
    chmod +x ~/bin/rust-analyzer
}

# extract any format
extract () {
    if [ -f $1 ]; then
        case $1 in
            *.tar.bz2)   tar xjf $1;;
            *.tar.gz)    tar xzf $1;;
            *.tar.xz)    tar xJf $1;;
            *.bz2)       bunzip2 $1;;
            *.rar)       rar x $1;;
            *.gz)        gunzip $1;;
            *.tar)       tar xf $1;;
            *.tbz2)      tar xjf $1;;
            *.tgz)       tar xzf $1;;
            *.zip)       unzip $1;;
            *.Z)         uncompress $1;;
            *.7z)        7z x $1;;
            *)           echo "'$1' cannot be extracted via extract()";;
        esac
        else
            echo "'$1' is not a valid file"
    fi
}

# Better SCP using RSYNC
rscp () {
    local sshflags=""
    for arg in "$@"; do
        case "$arg" in -*) sshflags="$sshflags $arg"; shift; sshflags="$sshflags $1"; shift;; esac
    done

    rsync -avzh --info=progress2 -e "ssh ${sshflags}" "$@"
}

# Create temporary directory and cd to it.
tempe () {
    cd "$(mktemp -d)"
    chmod -R 0700 .
    if [[ $# -eq 1 ]]; then
        mkdir -p "$1"
        cd "$1"
        chmod -R 0700 .
    fi
}

# Move items to the trash, like `rm`, but with restore.
trash () {
    if [[ "$(uname)" == 'Darwin' ]]; then
        # Heavily modified from [this script][0], licensed under the MIT License.
        # [0]: https://github.com/morgant/tools-osx/blob/71c2db389c48cee8d03931eeb083cfc68158f7ed/src/trash#L293-L311
        for arg in "$@"; do
           file="$(realpath "$arg")"
           /usr/bin/osascript -e "tell application \"Finder\" to delete POSIX file \"$file\"" > /dev/null
        done
    else
        gio trash "$@"
    fi
}

# create a new bash script
mksh () {
    if [ -f "$1" ]; then
        echo "$1: already exists"
        return 1
    fi
    cat <<EOF > "$1"
#!/usr/bin/env bash
set -euo pipefail
dir="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" && pwd)"
EOF
    chmod +x "$1"
    nvim "$1"
}

# create a new python script
mkpy () {
    if [ -f "$1" ]; then
        echo "$1: already exists"
        return 1
    fi
    cat <<EOF > "$1"
#!/bin/bash
"""exec" uv run --script "\$0" "\$@"
# /// script
# requires-python = ">=3.12"
# dependencies = [
# ]
# ///
"""

import sys


def main(argv: list[str]):
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
EOF
    chmod +x "$1"
    nvim "$1"
}

scratch () {
    file=$(mktemp)
    echo "opening $file"
    nvim "$file"
}

# Docker shortcodes
# - `d cls` => `docker container ls -a`
# - `d ils` => `docker image ls -a`
# - `d c`   => `docker container`
# - `d i`   => `docker image`
function d {
    case "$1" in
        "cls")
            shift
            docker container ls -a "$@"
            ;;
        "ils")
            shift
            docker image ls -a "$@"
            ;;
        "c")
            shift
            docker container "$@"
            ;;
        "i")
            shift
            if [ "${#@[@]}" = "0" ]; then
                docker images
            else
                docker image "$@"
            fi
            ;;
        *)
            docker "$@"
            ;;
    esac
}


# =============================================================================
# SDKs
# =============================================================================
export PICO_SDK_PATH=$HOME/pico-sdk

# =============================================================================
# PATH
# =============================================================================
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
PATH="$PNPM_HOME:$PATH"
PATH="$PNPM_HOME/bin:$PATH"
PATH="/opt/homebrew/bin:/opt/homebrew/sbin${PATH+:$PATH}"
# PATH="$HOMEBREW_PREFIX/opt/binutils/bin:$PATH"
# PATH="$HOMEBREW_PREFIX/opt/coreutils/libexec/gnubin:$PATH"
PATH="$HOMEBREW_PREFIX/opt/make/libexec/gnubin:$PATH"
PATH="$HOMEBREW_PREFIX/opt/gnu-getopt/bin:$PATH"
PATH="$HOMEBREW_PREFIX/opt/openjdk@11/bin:$PATH"
PATH="$HOMEBREW_PREFIX/opt/mysql@5.7/bin:$PATH"

# Core paths.
PATH="$PATH:/usr/bin/core_perl"
PATH="$PATH:$HOME/bin"
PATH="$PATH:$HOME/.zsh/bin"
PATH="$PATH:$HOME/.fzf/bin"
PATH="$PATH:$HOME/.cargo/bin"
PATH="$PATH:$HOME/.local/bin"
PATH="$PATH:$HOME/.rvm/bin"
PATH="$PATH:$HOME/.fastlane/bin"
PATH="$PATH:$HOME/gopath/bin"
PATH="$PATH:$HOME/neovim/bin"
PATH="$PATH:/usr/local/go/bin"
PATH="$PATH:/usr/local/share/dotnet"
PATH="$PATH:$HOME/flutter/bin"
if [ -x "$(command -v python3)" ]; then
    PATH="$PATH:$(python3 -m site --user-base)/bin"
fi
if [ -d "/Applications/Postgres.app/Contents/Versions/latest/bin" ]; then
    PATH="$PATH:/Applications/Postgres.app/Contents/Versions/latest/bin"
fi

# macOS specific
PATH="$PATH:/Applications/p4merge.app/Contents/MacOS"

# Cross Compiling Toolchains
PATH="$PATH:/usr/local/sh-elf/bin"
PATH="$PATH:/usr/local/sh-coff/bin"
PATH="$PATH:/usr/local/m68k-elf/bin"
PATH="$PATH:/Applications/microchip/xc8/v2.46/bin"

# Amazon
if [ -d "$HOME/.brazil_completion" ]; then
    PATH="$PATH:$HOME/.toolbox/bin"
fi

export PATH

# Start ssh-agent on startup
# eval `ssh-agent -s` > /dev/null 2>&1

# ━━ Homebrew ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
command -v security > /dev/null \
    && export HOMEBREW_GITHUB_API_TOKEN=$(security find-generic-password -a 'homebrew-token' -l 'github.com' -w)

# ━━ Lazygit ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
lg()
{
    export LAZYGIT_NEW_DIR_FILE=~/.lazygit/newdir

    lazygit "$@"

    if [ -f $LAZYGIT_NEW_DIR_FILE ]; then
            cd "$(cat $LAZYGIT_NEW_DIR_FILE)"
            rm -f $LAZYGIT_NEW_DIR_FILE > /dev/null
    fi
}


# ━━ Zoxide ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# zoxide (must appear after `compinit`)
command -v zoxide >/dev/null && eval "$(zoxide init zsh)"

# ━━ Pyenv ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PATH:$PYENV_ROOT/bin"
if [ -x "$(command -v pyenv)" ]; then
    eval "$(pyenv init -)"
fi

function pydoc { python3 -m pydoc "$*" }

# ━━ MANPATH ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
export MANPATH=$HOMEBREW_PREFIX/opt/coreutils/libexec/gnuman:$MANPATH
function mman { MANPATH=$HOME/p4/depot/liba/docs man $* | less }

# Better manpager
if [ -x "$(command -v nvim)" ]; then
    export MANPAGER='nvim -c "Man!"'
fi

# ━━ fnm ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
if [ -d "$HOME/.local/share/fnm" ]; then
    export PATH="$HOME/.local/share/fnm:$PATH"
else
    export PATH="$HOME/.fnm:$PATH"
fi

command -v fnm >/dev/null && eval "`fnm env`"

# ━━ External ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
if [ -f "$HOME/.p4creds" ]; then
    source "$HOME/.p4creds"
fi
if [ -f "$HOME/.env.accounts" ]; then
    source "$HOME/.env.accounts"
fi

# ━━ RVM ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# Load RVM into a shell session *as a function*
[[ -s "$HOME/.rvm/scripts/rvm" ]] && source "$HOME/.rvm/scripts/rvm"

# ━━ Nix ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
if [ -e /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]; then
    export NIX_PROFILES="/nix/var/nix/profiles/default $HOME/.nix-profile"
    export PATH="$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH"
fi

# ━━ Broot ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[[ -s "$HOME/.config/broot/launcher/bash/br" ]] && . "$HOME/.config/broot/launcher/bash/br"

# esp32
if [ -f "$HOME/export-esp.sh" ]; then
    . "$HOME/export-esp.sh"
fi

# ━━ ghcup ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[ -f "$HOME/.ghcup/env" ] && source "$HOME/.ghcup/env" # ghcup-env

# ━━ chruby ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
if [ -f "/usr/local/share/chruby/chruby.sh" ]; then
    . /usr/local/share/chruby/chruby.sh
    . /usr/local/share/chruby/auto.sh
    chruby ruby-3.3.0
fi

# ━━ MISE ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
if [ -f "$HOME/.local/bin/mise" ]; then
    eval "$($HOME/.local/bin/mise activate zsh)"
    if [ -f "$HOME/.local/share/mise/completions.zsh" ]; then
        . $HOME/.local/share/mise/completions.zsh
    fi
fi

# ━━ Terraform, OpenTofu and AWS CLI completion (bash style) ━━━━━━━━━━━
if (( $+commands[terraform] || $+commands[tofu] || $+commands[aws_completer] )); then
    autoload -U +X bashcompinit && bashcompinit
    (( $+commands[terraform] )) && complete -o nospace -C "$commands[terraform]" terraform
    (( $+commands[tofu] )) && complete -o nospace -C "$commands[tofu]" tofu
    # aws_completer completes commands and options, not local paths (s3 cp
    # build/...): -o default completes files when it gives nothing. Else
    # zsh ran it once per matcher-list entry (0.2 s each) and found nothing.
    (( $+commands[aws_completer] )) && complete -o default -C "$commands[aws_completer]" aws
fi


# ┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
# ┃ KEEP AT BOTTOM!                                          ┃
# ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
# Entirety of my startup file... then
if [[ "$PROFILE_STARTUP" == true ]]; then
    unsetopt xtrace
    exec 2>&3 3>&-
fi
