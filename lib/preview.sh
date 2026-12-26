#!/usr/bin/env bash
# Preview pane of the selection menu (called by fzf for the entry under the
# cursor). Standalone: it only reads the two files given as arguments.
# Usage: preview.sh ID META_FILE DETAILS_FILE
#   META_FILE    tab-separated: id, category, method, target, description, installed (0/1)
#   DETAILS_FILE blocks introduced by a "[id]" line, free text below
set -euo pipefail

id="${1:-}" meta="${2:-}" details="${3:-}"
[[ -n "$id" && "$id" != "__sep__" ]] || exit 0

bold=$'\033[1m' dim=$'\033[38;2;168;168;168m' reset=$'\033[0m'

line=$(awk -F'\t' -v id="$id" '$1 == id {print; exit}' "$meta")
[[ -n "$line" ]] || exit 0
IFS=$'\t' read -r _ category method target description installed <<<"$line"

printf '%s%s%s  %s[%s]%s\n\n' "$bold" "$id" "$reset" "$dim" "$category" "$reset"
printf '%s\n\n' "$description"
if [[ "$method" == "bootstrap" ]]; then
    printf '%sInstallé par ./install.sh --bootstrap (non sélectionnable ici)%s\n\n' "$dim" "$reset"
else
    if [[ "${installed:-0}" == "1" ]]; then
        printf '\033[38;2;47;181;128m● Déjà installé%s\n' "$reset"
    else
        printf '%sNon installé%s\n' "$dim" "$reset"
    fi
    printf '%sInstallation : %s (%s)%s\n\n' "$dim" "$method" "$target" "$reset"
fi

text=$(awk -v id="$id" '
    /^\[.*\]$/ { current = substr($0, 2, length($0) - 2); next }
    current == id && NF { print }
' "$details" 2>/dev/null || true)
if [[ -n "$text" ]]; then
    printf '%s\n' "$text"
else
    printf '%s(pas de description détaillée)%s\n' "$dim" "$reset"
fi
