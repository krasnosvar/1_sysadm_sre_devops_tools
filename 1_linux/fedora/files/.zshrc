export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="agnoster"
HIST_STAMPS="dd.mm.yyyy"

# Oh My Zsh plugins
plugins=(
  ansible golang docker docker-compose git kubectl helm
  terraform aws k9s python zsh-syntax-highlighting zsh-autosuggestions
)

source "$ZSH/oh-my-zsh.sh"

# Safe operational aliases (no blind `git add . && git push` shortcut)
alias rm='echo "Use trash-put instead of rm (override with \\rm file)"; false'
alias vi=nvim
alias k=kubectl

prompt_dir() {
  prompt_segment blue "$CURRENT_FG" '%1~'
}

export GOPATH="$HOME/go"
if command -v go >/dev/null 2>&1; then
  export PATH="$PATH:$(go env GOPATH)/bin"
fi
export PATH="$HOME/.local/bin:$PATH"
export PATH="${KREW_ROOT:-$HOME/.krew}/bin:$PATH"
export PATH="$PATH:$HOME/.lmstudio/bin"
export PATH="$HOME/.opencode/bin:$PATH"

export SSH_ASKPASS=""
export GIT_SSH_COMMAND="ssh -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no"
