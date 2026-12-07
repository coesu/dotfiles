;; sidekick.scm
;;
;; A tmux-backed Steel port of the active sidekick.nvim CLI mappings. Helix has
;; no embedded terminal, so CLI sessions live in tmux windows; this cog keeps
;; the same select/toggle/detach/send workflow and context templates.

(require "helix/editor.scm")
(require "helix/misc.scm")
(require (prefix-in helix.static. "helix/static.scm"))
(require-builtin helix/core/text as text.)

(provide sidekick-toggle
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
         sidekick-nes-select-escape)

(define SK-SEP "::evil-helix-sidekick::")
(define *sidekick-pane* #f)
(define *sidekick-tool* #f)
(define *sidekick-target* #f)
(define *sidekick-return-target* #f)
(define *sidekick-pending-message* #f)

(struct SidekickPane (id tool target cwd))

;; ---------------------------------------------------------------------------
;; Processes and tmux discovery

(define (sk-capture program args)
  (define spawned (spawn-process (with-stdout-piped (command program args))))
  (and (Ok? spawned)
       (let ([out (wait->stdout (Ok->value spawned))])
         (and (Ok? out) (Ok->value out)))))

(define (sk-run program args)
  (if (sk-capture program args) #t #f))

(define (sk-current-pane)
  (let ([out (sk-capture "tmux" (list "display-message" "-p" "#{pane_id}"))])
    (and out (trim out))))

(define (sk-current-target)
  (let ([out (sk-capture
              "tmux"
              (list "display-message" "-p"
                    "#{session_name}:#{window_index}.#{pane_index}"))])
    (and out (trim out))))

(define (sk-infer-tool tag session command)
  (cond
    [(not (equal? "" tag)) tag]
    [(or (starts-with? session "claude") (equal? command "claude")) "claude"]
    [(or (starts-with? session "codex") (equal? command "codex")) "codex"]
    [else #f]))

(define (sk-parse-pane line)
  (let ([parts (split-many line SK-SEP)])
    (if (>= (length parts) 6)
        (let* ([id (trim (list-ref parts 0))]
               [tag (trim (list-ref parts 1))]
               [session (trim (list-ref parts 2))]
               [target (trim (list-ref parts 3))]
               [command (trim (list-ref parts 4))]
               [cwd (trim (list-ref parts 5))]
               [tool (sk-infer-tool tag session command)])
          (and tool (SidekickPane id tool target cwd)))
        #f)))

(define (sk-panes)
  (define format
    (string-append "#{pane_id}" SK-SEP
                   "#{@evil_helix_sidekick}" SK-SEP
                   "#{session_name}" SK-SEP
                   "#{session_name}:#{window_index}.#{pane_index}" SK-SEP
                   "#{pane_current_command}" SK-SEP
                   "#{pane_current_path}"))
  (define out (sk-capture "tmux" (list "list-panes" "-a" "-F" format)))
  (if out
      (filter (lambda (pane) pane) (map sk-parse-pane (split-many out "\n")))
      '()))

(define (sk-find-pane id panes)
  (cond
    [(null? panes) #f]
    [(equal? id (SidekickPane-id (car panes))) (car panes)]
    [else (sk-find-pane id (cdr panes))]))

(define (sk-find-tool tool panes)
  (cond
    [(null? panes) #f]
    [(equal? tool (SidekickPane-tool (car panes))) (car panes)]
    [else (sk-find-tool tool (cdr panes))]))

(define (sk-active-pane)
  (and *sidekick-pane* (sk-find-pane *sidekick-pane* (sk-panes))))

(define (sk-switch pane)
  ;; select-window accepts a full session:window.pane target, then select-pane
  ;; makes the intended pane active when the target window contains splits.
  (and (sk-run "tmux" (list "select-window" "-t" (SidekickPane-target pane)))
       (sk-run "tmux" (list "select-pane" "-t" (SidekickPane-id pane)))))

;; ---------------------------------------------------------------------------
;; Session lifecycle

(define (sk-activate pane)
  (define current (sk-current-pane))
  (unless (and current (equal? current (SidekickPane-id pane)))
    (set! *sidekick-return-target* (sk-current-target)))
  (set! *sidekick-pane* (SidekickPane-id pane))
  (set! *sidekick-tool* (SidekickPane-tool pane))
  (set! *sidekick-target* (SidekickPane-target pane))
  (if (sk-switch pane)
      (set-status! (string-append "sidekick: " *sidekick-tool*))
      (set-error! "sidekick: could not focus tmux pane"))
  (when *sidekick-pending-message*
    (define message *sidekick-pending-message*)
    (set! *sidekick-pending-message* #f)
    (sk-send-to-pane pane message)))

(define (sk-start tool)
  (define cwd (or (sk-capture "pwd" '()) "."))
  (define format (string-append "#{pane_id}" SK-SEP
                                "#{session_name}:#{window_index}.#{pane_index}"))
  (define out
    (sk-capture "tmux"
                (list "new-window" "-dP" "-F" format
                      "-c" (trim cwd) "-n" (string-append "sidekick-" tool)
                      tool)))
  (if out
      (let ([parts (split-many (trim out) SK-SEP)])
        (if (>= (length parts) 2)
            (let* ([id (trim (list-ref parts 0))]
                   [target (trim (list-ref parts 1))]
                   [pane (SidekickPane id tool target (trim cwd))])
              (sk-run "tmux" (list "set-option" "-p" "-t" id
                                    "@evil_helix_sidekick" tool))
              (sk-activate pane))
            (set-error! "sidekick: could not parse new tmux pane")))
      (set-error! (string-append "sidekick: could not start " tool))))

(define (sk-pane-label pane)
  (string-append "● " (SidekickPane-tool pane)
                 "  [" (SidekickPane-target pane) "]  "
                 (SidekickPane-cwd pane)))

(define (sk-pane-value pane)
  (string-append "pane:" (SidekickPane-id pane)))

(define (sk-select-items)
  (define panes (sk-panes))
  (append (map (lambda (pane) (cons (sk-pane-label pane) (sk-pane-value pane))) panes)
          (list (cons "＋ claude  [new session]" "new:claude")
                (cons "＋ codex   [new session]" "new:codex"))))

(define (sk-select-value _label value)
  (cond
    [(starts-with? value "pane:")
     (let ([pane (sk-find-pane
                  (substring value 5 (string-length value))
                  (sk-panes))])
       (if pane (sk-activate pane) (set-error! "sidekick: tmux pane disappeared")))]
    [(starts-with? value "new:")
     (sk-start (substring value 4 (string-length value)))]
    [else (set-error! "sidekick: invalid picker entry")]))

(define (sidekick-select)
  (define items (sk-select-items))
  (push-component!
   (picker/labeled-choice
    (map car items) (map cdr items)
    (lambda (label value)
      (enqueue-thread-local-callback
       (lambda () (sk-select-value label value)))))))

;;@doc
;; Toggle the attached CLI pane. With no active pane, select a running or new
;; Claude/Codex session.
(define (sidekick-toggle)
  (define pane (sk-active-pane))
  (cond
    [(and pane (equal? (sk-current-pane) (SidekickPane-id pane)))
     (if *sidekick-return-target*
         (begin
           (sk-run "tmux" (list "select-window" "-t" *sidekick-return-target*))
           (set-status! "sidekick: returned to editor"))
         (set-warning! "sidekick: no previous tmux pane"))]
    [pane (sk-activate pane)]
    [else
     (let ([panes (sk-panes)])
       (if (= (length panes) 1)
           (sk-activate (car panes))
           (sidekick-select)))]))

;;@doc
;; Toggle a Claude session, creating one in the current working directory when
;; necessary. Port of `<leader>ac`.
(define (sidekick-toggle-claude)
  (let ([pane (sk-find-tool "claude" (sk-panes))])
    (if pane (sk-activate pane) (sk-start "claude"))))

;;@doc
;; Detach the current Sidekick session without killing its tmux window.
(define (sidekick-detach)
  (when (and *sidekick-pane* (equal? *sidekick-pane* (sk-current-pane))
             *sidekick-return-target*)
    (sk-run "tmux" (list "select-window" "-t" *sidekick-return-target*)))
  (set! *sidekick-pane* #f)
  (set! *sidekick-tool* #f)
  (set! *sidekick-target* #f)
  (set! *sidekick-return-target* #f)
  (set-status! "sidekick: detached (CLI remains in tmux)"))

;; ---------------------------------------------------------------------------
;; Context rendering and sending

(define (sk-current-path)
  (let ([path (editor-document->path (editor->doc-id (editor-focus)))])
    (and (string? path) path)))

(define (sk-send-to-pane pane text)
  (define buffer (string-append "evil-helix-sidekick-" (SidekickPane-id pane)))
  (if (and (sk-run "tmux" (list "set-buffer" "-b" buffer "--"
                                 (string-append text "\n")))
           (sk-run "tmux" (list "paste-buffer" "-b" buffer "-d" "-r"
                                 "-t" (SidekickPane-id pane))))
      (begin
        (sk-activate pane)
        (set-status! (string-append "sidekick: sent to " (SidekickPane-tool pane))))
      (set-error! "sidekick: failed to send to tmux pane")))

(define (sk-send text)
  (if (equal? "" (trim text))
      (set-warning! "sidekick: nothing to send")
      (let ([pane (sk-active-pane)])
        (if pane
            (sk-send-to-pane pane text)
            (begin
              (set! *sidekick-pending-message* text)
              (sidekick-select))))))

;;@doc
;; Send the current file position (`{this}` in sidekick.nvim).
(define (sidekick-send-this)
  (let ([path (sk-current-path)])
    (if path
        (sk-send (string-append "@" path
                                " :L" (number->string (+ 1 (helix.static.get-current-line-number)))
                                ":C" (number->string (+ 1 (helix.static.get-current-column-number)))))
        (set-error! "sidekick: current buffer has no file"))))

;;@doc
;; Send the current file (`{file}` in sidekick.nvim).
(define (sidekick-send-file)
  (let ([path (sk-current-path)])
    (if path
        (sk-send (string-append "@" path))
        (set-error! "sidekick: current buffer has no file"))))

;;@doc
;; Send the current visual selection (`{selection}` in sidekick.nvim).
(define (sidekick-send-selection)
  (sk-send (helix.static.current-selection->string)))

;;@doc
;; Prompt for an arbitrary message and send it to the active CLI.
(define (sidekick-prompt)
  (push-component!
   (prompt "Sidekick prompt: "
           (lambda (message)
             (enqueue-thread-local-callback
              (lambda () (sk-send message)))))))

;; ---------------------------------------------------------------------------
;; Copilot Next Edit Suggestions
;;
;; sidekick.nvim asks an attached Copilot LSP for
;; `textDocument/copilotInlineEdit`, renders its first hunk, and makes normal
;; Tab jump to that hunk before a second Tab applies all edits.  The active
;; Neovim config does not install/enable Copilot itself, so this remains
;; completely inert (and Tab remains jump-forward) unless a Copilot-named LSP
;; is attached to the current Helix document.

(define SIDEKICK-NES-DEBOUNCE-MS 100)

(struct SidekickNesEdit
  (doc-id view-id version lsp-name from to text hunk command))
(struct SidekickNesHint (doc-id view-id position text))

(define *sidekick-nes-edits* '())
(define *sidekick-nes-hint* #f)
(define *sidekick-nes-generation* 0)
(define *sidekick-nes-update-ticket* 0)
(define *sidekick-nes-setup?* #f)

(define (sk-nes-current-context)
  (define view-id (editor-focus))
  (list view-id (editor->doc-id view-id)))

(define (sk-nes-copilot-name)
  (define client
    (foldl
     (lambda (candidate found)
       (if (and (not found)
                (lsp-client-initialized? candidate)
                (let ([name (lsp-client-name candidate)])
                  (and name (string-contains? (string-downcase name) "copilot"))))
           candidate
           found))
     #f
     (get-active-lsp-clients)))
  (and client (lsp-client-name client)))

(define (sk-nes-remove-hint!)
  (when *sidekick-nes-hint*
    (remove-document-inlay-hint
     (SidekickNesHint-doc-id *sidekick-nes-hint*)
     (SidekickNesHint-view-id *sidekick-nes-hint*)
     (SidekickNesHint-position *sidekick-nes-hint*)
     (SidekickNesHint-text *sidekick-nes-hint*))
    (set! *sidekick-nes-hint* #f)))

;;@doc
;; Clear the visible suggestion and invalidate any request still in flight.
(define (sidekick-nes-clear)
  (set! *sidekick-nes-generation* (+ *sidekick-nes-generation* 1))
  (set! *sidekick-nes-edits* '())
  (sk-nes-remove-hint!))

(define (sk-nes-common-prefix a b)
  (define limit (min (string-length a) (string-length b)))
  (let loop ([index 0])
    (if (and (< index limit)
             (equal? (string-ref a index) (string-ref b index)))
        (loop (+ index 1))
        index)))

(define (sk-nes-preview text)
  (define lines (split-many text "\n"))
  (define first (if (null? lines) "" (car lines)))
  (string-append "  Copilot → "
                 (if (equal? "" first) "[delete]" first)
                 (if (> (length lines) 1) " …" "")))

(define (sk-nes-position position key)
  (and position (hash-try-get position key)))

(define (sk-nes-parse-edit raw doc-id view-id version lsp-name uri snapshot)
  ;; serde-json objects enter Steel with symbol keys.
  (define text-document (hash-try-get raw 'textDocument))
  (define range-value (hash-try-get raw 'range))
  (define start (and range-value (hash-try-get range-value 'start)))
  (define end (and range-value (hash-try-get range-value 'end)))
  (define replacement (hash-try-get raw 'text))
  (define edit-uri (and text-document (hash-try-get text-document 'uri)))
  (define edit-version (and text-document (hash-try-get text-document 'version)))
  (define from
    (and start
         (lsp-position->char-index
          doc-id lsp-name
          (sk-nes-position start 'line)
          (sk-nes-position start 'character))))
  (define to
    (and end
         (lsp-position->char-index
          doc-id lsp-name
          (sk-nes-position end 'line)
          (sk-nes-position end 'character))))
  (and (string? replacement)
       (equal? edit-uri uri)
       (= edit-version version)
       from to (<= from to) (<= to (string-length snapshot))
       (let* ([old (substring snapshot from to)]
              [hunk (+ from (sk-nes-common-prefix old replacement))])
         (SidekickNesEdit
          doc-id view-id version lsp-name from to replacement hunk
          (hash-try-get raw 'command)))))

(define (sk-nes-show! edits)
  (set! *sidekick-nes-edits* edits)
  (unless (null? edits)
    (define edit (car edits))
    (define preview (sk-nes-preview (SidekickNesEdit-text edit)))
    (when (add-document-inlay-hint
           (SidekickNesEdit-doc-id edit)
           (SidekickNesEdit-view-id edit)
           (SidekickNesEdit-hunk edit)
           preview)
      (set! *sidekick-nes-hint*
            (SidekickNesHint
             (SidekickNesEdit-doc-id edit)
             (SidekickNesEdit-view-id edit)
             (SidekickNesEdit-hunk edit)
             preview)))))

(define (sk-nes-handle-response response generation doc-id view-id version lsp-name uri)
  (when (and (= generation *sidekick-nes-generation*)
             (= (document-version doc-id) version))
    (define raw-edits (or (and response (hash-try-get response 'edits)) '()))
    (define snapshot (text.rope->string (editor->text doc-id)))
    (define edits
      (filter
       (lambda (edit) edit)
       (map (lambda (raw)
              (sk-nes-parse-edit
               raw doc-id view-id version lsp-name uri snapshot))
            raw-edits)))
    (sk-nes-remove-hint!)
    (sk-nes-show! edits)))

;;@doc
;; Request a fresh Copilot next-edit suggestion for the current document.
(define (sidekick-nes-update)
  (sidekick-nes-clear)
  (define lsp-name (sk-nes-copilot-name))
  (when lsp-name
    (define context (sk-nes-current-context))
    (define view-id (list-ref context 0))
    (define doc-id (list-ref context 1))
    (define params (current-lsp-position-params lsp-name))
    (when params
      (define text-document (hash-try-get params 'textDocument))
      (define uri (hash-try-get text-document 'uri))
      (define version (hash-try-get text-document 'version))
      (define generation *sidekick-nes-generation*)
      ;; Copilot requires this custom notification in addition to ordinary
      ;; didOpen/didChange synchronization performed by Helix.
      (send-lsp-notification
       lsp-name "textDocument/didFocus"
       (hash "textDocument" (hash "uri" uri)))
      (send-lsp-command
       lsp-name "textDocument/copilotInlineEdit" params
       (lambda (response)
         (sk-nes-handle-response
          response generation doc-id view-id version lsp-name uri))))))

(define (sk-nes-insert-descending edit edits)
  (cond
    [(null? edits) (list edit)]
    [(>= (SidekickNesEdit-from edit) (SidekickNesEdit-from (car edits)))
     (cons edit edits)]
    [else
     (cons (car edits) (sk-nes-insert-descending edit (cdr edits)))]))

(define (sk-nes-sort-descending edits)
  (foldl sk-nes-insert-descending '() edits))

(define (sk-nes-run-command edit)
  (define command-value (SidekickNesEdit-command edit))
  (when command-value
    (define command-name (hash-try-get command-value 'command))
    (when command-name
      (send-lsp-command
       (SidekickNesEdit-lsp-name edit)
       "workspace/executeCommand"
       (hash "command" command-name
             "arguments" (or (hash-try-get command-value 'arguments) '()))
       (lambda (_) void)))))

(define (sk-nes-apply!)
  (define edits *sidekick-nes-edits*)
  (if (null? edits)
      #f
      (begin
        (sidekick-nes-clear)
        (define changed #f)
        (for-each
         (lambda (edit)
           (when (helix.static.replace-document-range!
                  (SidekickNesEdit-doc-id edit)
                  (SidekickNesEdit-view-id edit)
                  (SidekickNesEdit-from edit)
                  (SidekickNesEdit-to edit)
                  (SidekickNesEdit-text edit))
             (set! changed #t)))
         (sk-nes-sort-descending edits))
        (when changed
          (for-each sk-nes-run-command edits)
          (set-status! "sidekick NES: applied suggestion"))
        changed)))

(define (sk-nes-jump!)
  (if (null? *sidekick-nes-edits*)
      #f
      (let* ([edit (car *sidekick-nes-edits*)]
             [context (sk-nes-current-context)]
             [doc-id (list-ref context 1)]
             [target (SidekickNesEdit-hunk edit)])
        (if (not (equal? doc-id (SidekickNesEdit-doc-id edit)))
            #f
            (begin
              (helix.static.set-current-selection-object!
               (helix.static.range->selection (helix.static.range target target)))
              (set-status! "sidekick NES: jumped to suggestion")
              #t)))))

;;@doc
;; Jump to an active next edit, apply it when already there, otherwise retain
;; Helix's normal Tab behavior (jump forward in the jumplist).
(define (sidekick-nes-jump-or-apply)
  (if (null? *sidekick-nes-edits*)
      (helix.static.jump_forward)
      (let ([target (SidekickNesEdit-hunk (car *sidekick-nes-edits*))])
        (if (= (cursor-position) target)
            (sk-nes-apply!)
            (sk-nes-jump!))))
  void)

(define (sidekick-nes-normal-escape)
  (sidekick-nes-clear)
  (helix.static.collapse_selection))

(define (sidekick-nes-select-escape)
  (sidekick-nes-clear)
  (helix.static.normal_mode))

(define (sk-nes-schedule-update)
  (set! *sidekick-nes-update-ticket* (+ *sidekick-nes-update-ticket* 1))
  (define ticket *sidekick-nes-update-ticket*)
  (enqueue-thread-local-callback-with-delay
   SIDEKICK-NES-DEBOUNCE-MS
   (lambda ()
     (when (= ticket *sidekick-nes-update-ticket*)
       (sidekick-nes-update)))))

(define (sk-nes-document-changed doc-id _old-rope)
  (define context (sk-nes-current-context))
  (when (equal? doc-id (list-ref context 1))
    (sidekick-nes-clear)
    (unless (equal? (editor-mode) (string->editor-mode "insert"))
      (sk-nes-schedule-update))))

(define (sk-nes-mode-switched event)
  (define mode (mode-switch-new event))
  (cond
    [(equal? mode (string->editor-mode "insert")) (sidekick-nes-clear)]
    [(equal? mode (string->editor-mode "normal")) (sk-nes-schedule-update)]))

;;@doc
;; Install the same request/clear lifecycle as sidekick.nvim: edits request a
;; new suggestion after a short debounce, insert mode and focus changes clear
;; stale suggestions, and leaving insert mode requests immediately.
(define (setup-sidekick-nes!)
  (unless *sidekick-nes-setup?*
    (set! *sidekick-nes-setup?* #t)
    (register-hook 'document-changed sk-nes-document-changed)
    (register-hook 'on-mode-switch sk-nes-mode-switched)
    (register-hook 'document-focus-lost (lambda (_) (sidekick-nes-clear)))
    (register-hook 'document-closed (lambda (_) (sidekick-nes-clear)))))
