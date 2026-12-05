# My custom, minimal prompt

# Options
setopt PROMPT_SUBST NO_PROMPT_BANG PROMPT_PERCENT

source "$ZDOTDIR/.packages/gitstatus/gitstatus.plugin.zsh"
zmodload -F zsh/stat b:zstat

# Use recorded branch bases to show stacks leading back to the default branch.
function gitstatus_prompt_stack_label() {
  emulate -L zsh
  local branch=$1 parent child record
  local -A parents seen

  while IFS= read -r -d '' record; do
    child=${record%%$'\n'*}
    child=${child#branch.}
    child=${child%.vscode-merge-base}
    parents[$child]=${record#*$'\n'}
  done < <(command git config --local --null --get-regexp '^branch\..*\.vscode-merge-base$' 2>/dev/null)

  [[ -n ${parents[$branch]} ]] || return 0
  local default_branch
  default_branch=$(command git symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null)
  default_branch=${default_branch#refs/remotes/origin/}

  local -a chain=("$branch")
  seen[$branch]=1
  while [[ -n ${parents[$branch]} ]]; do
    parent=${parents[$branch]}
    parent=${parent#refs/heads/}
    parent=${parent#refs/remotes/}
    parent=${parent#origin/}
    [[ -n $parent && -z ${seen[$parent]} ]] || return 0
    seen[$parent]=1
    chain=("$parent" "${chain[@]}")

    if [[ $parent == "$default_branch" || ( -z $default_branch && $parent == (main|master) ) ]]; then
      if (( ${#chain} > 2 )); then
        REPLY=${(j: → :)chain}
      fi
      return 0
    fi

    command git show-ref --verify --quiet "refs/heads/$parent" ||
      command git show-ref --verify --quiet "refs/remotes/origin/$parent" || return 0
    branch=$parent
  done
}

function gitstatus_prompt_branch_label() {
  emulate -L zsh
  local branch=$1
  REPLY=$branch

  if [[ ${_git_prompt_stack_dir-} != "$PWD" ]]; then
    local git_dir
    git_dir=$(command git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return 0
    typeset -g _git_prompt_stack_dir=$PWD _git_prompt_stack_config="$git_dir/config"
    typeset -g _git_prompt_stack_branch=''
  fi

  local -A config_stat
  zstat -H config_stat -- "$_git_prompt_stack_config" 2>/dev/null || return 0
  local fingerprint="$config_stat[inode]:$config_stat[mtime]:$config_stat[size]"
  if [[ ${_git_prompt_stack_branch-} == "$branch" && ${_git_prompt_stack_fingerprint-} == "$fingerprint" ]]; then
    REPLY=$_git_prompt_stack_label
    return 0
  fi

  gitstatus_prompt_stack_label "$branch"
  typeset -g _git_prompt_stack_branch=$branch _git_prompt_stack_fingerprint=$fingerprint
  typeset -g _git_prompt_stack_label=$REPLY
}

# NOTE: This is copied with small customizations from `gitstatus/gitstatus.prompt.zsh`
#
# Sets GITSTATUS_PROMPT to reflect the state of the current git repository. Empty if not
# in a git repository. In addition, sets GITSTATUS_PROMPT_LEN to the number of columns
# $GITSTATUS_PROMPT will occupy when printed.
#
# Example:
#
#   GITSTATUS_PROMPT='master ⇣42⇡42 ⇠42⇢42 *42 merge ~42 +42 !42 ?42'
#   GITSTATUS_PROMPT_LEN=39
#
#   master  current branch
#      ⇣42  local branch is 42 commits behind the remote
#      ⇡42  local branch is 42 commits ahead of the remote
#      ⇠42  local branch is 42 commits behind the push remote
#      ⇢42  local branch is 42 commits ahead of the push remote
#      *42  42 stashes
#    merge  merge in progress
#      ~42  42 merge conflicts
#      +42  42 staged changes
#      !42  42 unstaged changes
#      ?42  42 untracked files
function gitstatus_prompt_render() {
  emulate -L zsh
  typeset -g  GITSTATUS_PROMPT=''
  typeset -gi GITSTATUS_PROMPT_LEN=0

  if [[ $VCS_STATUS_RESULT != 'ok-sync' && $VCS_STATUS_RESULT != 'ok-async' ]]; then
    gitstatus_prompt_render_branch
    return 0
  fi

  local where REPLY  # branch name, tag or commit
  if [[ -n $VCS_STATUS_LOCAL_BRANCH ]]; then
    gitstatus_prompt_branch_label "$VCS_STATUS_LOCAL_BRANCH"
    where=$REPLY
  elif [[ -n $VCS_STATUS_TAG ]]; then
    where="#${VCS_STATUS_TAG}"
  else
    where="@${VCS_STATUS_COMMIT[1,8]}"
  fi

  local p="%B%F{blue}git:(%F{red}${where//\%/%%}%F{blue})%f%b"

  if (( VCS_STATUS_NUM_STAGED || VCS_STATUS_NUM_UNSTAGED || VCS_STATUS_NUM_UNTRACKED || VCS_STATUS_NUM_CONFLICTED )); then
    p+=" %B%F{yellow}✗%f%b"
  fi

  GITSTATUS_PROMPT="${p}"
  GITSTATUS_PROMPT_LEN=0
}

# Keep the branch visible even before gitstatusd returns its first response.
function gitstatus_prompt_render_branch() {
  emulate -L zsh
  typeset -g GITSTATUS_PROMPT=''
  typeset -gi GITSTATUS_PROMPT_LEN=0
  local branch REPLY
  branch=$(command git symbolic-ref --quiet --short HEAD 2>/dev/null)
  if [[ -z $branch ]]; then
    branch=$(command git rev-parse --short HEAD 2>/dev/null) || return 0
    [[ -n $branch ]] || return 0
    branch="@$branch"
  else
    gitstatus_prompt_branch_label "$branch"
    branch=$REPLY
  fi

  GITSTATUS_PROMPT="%B%F{blue}git:(%F{red}${branch//\%/%%}%F{blue})%f%b"
  GITSTATUS_PROMPT_LEN=0
}

# Queue status work without blocking prompt display. The callback carries the
# directory so a late response cannot replace the status for a newer directory.
function gitstatus_prompt_async_callback() {
  emulate -L zsh
  [[ $PWD == "$1" ]] || return 0
  gitstatus_prompt_render
  (( $+WIDGET )) && zle reset-prompt
}

function gitstatus_prompt_process_results() {
  gitstatus_process_results -t 0 'MY'
}

function gitstatus_prompt_update() {
  gitstatus_process_results -t 0 'MY'
  gitstatus_prompt_render_branch
  (( _GITSTATUS_NUM_INFLIGHT_MY )) && return 0

  local callback="gitstatus_prompt_async_callback ${(q)PWD}"
  gitstatus_query -t 0 -c "$callback" 'MY' || return 1
  [[ $VCS_STATUS_RESULT == 'ok-sync' ]] && gitstatus_prompt_render
}

# Start gitstatusd instance with name "MY". The same name is passed to
# gitstatus_query in gitstatus_prompt_update. The flags with -1 as values
# enable staged, unstaged, conflicted and untracked counters.
gitstatus_stop 'MY' && gitstatus_start -s -1 -u -1 -c -1 -d -1 'MY'
zle -F "$_GITSTATUS_RESP_FD_MY" gitstatus_prompt_process_results

# On every prompt, queue git status; the ZLE handler refreshes the prompt when it arrives.
autoload -Uz add-zsh-hook
add-zsh-hook precmd gitstatus_prompt_update

# Current folder name (bold cyan, robbyrussell style)
myprompt_path() {
  echo "%B%F{cyan}%c%f%b"
}

# If last command was successful (return 0), then green arrow, otherwise red
myprompt_char() {
  echo '%B%F{%(?.green.red)}➜%f%b'
}

PROMPT='$(myprompt_char)  $(myprompt_path)${GITSTATUS_PROMPT:+ ${GITSTATUS_PROMPT}} '
RPROMPT=''
