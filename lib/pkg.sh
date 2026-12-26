#!/usr/bin/env bash
# Installer backends. Each backend provides two functions:
#   pkg_<method>_installed TARGET   -> 0 when already present (read-only)
#   pkg_<method>_install   TARGET   -> performs the installation
# To support another platform later, add a backend here (for example dnf)
# and map it in detect_family; modules and manifests stay unchanged.

# Avoid Homebrew telemetry calls, even for read-only queries.
export HOMEBREW_NO_ANALYTICS=1

SPINNER_PID=""

# Show a "work in progress" line so a long silent step does not look frozen.
# On a terminal it is an animated spinner; otherwise a single text line.
# Usage: spinner_start description
spinner_start() {
    if [[ ! -t 2 ]]; then
        log_info "${1} (patienter, peut être long)..."
        return 0
    fi
    local parent=$$
    (
        local frames=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏') i=0
        # Stop by itself if the installer dies without calling spinner_stop.
        while kill -0 "$parent" 2>/dev/null; do
            printf '\r%s %s (patienter, peut être long)' "${frames[i % ${#frames[@]}]}" "$1" >&2
            i=$((i + 1))
            sleep 0.1
        done
    ) &
    SPINNER_PID=$!
}

# Stop the spinner started by spinner_start and clear its line.
spinner_stop() {
    if [[ -n "$SPINNER_PID" ]]; then
        kill "$SPINNER_PID" 2>/dev/null || true
        wait "$SPINNER_PID" 2>/dev/null || true
        SPINNER_PID=""
        printf '\r\033[K' >&2
    fi
}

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
    local logfile status=0
    logfile=$(mktemp "${TMPDIR:-/tmp}/linux-install.XXXXXX")
    log_debug "exec: $*"
    # Ask for the sudo password first so the prompt is not mixed with the spinner.
    if [[ "$1" == "sudo" ]] && ! sudo -n true 2>/dev/null; then
        sudo -v || return 1
    fi
    spinner_start "$description"
    "$@" >"$logfile" 2>&1 || status=$?
    spinner_stop
    if [[ "$status" -eq 0 ]]; then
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

# Check whether every listed Debian package is installed.
pkg_apt_installed() {
    local package
    for package in $1; do
        dpkg -s "$package" >/dev/null 2>&1 || return 1
    done
}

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

# --- cask (Homebrew casks that ship Linux builds) ----------------------

# Check whether a Homebrew cask is installed.
pkg_cask_installed() {
    local brew
    brew=$(brew_bin)
    [[ -n "$brew" ]] && "$brew" list --cask "${1##*/}" >/dev/null 2>&1
}

# Install a Homebrew cask (only casks with a Linux variation work).
pkg_cask_install() {
    local brew
    brew=$(brew_bin)
    if [[ -z "$brew" ]]; then
        [[ "${DRY_RUN:-0}" == "1" ]] || die "Homebrew introuvable (lancer le bootstrap d'abord)"
        brew="brew"
    fi
    run_logged "brew install --cask $1" "$brew" install --cask "$1"
}

# --- uv (Python tools, replaces pip/pipx) -------------------------------

# Check whether a uv tool is installed.
pkg_uv_installed() {
    command -v uv >/dev/null 2>&1 && uv tool list 2>/dev/null | awk '{print $1}' | grep -qxF -- "$1"
}

# Install a Python CLI as an isolated uv tool.
pkg_uv_install() {
    if ! command -v uv >/dev/null 2>&1 && [[ "${DRY_RUN:-0}" != "1" ]]; then
        die "uv est requis pour installer '$1' (ajouter uv à la sélection)"
    fi
    # Pin a stable Python: uv may otherwise pick a very recent interpreter
    # (3.15 on Ubuntu 26.04) for which native dependencies have no wheel yet.
    run_logged "uv tool install $1" uv tool install --python "${UV_TOOL_PYTHON:-3.13}" "$1"
}

# --- bun (JavaScript tools, replaces npm -g) ----------------------------

# Check whether a global bun package is installed.
pkg_bun_installed() {
    command -v bun >/dev/null 2>&1 && bun pm ls -g 2>/dev/null | grep -qF -- "── $1@"
}

# Install a JavaScript CLI globally with bun.
pkg_bun_install() {
    if ! command -v bun >/dev/null 2>&1 && [[ "${DRY_RUN:-0}" != "1" ]]; then
        die "bun est requis pour installer '$1' (ajouter bun à la sélection)"
    fi
    run_logged "bun add -g $1" bun add -g "$1"
}

# --- bootstrap (base tools installed by --bootstrap, display only) ------

# Base tools are always considered present: --bootstrap installs them.
pkg_bootstrap_installed() { return 0; }

# Never called through the menu (install_selection skips these entries).
pkg_bootstrap_install() { return 0; }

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

