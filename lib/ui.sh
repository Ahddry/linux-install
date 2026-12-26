#!/usr/bin/env bash
# Interactive selection menu built on fzf (multi-select, live filter, preview
# pane). Sourced by install.sh.

# Ask the user which entries to install and print the chosen ids, one per line.
# Categories are separated by non-selectable header lines; the preview pane
# shows the description and the details of the entry under the cursor.
# Usage: ui_select_ids
ui_select_ids() {
    command -v fzf >/dev/null 2>&1 \
        || die "fzf est requis pour le menu (./install.sh --bootstrap l'installe, ou utiliser --only / --profile)"
    # stdout is a pipe here (the caller captures the ids): test stdin and
    # stderr, fzf draws its interface on the terminal.
    [[ -t 0 && -t 2 ]] || die "Pas de terminal interactif (utiliser --only ou --profile)"

    # 24-bit colours: dim text #a8a8a8, category titles #ffca5d.
    local bold=$'\033[1m' dim=$'\033[38;2;168;168;168m' accent=$'\033[38;2;255;202;93m' reset=$'\033[0m'
    local menu meta selection line i last_category=""
    local green=$'\033[38;2;47;181;128m' mark installed
    log_info "Analyse des outils déjà installés..."
    pkg_snapshot_build
    menu=$(mktemp "${TMPDIR:-/tmp}/menu.XXXXXX")
    meta=$(mktemp "${TMPDIR:-/tmp}/meta.XXXXXX")

    # menu: "id<TAB>displayed line" ; meta: "id<TAB>category<TAB>method<TAB>target<TAB>description<TAB>installed(0/1)"
    for i in "${!M_ID[@]}"; do
        if [[ "${M_CATEGORY[$i]}" != "$last_category" ]]; then
            last_category="${M_CATEGORY[$i]}"
            printf '__sep__\t%s── %s ──%s\n' "$accent$bold" "${M_TITLE[$i]}" "$reset" >>"$menu"
        fi
        if [[ "${M_METHOD[$i]}" == "bootstrap" ]]; then
            printf '%s\t  %s· %-24s %s%s\n' "${M_ID[$i]}" "$dim" "${M_ID[$i]}" "${M_DESC[$i]}" "$reset" >>"$menu"
        else
            if pkg_snapshot_installed "${M_METHOD[$i]}" "${M_TARGET[$i]}"; then
                mark="${green}●${reset}"
            else
                mark=" "
            fi
            printf '%s\t %s %s%-26s%s %s%s%s\n' "${M_ID[$i]}" "$mark" "$bold" "${M_ID[$i]}" "$reset" "$dim" "${M_DESC[$i]}" "$reset" >>"$menu"
        fi
        installed=0
        [[ "${M_METHOD[$i]}" != "bootstrap" ]] && pkg_snapshot_installed "${M_METHOD[$i]}" "${M_TARGET[$i]}" && installed=1
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' "${M_ID[$i]}" "${M_CATEGORY[$i]}" "${M_METHOD[$i]}" "${M_TARGET[$i]}" "${M_DESC[$i]}" "$installed" >>"$meta"
    done

    selection=$(fzf --multi --ansi --no-sort --delimiter=$'\t' --with-nth=2 \
        --layout=reverse --height=100% --border=rounded \
        --prompt='Filtre > ' --marker='✔' --pointer='▶' --color='pointer:#2fb580,marker:#2fb580,header:#2fb580' \
        --header=$'Tab : cocher / décocher   Ctrl-A : tout cocher   Ctrl-D : tout décocher\nEntrée : valider   Échap : annuler   ● : déjà installé   (taper pour filtrer)' \
        --bind='ctrl-a:select-all,ctrl-d:deselect-all' \
        --preview="bash '${ROOT_DIR}/lib/preview.sh' {1} '${meta}' '${ROOT_DIR}/modules/details.txt'" \
        --preview-window='right,50%,wrap,border-left' <"$menu") || true
    rm -f "$menu" "$meta"

    while IFS= read -r line; do
        [[ -n "$line" && "${line%%$'\t'*}" != "__sep__" ]] && printf '%s\n' "${line%%$'\t'*}"
    done <<<"$selection"
    return 0
}

# Ask a yes/no question. Auto-accepts with --yes or --dry-run, refuses when
# no terminal is attached.
# Usage: ui_confirm "Question ?"
ui_confirm() {
    if [[ "${ASSUME_YES:-0}" == "1" || "${DRY_RUN:-0}" == "1" ]]; then
        return 0
    fi
    [[ -t 0 ]] || return 1
    local answer
    read -r -p "$1 [o/N] " answer
    [[ "$answer" =~ ^[oOyY]$ ]]
}
