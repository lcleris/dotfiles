# install\os\windows.ps1 — les étapes Windows qui suivent le clone.
# Chargé par bootstrap.ps1, qui fournit $Dir, Log, Step et Refresh-Path.

function Step-Packages {
  Step 'Packages (winget)'
  # winget renvoie un code non nul si un paquet est déjà là : on ne le traite pas en erreur.
  winget import -i "$Dir\packages\winget.json" --no-upgrade --ignore-unavailable `
    --accept-package-agreements --accept-source-agreements
  Refresh-Path
  Log 'packages\winget.json installed'
}

# Les lignes windows de links.tsv : { Src; Target; Skip = enfants qui ont leur propre ligne }.
function Get-Links {
  $docs = [Environment]::GetFolderPath('MyDocuments') # suit la redirection OneDrive
  $rows = @(Get-Content "$Dir\links.tsv" | Where-Object { $_ -match '^windows\s' } |
    ForEach-Object { , ($_.Trim() -split '\s+') })
  foreach ($r in $rows) {
    if ($r[2] -eq '-') { continue }
    $t = $r[2].Replace('%DOCUMENTS%', $docs)
    if ($t.StartsWith('~')) { $t = $HOME + $t.Substring(1) }
    $skip = @($rows | Where-Object { $_[2] -eq '-' -and $_[1].StartsWith("$($r[1])/") } |
      ForEach-Object { $_[1].Substring($r[1].Length + 1) })
    [pscustomobject]@{ Src = $r[1]; Target = [Environment]::ExpandEnvironmentVariables($t); Skip = $skip }
  }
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
  Step 'Symlinks (links.tsv)'
  foreach ($l in Get-Links) {
    # Comme stow : la cible est un vrai dossier, chaque enfant du dossier repo y est lié.
    $t = Get-Item -LiteralPath $l.Target -Force -ErrorAction SilentlyContinue
    if ($t -and $t.LinkType) { $t.Delete() } # ancien lien du dossier entier
    New-Item -ItemType Directory -Force $l.Target | Out-Null
    Get-ChildItem -LiteralPath "$Dir\$($l.Src)" -Force |
      Where-Object { $_.Name -notin $l.Skip } |
      ForEach-Object { Link-Item $_.FullName (Join-Path $l.Target $_.Name) }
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
  # node, go and java come from winget.json. bun uses its own installer (bun upgrade keeps it current).
  Step 'Language tools (bun)'
  if (Get-Command bun -ErrorAction SilentlyContinue) { Log 'bun already installed'; return }
  powershell -c "irm bun.sh/install.ps1 | iex"
  Log 'bun installed'
}
