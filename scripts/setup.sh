#!/usr/bin/env bash
# Interactive wizard and inline CLI orchestrator for dotrun setup.
set -euo pipefail

DOTRUN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OS_TAG=$([[ "$(uname -s)" == "Darwin" ]] && echo "mac" || echo "ubuntu")

usage() {
  cat <<EOF
Usage: $0 [OPTIONS]
   or: dr setup [OPTIONS]

Run with no arguments for an interactive setup wizard, or pass flags for inline setup.

Options:
  --all              Run Ubuntu bootstrap (on Ubuntu), install dr & register collection, install configs (+ --with-ssh-os), and init SSH keys
  --dr               Install dotrun (dr) CLI if not already installed
  --register         Register this collection with dr (dr -col add https://github.com/astielau-tm/dr)
  --ubuntu           Install Ubuntu base packages, Neovim, Starship, and zsh handoff
  --mac              Run brew-free macOS bootstrap (Xcode CLT check, Mise, Zsh plugins)
  --configs          Symlink core dotrun configs (git, nvim, tuios, starship, mise, base ssh, zsh hook)
  --ssh              Generate missing SSH auth & signing keys (via ssh-init-keys)
  --with-ssh-os      Render and install ~/.ssh/config.os (implies --configs)
  --with-hosts       Render hosts entries to ~/.config/dotrun/hosts.rendered (implies --configs)
  --apply-hosts      Append missing rendered hosts entries to /etc/hosts (implies --with-hosts)
  --mise-profile <p> Link configs/mise/profiles/<p>.toml (repeatable, implies --configs)
  --overlay <dir>    Apply private overlay dir (e.g. tm-private) via install.sh (implies --configs)
  --conflict <mode>  Conflict policy for install.sh: ask, dotrun, or existing
  -n, --dry-run      Preview install.sh changes without modifying \$HOME
  --touchid          Enable macOS Touch ID for sudo via /etc/pam.d/sudo_local (macOS only)
  --secretive        Install/configure Secretive for macOS SSH auth/push (macOS only)
  --zsh-plugins      Install zsh-autosuggestions & zsh-syntax-highlighting into ~/.local/share/zsh (no Homebrew needed)
  --hooks            Enable local git pre-commit hook (.githooks/pre-commit)
  --host <host>      Value for {host} placeholder (or set DOTRUN_HOST)
  --user <username>  Value for {username} placeholder (or set DOTRUN_USERNAME)
  --email <email>    Email for SSH key comments (or set DOTRUN_EMAIL)
  -h, --help         Show this help message
EOF
}

confirm() {
  local ans
  read -r -p "$1 [y/N] " ans
  [[ "$ans" =~ ^[Yy]$ ]]
}

install_dr() {
  if command -v dr >/dev/null 2>&1; then
    echo "OK: dr is already installed ($(command -v dr))."
    return 0
  fi
  local tmp_script rc=0
  tmp_script="$(mktemp)"
  if curl -fsSL "https://raw.githubusercontent.com/jvPalma/dotrun/master/install.sh" -o "$tmp_script"; then
    bash "$tmp_script" || rc=$?
  else
    rc=$?
  fi
  rm -f "$tmp_script"
  return "$rc"
}

collection_name() {
  awk -F': *' '/^name:/{print $2; exit}' "$DOTRUN/dotrun.collection.yml" 2>/dev/null || echo "astielau-tm"
}

register_collection() {
  local col_name
  col_name="$(collection_name)"
  if ! command -v dr >/dev/null 2>&1; then
    echo "Error: dr is not installed. Run with --dr first." >&2
    return 1
  fi
  if grep -qE "\\b${col_name}\\b" < <(dr -col list 2>/dev/null || true); then
    echo "OK: Collection '${col_name}' is already registered with dr."
    return 0
  fi
  if [[ -d "$HOME/.local/share/dotrun/core" ]]; then
    GIT_CONFIG_GLOBAL=/dev/null DR_CORE="${DR_CORE:-$HOME/.local/share/dotrun/core}" dr -col add "https://github.com/astielau-tm/dr"
  else
    GIT_CONFIG_GLOBAL=/dev/null dr -col add "https://github.com/astielau-tm/dr"
  fi
}

install_zsh_plugins() {
  local base="$HOME/.local/share/zsh"
  mkdir -p "$base"
  local repo name dst
  for pair in \
    "zsh-autosuggestions:https://github.com/zsh-users/zsh-autosuggestions.git" \
    "zsh-syntax-highlighting:https://github.com/zsh-users/zsh-syntax-highlighting.git"; do
    name="${pair%%:*}"
    repo="${pair#*:}"
    dst="$base/$name"
    if [[ -d "$dst/.git" ]]; then
      echo "Updating $name in $dst..."
      git -C "$dst" pull --ff-only
    elif [[ -d "$dst" ]]; then
      echo "OK: $dst already exists."
    else
      echo "Cloning $name -> $dst..."
      git clone --depth 1 "$repo" "$dst"
    fi
  done
}

print_next_steps() {
  cat <<'EOF'

=== Next Steps ===
  1. Reload your shell:          source ~/.zshrc
  2. Verify setup & security:    dot-doctor
  3. Test SSH commit signing:    sign-unlock && git-test-sign
  4. Install Mise tools:         mise install
  5. Review/clean old backups:   dot-clean-backups --dry-run
EOF
}

# Non-interactive flags (e.g., ./setup.sh --all or ./setup.sh --configs --ssh)
if (( $# > 0 )); then
  INSTALL_ARGS=()
  EMAIL_VAL=""
  DO_DR=0
  DO_REGISTER=0
  DO_UBUNTU=0
  DO_MAC=0
  DO_CONFIGS=0
  DO_SSH_KEYS=0
  DO_TOUCHID=0
  DO_SECRETIVE=0
  DO_ZSH_PLUGINS=0
  DO_HOOKS=0

  while (( $# > 0 )); do
    case "$1" in
      --all)
        DO_DR=1
        DO_REGISTER=1
        DO_UBUNTU=1
        DO_CONFIGS=1
        DO_SSH_KEYS=1
        INSTALL_ARGS+=(--with-ssh-os)
        shift
        ;;
      --dr)          DO_DR=1; shift ;;
      --register)    DO_REGISTER=1; shift ;;
      --ubuntu)      DO_UBUNTU=1; shift ;;
      --mac)         DO_MAC=1; shift ;;
      --configs)     DO_CONFIGS=1; shift ;;
      --ssh)         DO_SSH_KEYS=1; shift ;;
      --touchid)     DO_TOUCHID=1; shift ;;
      --secretive)   DO_SECRETIVE=1; shift ;;
      --zsh-plugins) DO_ZSH_PLUGINS=1; shift ;;
      --hooks)       DO_HOOKS=1; shift ;;
      --with-ssh-os) DO_CONFIGS=1; INSTALL_ARGS+=(--with-ssh-os); shift ;;
      --with-hosts)   DO_CONFIGS=1; INSTALL_ARGS+=(--with-hosts); shift ;;
      --apply-hosts)  DO_CONFIGS=1; INSTALL_ARGS+=(--apply-hosts); shift ;;
      --mise-profile) DO_CONFIGS=1; INSTALL_ARGS+=(--mise-profile "${2:?Missing --mise-profile value}"); shift 2 ;;
      --overlay)      DO_CONFIGS=1; INSTALL_ARGS+=(--overlay "${2:?Missing --overlay value}"); shift 2 ;;
      --conflict)     DO_CONFIGS=1; INSTALL_ARGS+=(--conflict "${2:?Missing --conflict value}"); shift 2 ;;
      -n|--dry-run)   DO_CONFIGS=1; INSTALL_ARGS+=(--dry-run); shift ;;
      --host)         INSTALL_ARGS+=(--host "${2:?Missing --host value}"); shift 2 ;;
      --user|--username) INSTALL_ARGS+=(--user "${2:?Missing --user value}"); shift 2 ;;
      --email)       EMAIL_VAL="${2:?Missing --email value}"; shift 2 ;;
      -h|--help)     usage; exit 0 ;;
      *)
        echo "Unknown option: $1" >&2
        usage >&2
        exit 1
        ;;
    esac
  done

  (( DO_DR )) && install_dr
  (( DO_REGISTER )) && register_collection
  (( DO_UBUNTU )) && [[ "$OS_TAG" == "ubuntu" ]] && "$DOTRUN/scripts/bootstrap-ubuntu.sh"
  (( DO_MAC )) && [[ "$OS_TAG" == "mac" ]] && "$DOTRUN/scripts/bootstrap-mac.sh"
  (( DO_CONFIGS )) && "$DOTRUN/scripts/install.sh" "${INSTALL_ARGS[@]}"
  (( DO_TOUCHID )) && [[ "$OS_TAG" == "mac" ]] && "$DOTRUN/scripts/macos-touchid-sudo"
  (( DO_SECRETIVE )) && [[ "$OS_TAG" == "mac" ]] && "$DOTRUN/scripts/macos-secretive"
  (( DO_ZSH_PLUGINS )) && install_zsh_plugins
  (( DO_HOOKS )) && git -C "$DOTRUN" config core.hooksPath .githooks && echo "Enabled git hooksPath (.githooks)."
  if (( DO_SSH_KEYS )); then
    if [[ -n "$EMAIL_VAL" ]]; then
      "$DOTRUN/scripts/ssh-init-keys" "$EMAIL_VAL"
    else
      "$DOTRUN/scripts/ssh-init-keys"
    fi
  fi
  [[ " ${INSTALL_ARGS[*]:-} " == *" --dry-run "* ]] || print_next_steps
  exit 0
