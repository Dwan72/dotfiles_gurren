# Load the login environment for interactive non-login shells too.
if [[ ! -o login && -f "$HOME/.zprofile" ]]; then
  source "$HOME/.zprofile"
fi

# Source additional local files if they exist.
[[ -f ~/.config/zsh/zprofile.local ]] && source ~/.config/zsh/zprofile.local

# Extend PATH.
export PNPM_HOME="$XDG_DATA_HOME/pnpm"
typeset -U path
path=(
  $HOME/.local/bin
  $HOME/.local/share/fnm
  $HOME/.pyenv/bin
  $HOME/dotfiles_gurren/bin
  /usr/local/{bin,sbin}
  /opt/homebrew/bin
  ${GOPATH:-$HOME/go}/bin
  $ANDROID_SDK_ROOT/emulator
  $ANDROID_SDK_ROOT/tools
  $ANDROID_SDK_ROOT/tools/bin
  $ANDROID_SDK_ROOT/platform-tools
  $XDG_DATA_HOME/nvim/mason/bin
  $PNPM_HOME
  $path
)

# Options

# Emacs mode in ZLE
bindkey -e

# Zsh history
export HISTFILE="$ZDOTDIR/.zsh_history"
export HISTSIZE=10000
export SAVEHIST=10000
setopt APPEND_HISTORY
setopt INC_APPEND_HISTORY  # Add to history right after executing
setopt SHARE_HISTORY  # Read history while executing commands
setopt EXTENDED_HISTORY
setopt HIST_SAVE_NO_DUPS
setopt HIST_FIND_NO_DUPS
setopt HIST_REDUCE_BLANKS

# Directory stack
setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT

# Misc
setopt AUTO_CD
setopt EXTENDED_GLOB

# Terminal tab title
tab_title_precmd() {
  print -Pn "\e]0;$(basename $(pwd))\a"
}
typeset -a precmd_functions
precmd_functions+=(tab_title_precmd)

# Includes
source $ZDOTDIR/aliases.zsh
source $ZDOTDIR/prompt.zsh
source $ZDOTDIR/completion.zsh

# Keybindings

# Search history more nicely with up/down
autoload -U up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey "^[[A" up-line-or-beginning-search
bindkey "^[[B" down-line-or-beginning-search

bindkey "^O" clear-screen

# Suspend and foreground Neovim with ctrl+z
foreground-nvim() {
  fg %nvim
}
zle -N foreground-nvim
bindkey '^Z' foreground-nvim

# Ctrl+W to delete until "/"
autoload -U select-word-style
select-word-style bash

# Alt+left/right to move by word
bindkey "^[[1;3C" forward-word
bindkey "^[[1;3D" backward-word

# Plugins

# FZF
if (( $+commands[fzf] )); then
  source <(fzf --zsh)
fi

source $ZDOTDIR/.packages/fzf-tab/fzf-tab.plugin.zsh
source $ZDOTDIR/.packages/zsh-autosuggestions/zsh-autosuggestions.zsh
source $ZDOTDIR/.packages/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh
source $ZDOTDIR/.packages/zsh-manydots-magic/manydots-magic

# Extra functions

function take() { [[ $# == 1 ]] && mkdir -p -- "$1" && cd -- "$1" }
compdef _directories take

# fnm (Fast Node Manager)
if (( $+commands[fnm] )); then
  eval "$(fnm env --use-on-cd --corepack-enabled --shell zsh)"
fi

# Lazy-load pyenv on first use to avoid ~25ms shell startup cost
if (( $+commands[pyenv] )); then
  export PYENV_ROOT="$HOME/.pyenv"
  pyenv() {
    unfunction pyenv
    eval "$(command pyenv init -)"
    pyenv "$@"
  }
fi

# macOS Homebrew Java & GNU sed (only when present)
if [[ -d "/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home" ]]; then
  export JAVA_HOME="/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home"
  path=("/opt/homebrew/opt/openjdk/bin" $path)
fi
if [[ -d "/opt/homebrew/opt/gnu-sed/libexec/gnubin" ]]; then
  path=("/opt/homebrew/opt/gnu-sed/libexec/gnubin" $path)
fi

# Zoxide
if (( $+commands[zoxide] )); then
  eval "$(zoxide init zsh)"
fi

# Yazi wrapper: cd into the directory exited from
function y() {
  local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
  yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d '' cwd < "$tmp"
  [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}
