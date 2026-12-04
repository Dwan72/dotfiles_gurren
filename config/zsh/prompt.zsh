# My custom, minimal prompt

# Options
setopt PROMPT_SUBST NO_PROMPT_BANG PROMPT_PERCENT

# Dependency on oh-my-zsh shrink-path script. Could probably copy the useful 
# parts for myself, but it's easy to just add a dependency. We're not using the 
# rest of oh-my-zsh anyways.
source $ZDOTDIR/.packages/ohmyzsh/plugins/shrink-path/shrink-path.plugin.zsh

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

  local      clean='%2F'  # green foreground
  local   modified='%3F'  # yellow foreground
  local  untracked='%6F'  # blue foreground
  local conflicted='%9F'  # red foreground

  local p

  local where REPLY  # branch name, tag or commit
  if [[ -n $VCS_STATUS_LOCAL_BRANCH ]]; then
    gitstatus_prompt_branch_label "$VCS_STATUS_LOCAL_BRANCH"
    where=$REPLY
  elif [[ -n $VCS_STATUS_TAG ]]; then
    p+='%f#'
    where=$VCS_STATUS_TAG
  else
    p+='%f@'
    where=${VCS_STATUS_COMMIT[1,8]}
  fi

  p+="${clean}${where//\%/%%}"             # escape %

  # ⇣42 if behind the remote.
  (( VCS_STATUS_COMMITS_BEHIND )) && p+=" ${clean}⇣${VCS_STATUS_COMMITS_BEHIND}"
  # ⇡42 if ahead of the remote; no leading space if also behind the remote: ⇣42⇡42.
  (( VCS_STATUS_COMMITS_AHEAD && !VCS_STATUS_COMMITS_BEHIND )) && p+=" "
  (( VCS_STATUS_COMMITS_AHEAD  )) && p+="${clean}⇡${VCS_STATUS_COMMITS_AHEAD}"
  # ⇠42 if behind the push remote.
  (( VCS_STATUS_PUSH_COMMITS_BEHIND )) && p+=" ${clean}⇠${VCS_STATUS_PUSH_COMMITS_BEHIND}"
  (( VCS_STATUS_PUSH_COMMITS_AHEAD && !VCS_STATUS_PUSH_COMMITS_BEHIND )) && p+=" "
  # ⇢42 if ahead of the push remote; no leading space if also behind: ⇠42⇢42.
  (( VCS_STATUS_PUSH_COMMITS_AHEAD  )) && p+="${clean}⇢${VCS_STATUS_PUSH_COMMITS_AHEAD}"
  # *42 if have stashes.
  (( VCS_STATUS_STASHES        )) && p+=" ${clean}*${VCS_STATUS_STASHES}"
  # 'merge' if the repo is in an unusual state.
  [[ -n $VCS_STATUS_ACTION     ]] && p+=" ${conflicted}${VCS_STATUS_ACTION}"
  # ~42 if have merge conflicts.
  (( VCS_STATUS_NUM_CONFLICTED )) && p+=" ${conflicted}~${VCS_STATUS_NUM_CONFLICTED}"
  # +42 if have staged changes.
  (( VCS_STATUS_NUM_STAGED     )) && p+=" ${modified}+${VCS_STATUS_NUM_STAGED}"
  # !42 if have unstaged changes.
  (( VCS_STATUS_NUM_UNSTAGED   )) && p+=" ${modified}!${VCS_STATUS_NUM_UNSTAGED}"
  # ?42 if have untracked files. It's really a question mark, your font isn't broken.
  (( VCS_STATUS_NUM_UNTRACKED  )) && p+=" ${untracked}?${VCS_STATUS_NUM_UNTRACKED}"

  GITSTATUS_PROMPT="${p}%f"

  # The length of GITSTATUS_PROMPT after removing %f and %F.
  GITSTATUS_PROMPT_LEN="${(m)#${${GITSTATUS_PROMPT//\%\%/x}//\%(f|<->F)}}"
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

  GITSTATUS_PROMPT="%2F${branch//\%/%%}%f"
  GITSTATUS_PROMPT_LEN=${(m)#branch}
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

STARTTIME='0'
ELAPSED='0'
myprompt_preexec() {
  STARTTIME=$SECONDS
}
myprompt_precmd_time() {
  ELAPSED=$(( $SECONDS-$STARTTIME ))
}
typeset -a preexec_functions
preexec_functions+=(myprompt_preexec)
precmd_functions+=(myprompt_precmd_time)

# Show the time the previous command took (but only if it took a significant 
# amount of time)
myprompt_previous_elapsed_time() {
  if (( ${ELAPSED:-0} > 0 )); then
    echo "  %F{yellow}${ELAPSED}s%f"
  fi
}

# Current working directory path in a nice way
myprompt_path() {
  echo "%F{blue}$(shrink_path -f)%f"
}

# If last command was successful (return 0), then green arrow, otherwise red
myprompt_char() {
  echo '%F{%(?.green.red)}❯%f'
}

PROMPT='$(myprompt_path)$(myprompt_previous_elapsed_time)
${GITSTATUS_PROMPT:+%8F%f ${GITSTATUS_PROMPT}
}$(myprompt_char) '
RPROMPT=''
