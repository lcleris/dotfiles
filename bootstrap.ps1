# =============================================================================
# bootstrap.ps1 — Loan CLERIS | Dotfiles Setup, Windows natif
# Usage: irm https://raw.githubusercontent.com/lcleris/dotfiles/main/bootstrap.ps1 | iex
# Some steps only (repo already cloned):
#   powershell -File $HOME\dotfiles\bootstrap.ps1 link tools
# Steps, in order: preflight git clone packages link tools
#
# Ce fichier amène le dépôt (preflight, git, clone) ; la suite vit dans
# install\os\windows.ps1, chargé une fois le dépôt cloné.
# Windows PowerShell 5.1 suffit. macOS, Linux et WSL : bootstrap.sh.
# Pas de fish, ghostty, CLIProxyAPI ni cpuq ici : le shell de travail est WSL.
# =============================================================================
param([string[]]$Steps)
$ErrorActionPreference = 'Stop'

$Repo = 'https://github.com/lcleris/dotfiles.git' # https : pas encore de clé SSH
$Dir = if ($env:DOTFILES_DIR) { $env:DOTFILES_DIR } else { "$HOME\dotfiles" }
$AllSteps = 'preflight', 'git', 'clone', 'packages', 'link', 'tools'

function Log($m) { Write-Host "  ✓ $m" -ForegroundColor Green }
function Step($m) { Write-Host "`n━━━ $m ━━━" -ForegroundColor Cyan }
function Refresh-Path {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
              [Environment]::GetEnvironmentVariable('Path', 'User')
}

function Step-Preflight {
  Step 'Preflight (windows)'
  # Le mode développeur permet de créer des symlinks sans être admin.
  $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
  $dev = (Get-ItemProperty $k -ErrorAction SilentlyContinue).AllowDevelopmentWithoutDevLicense
  if ($dev -ne 1) { throw 'Turn on Settings > System > For developers > Developer Mode, then rerun.' }
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw "winget missing: install 'App Installer' from the Microsoft Store, then rerun."
  }
  Log 'Developer Mode and winget OK'
}

function Step-Git {
  Step 'Git'
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
    Refresh-Path
  }
  Log (git --version)
}

function Step-Clone {
  Step 'Dotfiles'
  if (Test-Path "$Dir\.git") {
    git -C $Dir pull --rebase --autostash
  } else {
    # LF partout : les hooks Claude (.sh) tournent sous Git Bash et cassent en CRLF.
    git clone -c core.autocrlf=false -c core.symlinks=true $Repo $Dir
  }
  if ($LASTEXITCODE) { throw 'git failed' }
  Log "Dotfiles → $Dir"
}

if (-not $Steps) { $Steps = $AllSteps }
foreach ($s in $Steps) {
  if ($s -notin $AllSteps) { throw "Unknown step '$s'. Steps: $($AllSteps -join ' ')" }
}
foreach ($s in $Steps) {
  if (-not (Test-Path "function:Step-$s")) { . "$Dir\install\os\windows.ps1" }
  & "Step-$s"
}
