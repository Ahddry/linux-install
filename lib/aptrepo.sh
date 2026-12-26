#!/usr/bin/env bash
# Third-party apt repositories with a dedicated signed-by keyring
# (no deprecated apt-key, no key shared across repositories).

# Print the Docker-style distribution family: ubuntu or debian.
apt_distro() {
    case " ${OS_ID} ${OS_LIKE} " in
        *" ubuntu "*) printf 'ubuntu' ;;
        *) printf 'debian' ;;
    esac
}

# Print the release codename (UBUNTU_CODENAME for Ubuntu derivatives).
apt_codename() {
    local name
    name=$(os_release_value UBUNTU_CODENAME)
    [[ -n "$name" ]] || name=$(os_release_value VERSION_CODENAME)
    printf '%s' "$name"
}

# Add an apt repository: download the key, log its fingerprint, store it in
# /etc/apt/keyrings, write the source list and refresh the index. Does
# nothing if the source list already exists.
# The line template may contain the {KEYRING} placeholder.
# Usage: apt_repo_add name key_url "deb [signed-by={KEYRING}] url suite comp"
apt_repo_add() {
    local name="$1" key_url="$2" line_template="$3"
    local list="/etc/apt/sources.list.d/${name}.list" tmp ext keyring fpr

    if [[ -e "$list" ]]; then
        log_debug "dépôt apt ${name} déjà configuré"
        return 0
    fi
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        log_info "[dry-run] ajouter le dépôt apt ${name} (clé : ${key_url})"
        return 0
    fi

    tmp=$(mktemp "${TMPDIR:-/tmp}/aptrepo.XXXXXX")
    if ! curl -fsSL --proto '=https' --tlsv1.2 "$key_url" -o "$tmp"; then
        rm -f "$tmp"
        log_error "Téléchargement de la clé impossible : ${key_url}"
        return 1
    fi

    # ASCII-armoured keys keep .asc, binary keys use .gpg (both valid for apt).
    ext="gpg"
    grep -q 'BEGIN PGP' "$tmp" && ext="asc"
    keyring="/etc/apt/keyrings/${name}.${ext}"

    if command -v gpg >/dev/null 2>&1; then
        fpr=$(gpg --show-keys --with-colons "$tmp" 2>/dev/null | awk -F: '$1 == "fpr" {print $10; exit}')
        log_info "Clé ${name} : empreinte ${fpr:-inconnue}"
    fi

    run_logged "keyring ${name}" sudo install -D -m 0644 "$tmp" "$keyring" || return 1
    printf '%s\n' "${line_template//\{KEYRING\}/$keyring}" >"$tmp"
    run_logged "source apt ${name}" sudo install -D -m 0644 "$tmp" "$list" || return 1
    rm -f "$tmp"
    run_logged "apt-get update" sudo apt-get update
}
