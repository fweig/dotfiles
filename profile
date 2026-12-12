# Variables
export EDITOR='vim'

# Alias for unix
alias rsync='rsync -a --progress'
alias vi='nvim'
alias tmux="tmux -u"
alias ls="ls --color=auto"
alias ll="ls -lAF"
alias la="ls -A"
alias l="ls -CF"

# Alias for useful shorthands
alias bake="make -sCbuild"
alias bt="gdb -batch -ex=r -ex=bt --args"

alias codex="codex --sandbox read-only --ask-for-approval never"
alias codex-rw='command codex --sandbox workspace-write --ask-for-approval never'
