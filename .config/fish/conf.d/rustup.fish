# rustup : seulement si installé (absent sur une machine neuve).
test -f "$HOME/.cargo/env.fish"; and source "$HOME/.cargo/env.fish"
