# ─── 10-secrets.fish — équivalent de secrets.nu ──────────────────────────────
#
# Aucune valeur en clair ici : tout vient de ~/.local/bin/secret
# (Keychain sur macOS, libsecret sur Linux).
#
# Ajouter un secret manuellement :
#   printf %s "la_valeur" | secret set MON_SECRET
#
# Voir un secret stocké :
#   secret get MON_SECRET
# ─────────────────────────────────────────────────────────────────────────────

# Dans conf.d → chargé aussi dans les shells non-interactifs, donc les vars
# sont disponibles pour tous les process enfants (serveurs backend, etc.),
# exactement comme env.nu aujourd'hui.

function __secret_get -a service -d "Lire un secret (Keychain / libsecret)"
    $HOME/.local/bin/secret get $service 2>/dev/null | string trim
end

# ─── Liste des secrets à exporter ────────────────────────────────────────────
#   SOPS_AGE_KEY       — sops (casadana .env.encrypted)
for __secret in SOPS_AGE_KEY
    set -l __value (__secret_get $__secret)
    if test -n "$__value"
        set -gx $__secret $__value
    end
end
set -e __secret __value
