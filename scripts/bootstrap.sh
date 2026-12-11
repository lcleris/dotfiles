#!/usr/bin/env bash
# =============================================================================
# bootstrap.sh — Loan CLERIS | Dotfiles Setup
# Usage: curl -fsSL https://raw.githubusercontent.com/lcleris/dotfiles/main/scripts/bootstrap.sh | bash
# macOS and Linux (WSL included). Windows: scripts/bootstrap.ps1.
# Run only some steps:
#   bash scripts/bootstrap.sh link cliproxyapi
#   curl -fsSL …/bootstrap.sh | bash -s -- packages
# Steps, in order: preflight homebrew clone secrets packages shells link cliproxyapi tools
# =============================================================================

set -euo pipefail

# ─── Colors ───────────────────────────────────────────────────────────────────
RESET="\033[0m"
BOLD="\033[1m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
RED="\033[0;31m"
BLUE="\033[0;34m"
CYAN="\033[0;36m"

# ─── Config ───────────────────────────────────────────────────────────────────
DOTFILES_REPO="git@github.com:lcleris/dotfiles.git"
DOTFILES_DIR="${DOTFILES_DIR:-${HOME}/dotfiles}"
LOG_FILE="${HOME}/.dotfiles_bootstrap.log"
# secrets runs after clone: it goes through .local/bin/secret, which lives in the repo.
ALL_STEPS=(preflight homebrew clone secrets packages shells link cliproxyapi tools)

# ─── Helpers ──────────────────────────────────────────────────────────────────
log() { echo -e "${BOLD}${BLUE}[bootstrap]${RESET} $*" | tee -a "$LOG_FILE"; }
success() { echo -e "${BOLD}${GREEN}  ✓ $*${RESET}" | tee -a "$LOG_FILE"; }
warn() { echo -e "${BOLD}${YELLOW}  ⚠ $*${RESET}" | tee -a "$LOG_FILE"; }
error() {
  echo -e "${BOLD}${RED}  ✗ $*${RESET}" | tee -a "$LOG_FILE"
  exit 1
}
step() { echo -e "\n${BOLD}${CYAN}━━━ $* ━━━${RESET}" | tee -a "$LOG_FILE"; }
command_exists() { command -v "$1" &>/dev/null; }

# ─── Secrets ──────────────────────────────────────────────────────────────────
# Format: "KEYCHAIN_SERVICE_NAME:Description shown to the user"
REQUIRED_SECRETS=(
  "SOPS_AGE_KEY:Age private key for sops (decrypts project .env.encrypted files)"
  "CLIPROXY_API_KEY:Key clients send to CLIProxyAPI (access.api-keys in .config/cli-proxy-api/config.yaml)"
  "CLIPROXY_MANAGEMENT_KEY:CLIProxyAPI management API key (management.secret-key, used by the T3 Code usage view)"
)

step_secrets() {
  local SECRET="$DOTFILES_DIR/.local/bin/secret"
  step "Secrets"

  for entry in "${REQUIRED_SECRETS[@]}"; do
    local service="${entry%%:*}"
    local description="${entry#*:}"

    if "$SECRET" get "$service" &>/dev/null; then
      success "${service} → already stored"
      continue
    fi

    echo -e "\n  ${BOLD}${YELLOW}Missing secret: ${service}${RESET}"
    echo -e "  ${description}"
    echo -ne "  ${CYAN}Value:${RESET} "
    # stdin is the script itself under `curl | bash`, so read from the terminal.
    read -rs secret_value </dev/tty
    echo ""

    if [[ -n "$secret_value" ]]; then
      if printf '%s' "$secret_value" | "$SECRET" set "$service"; then
        success "${service} → stored"
      else
        warn "${service} → not stored (no keyring available?)"
      fi
    else
      warn "${service} → skipped (empty value)"
    fi
  done
}

# ─── Platform ─────────────────────────────────────────────────────────────────
# The only per-OS code here. An OS is one arm of the case below plus one
# <os>_<hook> function per name in PLATFORM_HOOKS; main refuses to start if one
# is missing. Everything else (brew bundle, brew services, stow, mise) is the
# same on macOS and Linux because Homebrew runs on both.
case "$(uname -s)" in
  Darwin) OS=macos ;;
  Linux) OS=linux ;; # WSL included
  *) echo "Unsupported OS: $(uname -s). On Windows run scripts/bootstrap.ps1." >&2 && exit 1 ;;
