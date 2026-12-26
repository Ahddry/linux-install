#!/usr/bin/env bash
# Environment detection: distribution, architecture, WSL, graphical session.
# Sourced by install.sh. Sets read-only globals: OS_ID, OS_LIKE, OS_VERSION,
# ARCH, IS_WSL (0/1) and HAS_GUI (0/1).

# Read one key from /etc/os-release without sourcing it.
# Usage: os_release_value KEY
os_release_value() {
    local key="$1" line
    [[ -r /etc/os-release ]] || return 0
    line=$(grep -m1 "^${key}=" /etc/os-release || true)
    line="${line#*=}"
    line="${line%\"}"
    printf '%s' "${line#\"}"
}

# Detect WSL from the kernel release string (works for WSL1 and WSL2).
# Returns 0 when running under WSL.
detect_wsl() {
    grep -qiE 'microsoft|wsl' /proc/sys/kernel/osrelease 2>/dev/null
}

# Detect a graphical session. WSL without WSLg is treated as headless.
# Returns 0 when a display server is reachable.
detect_gui() {
    [[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]]
}

# Fill the detection globals and make them read-only.
# Honours the FORCE_WSL / FORCE_GUI overrides (0 or 1) for testing.
detect_environment() {
    OS_ID=$(os_release_value ID)
    OS_LIKE=$(os_release_value ID_LIKE)
    OS_VERSION=$(os_release_value VERSION_ID)
    ARCH=$(uname -m)

    if [[ -n "${FORCE_WSL:-}" ]]; then
        IS_WSL="$FORCE_WSL"
    elif detect_wsl; then
        IS_WSL=1
    else
        IS_WSL=0
    fi

    if [[ -n "${FORCE_GUI:-}" ]]; then
        HAS_GUI="$FORCE_GUI"
    elif detect_gui; then
        HAS_GUI=1
    else
        HAS_GUI=0
    fi

    # shellcheck disable=SC2034  # globals are consumed by the other libraries
    readonly OS_ID OS_LIKE OS_VERSION ARCH IS_WSL HAS_GUI
}

# Return the package-manager family used by this distribution.
# Only "apt" is implemented; other families are listed so that a future
# backend (dnf, pacman, brew-only on macOS) has a single place to plug in.
# Prints: apt | unsupported
detect_family() {
    case " ${OS_ID} ${OS_LIKE} " in
        *" debian "* | *" ubuntu "*) printf 'apt' ;;
        *) printf 'unsupported' ;;
    esac
}
