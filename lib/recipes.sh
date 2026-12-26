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

# --- OpenJDK (Homebrew, keg-only: needs PATH) --------------------------

recipe_openjdk_installed() { pkg_brew_installed openjdk; }

# Install the latest OpenJDK and expose it in PATH through a zsh fragment.
recipe_openjdk_install() {
    pkg_brew_install openjdk || return 1
    shellrc_write_fragment "30-java" <<'EOF'
# OpenJDK from Homebrew is keg-only: expose its binaries explicitly.
path=("${HOMEBREW_PREFIX}/opt/openjdk/bin" $path)
EOF
}

# --- n (Node.js version manager, user-level prefix) --------------------

recipe_n_installed() { pkg_brew_installed n; }

# Install n and point its prefix to ~/.local, so that `n <version>` needs no
# sudo and the selected Node takes precedence over the Homebrew one.
recipe_n_install() {
    pkg_brew_install n || return 1
    shellrc_write_fragment "30-node-n" <<'EOF'
# n installs Node versions under ~/.local (first in PATH, see 20-paths).
export N_PREFIX="$HOME/.local"
EOF
}
