# Refresh Powerlevel10k's git segment when HEAD changes behind this shell's back
# (e.g. an agent in another pane or the devcontainer switching branches).
#
# Once a second while the shell sits at the prompt, read the repo's HEAD file
# (no forks, no repo scan). Only when it differs from what the last prompt saw,
# ask gitstatusd for a fresh status; p10k redraws the prompt when it arrives.
#
# Uses p10k internals (gitstatus_query_p9k_, _p9k_vcs_resume); p10k is vendored
# in zsh/powerlevel10k, so recheck this after updating it.

[[ -o interactive ]] || return 0

typeset -g _p10k_poll_head_file='' _p10k_poll_head=''

# Set _p10k_poll_head_file to the HEAD file of the repo containing $PWD.
# Handles worktrees/submodules, where .git is a file containing "gitdir: <path>".
_p10k_poll_find_head() {
  local dir=$PWD gitdir
  _p10k_poll_head_file=''
  while :; do
    if [[ -d $dir/.git ]]; then
      _p10k_poll_head_file=$dir/.git/HEAD
      return
    elif [[ -f $dir/.git ]]; then
      gitdir=${$(<$dir/.git)#gitdir: }
      [[ $gitdir == /* ]] || gitdir=$dir/$gitdir
      _p10k_poll_head_file=$gitdir/HEAD
      return
    fi
    [[ $dir == / ]] && return
    dir=${dir:h}
  done
}

# Record what HEAD looked like when this prompt was drawn.
_p10k_poll_precmd() {
  _p10k_poll_find_head
  _p10k_poll_head=''
  [[ -r $_p10k_poll_head_file ]] && _p10k_poll_head=$(<$_p10k_poll_head_file)
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _p10k_poll_precmd

# zsh sends SIGALRM every $TMOUT seconds while idle at the prompt. Without a
# TRAPALRM, TMOUT would make zsh exit, so both are defined together here.
# Deliberately not exported: bash children would treat it as an idle logout.
TRAPALRM() {
  zle || return 0
  [[ -n $_p10k_poll_head_file && -r $_p10k_poll_head_file ]] || return 0
  (( $+functions[gitstatus_query_p9k_] && $+functions[_p9k_vcs_resume] )) || return 0

  local head
  head=$(<$_p10k_poll_head_file) 2>/dev/null || return 0
  [[ $head == $_p10k_poll_head ]] && return 0

  # Redrawing would close a completion menu or interrupt a history search;
  # leave _p10k_poll_head stale so the next tick retries.
  [[ $WIDGET == *complet* || $WIDGET == *search* || $WIDGET == *menu* ]] && return 0
  # A gitstatus query is already in flight; its callback will redraw.
  (( $+_p9k__gitstatus_next_dir )) && return 0

  _p10k_poll_head=$head
  # Same call p10k makes from its precmd (_p9k_vcs_gitstatus): async query,
  # with _p9k_vcs_resume re-rendering the segment and resetting the prompt.
  _p9k__git_dir=$GIT_DIR
  gitstatus_query_p9k_ -d $_p9k__cwd_a -t 0 -c '_p9k_vcs_resume 1' POWERLEVEL9K || return 0
  if [[ $VCS_STATUS_RESULT == tout ]]; then
    _p9k__gitstatus_next_dir=''
    _p9k__gitstatus_start_time=$EPOCHREALTIME
  fi
  return 0
}

typeset -g TMOUT=1
