#!/usr/bin/env bash
# Manifest loader. A manifest is a text file in modules/, one tool per line:
#
#   id|method|target|conditions|description
#
# - id          unique short name, used by --only and profiles
# - method      installer backend: apt, brew, uv, bun (see lib/pkg.sh)
# - target      package name passed to the backend
# - conditions  comma-separated: wsl, !wsl, gui, !gui (empty = always)
# - description short text shown in the selection menu
#
# A line "#! Title" sets the category title shown in the menu.
# Other lines starting with '#' and blank lines are ignored. The category is the
# manifest file name without extension.

# Parallel arrays filled by manifest_load_all (index = entry number).
M_ID=()
M_CATEGORY=()
M_TITLE=()
M_METHOD=()
M_TARGET=()
M_DESC=()

# Check one condition token against the detected environment.
# Usage: condition_holds TOKEN ; returns 0 when satisfied.
condition_holds() {
    case "$1" in
        wsl) [[ "$IS_WSL" == "1" ]] ;;
        '!wsl') [[ "$IS_WSL" == "0" ]] ;;
        gui) [[ "$HAS_GUI" == "1" ]] ;;
        '!gui') [[ "$HAS_GUI" == "0" ]] ;;
        '') return 0 ;;
        *) die "Condition inconnue dans un manifeste : '$1'" ;;
    esac
}

# Check a comma-separated condition list (all must hold).
# Usage: conditions_hold "wsl,gui"
conditions_hold() {
    local token
    local -a tokens
    IFS=',' read -r -a tokens <<<"$1"
    for token in "${tokens[@]}"; do
        condition_holds "$token" || return 1
    done
    return 0
}

# Parse one manifest file and append its applicable entries to the arrays.
# Usage: manifest_load_file path
manifest_load_file() {
    local file="$1" category title id method target conditions description lineno=0
    category=$(basename "$file" .manifest)
    category="${category#[0-9][0-9]-}"
    title="$category"

    while IFS='|' read -r id method target conditions description || [[ -n "$id" ]]; do
        lineno=$((lineno + 1))
        if [[ "$id" == "#! "* ]]; then
            title="${id#"#! "}"
            continue
        fi
        [[ -z "$id" || "$id" == \#* ]] && continue
        if [[ -z "$method" || -z "$target" || -z "$description" ]]; then
            die "${file}:${lineno}: ligne invalide (5 champs attendus)"
        fi
        conditions_hold "$conditions" || continue
        M_ID+=("$id")
        M_CATEGORY+=("$category")
        M_TITLE+=("$title")
        M_METHOD+=("$method")
        M_TARGET+=("$target")
        M_DESC+=("$description")
    done <"$file"
}

# Load every manifest of a directory, sorted by file name.
# Usage: manifest_load_all dir
manifest_load_all() {
    local file
    for file in "$1"/*.manifest; do
        [[ -e "$file" ]] || continue
        manifest_load_file "$file"
    done
}

# Return the array index of an entry id, or fail.
# Usage: idx=$(manifest_index ID)
manifest_index() {
    local i
    for i in "${!M_ID[@]}"; do
        if [[ "${M_ID[$i]}" == "$1" ]]; then
            printf '%s' "$i"
            return 0
        fi
    done
    return 1
}
