# Profil PowerShell — l'équivalent Windows de fish conf.d/ (00-env, 20-tools, 30-abbr).
# Lié via links.tsv (bootstrap.ps1) dans Documents\PowerShell (pwsh 7) et
# Documents\WindowsPowerShell (5.1). Sur macOS/Linux, stow le pose dans
# ~/.config/powershell, là où pwsh le cherche aussi.

$env:EDITOR = 'nvim'
$env:STARSHIP_CONFIG = "$HOME/.config/starship/starship.toml"
$env:GIT_OPTIONAL_LOCKS = '0'

# ─── outils (même ordre que 20-tools.fish ; starship en dernier) ─────────────
if (Get-Command mise -ErrorAction SilentlyContinue) { (& mise activate pwsh) | Out-String | Invoke-Expression }
if (Get-Command zoxide -ErrorAction SilentlyContinue) { Invoke-Expression (& { (zoxide init powershell --cmd cd | Out-String) }) }
if (Get-Command starship -ErrorAction SilentlyContinue) { Invoke-Expression (& starship init powershell) }

# ─── raccourcis (30-abbr.fish) ───────────────────────────────────────────────
# PowerShell n'a pas d'abbr : ce sont des fonctions qui passent leurs arguments.
# Les alias intégrés du même nom (gc = Get-Content, gp = Get-ItemProperty) sont retirés.
$shortcuts = [ordered]@{
  l = 'eza --all --icons'; ll = 'eza --long --icons --git'
  lt = 'eza --tree --level=2 --long --icons --git'; lts = 'eza --tree --level=2 --icons --git'
  c = 'clear'; v = 'nvim'; b = 'bat'; lg = 'lazygit'
  gc = 'git commit -m'; gca = 'git commit -a -m'
  gp = 'git push origin HEAD'; gpf = 'git push origin HEAD --force'; gpsf = 'git push origin HEAD --force-with-lease'
  gpu = 'git pull origin'; pu = 'git pull'; gst = 'git status'; gdiff = 'git diff'
  gs = 'git switch'; gb = 'git branch'; gba = 'git branch -a'
  gadd = 'git add'; ga = 'git add -p'; gcoall = 'git checkout -- .'; gr = 'git remote'; gre = 'git reset'
}
foreach ($name in $shortcuts.Keys) {
  Remove-Item "alias:$name" -Force -ErrorAction SilentlyContinue
  $exe, $fixed = $shortcuts[$name] -split ' '
  Set-Item "function:global:$name" ([scriptblock]::Create("& '$exe' $($fixed -join ' ') @args"))
}
Remove-Variable shortcuts, name, exe, fixed