fi

# Interactive plain-Bash mode (opt-in per component)
if ! command -v dr >/dev/null 2>&1 && confirm "Install dotrun (dr) CLI?"; then
  install_dr
fi

COL_NAME="$(collection_name)"
if command -v dr >/dev/null 2>&1 && ! grep -qE "\\b${COL_NAME}\\b" < <(dr -col list 2>/dev/null || true); then
  if confirm "Register this collection with dr (dr -col add https://github.com/astielau-tm/dr)?"; then
    register_collection
  fi
fi

if [[ "$OS_TAG" == "ubuntu" ]] && confirm "Install Ubuntu base packages & zsh handoff?"; then
  "$DOTRUN/scripts/bootstrap-ubuntu.sh"
fi

if confirm "Symlink core dotrun configs (git, nvim, tuios, starship, mise, base ssh)?"; then
  INSTALL_ARGS=()
  if [[ -f "$DOTRUN/configs/ssh/config.${OS_TAG}" ]] && confirm "Also render & install OS/work SSH config (~/.ssh/config.os)?"; then
    INSTALL_ARGS+=(--with-ssh-os)
  fi
  if confirm "Also render hosts entries (~/.config/dotrun/hosts.rendered)?"; then
    INSTALL_ARGS+=(--with-hosts)
    if confirm "Apply missing hosts entries to /etc/hosts (requires sudo)?"; then
      INSTALL_ARGS+=(--apply-hosts)
    fi
  fi
  "$DOTRUN/scripts/install.sh" "${INSTALL_ARGS[@]}"