esac
PLATFORM_HOOKS=(preflight login_shell)

macos_preflight() {
  success "macOS $(sw_vers -productVersion)"
  if ! xcode-select -p &>/dev/null; then
    log "Installing Xcode Command Line Tools..."
    xcode-select --install
    until xcode-select -p &>/dev/null; do sleep 5; done
  fi
  success "Xcode Command Line Tools OK"
}

macos_login_shell() {
  local current
  current=$(dscl . -read "/Users/${USER}" UserShell 2>/dev/null | awk '{print $2}')
  [[ "$current" == "$1" ]] && return
  log "Setting fish as default shell (requires sudo)..."
  sudo dscl . -create "/Users/${USER}" UserShell "$1"
}

# Homebrew's prerequisites + secret-tool (.local/bin/secret). Goes by package
# manager, not distro name, so derivatives work; a new family is one more arm.
linux_preflight() {
  local pkgs
  if command_exists apt-get; then
    pkgs=(build-essential procps curl file git libsecret-tools)
    sudo apt-get update -qq && sudo apt-get install -y "${pkgs[@]}"
  elif command_exists dnf; then
    pkgs=(gcc gcc-c++ make procps-ng curl file git libsecret)
    sudo dnf install -y "${pkgs[@]}"
  elif command_exists pacman; then
    pkgs=(base-devel procps-ng curl file git libsecret)
    sudo pacman -S --needed --noconfirm "${pkgs[@]}"
  else
    error "No apt-get, dnf or pacman: install the Homebrew prerequisites by hand, then rerun from 'homebrew'."
  fi
  success "Linux prerequisites OK"
}

linux_login_shell() {
  [[ "$(getent passwd "$USER" | cut -d: -f7)" == "$1" ]] && return
  log "Setting fish as default shell (requires sudo)..."
  sudo chsh -s "$1" "$USER"
}

step_preflight() {
  step "Preflight ($OS)"
  "${OS}_preflight"
}

# ─── Homebrew ─────────────────────────────────────────────────────────────────
step_homebrew() {
  step "Homebrew"
  if command_exists brew; then
    warn "Homebrew already installed — updating..."
    GIT_TERMINAL_PROMPT=0 brew update --quiet
  else
    log "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    local b
    for b in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
      [[ -x "$b" ]] && break
    done
    eval "$("$b" shellenv)"
    # Login shells other than fish (zsh on macOS, bash on Linux) need it too.
    local rc="${HOME}/.zprofile"
    [[ "$OS" == linux ]] && rc="${HOME}/.profile"
    echo "eval \"\$(${b} shellenv)\"" >>"$rc"
  fi
  success "Homebrew $(brew --version | head -1)"
}

# ─── Clone dotfiles ───────────────────────────────────────────────────────────
step_clone() {
  step "Dotfiles"
  if [[ -d "${DOTFILES_DIR}/.git" ]]; then
    warn "Repo already cloned — syncing..."
    local current_branch
    current_branch=$(git -C "${DOTFILES_DIR}" rev-parse --abbrev-ref HEAD)
    log "Current branch: ${current_branch}"

    if git -C "${DOTFILES_DIR}" rev-parse --abbrev-ref "@{upstream}" &>/dev/null; then
      GIT_TERMINAL_PROMPT=0 git -C "${DOTFILES_DIR}" pull --rebase --autostash
    else
      warn "No upstream tracking for '${current_branch}' — fetching from origin..."
      GIT_TERMINAL_PROMPT=0 git -C "${DOTFILES_DIR}" fetch origin
      if git -C "${DOTFILES_DIR}" ls-remote --heads origin "${current_branch}" | grep -q "${current_branch}"; then
        git -C "${DOTFILES_DIR}" branch --set-upstream-to="origin/${current_branch}" "${current_branch}"
        git -C "${DOTFILES_DIR}" pull --rebase --autostash
      else
        warn "Branch '${current_branch}' does not exist on origin — staying on local commit."
      fi
    fi
  else
    log "Cloning ${DOTFILES_REPO}..."
    GIT_TERMINAL_PROMPT=0 git clone "${DOTFILES_REPO}" "${DOTFILES_DIR}"
  fi
  success "Dotfiles → ${DOTFILES_DIR}"
}

