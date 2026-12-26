# Aliases and colours (managed by linux-install).

# GNU ls and grep colours; dircolors also feeds the completion colours.
if (( $+commands[dircolors] )); then
    eval "$(dircolors -b)"
    alias ls='ls --color=auto'
    alias grep='grep --color=auto'
fi

alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias ..='cd ..'
alias ...='cd ../..'

# Git
alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias gl='git pull'
alias gd='git diff'
alias gb='git branch'
alias gco='git checkout'

# Python: `python` points to python3 (pip is provided by uv: uv pip, uv tool).
alias python='python3'
