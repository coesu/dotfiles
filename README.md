# Minimal Hyprland Dotfiles

Personal dotfiles built around a consistent **Base16 Gruvbox Dark Hard** (`#1d2021` background, `#83a598` aqua accent, `JetBrainsMono Nerd Font`, sharp `0px` borders) Wayland desktop experience.

## Features

- **Window Manager:** [Hyprland](https://hyprland.org/) (plus aligned [Sway](https://swaywm.org/) & [Mango](https://github.com/DreamMaoMao/mango) configs)
- **Bar:** [Waybar](https://github.com/Alexays/Waybar)
- **Notifications:** [SwayNC](https://github.com/ErikReider/SwayNotificationCenter)
- **Launcher/Workflows:** [Rofi](https://github.com/davatorium/rofi) (`rofi-hub`, `keybinds-overview`, `cliphist-rofi`, `codex-rofi`)
- **Terminal:** [foot](https://codeberg.org/dnkl/foot) (plus aligned [Ghostty](https://ghostty.org/) & [kitty](https://sw.kovidgoyal.net/kitty/) configs)
- **Editors:** [Neovim](https://neovim.io/) & [Helix](https://helix-editor.com/)
- **Shells:** [Zsh](https://www.zsh.org/) & [Fish](https://fishshell.com/) with [Starship](https://starship.rs/)
- **Email:** [aerc](https://aerc-mail.org/) with Gruvbox Dark Hard styleset
- **PDF Viewer:** [Zathura](https://pwmt.org/projects/zathura/)
- **Multiplexer:** [tmux](https://github.com/tmux/tmux/wiki)
- **GTK / Icons / Cursor:** `adw-gtk3-dark` (Gruvbox Dark Hard CSS overrides), `Gruvbox-Plus-Dark`, `Adwaita`

## Installation

1. **Clone the repository:**

   ```sh
   git clone https://github.com/coesu/dotfiles.git ~/dotfiles
   cd ~/dotfiles
   ```

2. **Install packages and link configs:**

   ```sh
   ./setup.sh --all --packages
   ```

   Or run `./setup.sh` with no arguments for the interactive menu. Existing files are backed up to `~/.dotfiles-backup-<timestamp>`.

3. **Verify the setup:**

   ```sh
   doctor
   check
   ```

## Dependencies

Core packages are listed in [packages](packages):

- `hyprland`, `hypridle`, `hyprlock`, `hyprpicker`, `waybar`, `swaync`, `rofi`, `foot`
- `xfce-polkit`, `xdg-desktop-portal`, `xdg-desktop-portal-gtk`, `xdg-desktop-portal-hyprland`
- `adw-gtk-theme`, `gruvbox-plus-icon-theme`, `ttf-jetbrains-mono-nerd`, `nwg-look`
- `neovim`, `helix`, `zsh`, `fish`, `starship`, `tmux`, `aerc`, `w3m`, `zathura`, `bat`, `eza`, `btop`, `pipemixer`
- `wl-clipboard`, `cliphist`, `wtype`, `grim`, `slurp`, `swappy`, `playerctl`, `brightnessctl`, `pass`, `jq`, `nushell`, `rg`, `fd`
- `codex` (optional, for the Rofi "Ask Codex" workflow)

## Terminal email

Run `./setup.sh --aerc` to link the shared settings, keybinds, and stylesets, then start `aerc` (or press `SUPER + ALT + M`).
Install `aerc`, `neovim`, and `w3m` on a fresh machine. On first launch without an account, aerc opens its account wizard (`~/.config/aerc/accounts.conf`, mode `0600`). To add another account, type `:new-account`.

| Action | Keys |
| --- | --- |
| Navigate messages or folders | `j` / `k` for messages, `J` / `K` for folders |
| Jump to the inbox | `gi` from the message list |
| Read a message and return | `Enter`, then `q` |
| Search the folder | `/`, enter a search, then `n` / `N` for matches |
| Reply to sender or reply to all | `r` / `R` |
| Archive | `a` in the list or reader |
| Compose | `m`, then `Tab` through the headers to the Neovim body |
| Review a draft | `Esc` then `:wq` in Neovim |
| Attach, send, or postpone | `a`, `y`, or `p` on the review screen |
| Show active bindings | `?` in the list or reader |

## Console autologin

To log in as `lars` automatically on tty1 after unlocking the encrypted disk:

```sh
sudo install -D -o root -g root -m 0644 ~/dotfiles/systemd/getty@tty1.service.d/autologin.conf /etc/systemd/system/getty@tty1.service.d/autologin.conf
sudo systemctl daemon-reload
```

The Zsh login profile starts Hyprland on tty1. This takes effect on the next boot; restarting the getty would end the current session. To undo, remove `/etc/systemd/system/getty@tty1.service.d/autologin.conf` and run `sudo systemctl daemon-reload`.

## Local Paths

Common script paths can be overridden with environment variables:

- `DOTFILES_BOOKMARKS_FILE`
- `DOTFILES_OTP_LIST`
- `DOTFILES_PDF_GLOB`
- `DOTFILES_PDF_SEARCH_ROOT`
- `DOTFILES_SCREENSHOT_DIR`
- `DOTFILES_CODEX_MODEL` (defaults to `gpt-5.5`)
- `DOTFILES_CODEX_SEARCH`

## Repository Structure

- **Application configs:** Top-level directories named after each application (`hypr/`, `waybar/`, `swaync/`, `rofi/`, `foot/`, `gtk-3.0/`, `gtk-4.0/`, `aerc/`, `nvim/`, `helix/`, etc.)
- **`setup.sh`:** Idempotent installer that backs up existing files, creates symlinks, installs Zsh plugins, and applies GTK/cursor/font `gsettings`.
- **`scripts/`:** Utility scripts symlinked into `~/.local/bin`, including `doctor` and `check`.
