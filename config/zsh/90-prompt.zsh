# Oh My Posh prompt (managed by linux-install). Keep it last.
# The theme uses Nerd Font icons: set a Nerd Font in the terminal.
_li_theme="${XDG_CONFIG_HOME:-$HOME/.config}/oh-my-posh/montheme.omp.json"
if (( $+commands[oh-my-posh] )) && [[ -r "$_li_theme" ]]; then
    eval "$(oh-my-posh init zsh --config "$_li_theme")"
fi
unset _li_theme
