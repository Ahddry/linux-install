# zsh-autocomplete (optional plugin, managed by linux-install).
# It must be sourced BEFORE compinit and replaces the call to it, hence the
# flag read by 60-completion.zsh.
_li_autocomplete="${HOMEBREW_PREFIX:-}/share/zsh-autocomplete/zsh-autocomplete.plugin.zsh"
if [[ -n "${HOMEBREW_PREFIX:-}" && -r "$_li_autocomplete" ]]; then
    source "$_li_autocomplete"
    _li_autocomplete_loaded=1
fi
unset _li_autocomplete
