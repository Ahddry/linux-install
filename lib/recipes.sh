#!/usr/bin/env bash
# Recipes: installs that need more than one step. A manifest entry with
# method "recipe" and target NAME requires two functions here:
#   recipe_NAME_installed   (read-only check, return 0 when present)
#   recipe_NAME_install

# --- Docker Engine (official apt repository) ---------------------------

recipe_docker_installed() { pkg_apt_installed docker-ce; }

# Install Docker Engine, buildx and the Compose plugin, and add the user to
# the docker group (a new login is needed for the group to apply).
recipe_docker_install() {
    local distro
    distro=$(apt_distro)
    apt_repo_add docker "https://download.docker.com/linux/${distro}/gpg" \
        "deb [arch=$(dpkg --print-architecture) signed-by={KEYRING}] https://download.docker.com/linux/${distro} $(apt_codename) stable" || return 1
    pkg_apt_install "docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin" || return 1
    run_logged "usermod docker" sudo usermod -aG docker "$USER"
    log_warn "Docker : se reconnecter pour appliquer le groupe docker"
}

# --- Visual Studio Code (Microsoft apt repository) ---------------------

recipe_vscode_installed() { pkg_apt_installed code; }

# Install VS Code from the Microsoft repository.
recipe_vscode_install() {
    apt_repo_add microsoft-vscode "https://packages.microsoft.com/keys/microsoft.asc" \
        "deb [arch=amd64,arm64,armhf signed-by={KEYRING}] https://packages.microsoft.com/repos/code stable main" || return 1
    pkg_apt_install code
}

# --- Firefox (Mozilla apt repository, not the Ubuntu snap stub) --------

recipe_firefox_installed() { pkg_apt_installed firefox && ! snap list firefox >/dev/null 2>&1; }

# Install Firefox from the Mozilla repository, pinned above the distro
# package so that the snap transition package is never chosen.
recipe_firefox_install() {
    apt_repo_add mozilla "https://packages.mozilla.org/apt/repo-signing-key.gpg" \
        "deb [signed-by={KEYRING}] https://packages.mozilla.org/apt mozilla main" || return 1
    if [[ "${DRY_RUN:-0}" != "1" && ! -e /etc/apt/preferences.d/mozilla ]]; then
        local tmp
        tmp=$(mktemp "${TMPDIR:-/tmp}/pin.XXXXXX")
        printf 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n' >"$tmp"
        run_logged "pin mozilla" sudo install -D -m 0644 "$tmp" /etc/apt/preferences.d/mozilla
        rm -f "$tmp"
    fi
    pkg_apt_install firefox
}

# --- Google Cloud CLI (Google apt repository) --------------------------

recipe_gcloud_installed() { pkg_apt_installed google-cloud-cli; }

# Install the Google Cloud CLI from the official repository.
recipe_gcloud_install() {
    apt_repo_add google-cloud-sdk "https://packages.cloud.google.com/apt/doc/apt-key.gpg" \
        "deb [signed-by={KEYRING}] https://packages.cloud.google.com/apt cloud-sdk main" || return 1
    pkg_apt_install google-cloud-cli
}

# --- OpenJDK 25 LTS (Homebrew, versioned formula = keg-only) -----------

readonly OPENJDK_FORMULA="openjdk@25"

recipe_openjdk_installed() { pkg_brew_installed "$OPENJDK_FORMULA"; }

# Install the OpenJDK LTS and expose it in PATH through a zsh fragment.
recipe_openjdk_install() {
    pkg_brew_install "$OPENJDK_FORMULA" || return 1
    shellrc_write_fragment "30-java" <<FRAGMENT
# Versioned Homebrew formulae are keg-only: expose the binaries explicitly.
path=("\${HOMEBREW_PREFIX}/opt/${OPENJDK_FORMULA}/bin" \$path)
FRAGMENT
}

# --- .NET 10 LTS (Homebrew, versioned formula = keg-only) ---------------

readonly DOTNET_FORMULA="dotnet@10"

recipe_dotnet_installed() { pkg_brew_installed "$DOTNET_FORMULA"; }

# Install the .NET SDK LTS and expose it (PATH and DOTNET_ROOT, as in the
# formula caveats).
recipe_dotnet_install() {
    pkg_brew_install "$DOTNET_FORMULA" || return 1
    shellrc_write_fragment "30-dotnet" <<FRAGMENT
export DOTNET_ROOT="\${HOMEBREW_PREFIX}/opt/${DOTNET_FORMULA}/libexec"
path=("\${HOMEBREW_PREFIX}/opt/${DOTNET_FORMULA}/bin" \$path)
FRAGMENT
}

