#!/usr/bin/env bash
# Sets up these dotfiles on macOS, Arch or Ubuntu/Debian. Safe to re-run.
# Must work with the bash 3.2 that ships with macOS.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
LOCAL_BIN="$HOME/.local/bin"
export PATH="$LOCAL_BIN:$PATH"

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }
has() { command -v "$1" >/dev/null 2>&1; }
as_root() { if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi; }

# True if version $1 >= $2
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" = "$2" ]; }

latest_tag() {
  local url
  url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest")"
  echo "${url##*/}"
}

# ---------- Packages ----------

install_macos() {
  if ! has brew && [ ! -x /opt/homebrew/bin/brew ] && [ ! -x /usr/local/bin/brew ]; then
    log "Installing Homebrew"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
  local b
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$b" ]; then eval "$("$b" shellenv)"; break; fi
  done
  log "Installing packages with brew"
  brew install git curl zsh tmux stow fzf zoxide neovim ripgrep fd lazygit \
    diff-so-fancy tree-sitter-cli python
}

install_arch() {
  log "Installing packages with pacman"
  as_root pacman -Syu --needed --noconfirm git curl zsh tmux stow fzf zoxide \
    neovim ripgrep fd lazygit diff-so-fancy tree-sitter-cli less unzip \
    base-devel xclip wl-clipboard python python-pip
}

install_debian() {
  log "Installing packages with apt"
  as_root apt-get update
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y git curl \
    ca-certificates zsh tmux stow zoxide ripgrep fd-find less unzip perl \
    build-essential xclip wl-clipboard python3 python3-pip python3-venv

  mkdir -p "$LOCAL_BIN"
  has fd || ln -sf "$(command -v fdfind)" "$LOCAL_BIN/fd"

  local arch nvim_arch
  case "$(uname -m)" in
    x86_64) arch=x86_64; nvim_arch=x86_64 ;;
    aarch64 | arm64) arch=arm64; nvim_arch=arm64 ;;
    *) die "unsupported CPU: $(uname -m)" ;;
  esac

  # apt's fzf and neovim are too old for this config, so use upstream builds
  if ! has fzf || ! version_ge "$(fzf --version | awk '{print $1}')" 0.48.0; then
    log "Installing fzf"
    [ -d "$HOME/.fzf" ] || git clone --depth 1 https://github.com/junegunn/fzf.git "$HOME/.fzf"
    git -C "$HOME/.fzf" pull --ff-only
    "$HOME/.fzf/install" --bin
    ln -sf "$HOME/.fzf/bin/fzf" "$LOCAL_BIN/fzf"
  fi

  if ! has nvim || ! version_ge "$(nvim --version | sed -n '1s/^NVIM v//p')" 0.11.2; then
    log "Installing Neovim"
    rm -rf "$HOME/.local/opt/nvim-linux-$nvim_arch"
    mkdir -p "$HOME/.local/opt"
    curl -fsSL "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-$nvim_arch.tar.gz" |
      tar -xz -C "$HOME/.local/opt"
    ln -sf "$HOME/.local/opt/nvim-linux-$nvim_arch/bin/nvim" "$LOCAL_BIN/nvim"
  fi

  if ! has tree-sitter; then
    log "Installing tree-sitter CLI"
    local ts_arch=x64
    [ "$arch" = x86_64 ] || ts_arch=arm64
    curl -fsSL "https://github.com/tree-sitter/tree-sitter/releases/latest/download/tree-sitter-linux-$ts_arch.gz" |
      gunzip >"$LOCAL_BIN/tree-sitter"
    chmod +x "$LOCAL_BIN/tree-sitter"
  fi

  if ! has lazygit; then
    log "Installing lazygit"
    local tag
    tag="$(latest_tag jesseduffield/lazygit)"
    curl -fsSL "https://github.com/jesseduffield/lazygit/releases/download/$tag/lazygit_${tag#v}_linux_$arch.tar.gz" |
      tar -xz -C "$LOCAL_BIN" lazygit
  fi

  if ! has diff-so-fancy; then
    log "Installing diff-so-fancy"
    curl -fsSL -o "$LOCAL_BIN/diff-so-fancy" \
      https://github.com/so-fancy/diff-so-fancy/releases/latest/download/diff-so-fancy
    chmod +x "$LOCAL_BIN/diff-so-fancy"
  fi
}

