# shellcheck shell=bash
# install/os/macos.sh — what differs on macOS (contract in install/steps.sh).

# shellcheck disable=SC2034 # read by install/steps.sh
SHELL_RC="$HOME/.zprofile"

os_preflight() {
  success "macOS $(sw_vers -productVersion)"
  if ! xcode-select -p &>/dev/null; then
    log "Installing Xcode Command Line Tools..."
    xcode-select --install
    until xcode-select -p &>/dev/null; do sleep 5; done
  fi
  success "Xcode Command Line Tools OK"
}

os_login_shell() {
  local current
  current=$(dscl . -read "/Users/${USER}" UserShell 2>/dev/null | awk '{print $2}')
  [[ "$current" == "$1" ]] && return
  log "Setting fish as default shell (requires sudo)..."
  sudo dscl . -create "/Users/${USER}" UserShell "$1"
}
