#!/usr/bin/env bash
# Bootstrap (--bootstrap) and upgrade (--upgrade) actions. Everything is
# idempotent and installs the latest available versions.

# System packages: Homebrew prerequisites plus zsh and common tools.
readonly BOOTSTRAP_APT_PACKAGES="build-essential procps curl file git wget unzip ca-certificates gnupg zsh"

# Tools installed with Homebrew right after it is available (latest versions).
# bun is installed separately with its official installer (see bootstrap_bun).
readonly BOOTSTRAP_BREW_TOOLS=(gum uv oh-my-posh)

# Download an installer script, show its SHA-256, and run it only after
# confirmation. Nothing is piped straight into a shell.
# Usage: bootstrap_run_remote_script URL
bootstrap_run_remote_script() {
    local url="$1" file hash
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        log_info "[dry-run] télécharger, afficher le SHA-256 puis exécuter ${url}"
        return 0
    fi
    file=$(mktemp "${TMPDIR:-/tmp}/remote-install.XXXXXX")
    curl -fsSL --proto '=https' --tlsv1.2 "$url" -o "$file" || {
        rm -f "$file"
        die "Téléchargement impossible : ${url}"
    }
    hash=$(sha256sum "$file" | cut -d' ' -f1)
    log_info "Script : ${url}"
    log_info "SHA-256 : ${hash}"
    if ! ui_confirm "Exécuter ce script ?"; then
        rm -f "$file"
        die "Annulé."
    fi
    NONINTERACTIVE=1 bash "$file"
    rm -f "$file"
}

# Install the apt prerequisites after refreshing the package index.
bootstrap_apt() {
    log_info "Paquets système : ${BOOTSTRAP_APT_PACKAGES}"
    run_logged "apt-get update" sudo apt-get update
    pkg_apt_install "$BOOTSTRAP_APT_PACKAGES"
}

# Install Homebrew (latest installer from its official repository) if absent,
# then make it available in the current process.
bootstrap_homebrew() {
    local brew
    brew=$(brew_bin)
    if [[ -n "$brew" ]]; then
        log_ok "Homebrew déjà présent : ${brew}"
    else
        bootstrap_run_remote_script "https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"
        brew=$(brew_bin)
    fi
    if [[ "${DRY_RUN:-0}" != "1" ]]; then
        [[ -n "$brew" ]] || die "Homebrew introuvable après l'installation"
        eval "$("$brew" shellenv)"
        run_logged "brew update" "$brew" update
    fi
}

# Install gum, uv and oh-my-posh with Homebrew (latest versions).
bootstrap_tools() {
    local tool
    for tool in "${BOOTSTRAP_BREW_TOOLS[@]}"; do
        log_info "Outil de base : ${tool##*/}"
        pkg_install brew "$tool" || die "Échec de l'installation de ${tool##*/}"
    done
}

# Install bun with its official installer (user-level, ~/.bun, self-updating
# through `bun upgrade`) so that it never depends on, or gets shadowed by,
# a Homebrew copy. The installer may append lines to ~/.zshrc itself.
bootstrap_bun() {
    if [[ -x "$HOME/.bun/bin/bun" ]]; then
        log_ok "bun déjà présent : $HOME/.bun/bin/bun"
    else
        bootstrap_run_remote_script "https://bun.sh/install"
        log_warn "Le script bun peut avoir ajouté des lignes à ~/.zshrc (à vérifier, elles sont redondantes avec 20-paths)"
    fi
    export PATH="$HOME/.bun/bin:$PATH"
}

# Write the shell fragments (Homebrew env, PATH) and the managed .zshrc block.
bootstrap_shell_integration() {
    local brew
    brew=$(brew_bin)
    brew="${brew:-/home/linuxbrew/.linuxbrew/bin/brew}"

    shellrc_write_fragment "10-homebrew" <<EOF
eval "\$(${brew} shellenv)"
EOF
    shellrc_write_fragment "20-paths" <<'EOF'
# Deduplicate PATH, then add user-level tool directories (uv tools, bun globals).
typeset -U path PATH
path=("$HOME/.local/bin" "$HOME/.bun/bin" $path)
EOF
    shellrc_ensure_block
}

# Make zsh the login shell when it is not already.
bootstrap_default_shell() {
    local current zsh_path
    current=$(getent passwd "$USER" | cut -d: -f7)
    zsh_path=$(command -v zsh || true)
    if [[ -z "$zsh_path" && "${DRY_RUN:-0}" != "1" ]]; then
        die "zsh introuvable"
    fi
    if [[ "$current" == "$zsh_path" ]]; then
        log_ok "zsh est déjà le shell par défaut"
        return 0
    fi
    if ui_confirm "Définir zsh comme shell par défaut ?"; then
        run_logged "chsh" sudo chsh -s "${zsh_path:-/usr/bin/zsh}" "$USER"
    fi
}

# Run the whole bootstrap sequence.
bootstrap_all() {
    bootstrap_apt
    bootstrap_homebrew
    bootstrap_tools
    bootstrap_bun
    bootstrap_shell_integration
    bootstrap_default_shell
    log_ok "Bootstrap terminé. Relancer le terminal puis ./install.sh"
}

# Upgrade apt packages, Homebrew formulae, uv tools and bun globals to the
# latest available versions.
upgrade_all() {
    local brew
    run_logged "apt-get update" sudo apt-get update
    run_logged "apt-get upgrade" sudo apt-get upgrade -y
    brew=$(brew_bin)
    if [[ -n "$brew" ]]; then
        run_logged "brew update" "$brew" update
        run_logged "brew upgrade" "$brew" upgrade
    fi
    if command -v uv >/dev/null 2>&1; then
        run_logged "uv tool upgrade" uv tool upgrade --all
    fi
    if command -v bun >/dev/null 2>&1; then
        run_logged "bun upgrade" bun upgrade
        run_logged "bun update -g" bun update -g
    fi
    log_ok "Mise à jour terminée"
}
