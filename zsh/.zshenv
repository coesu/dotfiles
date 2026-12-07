# Environment for all zsh shells (interactive and not). Sourced from ~/.zshenv.
# Interactive-only settings (aliases, keybindings, prompt) live in .zshrc.

# OS detection (exported so .zshrc can reuse it)
case "$(uname -s)" in
    Linux*)  export OS=linux;;
    Darwin*) export OS=macos;;
    *)       export OS=unknown;;
esac

# XDG Base Directory specification
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_DATA_DIRS="/usr/local/share:/usr/share"
export XDG_CONFIG_DIRS="/etc/xdg"

# XDG-compliant tool locations
export LESSHISTFILE="$XDG_STATE_HOME/less/history"
export WGETRC="$XDG_CONFIG_HOME/wget/wgetrc"
export PYTHON_HISTORY="$XDG_STATE_HOME/python/history"
export PYENV_ROOT="$XDG_DATA_HOME/pyenv"
export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/npmrc"
export NPM_CONFIG_CACHE="$XDG_CACHE_HOME/npm"
export CARGO_HOME="$XDG_DATA_HOME/cargo"
export RUSTUP_HOME="$XDG_DATA_HOME/rustup"
export GOPATH="$XDG_DATA_HOME/go"
export GOBIN="$HOME/.local/bin"
export JULIA_DEPOT_PATH="$XDG_DATA_HOME/julia:"
export JULIAUP_DEPOT_PATH="$XDG_DATA_HOME/juliaup"
export BUN_INSTALL="$XDG_DATA_HOME/bun"
export MPLCONFIGDIR="$XDG_CONFIG_HOME/matplotlib"
export DOCKER_CONFIG="$XDG_CONFIG_HOME/docker"

# Misc environment
export EDITOR=nvim
export MANPAGER="nvim +Man!"
export GTK_THEME=adw-gtk3-dark
export ZK_NOTEBOOK_DIR="$HOME/Syncthing/notes"
export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"

# Fuzzy finders (Base16 Gruvbox Dark Hard)
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
export SKIM_DEFAULT_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_DEFAULT_OPTS='--color=bg+:#3c3836,bg:#1d2021,fg:#d5c4a1,fg+:#fbf1c7,hl:#83a598,hl+:#fabd2f,pointer:#83a598,marker:#b8bb26,prompt:#83a598,info:#bdae93,border:#504945'
export SKIM_DEFAULT_OPTIONS='--color=bg+:#3c3836,bg:#1d2021,fg:#d5c4a1,fg+:#fbf1c7,matched:#83a598,matched_bg:#1d2021,current:#fbf1c7,current_bg:#3c3836,current_match:#fabd2f,current_match_bg:#3c3836,pointer:#83a598,marker:#b8bb26,prompt:#83a598,info:#bdae93,border:#504945'

# PATH (built once here). Scripts are symlinked into ~/.local/bin by setup.sh.
typeset -U path   # keep PATH entries unique
path=(
    "$HOME/.local/bin"
    "$CARGO_HOME/bin"
    "$GOBIN"
    "$GOPATH/bin"
    "$HOME/.juliaup/bin"
    "$HOME/.local/juliaup/bin"
    $path
)
[[ "$OS" == "linux" ]] && path+=("$HOME/.pixi/bin")
export PATH
