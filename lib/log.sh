#!/usr/bin/env bash
# Logging helpers. Sourced by install.sh, never executed directly.

# Colours are enabled only when stdout is a terminal and NO_COLOR is unset.
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    readonly C_RED=$'\033[31m' C_GREEN=$'\033[32m' C_YELLOW=$'\033[33m'
    readonly C_BLUE=$'\033[96m' C_GREY=$'\033[38;2;168;168;168m' C_RESET=$'\033[0m'
else
    readonly C_RED="" C_GREEN="" C_YELLOW="" C_BLUE="" C_GREY="" C_RESET=""
fi

# Print an informational message.
# Usage: log_info "message"
log_info() { printf '%s[info]%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }

# Print a success message.
# Usage: log_ok "message"
log_ok() { printf '%s[ ok ]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }

# Print a warning on stderr.
# Usage: log_warn "message"
log_warn() { printf '%s[warn]%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }

# Print an error on stderr.
# Usage: log_error "message"
log_error() { printf '%s[fail]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }

# Print a debug message, only when VERBOSE=1.
# Usage: log_debug "message"
log_debug() {
    if [[ "${VERBOSE:-0}" == "1" ]]; then
        printf '%s[dbug]%s %s\n' "$C_GREY" "$C_RESET" "$*"
    fi
    return 0
}

# Print an error and abort the whole script.
# Usage: die "message"
die() {
    log_error "$*"
    exit 1
}
