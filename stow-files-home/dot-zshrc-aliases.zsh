function yy() {
  local tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
  yazi "$@" --cwd-file="$tmp"
  if cwd="$(cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
    cd -- "$cwd"
  fi
  rm -f -- "$tmp"
}

## Sesh zsh plugin
function sesh-switch() {
  sesh connect $(
    sesh list -t --icons | fzf-tmux -p 55%,60% \
      --no-sort --ansi --border-label ' sesh ' --prompt '⚡  ' \
      --header '  ^a all ^t tmux ^g configs ^x zoxide ^d tmux kill ^f find' \
      --bind 'tab:down,btab:up' \
      --bind 'ctrl-a:change-prompt(⚡  )+reload(sesh list --icons)' \
      --bind 'ctrl-t:change-prompt(🪟  )+reload(sesh list -t --icons)' \
      --bind 'ctrl-g:change-prompt(⚙<fe0f>  )+reload(sesh list -c --icons)' \
      --bind 'ctrl-x:change-prompt(📁  )+reload(sesh list -z --icons)' \
      --bind 'ctrl-f:change-prompt(🔎  )+reload(fd -H -d 2 -t d -E .Trash . ~)' \
      --bind 'ctrl-d:execute(tmux kill-session -t {2..})+change-prompt(⚡  )+reload(sesh list --icons)'
  )
}

function sesh-last() {
  sesh last
}
## end: Sesh zsh plugin

## Git zsh plugin
function git_current_branch() { git branch --show-current; }

function __git_last_commit() { print -z "git commit -m \"$(git log --no-merges -1 --pretty=%B)\""; }
alias glc=__git_last_commit
function __git_last_commits() {
  local msg=$(git log --no-merges -15 --pretty=format:'%h %s' | fzf --prompt='Commit message> ' | cut -d' ' -f2-)
  print -z "git commit -m \"$msg\""
}
alias glcs=__git_last_commits

function __git_branch_local_switch() {
  _fzf_git_branches | xargs git checkout
}
alias gbs=__git_branch_local_switch

function __git_worktree_switch() {
  relative_path=$(pwd | sed -e "s#$(git rev-parse --show-toplevel)/##g")
  cd $(_fzf_git_worktrees | xargs -i{} echo {}/$relative_path)
}
alias gws=__git_worktree_switch

function __git_branch_remote_worktrunk() {
  local base=$(git branch --show-current)
  git branch --remotes --list --sort=-creatordate | cut -d '/' -f 2- | grep -v 'HEAD' | grep -v 'main' | fzf |
    xargs -I% wt switch --create % --base "$base"
}

function __git_branch_remote_switch() {
  git branch --remotes --list --sort=-creatordate | cut -d '/' -f 2- | grep -v 'HEAD' | grep -v 'main' | fzf --bind='enter:become(git checkout {})'
}
alias gbr=__git_branch_remote_switch

__git_set_upstream() { git branch --set-upstream-to=origin/$(git branch --show-current) $(git branch --show-current) }

alias gscb='git branch --show-current'
# git show previous branch
alias gspb="git name-rev @{-1} --name-only | grep -v '^$'"

alias gsv='gh stack view'
alias ghsv='gh stack view'
## end: git


## start:tmux
__tmux_rename_window_branch(){
  tmux rename-window $(git branch --show-current | head -c 12)
}
__tmux_rename_window_directory(){
  tmux rename-window $(basename $(pwd))
}

alias trwb=__tmux_rename_window_branch
alias trwd=__tmux_rename_window_directory
alias trw=trwb
## end: tmux



## GitHub CLI (gh) aliases
# Auto-switch gh auth based on git remote owner
# autoload -Uz quotedisplay
# __GH_BIN=$(command -v gh)
# function gh() {
#   # Skip auth check for auth commands to avoid recursion
#   if [[ "$1" != "auth" ]]; then
#     local repo_owner=$(git remote get-url origin 2>/dev/null | sed -E 's#.*github\.com[:/]##;s#\.git$##;s#/.*##')
#     local current_user=$($__GH_BIN api user 2>/dev/null | jq -r '.login')
#     if [[ -n "$repo_owner" && -n "$current_user" && "$repo_owner" != "$current_user" ]]; then
#       $__GH_BIN auth switch --user "$repo_owner" 2>/dev/null
#     fi
#   fi
#   "$__GH_BIN" "$@"
# }

function __gh_pr_create_with_title() {
  local title=$(git log -1 --pretty=%B)
  gh pr create --title "$title"
}
alias ghct=__gh_pr_create_with_title

