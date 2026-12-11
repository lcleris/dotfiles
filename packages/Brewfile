tap "getsentry/tools"
# Static analysis and lint tool, for (ba)sh scripts
brew "shellcheck"
# Static checker for GitHub Actions workflow files
brew "actionlint"
# Simple, modern, secure file encryption
brew "age"
# Clone of cat(1) with syntax highlighting and Git integration
brew "bat"
# Resource monitor. C++ version and continuation of bashtop and bpytop
brew "btop"
# Multi-shell multi-command argument completer
brew "carapace"
# Wrap Gemini CLI, Codex, Claude Code, Qwen Code as an API service
brew "cliproxyapi"
# Console Matrix
brew "cmatrix"
# Pack, ship and run any application as a lightweight container
brew "docker"
# Lean Theorem Prover installer and version manager
brew "elan-init"
# Modern, maintained replacement for ls
brew "eza"
# Simple, fast and user-friendly alternative to find
brew "fd"
# Play, record, convert, and stream select audio and video codecs
brew "ffmpeg"
# User-friendly command-line shell for UNIX-like operating systems
brew "fish"
# Lock file during command
brew "flock"
# Command-line fuzzy finder written in Go
brew "fzf"
# GitHub command-line tool
brew "gh"
# Distributed revision control system
brew "git"
# Quickly rewrite git repository history
brew "git-filter-repo"
# Audit git repos for secrets
brew "gitleaks"
# Open-source GitLab command-line tool
brew "glab"
# GNU Privacy Guard (OpenPGP)
brew "gnupg"
# Open-source build automation tool based on the Groovy and Kotlin DSL
brew "gradle"
# Handy way to save and run project-specific commands
brew "just"
# Statically typed programming language for the JVM
brew "kotlin"
# Lazier way to manage everything docker
brew "lazydocker"
# Simple terminal UI for git commands
brew "lazygit"
# Polyglot runtime manager (asdf rust clone)
brew "mise"
# Simple tool to make locally trusted development certificates
brew "mkcert"
# Ambitious Vim-fork focused on extensibility and agility
brew "neovim"
# OpenAPI Diff and Breaking Changes
brew "oasdiff"
# PDF rendering library (based on the xpdf-3.0 code base)
brew "poppler"
# Search tool like grep and The Silver Searcher
brew "ripgrep"
# Editor of encrypted files
brew "sops"
# Cross-shell prompt for astronauts
brew "starship"
# Organize software neatly under a single directory tree (e.g. /usr/local)
brew "stow"
# Extremely fast Python package installer and resolver, written in Rust
brew "uv"
# Watch files and take action when they change
brew "watchman"
# CLI for Git worktree management, designed for parallel AI agent workflows
brew "worktrunk"
# Shell extension to navigate your filesystem faster
brew "zoxide"
# Sentry command-line client for some generic tasks
brew "getsentry/tools/sentry", trusted: true

# macOS only: casks and Apple-platform tools. Linux gets the rest from Linuxbrew.
if OS.mac?
  tap "cameroncooke/axe"
  # Dependency manager for Cocoa projects
  brew "cocoapods"
  # Deep clean and optimize your Mac
  brew "mole"
  # Identify unused code in Swift projects
  brew "periphery"
  # Formatting tool for reformatting Swift code
  brew "swiftformat"
  # Tool to enforce Swift style and conventions
  brew "swiftlint"
  # Generate your Xcode project from a spec file and your folder structure
  brew "xcodegen"
  # CLI tool for interacting with iOS Simulators via accessibility and HID APIs
  brew "cameroncooke/axe/axe", trusted: true
  # Tools for building Android applications
  cask "android-studio"
  cask "font-atkinson-hyperlegible-mono"
  cask "font-atkinson-hyperlegible-next"
  cask "font-fira-code-nerd-font"
  cask "font-jetbrains-mono-nerd-font"
  # Set of tools to manage resources and applications hosted on Google Cloud
  cask "gcloud-cli"
  # Free cross-platform office suite, fresh version
  cask "libreoffice"
  # Replacement for Docker Desktop
  cask "orbstack"
  # Native desktop client for WhatsApp
  cask "whatsapp"
  cask "ghostty"
end
