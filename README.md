# dotfiles
The dotfiles I usually use for my system. Works on macOS, Arch and Ubuntu.

# Installation

```sh
git clone https://github.com/Draco1js/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

The script installs the tools (zsh, tmux, Neovim, fzf, zoxide, lazygit, Python,
nvm, Node, pnpm and friends), links the configs with `stow`, installs the tmux
plugins and makes zsh the default shell. It is safe to re-run. Files it would
overwrite are moved to `~/.dotfiles-backup/`.

On macOS, install the Xcode command line tools first (`xcode-select --install`).

The tmux and prompt arrows need a terminal with a Nerd Font (Ghostty has one
built in) and a UTF-8 locale.

# Machine-specific settings (not tracked)

- `~/.zshrc.local`: extra PATH entries, aliases, secrets
- `~/.config/git/local`: name, email, signing key, credential helper

```ini
[user]
  name = Your Name
  email = you@example.com
```

To track another app's config, add it to `.gitignore` as an exception.
