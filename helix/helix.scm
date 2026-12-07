(require "helix/editor.scm")
(require (prefix-in helix. "helix/commands.scm"))
(require (prefix-in helix.static. "helix/static.scm"))
(require "helix/misc.scm") ;; set-status!
(require (only-in "cogs/completion.scm"
                  setup-completion!))
;; `spawn-process`/`command` come from the steel prelude (steel/process).
(require (only-in "cogs/autosnippets.scm"
                  autosnippets-enable
                  autosnippets-disable
                  autosnippets-toggle
                  snippet-jump
                  snippet-jump-backward
                  snippet-jump-or-tab
                  snippet-expand
                  snippet-store-selection))
(require (only-in "cogs/zk.scm"
                  zk-new
                  zk-journal
                  zk-notes
                  zk-tag
                  zk-grep
                  zk-orphans
                  zk-backlinks
                  zk-links
                  zk-insert-link
                  zk-new-here
                  zk-new-from-title-selection
                  zk-new-from-content-selection
                  zk-match
                  zk-literature
                  zk-open-pdf
                  setup-zk-notebook-keymaps!))
(require (only-in "cogs/sidekick.scm"
                  sidekick-toggle
                  sidekick-toggle-claude
                  sidekick-select
                  sidekick-detach
                  sidekick-send-this
                  sidekick-send-file
                  sidekick-send-selection
                  sidekick-prompt
                  setup-sidekick-nes!
                  sidekick-nes-update
                  sidekick-nes-clear
                  sidekick-nes-jump-or-apply
                  sidekick-nes-normal-escape
                  sidekick-nes-select-escape))
(require (only-in "cogs/ninety-nine.scm"
                  setup-ninety-nine!
                  ninety-nine-fill-in-function-prompt
                  ninety-nine-fill-in-function
                  ninety-nine-visual
                  ninety-nine-visual-prompt
                  ninety-nine-stop-all-requests))
(require (only-in "cogs/editing.scm"
                  join-lines-keep-cursor
                  move-selected-lines-down
                  move-selected-lines-up
                  focused-view-size))
(require (only-in "cogs/pickers.scm"
                  setup-pickers!
                  current-buffer-lines
                  grep-current-word
                  recent-files
                  nvim-help
                  nvim-config-files
                  proximity-files))
(require (only-in "cogs/markdown.scm"
                  setup-markdown!
                  markdown-refresh-conceal
                  markdown-conceal-count
                  markdown-preview
                  markdown-preview-stop
                  markdown-preview-toggle
                  markdown-preview-url
                  MarkdownPreview
                  MarkdownPreviewStop
                  MarkdownPreviewToggle))

(provide git-add
         current-path
         copy-file-to-clipboard
         setup-completion!
         autosnippets-enable
         autosnippets-disable
         autosnippets-toggle
         snippet-jump
         snippet-jump-backward
         snippet-jump-or-tab
         snippet-expand
         snippet-store-selection
         zk-new
         zk-journal
         zk-notes
         zk-tag
         zk-grep
         zk-orphans
         zk-backlinks
         zk-links
         zk-insert-link
         zk-new-here
         zk-new-from-title-selection
         zk-new-from-content-selection
         zk-match
         zk-literature
         zk-open-pdf
         setup-zk-notebook-keymaps!
         sidekick-toggle
         sidekick-toggle-claude
         sidekick-select
         sidekick-detach
         sidekick-send-this
         sidekick-send-file
         sidekick-send-selection
         sidekick-prompt
         setup-sidekick-nes!
         sidekick-nes-update
         sidekick-nes-clear
         sidekick-nes-jump-or-apply
         sidekick-nes-normal-escape
         sidekick-nes-select-escape
         setup-ninety-nine!
         ninety-nine-fill-in-function-prompt
         ninety-nine-fill-in-function
         ninety-nine-visual
         ninety-nine-visual-prompt
         ninety-nine-stop-all-requests
         join-lines-keep-cursor
         move-selected-lines-down
         move-selected-lines-up
         focused-view-size
         setup-pickers!
         current-buffer-lines
         grep-current-word
         recent-files
         nvim-help
         nvim-config-files
         proximity-files
         setup-markdown!
         markdown-refresh-conceal
         markdown-conceal-count
         markdown-preview
         markdown-preview-stop
         markdown-preview-toggle
         markdown-preview-url
         MarkdownPreview
         MarkdownPreviewStop
         MarkdownPreviewToggle)

(define (current-path)
  (let* ([focus (editor-focus)]
         [focus-doc-id (editor->doc-id focus)])
    (editor-document->path focus-doc-id)))

;;@doc
;; Adds the current file to git
(define (git-add)
  (helix.run-shell-command
    (string-join (list "git" "add" (current-path)) " ")))

;;@doc
;; Copy the whole current file to the system clipboard via wl-copy.
;; Port of the Neovim `<leader>c` mapping (`!cat % | wl-copy`).
(define (copy-file-to-clipboard)
  (define path (current-path))
  (when path
    (spawn-process
     (command "sh" (list "-c" (string-append "cat '" path "' | wl-copy"))))
    (set-status! "copied file to clipboard")))
