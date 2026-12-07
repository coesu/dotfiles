# Interactive Zsh configuration.
# Shared environment variables and PATH are defined in zsh/.zshenv.

HISTFILE="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/history"
HISTSIZE=1000000
SAVEHIST=1000000

setopt append_history
setopt share_history
setopt hist_ignore_dups
setopt hist_expire_dups_first
setopt hist_find_no_dups
setopt hist_reduce_blanks
setopt inc_append_history

# Vi keybindings with a steady block cursor across modes (matching Fish, Neovim, Helix)
bindkey -v
function zle-keymap-select zle-line-init {
    printf '\e[2 q'
}
zle -N zle-keymap-select
zle -N zle-line-init

# Ensure a shared ssh-agent on $XDG_RUNTIME_DIR/ssh-agent.socket (Linux desktop only)
if [[ "${OS:-}" == "linux" ]] && [[ -z "${REMOTE_CONTAINERS:-}" ]] && [[ -z "${CODESPACES:-}" ]] && [[ -z "${DEVCONTAINER:-}" ]]; then
    if [[ -n "${XDG_RUNTIME_DIR:-}" ]]; then
        export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"
        if [[ ! -S "$SSH_AUTH_SOCK" ]]; then
            ssh-agent -t 1h -a "$SSH_AUTH_SOCK" >/dev/null 2>&1
        fi
    fi
fi

if [ -f "$HOME/.secrets/api-keys" ]; then
    source "$HOME/.secrets/api-keys"
fi

if [[ "${OS:-}" == "macos" ]] && [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
    path+=("/opt/homebrew/opt/findutils/libexec/gnubin")
fi

autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^e' edit-command-line
bindkey -s '^n' 'nvim +"FzfLua files"\n'
bindkey '^o' autosuggest-execute

if command -v tmux-sessionizer >/dev/null 2>&1; then
    bindkey -s '^f' 'tmux-sessionizer\n'
fi

if command -v bat >/dev/null 2>&1; then
    alias cat=bat
fi
if [[ "${OS:-}" == "linux" ]] && command -v pacman >/dev/null 2>&1; then
    alias pacman="sudo pacman"
fi
alias vim="nvim"
alias svim='sudo -E nvim'
alias mv='mv -iv'
alias cp='cp -iv'
alias rm='rm -iv'
alias za=zathura
alias :q=exit

if command -v dragon-drop >/dev/null 2>&1; then
    alias drag="dragon-drop -a -x"
fi

if command -v eza >/dev/null 2>&1; then
    alias ls="eza --icons=auto"
    alias ll="eza -l --icons=auto"
    alias la="eza -la --icons=auto"
else
    alias ls="ls --color=auto"
    alias ll="ls -l --color=auto"
    alias la="ls -la --color=auto"
fi

if command -v ask >/dev/null 2>&1; then
    alias '?'='noglob ask'
fi

copy() {
    if [[ "${OS:-}" == "macos" ]]; then
        command cat "$@" | pbcopy
    else
        command cat "$@" | wl-copy
    fi
}

screencopy() {
    emulate -L zsh
    setopt local_options null_glob

    local desktop="$HOME/Desktop"
    local newest=""
    local file
    local -a matches=("$desktop"/Screen*(N))

    if (( ${#matches} == 0 )); then
        echo "No Desktop screenshot matching 'Screen*' found." >&2
        return 1
    fi

    for file in "${matches[@]}"; do
        if [[ -z "$newest" || "$file" -nt "$newest" ]]; then
            newest="$file"
        fi
    done

    printf 'cp %q .\n' "$newest"
    command cp "$newest" .
}

# skim keybinds (only if file exists)
[[ -f "$HOME/.config/zsh/skim/keybinds.zsh" ]] && source "$HOME/.config/zsh/skim/keybinds.zsh"

# --- Manual Plugin Management ---
ZPLUGINS_DIR="${HOME}/.local/share/zsh-plugins"
mkdir -p "$ZPLUGINS_DIR"

# 1. zsh-autosuggestions
PLUGIN_PATH="${ZPLUGINS_DIR}/zsh-autosuggestions"
if [[ ! -d "$PLUGIN_PATH" ]] && command -v git >/dev/null 2>&1; then
    git clone --depth 1 https://github.com/zsh-users/zsh-autosuggestions.git "$PLUGIN_PATH"
fi
[[ -f "$PLUGIN_PATH/zsh-autosuggestions.zsh" ]] && source "$PLUGIN_PATH/zsh-autosuggestions.zsh"

# 2. zsh-syntax-highlighting
PLUGIN_PATH="${ZPLUGINS_DIR}/zsh-syntax-highlighting"
if [[ ! -d "$PLUGIN_PATH" ]] && command -v git >/dev/null 2>&1; then
    git clone --depth 1 https://github.com/zsh-users/zsh-syntax-highlighting.git "$PLUGIN_PATH"
fi
[[ -f "$PLUGIN_PATH/zsh-syntax-highlighting.zsh" ]] && source "$PLUGIN_PATH/zsh-syntax-highlighting.zsh"

# 3. zsh-completions
PLUGIN_PATH="${ZPLUGINS_DIR}/zsh-completions"
if [[ ! -d "$PLUGIN_PATH" ]] && command -v git >/dev/null 2>&1; then
    git clone --depth 1 https://github.com/zsh-users/zsh-completions.git "$PLUGIN_PATH"
fi
[[ -d "$PLUGIN_PATH/src" ]] && fpath=("$PLUGIN_PATH/src" $fpath)

if [[ "${OS:-}" == "macos" ]]; then
    fpath=(/opt/homebrew/share/zsh/site-functions $fpath)
fi

autoload -Uz compinit
ZSH_COMPDUMP="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/compdump"
mkdir -p "$(dirname "$ZSH_COMPDUMP")"
compinit -u -d "$ZSH_COMPDUMP"

# Password copy function (macOS only - uses osascript for concealed clipboard)
if [[ "${OS:-}" == "macos" ]]; then
    passc() {
        local PASSWORD
        PASSWORD=$(pass "$1" | head -n 1)
        if [ -n "$PASSWORD" ]; then
            osascript <<EOF
                set the clipboard to {«class priv»:"$PASSWORD", «class conc»:"$PASSWORD", string:"$PASSWORD"}
EOF
            echo "Password for '$1' copied as concealed data."
            (sleep 45 && pbcopy < /dev/null && echo "Clipboard cleared.") &!
        else
            echo "Error: Password not found."
        fi
    }
fi

if command -v yazi >/dev/null 2>&1; then
    yy() {
        local tmp cwd
        tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
        yazi "$@" --cwd-file="$tmp"
        if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
            builtin cd -- "$cwd"
        fi
        rm -f -- "$tmp"
    }
fi

if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi

if command -v direnv >/dev/null 2>&1; then
    eval "$(direnv hook zsh)"
fi

if command -v starship >/dev/null 2>&1; then
    eval "$(starship init zsh)"
fi

# Pi
export PATH="/home/lars/.pi/agent/bin:$PATH"
