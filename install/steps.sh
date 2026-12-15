# shellcheck shell=bash
# =============================================================================
# install/steps.sh — the install steps, identical on every Unix (macOS, Linux, WSL).
# Sourced by bootstrap.sh after install/os/<os>.sh. Nothing here tests the OS:
# what differs lives behind the contract of install/os/*.sh:
#   os_preflight      prerequisites before Homebrew (runs before the repo is cloned)
#   os_login_shell F  make F the login shell
#   SHELL_RC          rc file of the stock login shell, gets `brew shellenv`
# Must run on macOS's /bin/bash 3.2 (curl | bash): no mapfile, no empty "${a[@]}".
#
# Paths: $ROOT is where this code came from (the clone, or a tarball under
# curl | bash) and is read for data; $DOTFILES_DIR is the clone that gets linked.
# =============================================================================

ALL_STEPS=(preflight homebrew clone secrets packages shells link cliproxyapi tools)

# ─── Colors ───────────────────────────────────────────────────────────────────
RESET="\033[0m"
BOLD="\033[1m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
RED="\033[0;31m"
BLUE="\033[0;34m"
CYAN="\033[0;36m"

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

# ─── Preflight ────────────────────────────────────────────────────────────────
step_preflight() {
  step "Preflight ($OS)"
  os_preflight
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
    # The stock login shell (zsh on macOS, bash on Linux) needs it too.
    echo "eval \"\$(${b} shellenv)\"" >>"$SHELL_RC"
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
  step "Homebrew packages (packages/Brewfile)"
  brew bundle install --no-upgrade --file="${ROOT}/packages/Brewfile"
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

  os_login_shell "$fish_bin"
  success "Default shell → ${fish_bin}"
}

# ─── Symlinks ─────────────────────────────────────────────────────────────────
restow() { stow --restow --adopt "$@"; }
move_aside() { mv "$1" "$1.bak.$(date +%Y%m%d%H%M%S)"; }

# The unix rows of links.tsv, one per line: src TAB target TAB mode TAB ignores.
# target "-" rows are dropped; ignores lists the direct children that have a row
# of their own (they become stow --ignore). Empty fields are "-": tabs are IFS
# whitespace, so `read` would collapse an empty field.
link_rows() {
  awk '$1 == "unix" { n++; src[n] = $2; tgt[n] = $3; mode[n] = ($4 == "" ? "-" : $4) }
    END {
      for (i = 1; i <= n; i++) {
        if (tgt[i] == "-") continue
        ig = ""; p = src[i] "/"
        for (j = 1; j <= n; j++) {
          rest = substr(src[j], length(p) + 1)
          if (index(src[j], p) == 1 && index(rest, "/") == 0) ig = ig (ig == "" ? "" : " ") rest
        }
        printf "%s\t%s\t%s\t%s\n", src[i], tgt[i], mode[i], (ig == "" ? "-" : ig)
      }
    }' "$DOTFILES_DIR/links.tsv"
}

step_link() {
  step "Symlinks (stow)"
  mkdir -p "$HOME/.cache/starship" "$HOME/.cache/carapace"

  grep -qxF .DS_Store "$HOME/.gitignore_global" 2>/dev/null || echo .DS_Store >>"$HOME/.gitignore_global"
  git config --global core.excludesfile "$HOME/.gitignore_global"

  # Keeps autoMode out of the committed Claude settings.
  git -C "$DOTFILES_DIR" config filter.claude-settings.clean "jq 'del(.autoMode)'"
  git -C "$DOTFILES_DIR" config filter.claude-settings.smudge cat
  git -C "$DOTFILES_DIR" config filter.claude-settings.required true

  # Hand-made links from older setups block stow; stow's own come back on restow.
  local d
  for d in fish nvim starship ghostty zed; do
    if [[ -L "$HOME/.config/$d" ]]; then rm "$HOME/.config/$d"; fi
  done

  local src target mode ignores dest c args
  while IFS=$'\t' read -r src target mode ignores; do
    target="${target/#\~/$HOME}"
    # A plain file where the repo has a folder makes stow abort every link.
    while IFS= read -r d; do
      dest="$target/${d#"$DOTFILES_DIR/$src"/}"
      if [[ -f "$dest" && ! -L "$dest" ]]; then move_aside "$dest"; fi
    done < <(find "$DOTFILES_DIR/$src" -mindepth 1 -type d)
    # Real dirs, never folded into a link: logs and tokens must not land in the repo.
    mkdir -p "$target"
    [[ "$mode" == - ]] || chmod "$mode" "$target"
    args=()
    if [[ "$ignores" != - ]]; then
      for c in $ignores; do args+=("--ignore=^${c}\$"); done
    fi
    restow --dir="$DOTFILES_DIR/$(dirname "$src")" --target="$target" ${args[@]+"${args[@]}"} "$(basename "$src")"
  done < <(link_rows)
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

  # ~/.cli-proxy-api itself (real dir, 700, config.yaml stowed) is a links.tsv row,
  # set up by step_link: run both steps, in either order.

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
# node, go and java come from the Brewfile. bun uses its own installer: brew lags
# behind its releases, and `bun upgrade` keeps it current. SHELL=sh stops the
# installer from appending to the stowed config.fish (it already adds ~/.bun/bin).
step_tools() {
  step "Language tools (bun)"
  if command_exists bun || [[ -x "$HOME/.bun/bin/bun" ]]; then
    success "bun already installed"
  else
    curl -fsSL https://bun.sh/install | SHELL=/bin/sh bash
    success "bun installed"
  fi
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
  local f
  for f in os_preflight os_login_shell; do
    declare -F "$f" >/dev/null || error "install/os/$OS.sh does not define $f"
  done
  [[ -n "${SHELL_RC:-}" ]] || error "install/os/$OS.sh does not set SHELL_RC"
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

