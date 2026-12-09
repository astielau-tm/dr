#!/usr/bin/env bash
# Idempotent config linker and {host}/{username} template renderer for dotrun.
set -euo pipefail
shopt -u patsub_replacement 2>/dev/null || true

DOTRUN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OS_TAG=$([[ "$(uname -s)" == "Darwin" ]] && echo "mac" || echo "ubuntu")

HOST_VAL="${DOTRUN_HOST:-}"
USER_VAL="${DOTRUN_USERNAME:-}"
WITH_SSH_OS=0
WITH_HOSTS=0
WITH_ZSH=1
APPLY_HOSTS=0
DRY_RUN=0
CONFLICT_MODE="ask"
MISE_PROFILES=()
OVERLAY_DIR=""

usage() {
  cat <<EOF
Usage: $0 [OPTIONS]
   or: dr install [OPTIONS]

Core configs (mise, git, nvim, tuios, starship, base ssh, zsh hook) are linked by default.
Work-specific and system-level configs are opt-in:

Options:
  --host <host>             Value to substitute for {host} (or set DOTRUN_HOST)
  --user <username>         Value to substitute for {username} (or set DOTRUN_USERNAME)
  --with-ssh-os             Render and install ~/.ssh/config.os (OS/work SSH hosts & tunnels)
  --with-hosts              Render host entries to ~/.config/dotrun/hosts.rendered
  --apply-hosts             Also append missing rendered host entries to /etc/hosts (uses sudo)
  --mise-profile <name>     Link configs/mise/profiles/<name>.toml -> ~/.config/mise/config.<name>.toml (repeatable)
  --overlay <dir>           Apply private overlay dir (e.g. tm-private) to ~/.ssh/config.local & hosts.local
  --conflict <mode>         Conflict policy: ask (default), dotrun, or existing
  -n, --dry-run             Preview changes without modifying \$HOME or /etc/hosts
  --no-zsh                  Do not append dotrun init hook to ~/.zshrc
  -h, --help                Show this help message
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --host)          HOST_VAL="${2:?Missing value for --host}"; shift 2 ;;
    --user|--username) USER_VAL="${2:?Missing value for --user}"; shift 2 ;;
    --with-ssh-os)   WITH_SSH_OS=1; shift ;;
    --with-hosts)    WITH_HOSTS=1; shift ;;
    --apply-hosts)   WITH_HOSTS=1; APPLY_HOSTS=1; shift ;;
    --mise-profile)  MISE_PROFILES+=("${2:?Missing --mise-profile value}"); shift 2 ;;
    --overlay)       OVERLAY_DIR="${2:?Missing --overlay value}"; shift 2 ;;
    --conflict)
      CONFLICT_MODE="${2:?Missing --conflict value}"
      [[ "$CONFLICT_MODE" =~ ^(ask|dotrun|existing)$ ]] || { echo "Error: --conflict must be ask, dotrun, or existing" >&2; exit 1; }
      shift 2
      ;;
    -n|--dry-run)    DRY_RUN=1; shift ;;
    --no-zsh)        WITH_ZSH=0; shift ;;
    -h|--help)       usage; exit 0 ;;
    *)               echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

backup_if_needed() {
  local dst="$1"
  local bak="${dst}.bak"
  if [[ -e "$bak" || -L "$bak" ]]; then
    bak="${dst}.bak.$(date +%Y%m%d%H%M%S)"
  fi
  mv "$dst" "$bak"
  printf '%s' "$bak"
}

latest_backup() {
  local dst="$1" latest="" cand
  for cand in "${dst}.bak" "${dst}.bak."*; do
    [[ -f "$cand" ]] && latest="$cand"
  done
  printf '%s' "$latest"
}

