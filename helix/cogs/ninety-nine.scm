;; ninety-nine.scm
;;
;; Helix/Steel port of the active workflows from coesu/99:
;;   * replace the Tree-sitter function containing the cursor
;;   * replace the current (or most recent) visual range
;;   * optional directions prompt with @rule expansion
;;   * async Claude Code provider, tracked ranges, and stop-all cancellation

(require "helix/editor.scm")
(require "helix/misc.scm")
(require "helix/treesitter.scm")
(require (only-in "cogs/completion.scm" completion-rule-candidates))
(require (prefix-in helix.static. "helix/static.scm"))
(require-builtin helix/core/text as text.)

(provide setup-ninety-nine!
         ninety-nine-fill-in-function-prompt
         ninety-nine-fill-in-function
         ninety-nine-visual
         ninety-nine-visual-prompt
         ninety-nine-stop-all-requests)

(define NINETY-NINE-MODEL "anthropic/claude-sonnet-4-5")
(define NINETY-NINE-POLL-MS 100)
(define NINETY-NINE-HELPER "/home/lars/.config/helix/cogs/99-provider.py")

(struct NinetyNineRequest
  (id doc-id view-id path mode start end snapshot child directory cancelled)
  #:mutable)
(struct NinetyNineRange (doc-id view-id start end))

(define *ninety-nine-requests* (hash))
(define *ninety-nine-next-id* 0)
(define *ninety-nine-last-visual* #f)
(define *ninety-nine-setup?* #f)

;; The @context.function parts of 99's language queries. Running the actual
;; patterns matters for languages such as Elixir and C++: an ordinary nested
;; call/declaration must not win over the containing function.
(define NINETY-NINE-FUNCTION-QUERIES
  (hash
   "lua" "[(function_declaration) (function_definition)] @context.function"
   "luau" "[(function_declaration) (function_definition)] @context.function"
   "go" "[(function_declaration) (method_declaration) (func_literal)] @context.function"
   "java" "[(method_declaration) (constructor_declaration) (lambda_expression) (compact_constructor_declaration)] @context.function"
   "elixir"
   (string-append
    "(call\n  target: (identifier) @_func_type\n"
    "  (arguments (call target: (identifier) (do_block)))\n"
    "  (#any-of? @_func_type \"def\" \"defp\" \"defmacro\" \"defmacrop\")) @context.function\n"
    "(call\n  target: (identifier) @_func_type\n"
    "  (arguments (call target: (identifier) (arguments)))\n  (do_block)\n"
    "  (#any-of? @_func_type \"def\" \"defp\" \"defmacro\" \"defmacrop\")) @context.function\n"
    "(call\n  target: (identifier) @_func_type\n  (arguments (identifier))\n  (do_block)\n"
    "  (#any-of? @_func_type \"def\" \"defp\" \"defmacro\" \"defmacrop\")) @context.function\n"
    "(unary_operator\n  (call (arguments (anonymous_function (stab_clause right: (body)))))) @context.function\n"
    "(unary_operator\n  (call (arguments (anonymous_function (stab_clause (arguments)))))) @context.function\n")
   "cpp"
   (string-append
    "(function_definition) @context.function\n"
    "(declaration\n  declarator: (init_declarator\n    value: (lambda_expression))) @context.function\n"
    "(concept_definition\n  (requires_expression\n    requirements: (requirement_seq))) @context.function\n")
   "c" "(function_definition) @context.function"
   "ruby" "[(method) (singleton_method) (lambda)] @context.function"
   "typescript" "[(function_declaration) (function_expression) (arrow_function) (method_definition) (generator_function) (generator_function_declaration)] @context.function"
   "tsx" "[(function_declaration) (function_expression) (arrow_function) (method_definition) (generator_function) (generator_function_declaration)] @context.function"
   "javascript" "[(function_declaration) (function_expression) (arrow_function) (method_definition) (generator_function) (generator_function_declaration)] @context.function"
   "jsx" "[(function_declaration) (function_expression) (arrow_function) (method_definition) (generator_function) (generator_function_declaration)] @context.function"))

(define NINETY-NINE-QUERY-LOADER
  (tsquery-loader
   (lambda (language)
     (define source (hash-try-get NINETY-NINE-FUNCTION-QUERIES language))
     (and source (string->tsquery language source)))))

;; ---------------------------------------------------------------------------
;; Small IO/process helpers

(define (nn-read-file path)
  (with-handler
   (lambda (_) #f)
   (let ([port (open-input-file path)])
     (define value (read-port-to-string port))
     (close-input-port port)
     value)))

(define (nn-write-file path value)
  (define port (open-output-file path #:exists 'truncate))
  (write-string value port)
  (close-output-port port))

(define (nn-delete-directory directory)
  (define spawned (spawn-process (command "rm" (list "-rf" "--" directory))))
  (and (Ok? spawned) (wait (Ok->value spawned))))

(define (nn-make-temp-directory)
  (define spawned
    (spawn-process
     (with-stdout-piped
      (command "mktemp" (list "-d" "/tmp/evil-helix-99.XXXXXX")))))
  (and (Ok? spawned)
       (let ([output (wait->stdout (Ok->value spawned))])
         (and (Ok? output) (trim (Ok->value output))))))

(define (nn-current-context)
  (define view-id (editor-focus))
  (define doc-id (editor->doc-id view-id))
  (list view-id doc-id (editor->text doc-id) (editor-document->path doc-id)))

(define (nn-active-count)
  (length (hash-values->list *ninety-nine-requests*)))

;; ---------------------------------------------------------------------------
;; Range capture and Tree-sitter function discovery

(define (nn-current-range)
  (define context (nn-current-context))
  (define primary
    (helix.static.selection->primary-range
     (helix.static.current-selection-object)))
  (NinetyNineRange
   (list-ref context 1)
   (list-ref context 0)
   (helix.static.range->from primary)
   (helix.static.range->to primary)))

(define (nn-valid-range? range)
  (and range (< (NinetyNineRange-start range) (NinetyNineRange-end range))))

(define (nn-capture-visual!)
  (define range (nn-current-range))
  (when (nn-valid-range? range)
    (set! *ninety-nine-last-visual* range))
  range)

(define (nn-smallest-containing-node nodes byte)
  (foldl
   (lambda (node best)
     (define start (tsnode-start-byte node))
     (define end (tsnode-end-byte node))
     (if (and (<= start byte)
              (< byte end)
              (or (not best)
                  (< (- end start)
                     (- (tsnode-end-byte best) (tsnode-start-byte best)))))
         node
         best))
   #f
   nodes))

(define (nn-containing-function-range)
  (define context (nn-current-context))
  (define view-id (list-ref context 0))
  (define doc-id (list-ref context 1))
  (define rope (list-ref context 2))
  (define lang-value (editor-document->language doc-id))
  (define lang (if (string? lang-value) lang-value ""))
  (define query-source (hash-try-get NINETY-NINE-FUNCTION-QUERIES lang))
  (cond
    [(not query-source)
     (set-error! (string-append "99: unsupported function language: " lang))
     #f]
    [else
     (define cursor (cursor-position))
     (define byte (text.rope-char->byte rope cursor))
     (define query-result (query-document NINETY-NINE-QUERY-LOADER doc-id))
     (cond
       [(not query-result)
        (set-error! "99: no Tree-sitter syntax tree for this document")
        #f]
       [else
        (define captures
          (tsmatch-capture query-result "context.function"))
        (define function-node
          (and captures (nn-smallest-containing-node captures byte)))
        (if function-node
            (NinetyNineRange
             doc-id
             view-id
             (text.rope-byte->char rope (tsnode-start-byte function-node))
             (text.rope-byte->char rope (tsnode-end-byte function-node)))
            (begin
              (set-error! "99: cursor is not inside a supported function")
              #f))])]))

;; ---------------------------------------------------------------------------
;; Track active ranges through document edits (the Steel equivalent of 99's
;; extmarks). A document-changed event provides the old Rope; one common
;; prefix/suffix diff is sufficient to map both sticky range boundaries.

(define (nn-common-prefix old new)
  (define limit (min (string-length old) (string-length new)))
  (let loop ([index 0])
    (if (and (< index limit)
             (equal? (string-ref old index) (string-ref new index)))
        (loop (+ index 1))
        index)))

(define (nn-common-suffix old new prefix)
  (define old-length (string-length old))
  (define new-length (string-length new))
  (define limit (min (- old-length prefix) (- new-length prefix)))
  (let loop ([count 0])
    (if (and (< count limit)
             (equal? (string-ref old (- old-length count 1))
                     (string-ref new (- new-length count 1))))
        (loop (+ count 1))
        count)))

(define (nn-map-position position old-start old-end new-end after-sticky?)
  (cond
    [(< position old-start) position]
    [(and (= old-start old-end) (= position old-start))
     (if after-sticky? new-end old-start)]
    [(= position old-end) new-end]
    [(> position old-end) (+ position (- new-end old-end))]
    [after-sticky? new-end]
    [else old-start]))

(define (nn-track-document-change doc-id _old-rope)
  (define new-rope (editor->text doc-id))
  (define new (text.rope->string new-rope))
  (for-each
   (lambda (request)
     (when (and (equal? doc-id (NinetyNineRequest-doc-id request))
                (not (NinetyNineRequest-cancelled request)))
       ;; Hook callbacks are queued. Compare against the last snapshot mapped
       ;; for this request, not the event's potentially stale old Rope, so a
       ;; burst of edits is transformed exactly once.
       (define old (NinetyNineRequest-snapshot request))
       (unless (equal? old new)
         (define prefix (nn-common-prefix old new))
         (define suffix (nn-common-suffix old new prefix))
         (define old-end (- (string-length old) suffix))
         (define new-end (- (string-length new) suffix))
         (define mapped-start
           (nn-map-position (NinetyNineRequest-start request)
                            prefix old-end new-end #t))
         (define mapped-end
           (nn-map-position (NinetyNineRequest-end request)
                            prefix old-end new-end #f))
         (set-NinetyNineRequest-start! request (min mapped-start mapped-end))
         (set-NinetyNineRequest-end! request (max mapped-start mapped-end))
         (set-NinetyNineRequest-snapshot! request new))))
   (hash-values->list *ninety-nine-requests*)))

;; ---------------------------------------------------------------------------
;; Request lifecycle

(define (nn-remove-request! request)
  (set! *ninety-nine-requests*
        (hash-remove *ninety-nine-requests* (NinetyNineRequest-id request))))

(define (nn-reap request)
  (with-handler (lambda (_) #f) (wait (NinetyNineRequest-child request))))

(define (nn-finish-request request)
  ;; A cancelled/removed request can still have one already-queued poll.
  (when (hash-try-get *ninety-nine-requests* (NinetyNineRequest-id request))
    (nn-reap request)
    (nn-remove-request! request)
    (define directory (NinetyNineRequest-directory request))
    (define status (trim (or (nn-read-file (string-append directory "/status")) "error")))
    (cond
      [(NinetyNineRequest-cancelled request) void]
      [(equal? status "ok")
       (define response (or (nn-read-file (string-append directory "/response")) ""))
       (define changed
         (helix.static.replace-document-range!
          (NinetyNineRequest-doc-id request)
          (NinetyNineRequest-view-id request)
          (NinetyNineRequest-start request)
          (NinetyNineRequest-end request)
          response))
       (if changed
           (set-status! (string-append "99: applied response ("
                                       (number->string (nn-active-count)) " active)"))
           (set-error! "99: original document/range is no longer available"))]
      [else
       (define error-text
         (trim (or (nn-read-file (string-append directory "/error"))
                   "provider request failed")))
       (set-error! (string-append "99: " error-text))])
    (nn-delete-directory directory)))

(define (nn-poll-request request)
  (when (hash-try-get *ninety-nine-requests* (NinetyNineRequest-id request))
    (if (nn-read-file (string-append (NinetyNineRequest-directory request) "/status"))
        (nn-finish-request request)
        (enqueue-thread-local-callback-with-delay
         NINETY-NINE-POLL-MS
         (lambda () (nn-poll-request request))))))

(define (nn-start-request mode range directions)
  (when (and range (nn-valid-range? range))
    (define context (nn-current-context))
    (define current-doc-id (list-ref context 1))
    (cond
      [(not (equal? current-doc-id (NinetyNineRange-doc-id range)))
       (set-error! "99: captured range belongs to another document")]
      [(not (list-ref context 3))
       (set-error! "99: current buffer has no file path")]
      [(not (nn-read-file NINETY-NINE-HELPER))
       (set-error! (string-append "99: provider helper is missing: " NINETY-NINE-HELPER))]
      [else
       (define directory (nn-make-temp-directory))
       (if (not directory)
           (set-error! "99: could not create request directory")
           (begin
             (set! *ninety-nine-next-id* (+ *ninety-nine-next-id* 1))
             (define document (text.rope->string (list-ref context 2)))
             (nn-write-file (string-append directory "/document") document)
             (nn-write-file (string-append directory "/directions") directions)
             (define command-builder
               (command
                NINETY-NINE-HELPER
                (list directory
                      NINETY-NINE-MODEL
                      (helix.static.get-helix-cwd)
                      (list-ref context 3)
                      mode
                      (number->string (NinetyNineRange-start range))
                      (number->string (NinetyNineRange-end range)))))
             (define spawned (spawn-process command-builder))
             (if (not (Ok? spawned))
                 (begin
                   (nn-delete-directory directory)
                   (set-error! "99: could not start provider helper"))
                 (let ([request
                        (NinetyNineRequest
                         *ninety-nine-next-id*
                         (NinetyNineRange-doc-id range)
                         (NinetyNineRange-view-id range)
                         (list-ref context 3)
                         mode
                         (NinetyNineRange-start range)
                         (NinetyNineRange-end range)
                         document
                         (Ok->value spawned)
                         directory
                         #f)])
                   (set! *ninety-nine-requests*
                         (hash-insert *ninety-nine-requests*
                                      (NinetyNineRequest-id request)
                                      request))
                   (set-status! (string-append "99: "
                                               (if (equal? mode "function")
                                                   "Loading function"
                                                   "Implementing selection")
                                               "..."))
                   (nn-poll-request request)))))])))

(define (nn-kill-provider request)
  ;; The helper gives Claude a Linux parent-death signal, so killing this child
  ;; also terminates the provider without relying on a possibly stale PID.
  (with-handler
   (lambda (_) #f)
   (subprocess-kill (NinetyNineRequest-child request))))

(define (nn-cancel-request! request)
  (set-NinetyNineRequest-cancelled! request #t)
  (nn-kill-provider request)
  (nn-remove-request! request)
  (nn-delete-directory (NinetyNineRequest-directory request)))

;; ---------------------------------------------------------------------------
;; Public commands

(define (ninety-nine-fill-in-function)
  (define range (nn-containing-function-range))
  (when range (nn-start-request "function" range "")))

(define (ninety-nine-fill-in-function-prompt)
  (define range (nn-containing-function-range))
  (when range
    (push-component!
     (prompt-with-completion
      "99 function directions: "
      (completion-rule-candidates (helix.static.get-helix-cwd))
      (lambda (directions)
        (nn-start-request "function" range directions))))))

(define (ninety-nine-visual)
  (define range (nn-capture-visual!))
  (if (nn-valid-range? range)
      (nn-start-request "visual" range "")
      (set-error! "99: visual selection is empty")))

(define (ninety-nine-visual-prompt)
  (define current (nn-current-range))
  (define range
    (if (and (equal? (editor-mode) (string->editor-mode "select"))
             (nn-valid-range? current))
        (begin (set! *ninety-nine-last-visual* current) current)
        *ninety-nine-last-visual*))
  (if (not (nn-valid-range? range))
      (set-error! "99: no previous visual selection")
      (push-component!
       (prompt-with-completion
        "99 selection directions: "
        (completion-rule-candidates (helix.static.get-helix-cwd))
        (lambda (directions)
          (nn-start-request "visual" range directions))))))

(define (ninety-nine-stop-all-requests)
  (define requests (hash-values->list *ninety-nine-requests*))
  ;; Clear first so already-queued completion callbacks become no-ops.
  (set! *ninety-nine-requests* (hash))
  (for-each
   (lambda (request)
     (set-NinetyNineRequest-cancelled! request #t)
     (nn-kill-provider request)
     (nn-delete-directory (NinetyNineRequest-directory request)))
   requests)
  (set-status! (string-append "99: stopped " (number->string (length requests)) " request(s)")))

(define (nn-on-selection-change _view-id)
  (when (equal? (editor-mode) (string->editor-mode "select"))
    (nn-capture-visual!)))

(define (nn-on-document-closed event)
  (define closed-id (doc-closed-id event))
  (for-each
   (lambda (request)
     (when (equal? closed-id (NinetyNineRequest-doc-id request))
       (nn-cancel-request! request)))
   (hash-values->list *ninety-nine-requests*)))

(define (setup-ninety-nine!)
  (unless *ninety-nine-setup?*
    (set! *ninety-nine-setup?* #t)
    (register-hook 'selection-did-change nn-on-selection-change)
    (register-hook 'document-changed nn-track-document-change)
    (register-hook 'document-closed nn-on-document-closed)))
