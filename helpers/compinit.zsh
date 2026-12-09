autoload -Uz compinit

_dotrun_compinit() {
  local zcd="${ZDOTDIR:-$HOME}/.zcompdump-${ZSH_VERSION}"
  local fpath_str="${(j.:.)fpath}"
  local rebuild=0
  local dir

  # Rebuild if dump is missing or $fpath list changed
  if [[ ! -f "$zcd" || ! -f "$zcd.fpath" || "$(<"$zcd.fpath")" != "$fpath_str" ]]; then
    rebuild=1
  else
    # Rebuild if any directory in $fpath is newer than the dump
    for dir in $fpath; do
      if [[ -d "$dir" && "$dir" -nt "$zcd" ]]; then
        rebuild=1
        break
      fi
    done
  fi

  if (( rebuild )); then
    compinit -d "$zcd"
    print -r -- "$fpath_str" > "$zcd.fpath"
    zcompile "$zcd" 2>/dev/null
  else
    compinit -C -d "$zcd"
  fi
}

_dotrun_compinit
unfunction _dotrun_compinit

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'