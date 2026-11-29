# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# <!========== Path Stuff ==========!>
# Homebrew (Apple Silicon or Intel)
for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [[ -x $brew_bin ]]; then
    eval "$($brew_bin shellenv)"
    break
  fi
done
unset brew_bin

if [[ $OSTYPE == darwin* ]]; then
  export PNPM_HOME="$HOME/Library/pnpm"
else
  export PNPM_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/pnpm"
fi

typeset -U path fpath # no duplicate entries
# ~/.local/bin goes first so newer tools from install.sh beat old distro packages
path=("$HOME/.local/bin" "$PNPM_HOME" "$PNPM_HOME/bin" $path)

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"

# <!========== Set directory for zinit and it's plugins ==========!>
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

# <!========== Download zinit if it's not there ==========!>
if [[ ! -d $ZINIT_HOME ]]; then
  mkdir -p "$(dirname "$ZINIT_HOME")"
  git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

# <!========== Source zinit ==========!>
source "${ZINIT_HOME}/zinit.zsh"

# <!========== Powerlevel10k and completions ==========!>
zinit ice depth=1; zinit light romkatv/powerlevel10k
zinit light zsh-users/zsh-completions

# Snippets
zinit snippet OMZP::command-not-found
zinit snippet OMZP::sudo

# <!========== Load Completions ==========!>
[[ -d $HOME/.docker/completions ]] && fpath=("$HOME/.docker/completions" $fpath)
autoload -Uz compinit && compinit

zinit cdreplay -q

# Fzf key bindings. Must come before fzf-tab so that fzf-tab owns Tab.
(( $+commands[fzf] )) && source <(fzf --zsh)

# Order matters: fzf-tab after compinit, syntax highlighting last
zinit light Aloxaf/fzf-tab
zinit light zsh-users/zsh-autosuggestions
zinit light zsh-users/zsh-syntax-highlighting

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# <!========== Keybinds ==========!>
bindkey '^p' history-search-backward
bindkey '^n' history-search-forward

# <!========== History Config ==========!>
HISTSIZE=5000
HISTFILE=~/.zsh_history
SAVEHIST=$HISTSIZE
HISTDUP=erase
setopt appendhistory
setopt sharehistory
setopt hist_ignore_space
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_ignore_dups
setopt hist_find_no_dups

# <!========== Case insensitive autocompletion and colors =========!>
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

# <!========== Aliases and Shell Integrations ==========!>
alias ls='ls --color'
(( $+commands[nvim] )) && alias vim='nvim' # I keep accidentally using vim instead of nvim

(( $+commands[zoxide] )) && eval "$(zoxide init --cmd cd zsh)"
(( $+commands[ngrok] )) && eval "$(ngrok completion)"

# Generated for envman. Do not edit.
[ -s "$HOME/.config/envman/load.sh" ] && source "$HOME/.config/envman/load.sh"

# <!========== Machine-specific settings (untracked) ==========!>
[[ ! -f ~/.zshrc.local ]] || source ~/.zshrc.local
