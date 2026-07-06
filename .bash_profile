if [ -f ~/.secrets ]; then
  source ~/.secrets
fi

export BASH_SILENCE_DEPRECATION_WARNING=1
export PATH=$PATH:/opt/homebrew/bin
export PATH=/Applications/GitX.app/Contents/Resources:$PATH
export PATH=~/scripts:$PATH
export PATH=/usr/local/bin:$PATH
export PATH=$PATH:/usr/local/share/npm/bin
export PATH="/opt/homebrew/sbin:$PATH"
export PATH="/opt/homebrew/bin:$PATH"
export PATH="/usr/local/sbin:$PATH"
export PATH="/usr/local/opt/openssl/bin:$PATH"
export PATH=./.bin:$PATH

export GOPATH=~/go
export PATH=$PATH:$GOPATH/bin

# Patch for Ruby openssl issues with default Cert Store
# export RUBYOPT="-r$HOME/.rubyopenssl_default_store.rb $RUBYOPT"

# Starship Prompt management
# https://starship.rs/
eval "$(starship init bash)"

# ASDF
export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"

if [ -f `brew --prefix`/etc/bash_completion ]; then
  . `brew --prefix`/etc/bash_completion
  . `brew --prefix`/etc/bash_completion.d/git-prompt.sh
else
  echo "WARN: Bash Completion not found.  Install via:"
  echo "   brew install bash-completion"
fi

export CLICOLOR=1
export LSCOLORS=ExFxCxDxBxegedabagacad
export EDITOR=vim

# Readline Config
bind 'set completion-ignore-case on'
bind 'set completion-prefix-display-length 2'
bind 'set show-all-if-ambiguous on'

# Less Paging Config
alias less="less -X"

# Git Aliases
alias gpo="git push -u origin HEAD"
alias gg='git grep -in'
alias ggc='git grep -in --function-context'
alias gpr='git pull --rebase --stat'
alias gbsu="git branch --set-upstream-to=origin/\$(__git_ps1 %s) \$(__git_ps1 %s)"
alias gitFresh="git checkout main; git pull --rebase; git checkout -; git rebase main"
alias set-remote-upstream="git branch --set-upstream-to=origin/\$(__git_ps1 %s) \$(__git_ps1 %s)"
alias master='git checkout master'
alias main='git checkout main'
alias rubyLint='git diff --name-only master..$(__git_ps1 %s) | grep \\.rb | xargs rubocop'

alias b='bundle exec'
alias bs='bin/spring'
alias h='heroku'
alias r='rails'
alias bi='bundle install'
alias bo='EDITOR=subl bundle open'

alias k='kubectl'
alias please='sudo'

# Prod/Staging Kubernetes Config
alias kubeConfigStage='aws-vault exec stage -- aws eks update-kubeconfig --name babylist-stage-blue --region us-west-1 --alias bl-stage-blue'
alias kubeConfigProd='aws-vault exec prod -- aws eks update-kubeconfig --name babylist-prod-blue --region us-west-1 --alias bl-prod-blue'
alias k9s-prod='aws-vault exec prod -- k9s'
alias k9s-stage='aws-vault exec stage -- k9s'

# Project Aliases
alias dotfiles='cd ~/src/dotfiles'
alias web='cd ~/src/web'
alias sce='cd ~/src/shopify-checkout-extensions'
alias ill='cd ~/src/infrastructure-live'
alias ilr='cd ~/src/infrastructure-live-root'

# IRB Shell config
IRBRC=./config/.irbrc

### Added by the Heroku Toolbelt
export PATH="/usr/local/heroku/bin:$PATH"

# [[ -s "$HOME/.rvm/scripts/rvm" ]] && source "$HOME/.rvm/scripts/rvm" # Load RVM into a shell session *as a function*
eval "$(rbenv init - --no-rehash bash)"

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# Mise Setup
eval "$(mise activate bash)"

. "$HOME/.local/bin/env"

# Rostrum shell completion
eval "$(rostrum completion bash)"