link() {
  local src="$1" dst="$2"
  if (( DRY_RUN )); then
    if [[ -e "$dst" && ! -L "$dst" ]]; then
      echo "Dry-run: would back up $dst and link -> $src"
    elif [[ "$(readlink "$dst" 2>/dev/null || true)" != "$src" ]]; then
      echo "Dry-run: would link $dst -> $src"
    fi
    return 0
  fi

  if (( DRY_RUN )); then
    echo "Dry-run: would render ${src#"$DOTRUN"/} -> $dst (mode $mode)"
    return 0
  fi

  mkdir -p "$(dirname "$dst")"
  if [[ -e "$dst" && ! -L "$dst" ]]; then
    local has_diff=0
    if [[ -f "$dst" && -f "$src" ]]; then
      cmp -s "$dst" "$src" || has_diff=1
    elif [[ -d "$dst" && -d "$src" ]]; then
      diff -rq "$dst" "$src" >/dev/null 2>&1 || has_diff=1
    else
      has_diff=1
    fi

    if (( has_diff )); then
      if [[ "$CONFLICT_MODE" == "existing" ]]; then
        echo "Kept existing $dst (--conflict existing)"
        return 0
      fi

      echo "Diff ($dst vs dotrun):"
      if [[ -f "$dst" && -f "$src" ]]; then
        diff -u "$dst" "$src" | head -n 25 || true
      elif [[ -d "$dst" && -d "$src" ]]; then
        diff -rq "$dst" "$src" | head -n 25 || true
      fi

      if [[ "$CONFLICT_MODE" == "ask" && -t 0 ]]; then
        while true; do
          local ans
          read -r -p "Conflict for $dst: [U]se dotrun (back up existing), [k]eep existing, [d]iff? " ans
          case "${ans:-U}" in
            [Uu]) break ;;
            [Kk])
              echo "Kept existing $dst"
              return 0
              ;;
            [Dd])
              if [[ -f "$dst" && -f "$src" ]]; then
                diff -u "$dst" "$src" || true
              elif [[ -d "$dst" && -d "$src" ]]; then
                diff -rq "$dst" "$src" || true
              fi
              ;;
            *) echo "Please choose U, k, or d." ;;
          esac
        done
      fi
    fi

    local bak
    bak="$(backup_if_needed "$dst")"
    echo "Backed up existing $dst -> $bak"
  fi
  ln -sfn "$src" "$dst"
  echo "Linked $dst -> $src"
}

resolve_var() {
  local current="$1" prompt_text="$2" default_val="$3"
  if [[ -n "$current" ]]; then
    printf '%s' "$current"
    return 0
  fi
  if [[ -t 0 ]]; then
    local input
    read -r -p "$prompt_text [$default_val]: " input
    printf '%s' "${input:-$default_val}"
    return 0
  fi
  return 1
}

render_template() {
  local src="$1" dst="$2" mode="${3:-644}"
  local content
  content="$(<"$src")"

  if [[ "$content" == *"{host}"* ]]; then
    HOST_VAL="$(resolve_var "$HOST_VAL" "Enter {host} value" "$(hostname -s)")" || {
      echo "Error: {host} placeholder in $src requires --host, DOTRUN_HOST, or interactive input." >&2
      return 1
    }
    content="${content//\{host\}/$HOST_VAL}"
  fi

  if [[ "$content" == *"{username}"* ]]; then
    USER_VAL="$(resolve_var "$USER_VAL" "Enter {username} value" "$USER")" || {
      echo "Error: {username} placeholder in $src requires --user, DOTRUN_USERNAME, or interactive input." >&2
      return 1
    }
    content="${content//\{username\}/$USER_VAL}"
  fi

  if (( DRY_RUN )); then
    echo "Dry-run: would render ${src#"$DOTRUN"/} -> $dst (mode $mode)"
    return 0
  fi

  mkdir -p "$(dirname "$dst")"
  if [[ -L "$dst" ]]; then
    rm -f "$dst"
  elif [[ -f "$dst" ]] && ! grep -q "^# Rendered by dotrun" "$dst" 2>/dev/null; then
    local bak
    bak="$(backup_if_needed "$dst")"
    echo "Backed up existing $dst -> $bak"
  fi

  {
    echo "# Rendered by dotrun from ${src#"$DOTRUN"/}"
    printf '%s\n' "$content"
  } > "$dst"
  chmod "$mode" "$dst"
  echo "Rendered $dst (mode $mode)"
}

