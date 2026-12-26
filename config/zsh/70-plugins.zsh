# Optional tools and plugins, each loaded only when installed
# (managed by linux-install).

# zoxide: smarter cd (`z dir`), initialised after compinit.
if (( $+commands[zoxide] )); then
    eval "$(zoxide init zsh)"
fi

# zsh-autosuggestions (Homebrew).
if [[ -n "${HOMEBREW_PREFIX:-}" && -r "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
    source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
fi
