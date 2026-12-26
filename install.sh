#!/usr/bin/env bash
# Single entry point of the Linux environment installer.
# Usage: ./install.sh [--bootstrap | --upgrade | --shell-config | --list] [--dry-run] [--yes]
#                     [--verbose] [--only id1,id2] [--profile name]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly ROOT_DIR

# shellcheck source=lib/log.sh
source "$ROOT_DIR/lib/log.sh"
# shellcheck source=lib/detect.sh
source "$ROOT_DIR/lib/detect.sh"
# shellcheck source=lib/manifest.sh
source "$ROOT_DIR/lib/manifest.sh"
# shellcheck source=lib/pkg.sh
source "$ROOT_DIR/lib/pkg.sh"
# shellcheck source=lib/ui.sh
source "$ROOT_DIR/lib/ui.sh"
# shellcheck source=lib/aptrepo.sh
source "$ROOT_DIR/lib/aptrepo.sh"
# shellcheck source=lib/recipes.sh
source "$ROOT_DIR/lib/recipes.sh"
# shellcheck source=lib/shellrc.sh
source "$ROOT_DIR/lib/shellrc.sh"
# shellcheck source=lib/bootstrap.sh
source "$ROOT_DIR/lib/bootstrap.sh"

DRY_RUN=0
ASSUME_YES=0
VERBOSE=0
ACTION="install"
ONLY=""
PROFILE=""

# Print the command-line help.
usage() {
    cat <<'EOF'
Usage: ./install.sh [options]

Sans option : menu interactif (fzf) pour choisir les outils à installer.

  --bootstrap       prépare la machine (apt, Homebrew, fzf, uv, bun, zsh)
  --upgrade         met à jour apt, Homebrew, uv et bun
  --shell-config    réinstalle la configuration zsh et le thème du prompt
  --list            affiche les outils disponibles pour cet environnement
  --only a,b        installe uniquement ces identifiants (sans menu)
  --profile nom     installe la liste profiles/<nom>.list (sans menu)
  --yes             ne demande aucune confirmation
  --dry-run         affiche les actions sans rien modifier
  --verbose         affiche les messages de debug
  -h, --help        affiche cette aide
EOF
}

# Parse command-line arguments into the global option variables.
# Usage: parse_args "$@"
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --list) ACTION="list" ;;
            --bootstrap) ACTION="bootstrap" ;;
            --upgrade) ACTION="upgrade" ;;
            --shell-config) ACTION="shell-config" ;;
            --dry-run) DRY_RUN=1 ;;
            --yes | -y) ASSUME_YES=1 ;;
            --verbose | -v) VERBOSE=1 ;;
            --only)
                [[ $# -ge 2 ]] || die "--only attend une liste d'identifiants"
                ONLY="$2"
                shift
                ;;
            --profile)
                [[ $# -ge 2 ]] || die "--profile attend un nom"
                PROFILE="$2"
                shift
                ;;
            -h | --help)
                usage
                exit 0
                ;;
            *) die "Option inconnue : $1 (voir --help)" ;;
        esac
        shift
    done
}

# Print the entries available in this environment, grouped by category.
list_entries() {
    local i
    for i in "${!M_ID[@]}"; do
        printf '%-14s %-10s %-6s %s\n' "${M_ID[$i]}" "${M_CATEGORY[$i]}" "${M_METHOD[$i]}" "${M_DESC[$i]}"
    done
}

# Read a profile file (one id per line, '#' comments allowed) and print the ids.
# Usage: read_profile name
read_profile() {
    local file="$ROOT_DIR/profiles/$1.list" line
    [[ -r "$file" ]] || die "Profil introuvable : $file"
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%%#*}"
        line="${line//[[:space:]]/}"
        [[ -n "$line" ]] && printf '%s\n' "$line"
    done <"$file"
}

# Resolve the list of ids to install from --only, --profile or the menu.
# Prints one id per line.
resolve_selection() {
    if [[ -n "$ONLY" ]]; then
        tr ',' '\n' <<<"$ONLY"
    elif [[ -n "$PROFILE" ]]; then
        read_profile "$PROFILE"
    else
        ui_select_ids
    fi
}

# Install the selected ids and print a summary.
# Usage: install_selection id...
install_selection() {
    local id idx
    local -a failed=() done_ids=() unknown=()

    for id in "$@"; do
        if ! idx=$(manifest_index "$id"); then
            unknown+=("$id")
            continue
        fi
        if [[ "${M_METHOD[$idx]}" == "bootstrap" ]]; then
            log_debug "${id} : installé par --bootstrap, ignoré"
            continue
        fi
        log_info "${id} : ${M_DESC[$idx]}"
        if pkg_install "${M_METHOD[$idx]}" "${M_TARGET[$idx]}"; then
            done_ids+=("$id")
        else
            failed+=("$id")
        fi
    done

    echo
    log_ok "Traités : ${#done_ids[@]}"
    if [[ ${#unknown[@]} -gt 0 ]]; then
        log_warn "Ignorés (inconnus ou non applicables ici) : ${unknown[*]}"
    fi
    if [[ ${#failed[@]} -gt 0 ]]; then
        log_error "Échecs : ${failed[*]}"
        return 1
    fi
}

# Program entry point.
main() {
    parse_args "$@"
    [[ "$EUID" -ne 0 ]] || die "Ne pas lancer en root : sudo est appelé quand nécessaire."

    detect_environment
    [[ "$(detect_family)" == "apt" ]] || die "Distribution non supportée : ${OS_ID} (Debian/Ubuntu uniquement)"
    log_info "Environnement : ${OS_ID} ${OS_VERSION} ${ARCH}, WSL=${IS_WSL}, GUI=${HAS_GUI}"

    case "$ACTION" in
        bootstrap)
            bootstrap_all
            return 0
            ;;
        upgrade)
            upgrade_all
            return 0
            ;;
        shell-config)
            shellrc_install_static
            shellrc_ensure_block
            log_ok "Configuration zsh installée : ouvrir un nouveau terminal"
            return 0
            ;;
    esac

    manifest_load_all "$ROOT_DIR/modules"
    if [[ "$ACTION" == "list" ]]; then
        list_entries
        return 0
    fi

    local -a selected=()
    mapfile -t selected < <(resolve_selection)
    if [[ ${#selected[@]} -eq 0 ]]; then
        log_info "Rien à installer."
        return 0
    fi

    printf 'À installer : %s\n' "${selected[*]}"
    ui_confirm "Continuer ?" || die "Annulé."

    install_selection "${selected[@]}"
}

main "$@"