merge_ssh_hosts() {
  local old_cfg="$1" local_cfg="$2"
  [[ -f "$old_cfg" ]] || return 0
  ! grep -Fq "Include ~/.ssh/config.local" "$old_cfg" 2>/dev/null || return 0

  insert_ssh_directive() {
    local cfg="$1" target_host="$2" dir_line="$3"
    local tmp_ssh
    tmp_ssh="$(mktemp)"
    awk -v h="$target_host" -v ins="$dir_line" '
      BEGIN { in_block=0; inserted=0 }
      /^[[:space:]]*(Host|Match)[[:space:]]+/ {
        if (in_block && !inserted) { print "  " ins; inserted=1 }
        in_block = ($0 == h)
      }
      { print }
      END { if (in_block && !inserted) { print "  " ins } }
    ' "$cfg" > "$tmp_ssh"
    mv "$tmp_ssh" "$cfg"
    chmod 600 "$cfg"
  }

  # Split old_cfg into Host/Match blocks and semantically merge into local_cfg
  local block="" host_line=""
  flush_ssh_block() {
    [[ -n "$block" ]] || return 0
    if [[ -n "$host_line" ]] && [[ -f "$local_cfg" ]] && grep -Fqx "$host_line" "$local_cfg"; then
      # Host block already exists in local_cfg: merge missing directives semantically
      local existing_block line_trimmed key
      existing_block="$(awk -v h="$host_line" '
        /^[[:space:]]*(Host|Match)[[:space:]]+/ { in_b = ($0 == h); next }
        in_b { print }
      ' "$local_cfg")"
      while IFS= read -r -u 3 dline; do
        line_trimmed="${dline#"${dline%%[![:space:]]*}"}"
        [[ -z "$line_trimmed" || "$line_trimmed" == \#* || "$line_trimmed" == "$host_line" ]] && continue
        key="${line_trimmed%%[[:space:]]*}"
        if grep -Fqx "$line_trimmed" < <(printf '%s\n' "$existing_block" | sed 's/^[[:space:]]*//'); then
          continue
        fi
        # Multi-value directives (LocalForward, RemoteForward, DynamicForward, IdentityFile) append directly;
        # single-value directives only add if key is not already set in the block (unless user chooses).
        if [[ "$key" =~ ^(LocalForward|RemoteForward|DynamicForward|IdentityFile)$ ]] || \
           ! grep -Eq "^[[:space:]]*${key}[[:space:]]+" < <(printf '%s\n' "$existing_block"); then
          insert_ssh_directive "$local_cfg" "$host_line" "$line_trimmed"
          existing_block+=$'\n'"  $line_trimmed"
          echo "SSH: merged '${line_trimmed}' into '${host_line}' in $local_cfg"
        elif [[ "$CONFLICT_MODE" == "ask" && -t 0 ]]; then
          local ans
          read -r -p "SSH '${host_line}' directive '${key}' conflict (backup has '${line_trimmed}'). [K]eep local or [a]dd? " ans
          if [[ "${ans:-K}" =~ ^[Aa]$ ]]; then
            insert_ssh_directive "$local_cfg" "$host_line" "$line_trimmed"
            existing_block+=$'\n'"  $line_trimmed"
          fi
        fi
      done 3<<< "$block"
      return 0
    fi
    if [[ "$CONFLICT_MODE" == "ask" && -t 0 && -f "$local_cfg" && -n "$host_line" ]]; then
      local ans
      read -r -p "SSH block '${host_line}' not in $local_cfg. [A]dd to config.local or [s]kip? " ans
      [[ "${ans:-A}" =~ ^[Ss]$ ]] && return 0
    fi
    touch "$local_cfg"
    chmod 600 "$local_cfg"
    printf '\n%s\n' "$block" >> "$local_cfg"
    echo "SSH: added '${host_line:-global options}' -> $local_cfg"
  }

  while IFS= read -r -u 3 line || [[ -n "$line" ]]; do
    if [[ "$line" =~ ^[[:space:]]*(Host|Match)[[:space:]]+ ]]; then
      flush_ssh_block
      block="$line"
      host_line="$line"
    else
      block="${block:+${block}$'\n'}${line}"
    fi
  done 3< "$old_cfg"
  flush_ssh_block
}

# SSH (base config always; OS/work tunnels opt-in via --with-ssh-os)
(( ! DRY_RUN )) && mkdir -p "$HOME/.ssh"
link "$DOTRUN/configs/ssh/config" "$HOME/.ssh/config"
SSH_BAK="$(latest_backup "$HOME/.ssh/config")"
[[ -n "$SSH_BAK" ]] && merge_ssh_hosts "$SSH_BAK" "$HOME/.ssh/config.local"
if (( WITH_SSH_OS )) && [[ -f "$DOTRUN/configs/ssh/config.${OS_TAG}" ]]; then
  render_template "$DOTRUN/configs/ssh/config.${OS_TAG}" "$HOME/.ssh/config.os" 600
fi
if (( ! DRY_RUN )); then
  "$DOTRUN/scripts/ssh-fix-perms"
fi

# Mise (link config.toml & profiles individually so local overrides like config.local.toml stay intact)
merge_mise_tools() {
  local old_cfg="$1" new_cfg="$2" local_cfg="$3"
  [[ -f "$old_cfg" ]] || return 0

  # Extract key=raw_val pairs under [tools] from old_cfg
  local old_tools
  old_tools="$(awk '
    /^\[tools\]/ { in_tools=1; next }
    /^\[/ { in_tools=0 }
    in_tools && /^[[:space:]]*[A-Za-z0-9_.-]+[[:space:]]*=/ {
      sub(/^[[:space:]]+/, ""); sub(/[[:space:]]+$/, "")
      print
    }
  ' "$old_cfg")"
  [[ -n "$old_tools" ]] || return 0

  local line tool old_val new_val choice
  while IFS= read -r -u 3 line; do
    tool="${line%%=*}"
    tool="${tool//[[:space:]]/}"
    old_val="${line#*=}"
    old_val="${old_val#"${old_val%%[![:space:]]*}"}"

    # Skip if already defined in local_cfg
    if [[ -f "$local_cfg" ]] && grep -Eq "^[[:space:]]*${tool}[[:space:]]*=" "$local_cfg"; then
      continue
    fi

    new_val="$(awk -v t="$tool" '
      /^\[tools\]/ { in_tools=1; next }
      /^\[/ { in_tools=0 }
      in_tools && $0 ~ "^[[:space:]]*" t "[[:space:]]*=" {
        sub(/^[^=]*=[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit
      }
    ' "$new_cfg")"

    if [[ -z "$new_val" ]]; then
      choice="e"
      echo "Mise: preserving extra local tool '${tool} = ${old_val}' -> $local_cfg"
    elif [[ "$old_val" == "$new_val" ]]; then
      continue
    elif [[ -t 0 ]]; then
      read -r -p "Mise tool '${tool}' conflict: existing=${old_val} vs dotrun=${new_val}. Keep [E]xisting or use [d]otrun? " ans
      [[ "${ans:-E}" =~ ^[Dd]$ ]] && choice="d" || choice="e"
    else
      choice="e"
      echo "Mise: conflict for '${tool}' (existing=${old_val} vs dotrun=${new_val}); keeping existing in $local_cfg"
    fi

    if [[ "$choice" == "e" ]]; then
      if [[ ! -f "$local_cfg" ]]; then
        printf '# Local untracked Mise overrides (migrated by dotrun)\n[tools]\n' > "$local_cfg"
      elif ! grep -q '^\[tools\]' "$local_cfg"; then
        printf '\n[tools]\n' >> "$local_cfg"
      fi
      printf '%s = %s\n' "$tool" "$old_val" >> "$local_cfg"
    fi
  done 3<<< "$old_tools"
}

if (( ! DRY_RUN )) && [[ -L "$HOME/.config/mise" ]]; then
  rm -f "$HOME/.config/mise"
  mkdir -p "$HOME/.config/mise"
fi
link "$DOTRUN/configs/mise/config.toml" "$HOME/.config/mise/config.toml"
MISE_BAK="$(latest_backup "$HOME/.config/mise/config.toml")"
[[ -n "$MISE_BAK" ]] && merge_mise_tools "$MISE_BAK" "$DOTRUN/configs/mise/config.toml" "$HOME/.config/mise/config.local.toml"
[[ -d "$DOTRUN/configs/mise/profiles" ]] && \
  link "$DOTRUN/configs/mise/profiles" "$HOME/.config/mise/profiles"
[[ -f "$DOTRUN/configs/mise/profiles/${OS_TAG}.toml" ]] && \
  link "$DOTRUN/configs/mise/profiles/${OS_TAG}.toml" "$HOME/.config/mise/config.${OS_TAG}.toml"
for prof in "${MISE_PROFILES[@]}"; do
  if [[ "$prof" == "all" ]]; then
    for pf in "$DOTRUN/configs/mise/profiles/"*.toml; do
      [[ -f "$pf" ]] || continue
      pname="$(basename "$pf" .toml)"
      [[ "$pname" == "mac" || "$pname" == "ubuntu" ]] && [[ "$pname" != "$OS_TAG" ]] && continue
      link "$pf" "$HOME/.config/mise/config.${pname}.toml"
    done
    continue
  fi
  if [[ ! "$prof" =~ ^[A-Za-z0-9._-]+$ ]]; then
    echo "Error: Invalid mise profile name '$prof'." >&2
    exit 1
  fi
  if [[ -f "$DOTRUN/configs/mise/profiles/${prof}.toml" ]]; then
    link "$DOTRUN/configs/mise/profiles/${prof}.toml" "$HOME/.config/mise/config.${prof}.toml"
  else
    echo "Warning: Mise profile not found: $DOTRUN/configs/mise/profiles/${prof}.toml" >&2
  fi
done

# Git
link "$DOTRUN/configs/git/.gitconfig" "$HOME/.gitconfig"
[[ -f "$DOTRUN/configs/git/.gitignore_global" ]] && \
  link "$DOTRUN/configs/git/.gitignore_global" "$HOME/.gitignore_global"
if [[ "$OS_TAG" == "mac" && -f "$DOTRUN/configs/git/.gitconfig.mac" ]]; then
  link "$DOTRUN/configs/git/.gitconfig.mac" "$HOME/.gitconfig.os"
fi
merge_git_config() {
  local old_cfg="$1" new_cfg="$2" local_cfg="$3"
  [[ -f "$old_cfg" ]] || return 0
  ! grep -Fq "path = ~/.gitconfig.local" "$old_cfg" 2>/dev/null || return 0

  local line key old_val new_val choice
  while IFS= read -r -u 3 line; do
    [[ -z "$line" || "$line" != *=* ]] && continue
    key="${line%%=*}"
    old_val="${line#*=}"
    [[ "$key" != *.* || "$key" == "include.path" ]] && continue

    if [[ -f "$local_cfg" ]] && grep -Fqx "$old_val" < <(git config -f "$local_cfg" --get-all "$key" 2>/dev/null || true); then
      continue
    fi

    new_val="$(git config -f "$new_cfg" --get "$key" 2>/dev/null || true)"
    if [[ -z "$new_val" ]]; then
      choice="e"
      echo "Git: preserving '${key} = ${old_val}' -> $local_cfg"
    elif [[ "$old_val" == "$new_val" ]]; then
      continue
    elif [[ -t 0 ]]; then
      local ans
      read -r -p "Git '${key}' conflict: existing='${old_val}' vs dotrun='${new_val}'. Keep [E]xisting or use [d]otrun? " ans
      [[ "${ans:-E}" =~ ^[Dd]$ ]] && choice="d" || choice="e"
    else
      choice="e"
      echo "Git: conflict for '${key}' (existing='${old_val}' vs dotrun='${new_val}'); keeping existing in $local_cfg"
    fi

    if [[ "$choice" == "e" ]]; then
      touch "$local_cfg"
      git config -f "$local_cfg" --add "$key" "$old_val"
    fi
  done 3< <(git config -f "$old_cfg" --list 2>/dev/null || true)
}

if (( ! DRY_RUN )) && [[ ! -f "$HOME/.gitconfig.local" ]]; then
  cat <<'EOF' > "$HOME/.gitconfig.local"
# Local untracked git identity (not managed by dotrun)
# [user]
#   name = Your Name
#   email = you@example.com
#   signingkey = ~/.ssh/id_ed25519_sign.pub
EOF
  echo "Created starter ~/.gitconfig.local"
fi
GIT_BAK="$(latest_backup "$HOME/.gitconfig")"
[[ -n "$GIT_BAK" ]] && merge_git_config "$GIT_BAK" "$DOTRUN/configs/git/.gitconfig" "$HOME/.gitconfig.local"

# Neovim (link per-file so custom local plugins and lazy-lock.json stay intact)
if [[ -d "$DOTRUN/configs/nvim" ]]; then
  if (( ! DRY_RUN )) && [[ -L "$HOME/.config/nvim" ]]; then
    rm -f "$HOME/.config/nvim"
    mkdir -p "$HOME/.config/nvim"
  fi
  while IFS= read -r src_file; do
    rel="${src_file#"$DOTRUN/configs/nvim/"}"
    link "$src_file" "$HOME/.config/nvim/$rel"
  done < <(find "$DOTRUN/configs/nvim" -type f | sort)
fi

# TUIOS
merge_tuios_toml() {
  local old_cfg="$1" new_cfg="$2" override_cfg="$3"
  [[ -f "$old_cfg" ]] || return 0

  local cur_sec="" line key old_val new_val choice
  while IFS= read -r -u 3 line; do
    if [[ "$line" =~ ^\[([A-Za-z0-9_.-]+)\] ]]; then
      cur_sec="${BASH_REMATCH[1]}"
      continue
    fi
    [[ -z "$cur_sec" ]] && continue
    [[ "$line" =~ ^[[:space:]]*([A-Za-z0-9_.-]+)[[:space:]]*=[[:space:]]*(.+)$ ]] || continue
    key="${BASH_REMATCH[1]}"
    old_val="${BASH_REMATCH[2]}"
    old_val="${old_val%%[[:space:]]#*}"
    old_val="${old_val%"${old_val##*[![:space:]]}"}"

    if [[ -f "$override_cfg" ]] && awk -v s="$cur_sec" -v k="$key" '
      $0 == "[" s "]" { in_s=1; next }
      /^\[/ { in_s=0 }
      in_s && $0 ~ "^[[:space:]]*" k "[[:space:]]*=" { found=1; exit }
      END { exit !found }
    ' "$override_cfg"; then
      continue
    fi

    new_val="$(awk -v s="$cur_sec" -v k="$key" '
      $0 == "[" s "]" { in_s=1; next }
      /^\[/ { in_s=0 }
      in_s && $0 ~ "^[[:space:]]*" k "[[:space:]]*=" {
        sub(/^[^=]*=[[:space:]]*/, ""); sub(/[[:space:]]+#.*/, ""); sub(/[[:space:]]+$/, ""); print; exit
      }
    ' "$new_cfg")"

    if [[ -z "$new_val" ]]; then
      choice="e"
      echo "TUIOS: preserving '${cur_sec}.${key} = ${old_val}' -> $override_cfg"
    elif [[ "$old_val" == "$new_val" ]]; then
      continue
    elif [[ "$CONFLICT_MODE" == "ask" && -t 0 ]]; then
      local ans
      read -r -p "TUIOS '${cur_sec}.${key}' conflict: existing=${old_val} vs dotrun=${new_val}. Keep [E]xisting or use [d]otrun? " ans
      [[ "${ans:-E}" =~ ^[Dd]$ ]] && choice="d" || choice="e"
    elif [[ "$CONFLICT_MODE" == "dotrun" ]]; then
      choice="d"
    else
      choice="e"
      echo "TUIOS: conflict for '${cur_sec}.${key}' (existing=${old_val} vs dotrun=${new_val}); keeping existing in $override_cfg"
    fi

    if [[ "$choice" == "e" ]]; then
      mkdir -p "$(dirname "$override_cfg")"
      if [[ ! -f "$override_cfg" ]] || ! grep -Fqx "[$cur_sec]" "$override_cfg"; then
        printf '\n[%s]\n' "$cur_sec" >> "$override_cfg"
      fi
      local tmp_tuios
      tmp_tuios="$(mktemp)"
      awk -v s="$cur_sec" -v k="$key" -v v="$old_val" '
        BEGIN { in_s=0; inserted=0 }
        /^\[/ {
          if (in_s && !inserted) { print k " = " v; inserted=1 }
          in_s = ($0 == "[" s "]")
        }
        { print }
        END { if (in_s && !inserted) { print k " = " v } }
      ' "$override_cfg" > "$tmp_tuios"
      mv "$tmp_tuios" "$override_cfg"
    fi
  done 3< "$old_cfg"
}

if [[ -f "$DOTRUN/configs/tuios/config.toml" ]]; then
  link "$DOTRUN/configs/tuios/config.toml" "$HOME/.config/tuios/config.toml"
  TUIOS_BAK="$(latest_backup "$HOME/.config/tuios/config.toml")"
  [[ -n "$TUIOS_BAK" ]] && merge_tuios_toml "$TUIOS_BAK" "$DOTRUN/configs/tuios/config.toml" "$HOME/.config/tuios/local.override.toml"
fi
[[ -f "$DOTRUN/configs/tuios/local.${OS_TAG}.toml" ]] && \
  link "$DOTRUN/configs/tuios/local.${OS_TAG}.toml" "$HOME/.config/tuios/local.toml"

# Starship
[[ -f "$DOTRUN/configs/starship/config.toml" ]] && \
  link "$DOTRUN/configs/starship/config.toml" "$HOME/.config/starship.toml"

# Hosts (opt-in via --with-hosts / --apply-hosts)
if (( WITH_HOSTS )); then
  HOSTS_OUT="$HOME/.config/dotrun/hosts.rendered"
  HOSTS_TMP="$(mktemp)"
  trap 'rm -f "$HOSTS_TMP"' EXIT
  [[ -s "$DOTRUN/configs/hosts/entries.common" ]] && cat "$DOTRUN/configs/hosts/entries.common" >> "$HOSTS_TMP"
  [[ -s "$DOTRUN/configs/hosts/entries.${OS_TAG}" ]] && cat "$DOTRUN/configs/hosts/entries.${OS_TAG}" >> "$HOSTS_TMP"
  [[ -s "$HOME/.config/dotrun/hosts.local" ]] && cat "$HOME/.config/dotrun/hosts.local" >> "$HOSTS_TMP"
  if [[ -s "$HOSTS_TMP" ]]; then
    render_template "$HOSTS_TMP" "$HOSTS_OUT" 644
    if (( APPLY_HOSTS )); then
      if (( DRY_RUN )); then
        DOTRUN_HOST="$HOST_VAL" "$DOTRUN/scripts/hosts-sync" --dry-run
      else
        DOTRUN_HOST="$HOST_VAL" "$DOTRUN/scripts/hosts-sync"
      fi
    elif (( ! DRY_RUN )); then
      echo "Review $HOSTS_OUT and re-run with --apply-hosts (or hosts-sync) to update /etc/hosts."
    fi
  else
    echo "Skipping hosts: no entries for $OS_TAG."
  fi
fi

# Private overlay (opt-in via --overlay <dir>, e.g. tm-private)
if [[ -n "$OVERLAY_DIR" ]]; then
  if [[ ! -d "$OVERLAY_DIR" ]]; then
    echo "Error: Overlay directory not found: $OVERLAY_DIR" >&2
    exit 1
  fi
  if [[ -f "$OVERLAY_DIR/configs/ssh/config.${OS_TAG}" ]]; then
    render_template "$OVERLAY_DIR/configs/ssh/config.${OS_TAG}" "$HOME/.ssh/config.local" 600
  fi
  if [[ -f "$OVERLAY_DIR/configs/hosts/entries.${OS_TAG}" ]]; then
    render_template "$OVERLAY_DIR/configs/hosts/entries.${OS_TAG}" "$HOME/.config/dotrun/hosts.local" 644
  fi
fi

# Wire ~/.zshrc without symlinking it (uses the actual dotrun path)
if (( WITH_ZSH )); then
  INIT_LINE="[[ -f \"$DOTRUN/helpers/init.zsh\" ]] && source \"$DOTRUN/helpers/init.zsh\""
  if ! grep -Fq "helpers/init.zsh" "$HOME/.zshrc" 2>/dev/null; then
    if (( DRY_RUN )); then
      echo "Dry-run: would add dotrun init hook to ~/.zshrc ($DOTRUN)"
    else
      printf "\n%s\n" "$INIT_LINE" >> "$HOME/.zshrc"
      echo "Added dotrun init hook to ~/.zshrc ($DOTRUN)"
    fi
  fi
fi

# Make all scripts executable (skip markdown docs)
if (( ! DRY_RUN )); then
  for f in "$DOTRUN/scripts/"*; do
    [[ "$f" == *.md ]] || chmod +x "$f"
  done
fi

echo "Done ($OS_TAG)."
