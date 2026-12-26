#!/usr/bin/env bash
# Managed zsh integration. ~/.zshrc is never overwritten: a single marked
# block is inserted (or replaced) at its end. The block sources every
# fragment of ~/.config/linux-install/zsh/*.zsh in alphabetical order, so
# each module owns one small file and personal lines outside the block stay.

readonly SHELLRC_BEGIN="# >>> linux-install >>>"
readonly SHELLRC_END="# <<< linux-install <<<"

# Print the directory that holds the zsh fragments.
shellrc_fragment_dir() {
    printf '%s' "${XDG_CONFIG_HOME:-$HOME/.config}/linux-install/zsh"
}

# Insert or refresh the managed block at the end of ~/.zshrc (idempotent).
# A one-time backup is kept as ~/.zshrc.pre-linux-install.
shellrc_ensure_block() {
    local zshrc="$HOME/.zshrc" tmp
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        log_info "[dry-run] bloc géré ajouté/mis à jour dans ${zshrc}"
        return 0
    fi
    touch "$zshrc"
    if [[ ! -e "$zshrc.pre-linux-install" ]]; then
        cp -p "$zshrc" "$zshrc.pre-linux-install"
    fi

    tmp=$(mktemp "${TMPDIR:-/tmp}/zshrc.XXXXXX")
    # Copy everything except a previous managed block.
    awk -v b="$SHELLRC_BEGIN" -v e="$SHELLRC_END" '
        $0 == b { skip = 1; next }
        $0 == e { skip = 0; next }
        !skip { print }
    ' "$zshrc" >"$tmp"
    {
        printf '%s\n' "$SHELLRC_BEGIN"
        cat <<'EOF'
# Managed by linux-install. Edit the fragments, not this block.
for _li_f in "${XDG_CONFIG_HOME:-$HOME/.config}"/linux-install/zsh/*.zsh(N); do
    source "$_li_f"
done
unset _li_f
EOF
        printf '%s\n' "$SHELLRC_END"
    } >>"$tmp"
    cat "$tmp" >"$zshrc"
    rm -f "$tmp"
}

# Write one fragment from stdin, e.g. `shellrc_write_fragment 10-homebrew`.
# The numeric prefix fixes the load order.
# Usage: shellrc_write_fragment name < content
shellrc_write_fragment() {
    local name="$1" dir
    dir=$(shellrc_fragment_dir)
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        log_info "[dry-run] fragment ${dir}/${name}.zsh"
        cat >/dev/null
        return 0
    fi
    mkdir -p "$dir"
    cat >"${dir}/${name}.zsh"
    log_debug "fragment écrit : ${dir}/${name}.zsh"
}

# Copy the static zsh fragments (config/zsh) and the Oh My Posh theme
# (config/oh-my-posh) of this repository to their user locations. Existing
# files with the same name are overwritten: edit the repository, not the copies.
shellrc_install_static() {
    local dir theme_dir file
    dir=$(shellrc_fragment_dir)
    theme_dir="${XDG_CONFIG_HOME:-$HOME/.config}/oh-my-posh"
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        log_info "[dry-run] copier config/zsh/*.zsh vers ${dir} et le thème vers ${theme_dir}"
        return 0
    fi
    mkdir -p "$dir" "$theme_dir"
    for file in "$ROOT_DIR"/config/zsh/*.zsh; do
        install -m 0644 "$file" "$dir/$(basename "$file")"
        log_debug "fragment copié : $(basename "$file")"
    done
    install -m 0644 "$ROOT_DIR/config/oh-my-posh/montheme.omp.json" "$theme_dir/montheme.omp.json"
}