function __gh_pr_comment_codex() {
  gh pr comment -b '/codex-review'
}
alias ghcc=__gh_pr_comment_codex

alias ghs='gh pr status'
alias ghp='gh pr list'
alias ghm='gh pr list --author "@me"'
alias gha='gh auth switch'
alias ghi='gh issue list'
alias ghw='gh workflow list'
## end: GitHub CLI

## Zellij zsh plugin
if command -v zellij >/dev/null; then
  # source <(zellij setup --generate-completion zsh)
  function zellij_rename_session() {
    zellij action rename-session $(basename $PWD)
  }
  function zellij_restore_session() {
    zellij list-sessions -n -s | fzf --bind='enter:become(zellij attach {})'
  }
  function zellij_rename_tab_git() {
    zellij action undo-rename-tab
    local current_tab
    current_tab=$(zellij action dump-layout | grep -e 'tab' | grep -e 'focus=true' | grep -e '#.' -o)
    local current_branch
    current_branch=$(git branch --show-current | cut -d'-' -f1)

    zellij action rename-tab "$current_tab:$current_branch"
  }
  alias zj=zellij
  alias zjR=zellij_rename_session
  alias zjr=zellij_restore_session
  alias zjg=zellij_rename_tab_git
fi
## end:Zellij zsh plugin

# Purge completion cache files older than 7 days so they regenerate on next load.
_refresh_completion_cache() {
  find "$HOME/.cache" -maxdepth 1 -name '*_completion.zsh' -mtime +7 -delete 2>/dev/null
}
_refresh_completion_cache
# Cache and source a shell completion script.
# Usage: _cache_completion NAME CMD [ARGS...]
_cache_completion() {
  local cache_file=$HOME/.cache/${1}_completion.zsh
  if [[ ! -f $cache_file ]]; then
    shift
    "$@" >"$cache_file"
  fi
  eval "$(cat $cache_file)"
}

# Report how often commands in atuin history could have been replaced by an alias.
# Checks both full commands and prefixes (e.g. "git status" matches alias gs).
# Usage: atuin-alias-opportunities [LIMIT] [MIN_EXPANSION_LEN] [MIN_SAVINGS]
#   LIMIT:            how many history entries to check (default: 5000)
#   MIN_EXPANSION_LEN: skip aliases whose expansion is shorter than this (default: 2)
#   MIN_SAVINGS:      skip aliases that save fewer than this many characters;
#                     set to 0 to include all aliases (default: 1)
function atuin-alias-opportunities() {
  emulate -L zsh
  local limit=${1:-5000}
  local min_exp_len=${2:-2}
  local min_savings=${3:-1}

  if ! command -v atuin >/dev/null 2>&1; then
    print -u2 "atuin not found"
    return 1
  fi

  # Collect current shell aliases: name -> expansion
  local -A alias_map
  local raw name exp
  for raw in ${(f)"$(alias)"}; do
    [[ "$raw" == *=* ]] || continue
    name=${raw%%=*}
    exp=${raw#*=}
    exp=${(Q)exp}
    [[ ${#exp} -ge $min_exp_len ]] || continue
    (( min_savings > 0 )) && (( ${#exp} - ${#name} < min_savings )) && continue
    alias_map[$name]=$exp
  done

  if (( ${#alias_map} == 0 )); then
    print -u2 "no aliases found"
    return 1
  fi

  # Fetch recent atuin history
  local -a history_cmds
  history_cmds=(${(f)"$(atuin search --format '{command}' --limit $limit '')"})

  # Count opportunities per alias
  local -A counts
  local cmd
  for name exp in ${(kv)alias_map}; do
    counts[$name]=0
  done

  for cmd in $history_cmds; do
    [[ -n "$cmd" ]] || continue
    for name exp in ${(kv)alias_map}; do
      # Skip commands that already use this alias
      [[ "$cmd" == "$name" || "$cmd" == "$name "* ]] && continue
      # Count if the command equals or starts with the alias expansion
      if [[ "$cmd" == "$exp" || "$cmd" == "$exp "* ]]; then
        (( counts[$name]++ ))
      fi
    done
  done

  # Print sorted results (aliases with at least one opportunity)
  for name in ${(k)counts}; do
    (( counts[$name] > 0 )) || continue
    printf "%5d  %s='%s'\n" $counts[$name] "$name" "${alias_map[$name]}"
  done | sort -k1,1rn -k2,2
}
