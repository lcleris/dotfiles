#!/usr/bin/env bash
# =============================================================================
# bootstrap.sh — Loan CLERIS | Dotfiles Setup for macOS, Linux and WSL
# Usage: curl -fsSL https://raw.githubusercontent.com/lcleris/dotfiles/main/bootstrap.sh | bash
# Run only some steps:
#   bash bootstrap.sh link cliproxyapi
#   curl -fsSL …/bootstrap.sh | bash -s -- packages
# Windows: bootstrap.ps1.
#
# This file only finds the code and picks the OS:
#   install/steps.sh      the steps, the same on every Unix
#   install/os/<os>.sh    what differs per OS (adding an OS = one file + one arm below)
# =============================================================================

set -euo pipefail

DOTFILES_REPO="git@github.com:lcleris/dotfiles.git"
DOTFILES_DIR="${DOTFILES_DIR:-${HOME}/dotfiles}"
LOG_FILE="${HOME}/.dotfiles_bootstrap.log"

case "$(uname -s)" in
  Darwin) OS=macos ;;
  Linux) OS=linux ;; # WSL included
  *) echo "Unsupported OS: $(uname -s). On Windows run bootstrap.ps1." >&2 && exit 1 ;;
esac

# The code sits next to this file in a clone. Under curl | bash there is no clone
# yet, so fetch the same branch as a tarball: curl and tar exist on a bare
# machine, git may not.
self="${BASH_SOURCE[0]:-}"
if [[ -n "$self" && -f "$(dirname "$self")/install/steps.sh" ]]; then
  ROOT="$(cd "$(dirname "$self")" && pwd)"
else
  ROOT="$(mktemp -d)"
  trap 'rm -rf "$ROOT"' EXIT
  curl -fsSL "https://codeload.github.com/lcleris/dotfiles/tar.gz/${DOTFILES_REF:-main}" |
    tar -xz --strip-components=1 -C "$ROOT"
fi

# shellcheck source=install/steps.sh
source "$ROOT/install/steps.sh"
# shellcheck source=/dev/null
source "$ROOT/install/os/$OS.sh"

main "$@"
