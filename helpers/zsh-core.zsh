# Shared PATH additions (deduplicated via typeset -U path in init.zsh)
path=(
  "${KREW_ROOT:-$HOME/.krew}/bin"
  "$HOME/.local/bin"
  "$HOME/go/bin"
  "$HOME/.cargo/bin"
  $path
)
[[ -d /opt/nvim-linux-x86_64/bin ]] && path=("/opt/nvim-linux-x86_64/bin" $path)
[[ -d /opt/nvim-linux-arm64/bin ]]  && path=("/opt/nvim-linux-arm64/bin" $path)

# Default editor
export EDITOR="nvim"
export VISUAL="nvim"

# History
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_FIND_NO_DUPS
setopt SHARE_HISTORY
setopt INC_APPEND_HISTORY

# Opt-in idle shell timeout (e.g. 15m = 900s when no OS/terminal screen lock is active)
if [[ "${DOTRUN_IDLE_TIMEOUT:-0}" == "1" ]]; then
  export TMOUT="${DOTRUN_TMOUT:-900}"
fi

# Combine ~/.kube/config and ~/.kube/*.config into KUBECONFIG (if not already set)
if [[ -z "${KUBECONFIG:-}" ]]; then
  _kubeconfigs=()
  [[ -f "$HOME/.kube/config" ]] && _kubeconfigs+=("$HOME/.kube/config")
  for _kc in "$HOME/.kube"/*.config(N); do
    [[ -f "$_kc" ]] && _kubeconfigs+=("$_kc")
  done
  (( $#_kubeconfigs )) && export KUBECONFIG="${(j.:.)_kubeconfigs}"
  unset _kubeconfigs _kc
fi

# Guarded tool initializations (lazy-load kubectl completion to keep startup fast)
if (( $+commands[kubectl] )); then
  kubectl() {
    unfunction kubectl
    source <(command kubectl completion zsh)
    kubectl "$@"
  }
fi
(( $+commands[zoxide] ))   && eval "$(zoxide init zsh)"
(( $+commands[starship] )) && eval "$(starship init zsh)"
(( $+commands[mise] ))     && eval "$(mise activate zsh)"
