#!/usr/bin/env bash
# Brew-free macOS bootstrap: checks Xcode CLT, installs Mise, and installs Zsh plugins.
# Usage: bootstrap-mac.sh [-h|--help]
set -euo pipefail

DOTRUN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  echo "Usage: $0 | dr bootstrap-mac"
  echo "Checks Xcode Command Line Tools, installs Mise if missing (no Homebrew), and installs Zsh plugins."
  exit 0
fi

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Skipping: bootstrap-mac.sh is macOS-only."
  exit 0
fi

if ! xcode-select -p >/dev/null 2>&1; then
  echo "Xcode Command Line Tools not found. Run: xcode-select --install" >&2
  exit 1
fi

if ! command -v mise >/dev/null 2>&1; then
  tmp_mise="$(mktemp)"
  rc=0
  if curl -fsSL "https://mise.run" -o "$tmp_mise"; then
    sh "$tmp_mise" || rc=$?
  else
    rc=$?
  fi
  rm -f "$tmp_mise"
  (( rc == 0 )) || exit "$rc"
fi

"$DOTRUN/scripts/setup.sh" --zsh-plugins
echo "macOS bootstrap complete. Run 'mise install' after linking configs."
