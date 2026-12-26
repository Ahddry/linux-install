#!/usr/bin/env bash
# Interactive selection menu built on gum. Falls back to an error message
# when gum is missing or no terminal is attached.

# Build the menu lines "id : description", grouped by category order.
# Usage: ui_menu_lines
ui_menu_lines() {
    local i
    for i in "${!M_ID[@]}"; do
        printf '%s : [%s] %s\n' "${M_ID[$i]}" "${M_CATEGORY[$i]}" "${M_DESC[$i]}"
    done
}

# Ask the user which entries to install and print the chosen ids, one per line.
# Usage: ui_select_ids
ui_select_ids() {
    command -v gum >/dev/null 2>&1 || die "gum est requis pour le menu (utiliser --only ou --profile sinon)"
    [[ -t 0 && -t 1 ]] || die "Pas de terminal interactif (utiliser --only ou --profile)"

    local selection line
    selection=$(ui_menu_lines | gum choose --no-limit --height 25 \
        --header "Espace : cocher, Entrée : valider. Rien de coché = tout annuler.") || return 0
    while IFS= read -r line; do
        [[ -n "$line" ]] && printf '%s\n' "${line%% : *}"
    done <<<"$selection"
}
