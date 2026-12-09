#!/usr/bin/env bash
# Bootstrap Ubuntu with core CLI tools, latest Neovim, Starship, and zsh handoff.
# Usage: ./scripts/bootstrap-ubuntu.sh [-h|--help]
set -euo pipefail

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  echo "Usage: $0 | dr bootstrap-ubuntu"
  echo "Installs Ubuntu base packages (apt), latest Neovim (/opt), Starship, and ~/.bashrc -> zsh handoff."
  exit 0
fi

# 1. Core shell, search, clipboard, and compiler tools
sudo apt update && sudo apt install -y \
  zsh git curl unzip build-essential xclip \
  fzf zoxide ripgrep fd-find \
  zsh-autosuggestions zsh-syntax-highlighting

# Expose fd-find as 'fd'
mkdir -p "$HOME/.local/bin"
ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"

# 2. Install latest Neovim (auto-detects x86_64 vs arm64)
ARCH=$(uname -m)
[[ "$ARCH" == "aarch64" ]] && ARCH="arm64"
NVIM_TAR="nvim-linux-${ARCH}.tar.gz"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

curl -fsSL -o "${TMP_DIR}/${NVIM_TAR}" "https://github.com/neovim/neovim/releases/latest/download/${NVIM_TAR}"
sudo rm -rf "/opt/nvim-linux-${ARCH}"
sudo tar -C /opt -xzf "${TMP_DIR}/${NVIM_TAR}"
sudo ln -sf "/opt/nvim-linux-${ARCH}/bin/nvim" /usr/local/bin/nvim

# 3. Install Starship (non-interactive, if not already installed)
if ! command -v starship >/dev/null 2>&1; then
  curl -fsSL https://starship.rs/install.sh | sh -s -- -y
fi

# 4. Launch zsh from ~/.bashrc for LDAP-managed accounts (replaces chsh)
ZSH_EXEC_BLOCK='
# Auto-switch to zsh for interactive shells (LDAP workaround)
if [[ -t 1 && -x "$(command -v zsh)" && -z "$ZSH_VERSION" ]]; then
  export SHELL="$(command -v zsh)"
  exec "$SHELL" -l
fi'

if ! grep -q "Auto-switch to zsh" "$HOME/.bashrc" 2>/dev/null; then
  printf "\n%s\n" "$ZSH_EXEC_BLOCK" >> "$HOME/.bashrc"
  echo "Added interactive zsh handoff to ~/.bashrc"
fi