install_packages() {
  if [ "$(uname)" = Darwin ]; then
    install_macos
  elif has pacman; then
    install_arch
  elif has apt-get; then
    install_debian
  else
    die "unsupported system (need macOS, Arch or Ubuntu/Debian)"
  fi
}

# ---------- Node, nvm, pnpm ----------

install_node() {
  export NVM_DIR="$HOME/.nvm"
  if [ ! -s "$NVM_DIR/nvm.sh" ]; then
    log "Installing nvm"
    # PROFILE=/dev/null: .zshrc already loads nvm, don't let the installer edit it
    curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/$(latest_tag nvm-sh/nvm)/install.sh" |
      PROFILE=/dev/null bash
  fi
  # nvm.sh is not safe under `set -eu`
  set +eu
  . "$NVM_DIR/nvm.sh" --no-use
  if ! nvm use default >/dev/null 2>&1; then
    log "Installing Node LTS"
    nvm install --lts && nvm alias default 'lts/*' && nvm use default
  fi
  local ok=$?
  set -eu
  [ "$ok" -eq 0 ] || die "Node installation failed"
  if ! has pnpm; then
    log "Installing pnpm"
    npm install -g pnpm
  fi
}

# ---------- Symlinks ----------

# Older setups linked all of ~/.config into this repo, so every app wrote here.
# Make ~/.config a real directory and move untracked app folders back into it.
unfold_config() {
  [ -L "$HOME/.config" ] && [ "$HOME/.config" -ef "$DOTFILES/.config" ] || return 0
  log "Turning ~/.config into a real directory (backup in $BACKUP)"
  mkdir -p "$BACKUP"
  cp -pR "$DOTFILES/.config" "$BACKUP/config-before-unfold"
  rm "$HOME/.config"
  mkdir "$HOME/.config"
  local entry name
  for entry in "$DOTFILES/.config"/* "$DOTFILES/.config"/.[!.]*; do
    [ -e "$entry" ] || continue
    name="${entry##*/}"
    if [ -z "$(git -C "$DOTFILES" ls-files -- ".config/$name")" ]; then
      mv "$entry" "$HOME/.config/$name"
    fi
  done
}

# Move aside any real file that stow would collide with
backup_conflicts() {
  local file target
  git -C "$DOTFILES" ls-files --cached --others --exclude-standard -- .zshrc .p10k.zsh .config |
    while IFS= read -r file; do
      [ -e "$DOTFILES/$file" ] || continue
      target="$HOME/$file"
      [ -e "$target" ] || [ -L "$target" ] || continue
      [ "$target" -ef "$DOTFILES/$file" ] && continue
      log "Backing up $target"
      mkdir -p "$BACKUP/$(dirname "$file")"
      mv "$target" "$BACKUP/$file"
    done
}

link_dotfiles() {
  unfold_config
  mkdir -p "$HOME/.config"
  backup_conflicts
  log "Linking dotfiles with stow"
  stow --restow --dir="$DOTFILES" --target="$HOME" .
}

# ---------- tmux ----------

install_tmux_plugins() {
  local plugins="$HOME/.config/tmux/plugins" session="dotfiles-install-$$"
  log "Installing tmux plugins"
  [ -d "$plugins/tpm" ] || git clone --depth 1 https://github.com/tmux-plugins/tpm "$plugins/tpm"
  # TPM needs a server that has loaded the config
  tmux new-session -d -s "$session"
  tmux source-file "$HOME/.config/tmux/tmux.conf"
  "$plugins/tpm/bin/install_plugins"
  tmux source-file "$HOME/.config/tmux/tmux.conf" # apply to running sessions
  tmux kill-session -t "$session"
}

# ---------- Default shell ----------

set_default_shell() {
  local current zsh_path
  if [ "$(uname)" = Darwin ]; then
    current="$(dscl . -read "/Users/$(id -un)" UserShell | awk '{print $2}')"
  else
    current="$(getent passwd "$(id -un)" | cut -d: -f7)"
  fi
  [ "${current##*/}" = zsh ] && return 0
  zsh_path="$(command -v zsh)"
  [ -x /bin/zsh ] && zsh_path=/bin/zsh
  log "Making zsh the default shell"
  chsh -s "$zsh_path" || echo "Could not change shell. Run: chsh -s $zsh_path"
}

install_packages
install_node
link_dotfiles
install_tmux_plugins
set_default_shell

log "Done. Open a new terminal (zsh plugins download on first start)."
