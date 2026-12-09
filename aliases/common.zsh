# Navigation & Shell
alias ..='cd ..'
alias ...='cd ../..'
alias reload='source ~/.zshrc'
alias comp-rebuild='rm -f ~/.zcompdump* && exec zsh'

# Editor
alias v='nvim'
alias vi='nvim'
alias vim='nvim'

# Git
alias gs='git status -sb'
alias gd='git diff'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline --graph --decorate -n 15'

# Docker
alias dps="docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'"
alias dcu='docker compose up -d'
alias dcd='docker compose down'

# Kubernetes
alias k='kubectl'
alias kgp='kubectl get pods'
alias kgs='kubectl get svc'
alias kga='kubectl get all'
alias kctx='k ctx'
alias kns='k ns'

# TUIOS
alias t='tuios attach || tuios new main'
alias ta='tuios attach'
alias trl='tuios config apply'

# SSH signing key management (push key stays out of agent; 12h max agent lifetime)
alias sign-unlock='ssh-add -t 12h "$HOME/.ssh/${DOTRUN_SSH_SIGN_KEY:-id_ed25519_sign}"'
alias sign-lock='ssh-add -d "$HOME/.ssh/${DOTRUN_SSH_SIGN_KEY:-id_ed25519_sign}"'
alias keys='ssh-add -l'