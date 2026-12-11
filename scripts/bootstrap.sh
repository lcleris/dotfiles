#!/usr/bin/env bash
# Moved to the repo root (bootstrap.sh). Kept so old commands keep working:
#   curl -fsSL https://raw.githubusercontent.com/lcleris/dotfiles/main/scripts/bootstrap.sh | bash
set -euo pipefail
self="${BASH_SOURCE[0]:-}"
if [[ -n "$self" && -f "$(dirname "$self")/../bootstrap.sh" ]]; then
  exec bash "$(dirname "$self")/../bootstrap.sh" "$@"
fi
curl -fsSL https://raw.githubusercontent.com/lcleris/dotfiles/main/bootstrap.sh | bash -s -- "$@"
