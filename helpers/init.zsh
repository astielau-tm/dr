# Resolve the dotrun root directory relative to this file
export DOTRUN="${${(%):-%x}:A:h:h}"
OS_TAG=$([[ "$OSTYPE" == darwin* ]] && echo "mac" || echo "ubuntu")
if [[ -z "${MISE_ENV:-}" || "${_DOTRUN_MISE_ENV:-0}" == "1" ]]; then
  _mise_envs=("$OS_TAG")
  for _mp in "$HOME/.config/mise"/config.*.toml(N); do
    _mn="${${_mp:t}#config.}"
    _mn="${_mn%.toml}"
    [[ "$_mn" == "local" || "$_mn" == "$OS_TAG" || "$_mn" == "mac" || "$_mn" == "ubuntu" ]] && continue
    _mise_envs+=("$_mn")
  done
  export MISE_ENV="${(j:,:)_mise_envs}"
  export _DOTRUN_MISE_ENV=1
  unset _mise_envs _mp _mn
fi

# Deduplicate PATH and put dotrun/scripts first
typeset -U path
path=("$DOTRUN/scripts" $path)

# Load shared + OS-specific helpers and aliases (compile stale .zwc bytecode)
for dir in helpers aliases; do
  for f in "$DOTRUN/$dir"/*.zsh(N); do
    [[ "${f:t}" == "init.zsh" ]] && continue
    [[ ! -f "${f}.zwc" || "$f" -nt "${f}.zwc" ]] && zcompile "$f" 2>/dev/null || true
    case "$f" in
      *.mac.zsh)    [[ "$OS_TAG" == "mac" ]]    && source "$f" ;;
      *.ubuntu.zsh) [[ "$OS_TAG" == "ubuntu" ]] && source "$f" ;;
      *)            source "$f" ;;
    esac
  done
done

# Load syntax highlighting strictly last
if [[ "$OS_TAG" == "ubuntu" && -f /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
elif [[ "$OS_TAG" == "mac" && -f /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
elif [[ -f "$HOME/.local/share/zsh/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]]; then
  source "$HOME/.local/share/zsh/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi