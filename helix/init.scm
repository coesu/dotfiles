(require "cogs/autosnippets.scm")
(require "helix/keymaps.scm")

;; --- autosnippets -----------------------------------------------------------
;; Engine: cogs/autosnippets.scm. Snippet definitions ported from the LuaSnip
;; setup in ~/dotfiles/nvim/LuaSnip.
;;
;; $0 in a body = cursor position after expansion; <++> = jump marker.
;;   C-i / tab (insert)   jump to next <++> marker, or insert a tab when
;;                        the buffer has none          (:snippet-jump-or-tab)
;;   C-j (insert/normal)  jump to next <++> marker      (:snippet-jump)
;;   C-t (insert)         expand a manual snippet       (:snippet-expand)
;;   :autosnippets-toggle turn automatic expansion on/off
;;
;; Note: in terminals without the enhanced keyboard protocol, C-i and tab
;; are the same key - both are bound to the same command on purpose.
;;
;; markdown.scm must come before tex-and-markdown.scm: on trigger ties
;; (tbb/tii) the earlier registration wins.

(require "cogs/snippets/markdown.scm")
(require "cogs/snippets/tex-and-markdown.scm")
(require "cogs/snippets/latex.scm")
(require "cogs/snippets/python.scm")
(require "cogs/snippets/c.scm")
(require "cogs/snippets/cpp.scm")
(require "cogs/snippets/lua.scm")

(setup-autosnippets!)
(setup-completion!)
(setup-ninety-nine!)
(setup-zk-notebook-keymaps!)
(setup-sidekick-nes!)
(setup-pickers!)
(setup-markdown!)

;; --- keybindings ------------------------------------------------------------
;; Ported from ~/.config/nvim/lua/user/keymaps.lua, fzf.lua, lsp.lua.
;;
;; NOTE: these live here (not in config.toml [keys]) on purpose. `add-global-
;; keybinding` reinstalls the global keymap from the built-in defaults, which
;; overrides anything set in config.toml [keys]. So all custom bindings must go
;; through here to survive.
;;
;; Helix defaults already match much of the Neovim config and are kept as-is:
;;   space f  file picker          space y / space Y  yank to clipboard
;;   space p / space P  paste from clipboard
;;   space a  code action          space R            replace sel w/ clipboard
;;   space d  diagnostics          gd / gr / gy       goto def / refs / type
;;   space r  rename symbol        space b            buffer picker
;; Only the divergent bindings are set below.
;;
;; Trade-offs worth knowing:
;;   * space c -> copy whole file to clipboard (nvim <leader>c). This shadows
;;     Helix's `space c` comment toggle; C-c still toggles comments.
;;   * space s becomes a Telescope-style picker submenu (nvim <leader>s*); the
;;     default symbol picker moves to `space s S`.
;;   * nvim's <leader>r (resend last tmux command) moves to `space t`, since
;;     `space r` is Helix rename.
(add-global-keybinding
 (hash
  "insert" (hash "C-i" ":snippet-jump-or-tab"
                 "tab" ":snippet-jump-or-tab"
                 "C-space" "completion"
                 "C-e" "no_op"
                 "C-o" "no_op"
                 "C-u" ":snippet-jump"
                 "C-b" ":snippet-jump-backward"
                 "C-j" ":snippet-jump"
                 "C-t" ":snippet-expand"
                 "C-s" ":sidekick-toggle")
  "normal" (hash
            "tab" ":sidekick-nes-jump-or-apply"
            "esc" ":sidekick-nes-normal-escape"
            "C-j" ":snippet-jump"
            "C-s" ":sidekick-toggle"
            ;; Preserve the Neovim viewport-centering remaps.
            "C-d" (list "page_cursor_half_down" "align_view_center")
            "C-u" (list "page_cursor_half_up" "align_view_center")
            "n" (list "search_next" "align_view_center")
            "N" (list "search_prev" "align_view_center")
            "J" ":join-lines-keep-cursor"
            "Q" "no_op"                                  ; nvim: Q = <nop>
            "K" "hover"                                    ; nvim: K = hover
            "L" "goto_next_buffer"                         ; nvim: <S-l> = :bnext
            "H" "goto_previous_buffer"                     ; nvim: <S-h> = :bprevious
            "C-p" ":proximity-files"                       ; nvim: proximity-sorted fzf files
            "C-f" ":sh tmux neww tmux-sessionizer"         ; nvim: <C-f> = sessionizer
            "A-j" "increase_view_height"                    ; nvim: resize +10
            "A-k" "decrease_view_height"                    ; nvim: resize -10
            "A-h" "decrease_view_width"                     ; nvim: vertical resize -10
            "A-l" "increase_view_width"                     ; nvim: vertical resize +10
            "g" (hash "I" "goto_implementation")           ; nvim: gI
            "space" (hash
                     "space" "buffer_picker"               ; nvim: <leader><leader>
                     "/" ":current-buffer-lines"           ; nvim: fuzzy current-buffer lines
                     "-" "hsplit"                          ; nvim: <leader>-
                     "v" "vsplit"                          ; nvim: <leader>v
                     "F" "format_selections"               ; nvim: <leader>F
                     "D" "goto_type_definition"            ; nvim: <leader>D
                     ;; Vim permits <leader>c to be both a complete mapping
                     ;; and the prefix of <leader>ca. `_fallback` executes
                     ;; after the keymap timeout when no child key arrives.
                     "c" (hash "_fallback" ":copy-file-to-clipboard"
                               "a" "code_action")           ; nvim: <leader>ca
                     "d" "evil_delete_noyank"               ; nvim: "_d
                     "t" ":sh tmux send-keys -t 1 Up Enter" ; nvim: <leader>r
                     ;; sidekick.nvim CLI mappings
                     "a" (hash "a" ":sidekick-toggle"
                               "s" ":sidekick-select"
                               "d" ":sidekick-detach"
                               "t" ":sidekick-send-this"
                               "f" ":sidekick-send-file"
                               "p" ":sidekick-prompt"
                               "c" ":sidekick-toggle-claude")
                     ;; coesu/99 Claude Code workflows
                     "n" (hash "a" ":ninety-nine-fill-in-function-prompt"
                               "r" ":ninety-nine-fill-in-function"
                               "s" ":ninety-nine-visual-prompt")
                     ;; Zettelkasten (nvim zk.lua <leader>o*)
                     "o" (hash "n" ":zk-new"               ; new note (prompts)
                               "j" ":zk-journal"           ; journal note
                               "f" ":zk-notes"             ; notes picker
                               "t" ":zk-tag"               ; notes by tag
                               "s" ":zk-grep"              ; full-text search
                               "o" ":zk-orphans"           ; orphan notes
                               "L" ":zk-literature"        ; create/open Zotero literature note
                               "p" ":zk-open-pdf")         ; open literature PDF
                     ;; Telescope-style pickers (nvim fzf.lua <leader>s*)
                     "s" (hash "f" "file_picker"           ; <leader>sf / <leader>f
                               "g" "global_search"         ; <leader>sg live grep
                               "d" "diagnostics_picker"    ; <leader>sd
                               "r" "last_picker"           ; <leader>sr resume
                               "." ":recent-files"         ; <leader>s. oldfiles
                               "h" ":nvim-help"            ; <leader>sh help tags
                               "k" "command_palette"       ; <leader>sk keymaps
                               "n" ":nvim-config-files"    ; <leader>sn Neovim config
                               "b" "buffer_picker"
                               "j" "jumplist_picker"
                               "D" "workspace_diagnostics_picker"
                               "w" ":grep-current-word"    ; <leader>sw grep cword
                               "s" "command_palette"       ; <leader>ss fzf builtins
                               "S" "symbol_picker")         ; displaced Helix default
                     "w" (hash "s" "workspace_symbol_picker"))) ; nvim: <leader>ws
  ;; select mode: paste over selection w/o clobbering the clipboard
  ;; (nvim <leader>p). Helix keeps deletes in their own register, so
  ;; replace-with-clipboard is non-destructive to the clipboard.
  "select" (hash "esc" ":sidekick-nes-select-escape"
                 "C-s" ":sidekick-toggle"
                 "J" ":move-selected-lines-down"
                 "K" ":move-selected-lines-up"
                 "C-i" ":snippet-store-selection"
                 "tab" ":snippet-store-selection"
                 "space" (hash "p" "replace_selections_with_clipboard"
                               "d" "evil_delete_noyank"
                               "F" "format_selections"
                               "n" (hash "t" ":ninety-nine-visual"
                                         "g" ":ninety-nine-stop-all-requests"
                                         "s" ":ninety-nine-visual-prompt")
                               ;; zk.lua's global visual ZkMatch mapping.
                               "o" (hash "s" ":zk-match")
                               "a" (hash "t" ":sidekick-send-this"
                                         "v" ":sidekick-send-selection"
                                         "p" ":sidekick-prompt")))))