# ─── Packages ─────────────────────────────────────────────────────────────────
step_packages() {
  step "Homebrew packages (Brewfile)"
  brew bundle install --no-upgrade --file="${DOTFILES_DIR}/Brewfile"
  success "Brewfile installed"
}

# ─── Shells ───────────────────────────────────────────────────────────────────
# fish is the login shell.
step_shells() {
  step "Shells"
  local fish_bin
  fish_bin="$(brew --prefix)/bin/fish"

  if ! grep -qxF "$fish_bin" /etc/shells; then
    log "Adding ${fish_bin} to /etc/shells (requires sudo)..."
    echo "$fish_bin" | sudo tee -a /etc/shells >/dev/null
    success "${fish_bin} added to /etc/shells"
  fi

  "${OS}_login_shell" "$fish_bin"
  success "Default shell → ${fish_bin}"
}

# ─── Symlinks ─────────────────────────────────────────────────────────────────
restow() { stow --restow --adopt "$@"; }
move_aside() { mv "$1" "$1.bak.$(date +%Y%m%d%H%M%S)"; }

step_link() {
  step "Symlinks (stow)"
  mkdir -p "$HOME/.config" "$HOME/.cache/starship" "$HOME/.cache/carapace" "$HOME/.local/bin" "$HOME/.claude" "$HOME/.codex"

  grep -qxF .DS_Store "$HOME/.gitignore_global" 2>/dev/null || echo .DS_Store >>"$HOME/.gitignore_global"
  git config --global core.excludesfile "$HOME/.gitignore_global"

  # Keeps autoMode out of the committed Claude settings.
  git -C "$DOTFILES_DIR" config filter.claude-settings.clean "jq 'del(.autoMode)'"
  git -C "$DOTFILES_DIR" config filter.claude-settings.smudge cat
  git -C "$DOTFILES_DIR" config filter.claude-settings.required true

  # Hand-made links from older setups block stow; stow's own come back on restow.
  for d in fish nvim starship ghostty zed; do
    if [[ -L "$HOME/.config/$d" ]]; then rm "$HOME/.config/$d"; fi
  done
  # A plain file where the repo has a folder makes stow abort every link.
  local src dest
  while IFS= read -r src; do
    dest="$HOME/${src#"$DOTFILES_DIR"/}"
    if [[ -f "$dest" && ! -L "$dest" ]]; then move_aside "$dest"; fi
  done < <(find "$DOTFILES_DIR/.config" "$DOTFILES_DIR/.claude" -mindepth 1 -type d)

  # cli-proxy-api goes to its native config root, not ~/.config.
  restow --dir="$DOTFILES_DIR" --target="$HOME/.config" --ignore='^cli-proxy-api$' .config
  # .claude/skills holds this repo's own skills, kept out of the global ~/.claude/skills.
  restow --dir="$DOTFILES_DIR" --target="$HOME/.claude" --ignore='^skills$' .claude
  restow --dir="$DOTFILES_DIR" --target="$HOME/.codex" .codex
  restow --dir="$DOTFILES_DIR/.local" --target="$HOME/.local/bin" bin
  success "Dotfiles linked"
}

