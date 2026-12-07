;; Native completion sources matching the active blink.cmp configuration.

(require "helix/misc.scm")

(provide setup-completion! completion-rule-candidates)

(define COMPLETION-HELPER "/home/lars/.config/helix/scripts/completion-sources.py")
(define *completion-setup?* #f)

(define (completion-helper source prefix text cwd)
  (with-handler
   (lambda (_) '())
   (let ([spawned
          (spawn-process
           (with-stdin-piped
            (with-stdout-piped
             (command "python3"
                      (list COMPLETION-HELPER source
                            "--cwd" cwd
                            "--prefix" prefix)))))])
     (if (not (Ok? spawned))
         '()
         (let* ([child (Ok->value spawned)]
                [input (child-stdin child)])
           (when input
             (write-string text input)
             (close-output-port input))
           (let ([output (wait->stdout child)])
             (if (Ok? output)
                 (string->jsexpr (Ok->value output))
                 '())))))))

(define (completion-rule-candidates cwd)
  (completion-helper "rules" "" "" cwd))

(define (pandoc-reference-completions prefix trigger text _path _language _cursor cwd _manual)
  (if (equal? trigger "@")
      (completion-helper "pandoc" prefix text cwd)
      '()))

(define (zotero-completions prefix trigger text _path _language _cursor cwd _manual)
  (if (equal? trigger "@")
      (completion-helper "zotero" prefix text cwd)
      '()))

(define (setup-completion!)
  (unless *completion-setup?*
    (set! *completion-setup?* #t)
    ;; blink.lua replaces the default source list for Markdown, so the 99
    ;; provider is intentionally not registered here. It belongs to its prompt.
    (register-completion-provider!
     "pandoc-references"
     (hash "filetypes" (list "markdown")
           "trigger-characters" (list "@")
           "continuation-characters" (list "-" ":" "_")
           "include-trigger" #t)
     pandoc-reference-completions)
    ;; zotcite exposes an in-process Neovim LSP. In Helix the same local data is
    ;; a plugin provider, with @ retained while its generated key is inserted.
    (register-completion-provider!
     "zotero"
     (hash "filetypes"
           (list "markdown" "pandoc" "quarto" "rmd" "rnoweb"
                 "latex" "tex" "typst" "vimwiki")
           "trigger-characters" (list "@")
           "continuation-characters" (list "-")
           "include-trigger" #f)
     zotero-completions)))
