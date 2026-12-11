# =============================================================================
# bootstrap.ps1 — Loan CLERIS | Dotfiles Setup, Windows natif
# Usage: irm https://raw.githubusercontent.com/lcleris/dotfiles/main/scripts/bootstrap.ps1 | iex
# Some steps only (repo already cloned):
#   powershell -File $HOME\dotfiles\scripts\bootstrap.ps1 link tools
# Steps, in order: preflight git clone packages link tools
#
# Windows PowerShell 5.1 suffit. macOS, Linux et WSL : scripts/bootstrap.sh.
# Pas de fish, ghostty, CLIProxyAPI ni cpuq ici : le shell de travail est WSL.
# =============================================================================
param([string[]]$Steps)
$ErrorActionPreference = 'Stop'

$Repo = 'https://github.com/lcleris/dotfiles.git' # https : pas encore de clé SSH
$Dir = if ($env:DOTFILES_DIR) { $env:DOTFILES_DIR } else { "$HOME\dotfiles" }
$AllSteps = 'preflight', 'git', 'clone', 'packages', 'link', 'tools'

# Où chaque dossier du repo atterrit sous Windows. Comme stow sur macOS/Linux :
# la cible est un vrai dossier, chaque enfant du dossier repo y est lié.
# Ajouter une config Windows = une ligne ici.
$Docs = [Environment]::GetFolderPath('MyDocuments') # suit la redirection OneDrive
$Links = @(
  @('.config\nvim', "$env:LOCALAPPDATA\nvim"),
  @('.config\zed', "$env:APPDATA\Zed"),
  @('.config\starship', "$HOME\.config\starship"),
  @('.config\mise', "$HOME\.config\mise"),
  @('.config\powershell', "$Docs\PowerShell"),        # pwsh 7
  @('.config\powershell', "$Docs\WindowsPowerShell"), # Windows PowerShell 5.1
  @('.claude', "$HOME\.claude"),
  @('.codex', "$HOME\.codex"),
  @('.local\bin', "$HOME\.local\bin")
)
# Enfants jamais liés (comme les --ignore de step_link). cpuq est POSIX
# (fcntl, ps, sysctl) : absent ici, ses hooks Claude ne font rien.
$Skip = @{ '.claude' = @('skills'); '.local\bin' = @('cpuq') }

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

function Step-Packages {
  Step 'Packages (winget)'
  # winget renvoie un code non nul si un paquet est déjà là : on ne le traite pas en erreur.
  winget import -i "$Dir\scripts\winget.json" --no-upgrade --ignore-unavailable `
    --accept-package-agreements --accept-source-agreements
  Refresh-Path
  Log 'winget.json installed'
}

# Idempotent : un lien déjà bon reste ; un lien ailleurs est remplacé ; un vrai
# fichier ou dossier en travers est renommé <nom>.bak.<horodatage> (move_aside).
function Link-Item($Src, $Dest) {
  $item = Get-Item -LiteralPath $Dest -Force -ErrorAction SilentlyContinue
  if ($item) {
    if ($item.LinkType -eq 'SymbolicLink') {
      if ($item.Target -eq $Src) { return }
      $item.Delete()
    } else {
      Rename-Item -LiteralPath $Dest "$Dest.bak.$(Get-Date -Format yyyyMMddHHmmss)"
    }
  }
  New-Item -ItemType SymbolicLink -Path $Dest -Target $Src | Out-Null
}

function Step-Link {
  Step 'Symlinks'
  foreach ($row in $Links) {
    $src, $target = $row
    $t = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
    if ($t -and $t.LinkType) { $t.Delete() } # ancien lien du dossier entier
    New-Item -ItemType Directory -Force $target | Out-Null
    Get-ChildItem -LiteralPath "$Dir\$src" -Force |
      Where-Object { $_.Name -notin $Skip[$src] } |
      ForEach-Object { Link-Item $_.FullName (Join-Path $target $_.Name) }
  }
  # Comme step_link : autoMode reste hors du settings.json commité.
  git -C $Dir config filter.claude-settings.clean "jq 'del(.autoMode)'"
  git -C $Dir config filter.claude-settings.smudge cat
  git -C $Dir config filter.claude-settings.required true
  # Le profil PowerShell ne se charge pas sous la politique par défaut (Restricted).
  if ((Get-ExecutionPolicy -Scope CurrentUser) -in 'Undefined', 'Restricted') {
    Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force
  }
  Log 'Dotfiles linked'
}

function Step-Tools {
  Step 'Language tools (mise)'
  Push-Location $HOME
  try { mise install --yes; if ($LASTEXITCODE) { throw 'mise install failed' } }
  finally { Pop-Location }
  Log 'mise tools installed'
}

if (-not $Steps) { $Steps = $AllSteps }
foreach ($s in $Steps) {
  if (-not (Test-Path "function:Step-$s")) {
    throw "Unknown step '$s'. Steps: $($AllSteps -join ' ')"
  }
}
foreach ($s in $Steps) { & "Step-$s" }