# ─── CLIProxyAPI ──────────────────────────────────────────────────────────────
# Local proxy that spreads Claude Code over several Claude accounts. Its two
# secrets live in the Keychain and go through scripts/cliproxy-secrets.sh as a
# git filter, so the public repo only holds placeholders. OAuth tokens
# (~/.cli-proxy-api/claude-*.json) never enter the repo: on a new machine,
# log in again with `cliproxyapi -claude-login`.
step_cliproxyapi() {
  step "CLIProxyAPI"
  git -C "$DOTFILES_DIR" config filter.cliproxy-secrets.clean "$DOTFILES_DIR/scripts/cliproxy-secrets.sh clean"
  git -C "$DOTFILES_DIR" config filter.cliproxy-secrets.smudge "$DOTFILES_DIR/scripts/cliproxy-secrets.sh smudge"
  git -C "$DOTFILES_DIR" config filter.cliproxy-secrets.required true

  # A fresh clone is checked out before the filter exists, so it still holds
  # the placeholders. Checking the file out again runs the smudge.
  local config=.config/cli-proxy-api/config.yaml
  if grep -q '__CLIPROXY_' "$DOTFILES_DIR/$config"; then
    rm "$DOTFILES_DIR/$config"
    git -C "$DOTFILES_DIR" checkout -- "$config"
  fi

  # Real dir: it holds the OAuth tokens and the logs, only config.yaml is stowed.
  mkdir -p "$HOME/.cli-proxy-api"
  chmod 700 "$HOME/.cli-proxy-api"
  restow --dir="$DOTFILES_DIR/.config" --target="$HOME/.cli-proxy-api" cli-proxy-api

  # The brew service reads $(brew --prefix)/etc/cliproxyapi.conf and takes no -config flag.
  ln -sfn "$HOME/.cli-proxy-api/config.yaml" "$(brew --prefix)/etc/cliproxyapi.conf"
  # Linux: brew services needs systemd --user, often missing on WSL and in containers.
  if brew services start cliproxyapi; then
    success "CLIProxyAPI running"
  else
    warn "CLIProxyAPI not started as a service: run 'cliproxyapi' by hand, or enable systemd"
  fi
}

# ─── Language tools ───────────────────────────────────────────────────────────
# Runs after `link`, so ~/.config/mise/config.toml is in place.
step_tools() {
  step "Language tools (mise)"
  (cd "$HOME" && mise install --yes)
  success "mise tools installed"
}

finish() {
  echo -e "\n${BOLD}${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  echo -e "${BOLD}${GREEN}  ✓ Bootstrap complete!${RESET}"
  echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  echo -e "\n  ${BOLD}Dotfiles:${RESET} ${DOTFILES_DIR}"
  echo -e "  ${BOLD}Logs:    ${RESET} ${LOG_FILE}"
  echo -e "\n  ${YELLOW}➜ Restart your terminal:${RESET} ${CYAN}exec fish${RESET}\n"
}

# ─── Main ─────────────────────────────────────────────────────────────────────
main() {
  local h
  for h in "${PLATFORM_HOOKS[@]}"; do
    declare -F "${OS}_$h" >/dev/null || error "OS '$OS' has no ${OS}_$h"
  done
  local steps=("$@")
  [[ ${#steps[@]} -gt 0 ]] || steps=("${ALL_STEPS[@]}")
  for s in "${steps[@]}"; do
    declare -F "step_$s" >/dev/null || error "Unknown step '$s'. Steps: ${ALL_STEPS[*]}"
  done

  echo -e "\n${BOLD}${CYAN}"
  echo "  ██╗      ██████╗  █████╗ ███╗   ██╗     ██████╗██╗     ███████╗██████╗ ██╗███████╗"
  echo "  ██║     ██╔═══██╗██╔══██╗████╗  ██║    ██╔════╝██║     ██╔════╝██╔══██╗██║██╔════╝"
  echo "  ██║     ██║   ██║███████║██╔██╗ ██║    ██║     ██║     █████╗  ██████╔╝██║███████╗"
  echo "  ██║     ██║   ██║██╔══██║██║╚██╗██║    ██║     ██║     ██╔══╝  ██╔══██╗██║╚════██║"
  echo "  ███████╗╚██████╔╝██║  ██║██║ ╚████║    ╚██████╗███████╗███████╗██║  ██║██║███████║"
  echo "  ╚══════╝ ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═══╝    ╚═════╝╚══════╝╚══════╝╚═╝  ╚═╝╚═╝╚══════╝"
  echo -e "${RESET}"
  echo -e "  ${BOLD}Dotfiles Bootstrap${RESET}"
  echo -e "  Log: ${LOG_FILE}\n"

  echo "Bootstrap started at $(date): ${steps[*]}" >"$LOG_FILE"

  for s in "${steps[@]}"; do "step_$s"; done
  [[ $# -gt 0 ]] || finish
}

main "$@"
