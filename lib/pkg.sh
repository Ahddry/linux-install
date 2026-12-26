#!/usr/bin/env bash
# Installer backends. Each backend provides two functions:
#   pkg_<method>_installed TARGET   -> 0 when already present (read-only)
#   pkg_<method>_install   TARGET   -> performs the installation
# To support another platform later, add a backend here (for example dnf)
# and map it in detect_family; modules and manifests stay unchanged.

# Avoid Homebrew telemetry calls, even for read-only queries.
export HOMEBREW_NO_ANALYTICS=1

# Run a command, honouring --dry-run. Output goes to a log file and is shown
# only on failure, so errors are never hidden.
# Usage: run_logged description command [args...]
run_logged() {
    local description="$1"
    shift
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        log_info "[dry-run] $*"
        return 0
    fi
    local logfile
    logfile=$(mktemp "${TMPDIR:-/tmp}/linux-install.XXXXXX")
    log_debug "exec: $*"
    if "$@" >"$logfile" 2>&1; then
        rm -f "$logfile"
        return 0
    fi
    log_error "Échec : ${description}"
    tail -n 20 "$logfile" >&2
    log_error "Journal complet : ${logfile}"
    return 1
}

# Locate the Homebrew executable (Linuxbrew default locations).
# Prints the path, or nothing when absent.
brew_bin() {
    local candidate
    for candidate in /home/linuxbrew/.linuxbrew/bin/brew "$HOME/.linuxbrew/bin/brew"; do
        if [[ -x "$candidate" ]]; then
            printf '%s' "$candidate"
            return 0
        fi
    done
    command -v brew || true
}

# --- apt ----------------------------------------------------------------

# Check whether a Debian package is installed.
pkg_apt_installed() { dpkg -s "$1" >/dev/null 2>&1; }

# Install Debian packages (target may hold several space-separated names).
pkg_apt_install() {
    # shellcheck disable=SC2086  # word splitting of the target is intended
    run_logged "apt install $1" sudo apt-get install -y $1
}

# --- brew ---------------------------------------------------------------

# Check whether a Homebrew formula is installed.
pkg_brew_installed() {
    local brew
    brew=$(brew_bin)
    # Strip the tap prefix ("owner/tap/name" -> "name") for the lookup.
    [[ -n "$brew" ]] && "$brew" list --formula "${1##*/}" >/dev/null 2>&1
}

# Install a Homebrew formula. Target may be "tap/name" (auto-tapped by brew).
pkg_brew_install() {
    local brew
    brew=$(brew_bin)
    if [[ -z "$brew" ]]; then
        [[ "${DRY_RUN:-0}" == "1" ]] || die "Homebrew introuvable (lancer le bootstrap d'abord)"
        brew="brew"
    fi
    run_logged "brew install $1" "$brew" install "$1"
}

# --- uv (Python tools, replaces pip/pipx) -------------------------------

# Check whether a uv tool is installed.
pkg_uv_installed() {
    command -v uv >/dev/null 2>&1 && uv tool list 2>/dev/null | grep -q "^$1 "
}

# Install a Python CLI as an isolated uv tool.
pkg_uv_install() {
    if ! command -v uv >/dev/null 2>&1 && [[ "${DRY_RUN:-0}" != "1" ]]; then
        die "uv est requis pour installer '$1' (ajouter uv à la sélection)"
    fi
    run_logged "uv tool install $1" uv tool install "$1"
}

# --- bun (JavaScript tools, replaces npm -g) ----------------------------

# Check whether a global bun package is installed.
pkg_bun_installed() {
    command -v bun >/dev/null 2>&1 && bun pm ls -g 2>/dev/null | grep -q " $1@"
}

# Install a JavaScript CLI globally with bun.
pkg_bun_install() {
    if ! command -v bun >/dev/null 2>&1 && [[ "${DRY_RUN:-0}" != "1" ]]; then
        die "bun est requis pour installer '$1' (ajouter bun à la sélection)"
    fi
    run_logged "bun add -g $1" bun add -g "$1"
}

# --- dispatcher ---------------------------------------------------------

# Install one manifest entry, skipping it when already present.
# Usage: pkg_install METHOD TARGET
# Returns 0 on success or skip, 1 on failure, 2 on unknown method.
pkg_install() {
    local method="$1" target="$2"
    if ! declare -F "pkg_${method}_install" >/dev/null; then
        log_error "Méthode d'installation inconnue : ${method}"
        return 2
    fi
    if "pkg_${method}_installed" "$target"; then
        log_debug "${target} déjà installé (${method})"
        return 0
    fi
    "pkg_${method}_install" "$target"
}
