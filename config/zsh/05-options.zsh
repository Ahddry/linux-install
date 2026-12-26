# Shell options, history and key bindings (managed by linux-install).

# History: large, shared between sessions, without duplicates. A command typed
# with a leading space is not recorded (handy for one-off secrets).
HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000
setopt hist_ignore_all_dups hist_ignore_space hist_reduce_blanks share_history

# Allow comments on the interactive command line.
setopt interactive_comments

# Emacs key bindings, even when EDITOR is set to vi.
bindkey -e
