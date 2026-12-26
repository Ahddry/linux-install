#!/usr/bin/env bash
# Static consistency check of all manifests for one environment (use the
# FORCE_WSL / FORCE_GUI variables to cover the four combinations).
# Verifies unique ids, known backends, existing recipes and bin scripts.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for lib in log detect manifest pkg aptrepo recipes shellrc; do
    # shellcheck source=/dev/null
    source "$ROOT_DIR/lib/${lib}.sh"
done

detect_environment
manifest_load_all "$ROOT_DIR/modules"

errors=0
declare -A seen=()
for i in "${!M_ID[@]}"; do
    id="${M_ID[$i]}" method="${M_METHOD[$i]}" target="${M_TARGET[$i]}"
    if [[ -n "${seen[$id]:-}" ]]; then
        log_error "id en double : ${id}"
        errors=$((errors + 1))
    fi
    seen[$id]=1
    for suffix in install installed; do
        if ! declare -F "pkg_${method}_${suffix}" >/dev/null; then
            log_error "${id} : méthode inconnue '${method}'"
            errors=$((errors + 1))
        fi
    done
    if [[ "$method" == "recipe" ]]; then
        for suffix in install installed; do
            declare -F "recipe_${target}_${suffix}" >/dev/null || {
                log_error "${id} : recipe_${target}_${suffix} manquante"
                errors=$((errors + 1))
            }
        done
    fi
    if [[ "$method" == "bin" && ! -f "$ROOT_DIR/bin/${target}" ]]; then
        log_error "${id} : bin/${target} introuvable"
        errors=$((errors + 1))
    fi
done

# Every id of every manifest (whatever the environment) needs a details block.
mapfile -t all_ids < <(awk -F'|' '/^#/ || NF < 5 {next} {print $1}' "$ROOT_DIR"/modules/*.manifest | sort -u)
mapfile -t detail_ids < <(sed -n 's/^\[\(.*\)\]$/\1/p' "$ROOT_DIR/modules/details.txt" | sort -u)
all_list=$(printf '%s\n' "${all_ids[@]}")
detail_list=$(printf '%s\n' "${detail_ids[@]}")
for id in "${all_ids[@]}"; do
    if ! grep -qxF -- "$id" <<<"$detail_list"; then
        log_error "${id} : description détaillée manquante dans modules/details.txt"
        errors=$((errors + 1))
    fi
done
for id in "${detail_ids[@]}"; do
    if ! grep -qxF -- "$id" <<<"$all_list"; then
        log_error "${id} : bloc de details.txt sans entrée de manifeste"
        errors=$((errors + 1))
    fi
done

log_info "WSL=${IS_WSL} GUI=${HAS_GUI} : ${#M_ID[@]} entrées, ${errors} erreur(s)"
[[ "$errors" -eq 0 ]]
