#!/usr/bin/env bash
# Remote bootstrapper for dotrun collection: ensures dr is installed, registers the
# collection (cloning into dotrun's collections dir), and runs scripts/setup.sh.
# Usage: bootstrap.sh [setup.sh options...]
set -euo pipefail

COLLECTION_NAME="${DOTRUN_COLLECTION_NAME:-astielau-tm}"
COLLECTION_URL="${DOTRUN_COLLECTION_URL:-https://github.com/astielau-tm/dr}"
COLLECTION_DIR="${DOTRUN_COLLECTION_DIR:-$HOME/.local/share/dotrun/collections/$COLLECTION_NAME}"

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  cat <<EOF
Usage: $0 [setup.sh OPTIONS...]

Installs dotrun (dr) if missing, registers $COLLECTION_URL via 'dr -col add',
and runs scripts/setup.sh from $COLLECTION_DIR.
EOF
  exit 0
fi

if ! command -v dr >/dev/null 2>&1; then
  tmp_script="$(mktemp)"
  rc=0
  if curl -fsSL "https://raw.githubusercontent.com/jvPalma/dotrun/master/install.sh" -o "$tmp_script"; then
    bash "$tmp_script" || rc=$?
  else
    rc=$?
  fi
  rm -f "$tmp_script"
  (( rc == 0 )) || exit "$rc"
fi

if ! grep -qE "\\b${COLLECTION_NAME}\\b" < <(dr -col list 2>/dev/null || true); then
  DR_CORE="${DR_CORE:-$HOME/.local/share/dotrun/core}" dr -col add "$COLLECTION_URL"
fi

if [[ ! -x "$COLLECTION_DIR/scripts/setup.sh" ]]; then
  echo "Error: Collection setup script not found at $COLLECTION_DIR/scripts/setup.sh" >&2
  exit 1
fi

if [[ ! -t 0 && -e /dev/tty && $# -eq 0 ]]; then
  exec "$COLLECTION_DIR/scripts/setup.sh" </dev/tty
else
  exec "$COLLECTION_DIR/scripts/setup.sh" "$@"
fi
