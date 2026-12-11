# ─── 00-env.fish — équivalent de env.nu ──────────────────────────────────────
# conf.d/*.fish est sourcé automatiquement, dans l'ordre lexical, AVANT
# config.fish, et dans TOUS les shells (login, non-login, interactif ou non).

# ─── base PATH ───────────────────────────────────────────────────────────────
# fish_add_path prepend + dédoublonne tout seul (idempotent), et ignore les
# dossiers absents : on liste les préfixes brew macOS et Linux sans tester l'OS.
# -g = global (pas -U : on veut que le repo soit la source de vérité, pas
# ~/.config/fish/fish_variables qui n'est pas versionné).
fish_add_path -gp /opt/homebrew/bin
fish_add_path -gp /opt/homebrew/sbin
fish_add_path -gp /home/linuxbrew/.linuxbrew/bin
fish_add_path -gp /home/linuxbrew/.linuxbrew/sbin
fish_add_path -gp /usr/local/bin
fish_add_path -gp $HOME/.local/bin

# ─── ENV vars ────────────────────────────────────────────────────────────────
set -gx EDITOR nvim
set -gx STARSHIP_CONFIG $HOME/.config/starship/starship.toml
set -gx GIT_OPTIONAL_LOCKS 0

# ─── Android SDK (si installé) ───────────────────────────────────────────────
for sdk in $HOME/Library/Android/sdk $HOME/Android/Sdk # macOS, Linux
    test -d $sdk; or continue
    set -gx ANDROID_HOME $sdk
    fish_add_path -ga $ANDROID_HOME/emulator
    fish_add_path -ga $ANDROID_HOME/platform-tools
    fish_add_path -ga $ANDROID_HOME/cmdline-tools/latest/bin
    break
end

# ─── CARAPACE_BRIDGES (completions multi-shell) ──────────────────────────────
# 'fish' retiré : carapace tourne nativement en fish, se brider soi-même
# ne sert à rien.
set -gx CARAPACE_BRIDGES 'zsh,bash,inshellisense'

# ─── GPG ─────────────────────────────────────────────────────────────────────
# `tty` échoue sans terminal attaché → on garde ça pour les shells interactifs.
if status is-interactive
    set -gx GPG_TTY (tty)
end
