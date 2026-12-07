;; markdown.scm
;;
;; Compatibility for after/ftplugin/markdown.lua,
;; after/syntax/markdown.lua, and markdown-preview.nvim.

(require "helix/editor.scm")
(require "helix/misc.scm")
(require "helix/treesitter.scm")
(require (prefix-in helix.static. "helix/static.scm"))
(require-builtin helix/core/text as text.)

(provide setup-markdown!
         markdown-refresh-conceal
         markdown-conceal-count
         markdown-preview
         markdown-preview-stop
         markdown-preview-toggle
         markdown-preview-url
         MarkdownPreview
         MarkdownPreviewStop
         MarkdownPreviewToggle)

(define *markdown-setup?* #f)
(define *markdown-conceal-count* 0)

;; ---------------------------------------------------------------------------
;; conceallevel=2, implemented as zero-width grapheme overlays

(define MARKDOWN-CONCEAL-QUERY
  (tsquery-loader
   (lambda (language)
     (cond
       [(equal? language "markdown.inline")
        (string->tsquery
         language
         (string-append
          "(emphasis_delimiter) @conceal.range\n"
          "(code_span_delimiter) @conceal.range\n"
          "(image \"!\" @conceal.range)\n"
          "(image [\"[\" \"]\" \"(\" \")\"] @conceal.range)\n"
          "(inline_link [\"[\" \"]\" \"(\" \")\"] @conceal.range)\n"
          "(shortcut_link [\"[\" \"]\"] @conceal.range)\n"
          "(link_destination) @conceal.range\n"
          "(strikethrough) @conceal.strike\n"))]
       [(equal? language "markdown")
        (string->tsquery
         language
         (string-append
          "(fenced_code_block_delimiter) @conceal.range\n"
          "(info_string) @conceal.range\n"))]
       [else #f]))))

(define (md-context-for-document doc-id)
  (define view-id (editor-doc-in-view? doc-id))
  (and view-id (list view-id doc-id (editor->text doc-id))))

(define (md-node-range rope node)
  (list (text.rope-byte->char rope (tsnode-start-byte node))
        (text.rope-byte->char rope (tsnode-end-byte node))))

(define (md-capture-ranges rope nodes)
  (if nodes
      (flatten (map (lambda (node) (md-node-range rope node)) nodes))
      '()))

(define (md-strike-ranges rope nodes)
  (if (not nodes)
      '()
      (flatten
       (map
        (lambda (node)
          (define start-byte (tsnode-start-byte node))
          (define end-byte (tsnode-end-byte node))
          (define start (text.rope-byte->char rope start-byte))
          (define after-start
            (text.rope-byte->char rope (min end-byte (+ start-byte 2))))
          (define before-end
            (text.rope-byte->char rope (max start-byte (- end-byte 2))))
          (define end (text.rope-byte->char rope end-byte))
          (list start after-start before-end end))
        nodes))))

(define (md-ranges-without-line rope ranges excluded-line)
  (let loop ([remaining ranges] [kept '()])
    (if (< (length remaining) 2)
        (reverse kept)
        (let* ([start (car remaining)]
               [end (list-ref remaining 1)]
               [start-line (text.rope-char->line rope start)]
               [last-char (if (> end start) (- end 1) start)]
               [end-line (text.rope-char->line rope last-char)])
          (if (and (<= start-line excluded-line) (<= excluded-line end-line))
              (loop (cdr (cdr remaining)) kept)
              ;; Build in reverse pair order; the final reverse restores the
              ;; original flat (start end ...) representation.
              (loop (cdr (cdr remaining)) (cons end (cons start kept))))))))

(define (md-refresh-document doc-id)
  (define context (md-context-for-document doc-id))
  (if (and context (equal? (editor-document->language doc-id) "markdown"))
      (let* ([view-id (list-ref context 0)]
             [rope (list-ref context 2)]
             [result (query-document MARKDOWN-CONCEAL-QUERY doc-id)]
             [ordinary
              (and result
                   (md-capture-ranges rope
                                      (tsmatch-capture result "conceal.range")))]
             [strike
              (and result
                   (md-strike-ranges rope
                                     (tsmatch-capture result "conceal.strike")))]
             [ranges (append (if ordinary ordinary '())
                             (if strike strike '()))]
             [focused-doc-id (editor->doc-id (editor-focus))]
             [visible-ranges
              (if (equal? doc-id focused-doc-id)
                  (md-ranges-without-line
                   rope ranges (text.rope-char->line rope (cursor-position)))
                  ranges)])
        (set! *markdown-conceal-count*
              (set-document-conceal-ranges! doc-id view-id visible-ranges)))
      (set! *markdown-conceal-count* 0)))

;;@doc
;; Recompute Markdown conceal overlays for the focused document.
(define (markdown-refresh-conceal)
  (md-refresh-document (editor->doc-id (editor-focus)))
  void)

;;@doc
;; Show the current number of concealed Markdown graphemes.
(define (markdown-conceal-count)
  (set-status!
   (string-append (number->string *markdown-conceal-count*)
                  " concealed markdown graphemes"))
  void)

;; ---------------------------------------------------------------------------
;; Browser preview backed by Pandoc and a localhost refresh server

(define MARKDOWN-PREVIEW-SERVER
  "/home/lars/.config/helix/scripts/markdown-preview-server.py")

(define *markdown-preview-child* #f)
(define *markdown-preview-doc-id* #f)
(define *markdown-preview-state* #f)
(define *markdown-preview-url* #f)

(define (md-write-file path value)
  (define port (open-output-file path #:exists 'truncate))
  (write-string value port)
  (close-output-port port))

(define (md-current-context)
  (define view-id (editor-focus))
  (define doc-id (editor->doc-id view-id))
  (list view-id doc-id (editor->text doc-id) (editor-document->path doc-id)))

(define (md-make-state-file)
  (define spawned
    (spawn-process
     (with-stdout-piped
      (command "mktemp" (list "/tmp/evil-helix-markdown-preview.XXXXXX.md")))))
  (and (Ok? spawned)
       (let ([output (wait->stdout (Ok->value spawned))])
         (and (Ok? output) (trim (Ok->value output))))))

(define (md-update-preview-state doc-id)
  (when (and *markdown-preview-state*
             (equal? doc-id *markdown-preview-doc-id*))
    (define rope (editor->text doc-id))
    (when rope
      (md-write-file *markdown-preview-state* (text.rope->string rope)))))

(define (md-browser-command)
  (define configured (maybe-get-env-var "HELIX_MARKDOWN_PREVIEW_BROWSER"))
  (if (and (Ok? configured) (not (equal? "" (Ok->value configured))))
      (Ok->value configured)
      "xdg-open"))

(define (md-open-browser url)
  (define spawned
    (spawn-process (command (md-browser-command) (list url))))
  (unless (Ok? spawned)
    (set-error! "markdown preview: could not start browser")))

;;@doc
;; Start (or reopen) a browser preview for the current Markdown document.
(define (markdown-preview)
  (define context (md-current-context))
  (define doc-id (list-ref context 1))
  (define path (list-ref context 3))
  (cond
    [(not (equal? (editor-document->language doc-id) "markdown"))
     (set-error! "MarkdownPreview is only available in Markdown buffers")]
    [(and *markdown-preview-child*
          (equal? doc-id *markdown-preview-doc-id*)
          *markdown-preview-url*)
     (md-update-preview-state doc-id)
     (md-open-browser *markdown-preview-url*)
     (set-status! (string-append "Markdown preview: " *markdown-preview-url*))]
    [else
     (markdown-preview-stop)
     (define state (md-make-state-file))
     (if (not state)
         (set-error! "markdown preview: could not create state file")
         (let* ([directory
                 (if (string? path)
                     (parent-name path)
                     (helix.static.get-helix-cwd))]
                [spawned
                 (spawn-process
                  (with-stdout-piped
                   (command "python3"
                            (list MARKDOWN-PREVIEW-SERVER state directory))))])
           (if (not (Ok? spawned))
               (begin
                 (with-handler (lambda (_) void) (delete-file! state))
                 (set-error! "markdown preview: could not start server"))
               (let* ([child (Ok->value spawned)]
                      [stdout (child-stdout child)]
                      [url (and stdout (read-line-from-port stdout))])
                 (if (or (not (string? url)) (equal? "" (trim url)))
                     (begin
                       (with-handler (lambda (_) void) (kill child))
                       (with-handler (lambda (_) void) (delete-file! state))
                       (set-error! "markdown preview: server returned no URL"))
                     (begin
                       (set! *markdown-preview-child* child)
                       (set! *markdown-preview-doc-id* doc-id)
                       (set! *markdown-preview-state* state)
                       (set! *markdown-preview-url* (trim url))
                       (md-update-preview-state doc-id)
                       (md-open-browser *markdown-preview-url*)
                       (set-status!
                        (string-append "Markdown preview: "
                                       *markdown-preview-url*))))))))])
  void)

;;@doc
;; Stop the active Markdown preview server and remove its state file.
(define (markdown-preview-stop)
  (when *markdown-preview-child*
    (with-handler (lambda (_) void) (kill *markdown-preview-child*))
    (with-handler (lambda (_) void) (wait *markdown-preview-child*)))
  (when *markdown-preview-state*
    (with-handler (lambda (_) void) (delete-file! *markdown-preview-state*)))
  (set! *markdown-preview-child* #f)
  (set! *markdown-preview-doc-id* #f)
  (set! *markdown-preview-state* #f)
  (set! *markdown-preview-url* #f)
  (set-status! "Markdown preview stopped")
  void)

;;@doc
;; Toggle the active Markdown preview.
(define (markdown-preview-toggle)
  (if *markdown-preview-child*
      (markdown-preview-stop)
      (markdown-preview)))

(define (markdown-preview-url)
  (if *markdown-preview-url*
      (set-status! *markdown-preview-url*)
      (set-status! "Markdown preview is not running"))
  void)

;; Exact markdown-preview.nvim command aliases.
(define (MarkdownPreview) (markdown-preview))
(define (MarkdownPreviewStop) (markdown-preview-stop))
(define (MarkdownPreviewToggle) (markdown-preview-toggle))

(define (md-document-opened doc-id)
  (when (and *markdown-preview-doc-id*
             (not (editor-doc-in-view? *markdown-preview-doc-id*)))
    (markdown-preview-stop))
  (when (equal? (editor-document->language doc-id) "markdown")
    (md-refresh-document doc-id)))

(define (md-document-changed doc-id _old-rope)
  (when (equal? (editor-document->language doc-id) "markdown")
    (md-refresh-document doc-id))
  (md-update-preview-state doc-id))

(define (md-selection-changed view-id)
  (define doc-id (editor->doc-id view-id))
  (when (equal? (editor-document->language doc-id) "markdown")
    (md-refresh-document doc-id)))

(define (md-document-closed event)
  (when (equal? (doc-closed-id event) *markdown-preview-doc-id*)
    (markdown-preview-stop)))

(define (md-document-focus-lost _doc-id)
  ;; markdown-preview.nvim's default auto_close stops when its buffer becomes
  ;; hidden, but not when it remains visible in another split.
  (when (and *markdown-preview-doc-id*
             (not (editor-doc-in-view? *markdown-preview-doc-id*)))
    (markdown-preview-stop)))

(define (setup-markdown!)
  (unless *markdown-setup?*
    (set! *markdown-setup?* #t)
    (register-hook 'document-opened md-document-opened)
    (register-hook 'document-changed md-document-changed)
    (register-hook 'selection-did-change md-selection-changed)
    (register-hook 'document-closed md-document-closed)
    (register-hook 'document-focus-lost md-document-focus-lost))
  void)