# --- installed-state snapshot (fast menu display) ------------------------
# One query per package manager instead of one per entry, so the menu can mark
# every installed tool in a second or two. Read-only; the install path keeps
# using the exact pkg_<method>_installed checks.

declare -gA SNAP_APT=() SNAP_BREW=() SNAP_CASK=() SNAP_UV=() SNAP_BUN=() SNAP_FLATPAK=()

# Fill an associative array (named by $1) with the lines read on stdin.
# Usage: _snap_fill ARRAY_NAME < <(command)   (no pipe: it would run in a subshell)
_snap_fill() {
    local -n target_set="$1"
    local name
    while IFS= read -r name; do
        # shellcheck disable=SC2034  # target_set is a nameref to the caller's array
        [[ -n "$name" ]] && target_set["$name"]=1
    done
}

# Query every package manager once and remember what is installed.
pkg_snapshot_build() {
    local brew
    SNAP_APT=() SNAP_BREW=() SNAP_CASK=() SNAP_UV=() SNAP_BUN=() SNAP_FLATPAK=()
    if command -v dpkg-query >/dev/null 2>&1; then
        # "name ii " lines: keep installed packages, drop the ":arch" suffix.
        _snap_fill SNAP_APT < <(dpkg-query -W -f='${Package} ${db:Status-Abbrev}\n' 2>/dev/null \
            | awk '$2 == "ii" {print $1}')
    fi
    brew=$(brew_bin)
    if [[ -n "$brew" ]]; then
        _snap_fill SNAP_BREW < <("$brew" list --formula -1 2>/dev/null)
        _snap_fill SNAP_CASK < <("$brew" list --cask -1 2>/dev/null)
    fi
    if command -v uv >/dev/null 2>&1; then
        _snap_fill SNAP_UV < <(uv tool list 2>/dev/null | awk '$1 != "-" {print $1}')
    fi
    if command -v bun >/dev/null 2>&1; then
        # Tree lines such as "├── @scope/name@1.2.3": keep "@scope/name".
        _snap_fill SNAP_BUN < <(bun pm ls -g 2>/dev/null | sed -n 's/^.*── \(.*\)@[^@]*$/\1/p')
    fi
    if command -v flatpak >/dev/null 2>&1; then
        _snap_fill SNAP_FLATPAK < <(flatpak list --app --columns=application 2>/dev/null)
    fi
}

# Tell from the snapshot whether an entry is installed (0 = yes).
# Usage: pkg_snapshot_installed METHOD TARGET
pkg_snapshot_installed() {
    local method="$1" target="$2" package
    case "$method" in
        apt)
            for package in $target; do
                [[ -n "${SNAP_APT[$package]:-}" ]] || return 1
            done
            ;;
        brew) [[ -n "${SNAP_BREW[${target##*/}]:-}" ]] ;;
        cask) [[ -n "${SNAP_CASK[${target##*/}]:-}" ]] ;;
        uv) [[ -n "${SNAP_UV[$target]:-}" ]] ;;
        bun) [[ -n "${SNAP_BUN[$target]:-}" ]] ;;
        flatpak) [[ -n "${SNAP_FLATPAK[$target]:-}" ]] ;;
        bin | recipe) "pkg_${method}_installed" "$target" ;;
        *) return 1 ;;
    esac
}

# --- flatpak (sandboxed desktop apps) -----------------------------------

# Check whether a Flatpak application is installed.
pkg_flatpak_installed() {
    command -v flatpak >/dev/null 2>&1 && flatpak info "$1" >/dev/null 2>&1
}

# Install a Flathub application for the current user (no sudo for the app).
pkg_flatpak_install() {
    if ! command -v flatpak >/dev/null 2>&1; then
        pkg_apt_install flatpak || return 1
    fi
    run_logged "flathub remote" flatpak --user remote-add --if-not-exists \
        flathub https://dl.flathub.org/repo/flathub.flatpakrepo || return 1
    run_logged "flatpak install $1" flatpak --user install -y flathub "$1"
}

# --- bin (scripts of this repository, symlinked into ~/.local/bin) -------

# Check whether a repository script is linked in ~/.local/bin.
pkg_bin_installed() { [[ -L "$HOME/.local/bin/$1" ]]; }

# Link bin/<name> of this repository into ~/.local/bin.
pkg_bin_install() {
    [[ -f "$ROOT_DIR/bin/$1" ]] || die "Script introuvable : bin/$1"
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        log_info "[dry-run] ln -s bin/$1 ~/.local/bin/$1"
        return 0
    fi
    mkdir -p "$HOME/.local/bin"
    ln -sfn "$ROOT_DIR/bin/$1" "$HOME/.local/bin/$1"
}

# --- recipe (custom multi-step installs, see lib/recipes.sh) ------------

# Check a recipe through its recipe_<name>_installed function.
pkg_recipe_installed() { "recipe_${1}_installed"; }

# Run a recipe through its recipe_<name>_install function.
pkg_recipe_install() { "recipe_${1}_install"; }