fi

if confirm "Initialize missing SSH auth & signing keys?"; then
  SSH_ARGS=()
  if confirm "Use a YubiKey FIDO2 (ed25519-sk) for the auth/push key?"; then
    SSH_ARGS+=(--auth-sk)
  fi
  "$DOTRUN/scripts/ssh-init-keys" "${SSH_ARGS[@]}"
fi

if [[ "$OS_TAG" == "mac" ]] && confirm "Enable Touch ID for sudo via /etc/pam.d/sudo_local?"; then
  "$DOTRUN/scripts/macos-touchid-sudo"
fi

if [[ "$OS_TAG" == "mac" ]] && [[ ! -f "$HOME/.ssh/config.secretive" ]] && confirm "Install/configure Secretive for SSH auth/push (Touch ID Secure Enclave)?"; then
  "$DOTRUN/scripts/macos-secretive"
fi

if [[ "$OS_TAG" == "mac" ]] && [[ ! -d "$HOME/.local/share/zsh/zsh-autosuggestions" ]] && confirm "Install zsh-autosuggestions & zsh-syntax-highlighting into ~/.local/share/zsh?"; then
  install_zsh_plugins
fi

if [[ "$(git -C "$DOTRUN" config --get core.hooksPath 2>/dev/null || true)" != ".githooks" ]] && confirm "Enable local pre-commit safety hook (.githooks)?"; then
  git -C "$DOTRUN" config core.hooksPath .githooks
  echo "Enabled git hooksPath (.githooks)."
fi

print_next_steps
