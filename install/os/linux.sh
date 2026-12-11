# shellcheck shell=bash
# install/os/linux.sh — what differs on Linux, WSL included (contract in install/steps.sh).

# shellcheck disable=SC2034 # read by install/steps.sh
SHELL_RC="$HOME/.profile"

# Homebrew's prerequisites, listed per package manager in packages/linux-prereqs.txt.
# Goes by package manager, not distro name, so derivatives work. A new manager is
# one line there plus one arm below.
os_preflight() {
  local pm pkgs
  for pm in apt-get dnf pacman ""; do
    [[ -z "$pm" ]] || ! command_exists "$pm" || break
  done
  [[ -n "$pm" ]] || error "No apt-get, dnf or pacman: install Homebrew's prerequisites by hand, then rerun from 'homebrew'."
  read -ra pkgs <<<"$(awk -v pm="$pm" '$1 == pm { $1 = ""; print }' "$ROOT/packages/linux-prereqs.txt")"
  case "$pm" in
    apt-get) sudo apt-get update -qq && sudo apt-get install -y "${pkgs[@]}" ;;
    dnf) sudo dnf install -y "${pkgs[@]}" ;;
    pacman) sudo pacman -S --needed --noconfirm "${pkgs[@]}" ;;
  esac
  success "Linux prerequisites OK ($pm)"
}

os_login_shell() {
  [[ "$(getent passwd "$USER" | cut -d: -f7)" == "$1" ]] && return
  log "Setting fish as default shell (requires sudo)..."
  sudo chsh -s "$1" "$USER"
}
