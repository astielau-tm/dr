# Test non-interactive SSH commit signing (simulates code agents) without leaving a commit
git-test-sign() {
  GIT_TERMINAL_PROMPT=0 git commit --allow-empty -m "test: ssh signing" &&
    git log --show-signature -1 &&
    git reset --soft HEAD~1
}

# Verify which GitHub user an SSH host alias authenticates as
gh-whoami() {
  ssh -T "git@${1}"
}

# Interactive git branch switcher with commit log preview
gsw() {
  local branch
  branch=$(
    git branch --sort=-committerdate --format='%(refname:short)' |
      fzf --height=40% --reverse --border \
          --prompt="Switch branch > " \
          --preview='git log -n 10 --oneline --graph --color=always {}'
  ) || return
  git switch "$branch"
}

# Interactive git branch switcher with commit log preview
gswa() {
  local branch
  branch=$(
    git branch -a --sort=-committerdate --format='%(refname:short)' |
      grep -v 'HEAD' |
      fzf --height=40% --reverse --border \
          --prompt="Switch branch (all) > " \
          --preview='git log -n 10 --oneline --graph --color=always {}'
  ) || return
  git switch "${branch#origin/}"
}