# --- n (Node.js version manager, installed with bun) -------------------

recipe_n_installed() { pkg_bun_installed n; }

# Install n as a bun global with its prefix in ~/.n. The fragment puts
# ~/.n/bin before the Homebrew directories, so a Node selected with `n` is
# never shadowed by the Homebrew one (the other Homebrew tools stay reachable).
recipe_n_install() {
    pkg_bun_install n || return 1
    shellrc_write_fragment "30-node-n" <<'FRAGMENT'
export N_PREFIX="$HOME/.n"
path=("$N_PREFIX/bin" $path)
FRAGMENT
}

# --- Rust (official rustup installer, multiple toolchains) --------------

recipe_rust_installed() { [[ -x "$HOME/.cargo/bin/rustup" ]]; }

# Install rustup without touching shell files, then expose ~/.cargo/bin.
recipe_rust_install() {
    bootstrap_run_remote_script "https://sh.rustup.rs" -y --no-modify-path || return 1
    shellrc_write_fragment "30-rust" <<'FRAGMENT'
path=("$HOME/.cargo/bin" $path)
FRAGMENT
}

# --- Opengrep (official installer, cosign-verified) ---------------------

recipe_opengrep_installed() { [[ -x "$HOME/.opengrep/cli/latest/opengrep" ]]; }

# Install (or update) Opengrep in ~/.opengrep with a link in ~/.local/bin.
# cosign is installed first so that the signature check is always done.
recipe_opengrep_install() {
    pkg_install brew cosign || return 1
    bootstrap_run_remote_script \
        "https://raw.githubusercontent.com/opengrep/opengrep/main/install.sh" --verify-signatures
}

# --- Claude Code (official installer, self-updating) --------------------

recipe_claude_code_installed() { command -v claude >/dev/null 2>&1; }

# Install the latest Claude Code in ~/.local/bin (checksum verified by its
# own installer).
recipe_claude_code_install() {
    bootstrap_run_remote_script "https://claude.ai/install.sh" latest
}

# --- sandbox-runtime (seccomp filter for the Claude Code sandbox) -------

recipe_claude_sandbox_runtime_installed() {
    command -v npm >/dev/null 2>&1 \
        && npm ls -g --depth=0 @anthropic-ai/sandbox-runtime >/dev/null 2>&1
}

# Install sandbox-runtime with the active npm, as the claude-config README
# requires. It lives in the global modules of the active Node version.
recipe_claude_sandbox_runtime_install() {
    if ! command -v npm >/dev/null 2>&1 && [[ "${DRY_RUN:-0}" != "1" ]]; then
        log_error "npm introuvable : installer 'node' ou 'n' (puis n lts) avant sandbox-runtime"
        return 1
    fi
    run_logged "npm install -g sandbox-runtime" npm install -g @anthropic-ai/sandbox-runtime
}

# --- claude-config (personal configuration, cloned but never applied) ---

readonly CLAUDE_CONFIG_REPO="Ahddry/claude-config"

# Print the clone destination (override with CLAUDE_CONFIG_DIR).
claude_config_dir() { printf '%s' "${CLAUDE_CONFIG_DIR:-$HOME/code/projets/claude-config}"; }

recipe_claude_config_installed() { [[ -d "$(claude_config_dir)/.git" ]]; }

# Create the dedicated npm cache and clone the private configuration
# repository with gh. The configuration is NOT applied: run its own
# install.sh (preview), then install.sh --apply, yourself.
recipe_claude_config_install() {
    local dest
    dest=$(claude_config_dir)
    run_logged "npm cache dir" mkdir -p "$HOME/.cache/claude-code/npm" || return 1
    if [[ "${DRY_RUN:-0}" != "1" ]] && ! command -v gh >/dev/null 2>&1; then
        log_error "gh introuvable : l'installer (entrée utils) puis lancer 'gh auth login'"
        return 1
    fi
    if [[ "${DRY_RUN:-0}" != "1" ]] && ! gh auth status >/dev/null 2>&1; then
        log_error "gh n'est pas authentifié : lancer 'gh auth login' puis relancer"
        return 1
    fi
    run_logged "mkdir $(dirname "$dest")" mkdir -p "$(dirname "$dest")" || return 1
    run_logged "gh repo clone ${CLAUDE_CONFIG_REPO}" gh repo clone "$CLAUDE_CONFIG_REPO" "$dest" || return 1
    log_info "Config clonée dans ${dest} : lancer ./install.sh (aperçu) puis ./install.sh --apply"
}
