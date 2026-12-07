;; autosnippets.scm
;;
;; Automatically expanded snippets for Helix (steel plugin system),
;; feature-compatible with a LuaSnip autosnippet setup:
;;
;;   * plain and prev-char-class triggers (LuaSnip's `([^%a])trig` patterns)
;;   * trailing-capture triggers (LuaSnip's `trig([%w])` patterns)
;;   * conditions: line-begin, math zone / text (treesitter), tikzpicture
;;   * tabstops: `$0` = first cursor position, `<++>` = later jump markers
;;   * visual capture: `<VISUAL>` (first field) / `<VISUAL+>` (later field)
;;   * first-field mirrors: `<@>` is resolved when leaving the first field
;;   * manual snippets (LuaSnip's non-auto snippets) expand via :snippet-expand
;;
;; Registration:
;;
;;   (snip! langs trigger body opt ...)
;;
;;   langs   - language name, or list of names, as in languages.toml
;;   trigger - the literal text that fires the snippet
;;   body    - string with optional `$0` and `<++>` markers, or a function
;;             (lambda (captures) string) for trailing-capture triggers
;;   opts    - symbols:
;;     'manual        expand only via :snippet-expand (default: automatic)
;;     'line-begin    only at start of line (only whitespace before trigger)
;;     'math          only inside a math zone (latex/markdown, treesitter)
;;     'text          only outside a math zone
;;     'tikz          only inside a tikzpicture environment
;;     'no-word       no word-boundary check (LuaSnip wordTrig=false)
;;     'not-letter    prev char must not be a letter          ([^%a])
;;     'not-lower     prev char must not be lowercase         ([^%l])
;;     'not-bs        prev char must not be a backslash       ([^%\])
;;     'not-letter-bs prev char must not be letter/backslash  ([^%a%\])
;;     'alnum-close   prev char must be alnum or ) ] }        ([%w%)%]%}])
;;     'letter-close  prev char must be letter or ) ] }       ([%a%)%]%}])
;;     'tail-alnum    trigger is followed by one alnum char, passed to the
;;                    body function as a capture               (trig([%w]))

(require "helix/editor.scm")
(require "helix/misc.scm")
(require "helix/treesitter.scm")
(require (prefix-in helix.static. "helix/static.scm"))
(require-builtin helix/core/text as text.)

(provide setup-autosnippets!
         autosnippet!
         snip!
         snippet-jump
         snippet-jump-backward
         snippet-jump-or-tab
         snippet-expand
         snippet-store-selection
         autosnippets-enable
         autosnippets-disable
         autosnippets-toggle)

(define MARKER "<++>")
(define VISUAL "<VISUAL>")
(define VISUAL-NEXT "<VISUAL+>")
(define MIRROR "<@>")

(struct Snip (trig tail prev cnd body auto))

;; lang name -> list of Snip, newest first (ties resolved oldest-first)
(define *snippets* (hash))
(define *enabled* #t)
(define *expanding* #f)
(define *stored-selection* #f)
(define *mirror-start* #f)
(define *mirror-doc-id* #f)
(define *jump-history* '())
(define *jump-forward* '())

;; ---------------------------------------------------------------------------
;; Registration

(define (add-snip! lang s)
  (define existing (or (hash-try-get *snippets* lang) '()))
  (set! *snippets* (hash-insert *snippets* lang (cons s existing))))

;; Every snippet with tabstops gets a final jump point at its end (LuaSnip's
;; implicit i(0)), so after filling the stops one more jump continues typing
;; after the snippet. Bodies already ending in a stop are left alone: the
;; cursor (or last jump) already lands at the end there.
(define (with-exit-marker body)
  (if (and (string? body)
           (or (string-contains? body "$0")
               (string-contains? body MARKER)
               (string-contains? body VISUAL)
               (string-contains? body VISUAL-NEXT))
           (not (ends-with? body "$0"))
           (not (ends-with? body MARKER)))
      (string-append body MARKER)
      body))

(define (snip! langs trig body-raw . opts)
  (define body (with-exit-marker body-raw))
  (define lang-list (if (list? langs) langs (list langs)))
  (define tail (if (member 'tail-alnum opts) 'alnum #f))
  (define prev
    (cond
      [(member 'no-word opts) #f]
      [(member 'not-letter opts) 'not-letter]
      [(member 'not-lower opts) 'not-lower]
      [(member 'not-bs opts) 'not-bs]
      [(member 'not-letter-bs opts) 'not-letter-bs]
      [(member 'alnum-close opts) 'alnum-close]
      [(member 'letter-close opts) 'letter-close]
      [else 'word]))
  (define cnd
    (cond
      [(member 'line-begin opts) 'line-begin]
      [(member 'math opts) 'math]
      [(member 'text opts) 'text]
      [(member 'tikz opts) 'tikz]
      [else #f]))
  (define auto (not (member 'manual opts)))
  (for-each (lambda (lang) (add-snip! lang (Snip trig tail prev cnd body auto)))
            lang-list))

;;@doc
;; Backwards-compatible simple registration: word-boundary autosnippet.
;; (autosnippet! trigger body [langs])
(define (autosnippet! trig body . langs)
  (define lang-list
    (cond
      [(null? langs) (list "*")]
      [(list? (car langs)) (car langs)]
      [else (list (car langs))]))
  (apply snip! (list lang-list trig body)))

;; ---------------------------------------------------------------------------
;; Character classes

(define (char-in? c chars) (string-contains? chars (list->string (list c))))
(define (word-char? c) (char-in? c "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"))
(define (letter? c) (char-in? c "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"))
(define (lower? c) (char-in? c "abcdefghijklmnopqrstuvwxyz"))
(define (alnum? c) (char-in? c "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"))
(define (close-delim? c) (char-in? c ")]}"))
(define (backslash? c) (equal? c #\\))

;; prev-char check; c is the char before the matched trigger, or #f at
;; buffer/line start
(define (prev-ok? spec c trig)
  (cond
    [(not spec) #t]
    [(eq? spec 'word)
     ;; boundary only matters when the trigger itself starts with a word char
     (or (not (word-char? (string-ref trig 0)))
         (not c)
         (not (word-char? c)))]
    [(eq? spec 'not-letter) (or (not c) (not (letter? c)))]
    [(eq? spec 'not-lower) (or (not c) (not (lower? c)))]
    [(eq? spec 'not-bs) (or (not c) (not (backslash? c)))]
    [(eq? spec 'not-letter-bs) (or (not c) (not (or (letter? c) (backslash? c))))]
    [(eq? spec 'alnum-close) (and c (or (alnum? c) (close-delim? c)))]
    [(eq? spec 'letter-close) (and c (or (letter? c) (close-delim? c)))]
    [else #f]))

;; ---------------------------------------------------------------------------
;; Trigger matching (textual part; conditions are checked separately)
;;
;; Returns (match-len . captures) or #f. `before` is the text just before the
;; cursor; `before-start` tells whether `before` begins at the start of the
;; document/line context (i.e. there is nothing before it).

(define (try-match s before before-full?)
  (define trig (Snip-trig s))
  (define bl (string-length before))
  (define tl (string-length trig))
  (cond
    [(Snip-tail s)
     ;; trigger + one alnum char (the capture)
     (and (> bl tl)
          (alnum? (string-ref before (- bl 1)))
          (suffix-at? before trig (- bl 1))
          (let ([pc (prev-char before (- bl tl 1) before-full?)])
            (and (prev-ok? (Snip-prev s) pc trig)
                 (cons (+ tl 1) (list (substring before (- bl 1) bl))))))]
    [else
     (and (>= bl tl)
          (suffix-at? before trig bl)
          (let ([pc (prev-char before (- bl tl) before-full?)])
            (and (prev-ok? (Snip-prev s) pc trig)
                 (cons tl '()))))]))

;; does `s` end with `pat` when truncated to length `end`?
(define (suffix-at? s pat end)
  (define pl (string-length pat))
  (and (>= end pl) (equal? (substring s (- end pl) end) pat)))

;; char before index idx in `before`, or #f when out of range. When `before`
;; is a truncated slice (not full context), out-of-range means unknown - we
;; keep enough context (max trigger len + 1) that this only happens at the
;; start of the document, where #f is the right answer anyway.
(define (prev-char before idx full?)
  (if (> idx 0) (string-ref before (- idx 1)) #f))

;; ---------------------------------------------------------------------------
;; Conditions

(define (line-begin? rope pos match-len)
  (define line-idx (text.rope-char->line rope pos))
  (define line-start (text.rope-line->char rope line-idx))
  (define prefix-end (- pos match-len))
  (and (>= prefix-end line-start)
       (equal? "" (trim (text.rope->string (text.rope->slice rope line-start prefix-end))))))

(define MATH-KINDS '("displayed_equation" "inline_formula" "math_environment"))

(define (find-latex-tree trees)
  (cond
    [(not (list? trees)) #f]
    [(null? trees) #f]
    [(equal? "latex" (tstree->language (car trees))) (car trees)]
    [else (find-latex-tree (cdr trees))]))

(define (math-walk node default)
  (cond
    [(not node) default]
    [(equal? (tsnode-kind node) "text_mode") #f]
    [(member (tsnode-kind node) MATH-KINDS) #t]
    [else (math-walk (tsnode-parent node) default)]))

;; In a latex document: inside a math node. In markdown: inside the injected
;; latex layer ($...$ / $$...$$), unless in \text{...}.
(define (in-mathzone? doc-id lang rope pos)
  (define byte-hi (text.rope-char->byte rope pos))
  (define byte-lo (if (> pos 0) (text.rope-char->byte rope (- pos 1)) byte-hi))
  (define latex-tree (find-latex-tree (document->layers-byte-range doc-id byte-lo byte-hi)))
  (cond
    [(not latex-tree) #f]
    [else
     (define node (tsnode-named-descendant-byte-range (tstree->root latex-tree) byte-lo byte-hi))
     ;; inside an injected latex layer (markdown math) default to math;
     ;; in a root latex document default to text
     (math-walk node (not (equal? lang "latex")))]))

(define (substring-index-from s needle from)
  (define n (string-length needle))
  (define m (string-length s))
  (define (loop i)
    (cond
      [(> (+ i n) m) #f]
      [(equal? (substring s i (+ i n)) needle) i]
      [else (loop (+ i 1))]))
  (loop from))

(define (substring-index s needle) (substring-index-from s needle 0))

(define (last-index-of s needle)
  (define (loop from best)
    (define idx (substring-index-from s needle from))
    (if idx (loop (+ idx 1) idx) best))
  (loop 0 #f))

(define (replace-token s token replacement)
  (let loop ([rest s] [acc ""])
    (define idx (substring-index rest token))
    (if idx
        (loop (substring rest (+ idx (string-length token)) (string-length rest))
              (string-append acc (substring rest 0 idx) replacement))
        (string-append acc rest))))

(define (resolve-visual body)
  (define has-visual
    (or (string-contains? body VISUAL) (string-contains? body VISUAL-NEXT)))
  (if (not has-visual)
      body
      (let* ([selected (and *stored-selection* *stored-selection*)]
             [first (if selected selected "$0")]
             [later (if selected selected MARKER)]
             [resolved (replace-token (replace-token body VISUAL first)
                                      VISUAL-NEXT later)])
        (set! *stored-selection* #f)
        resolved)))

(define (in-tikz? rope pos)
  (define before (text.rope->string (text.rope->slice rope 0 pos)))
  (define b (last-index-of before "\\begin{tikzpicture}"))
  (and b
       (let ([e (last-index-of before "\\end{tikzpicture}")])
         (or (not e) (> b e)))))

;; condition check with a per-keystroke cache for the (expensive) math lookup
(define (make-condition-checker doc-id lang rope pos)
  (define math-state 'unknown)
  (define (math?)
    (when (eq? math-state 'unknown)
      (set! math-state (in-mathzone? doc-id lang rope pos)))
    math-state)
  (lambda (cnd match-len)
    (cond
      [(not cnd) #t]
      [(eq? cnd 'line-begin) (line-begin? rope pos match-len)]
      [(eq? cnd 'math) (math?)]
      [(eq? cnd 'text) (not (math?))]
      [(eq? cnd 'tikz) (in-tikz? rope pos)]
      [else #f])))

;; ---------------------------------------------------------------------------
;; Expansion

(define (repeat! n f)
  (when (> n 0)
    (f)
    (repeat! (- n 1) f)))

(define (max-trigger-len snips)
  (foldl (lambda (s m) (max m (+ 2 (string-length (Snip-trig s))))) 0 snips))

;; auto-pair cleanup: if the trigger contains an opening pair char and the
;; matching closer sits right after the cursor, it was almost certainly
;; auto-inserted - remove it together with the trigger
(define PAIR-OPEN "([{\"'`")
(define (pair-close c)
  (cond
    [(equal? c #\() #\)]
    [(equal? c #\[) #\]]
    [(equal? c #\{) #\}]
    [else c]))

(define (any-char? f lst)
  (cond
    [(null? lst) #f]
    [(f (car lst)) #t]
    [else (any-char? f (cdr lst))]))

(define (stray-closer? trig rope pos)
  (and (< pos (text.rope-len-chars rope))
       (let ([next (text.rope-char-ref rope pos)])
         (any-char? (lambda (c) (and (char-in? c PAIR-OPEN) (equal? next (pair-close c))))
                    (string->list trig)))))

(define (indent-continuations body indent)
  (if (equal? indent "")
      body
      (let loop ([acc ""] [rest body])
        (define idx (substring-index rest "\n"))
        (if idx
            (loop (string-append acc (substring rest 0 (+ idx 1)) indent)
                  (substring rest (+ idx 1) (string-length rest)))
            (string-append acc rest)))))

(define (expand! s match-len captures rope pos)
  (define raw (Snip-body s))
  (define body0
    (resolve-visual (if (procedure? raw) (raw captures) raw)))
  (define mirrored? (string-contains? body0 MIRROR))
  ;; re-indent multi-line line-begin snippets to the current indentation
  (define body
    (if (and (eq? (Snip-cnd s) 'line-begin) (string-contains? body0 "\n"))
        (let* ([line-idx (text.rope-char->line rope pos)]
               [line-start (text.rope-line->char rope line-idx)]
               [indent (text.rope->string (text.rope->slice rope line-start (- pos match-len)))])
          (indent-continuations body0 indent))
        body0))
  (define idx (substring-index body "$0"))
  (define pre (if idx (substring body 0 idx) body))
  (define post (if idx (substring body (+ idx 2) (string-length body)) ""))
  (set! *expanding* #t)
  (when (stray-closer? (Snip-trig s) rope pos)
    (helix.static.delete_char_forward))
  (repeat! match-len helix.static.delete_char_backward)
  (helix.static.insert_string (string-append pre post))
  (when (> (string-length post) 0)
    (if (string-contains? post "\n")
        ;; move_char_left does not cross line boundaries, so for multi-line
        ;; tails jump the primary cursor to the absolute position instead
        (let ([target (- (cursor-position) (string-length post))])
          (helix.static.set-current-selection-object!
           (helix.static.range->selection (helix.static.range target target))))
        (repeat! (string-length post) helix.static.move_char_left)))
  (define field-position (cursor-position))
  (set! *jump-history* (list field-position))
  (set! *jump-forward* '())
  (if mirrored?
      (begin
        (set! *mirror-start* field-position)
        (set! *mirror-doc-id* (editor->doc-id (editor-focus))))
      (begin
        (set! *mirror-start* #f)
        (set! *mirror-doc-id* #f)))
  (set! *expanding* #f))

;; ---------------------------------------------------------------------------
;; Matching driver

(define (snippets-for lang)
  (or (hash-try-get *snippets* lang) '()))

;; best = longest match among candidates that pass their condition;
;; scanning newest-first with >= so the earliest registered wins ties
(define (find-best snips before cond-ok?)
  (foldl (lambda (s best)
           (define m (try-match s before #f))
           (if (and m
                    (or (not best) (>= (car m) (car (cdr best))))
                    (cond-ok? (Snip-cnd s) (car m)))
               (list s (car m) (cdr m))
               best))
         #f
         snips))

(define (current-context)
  (define doc-id (editor->doc-id (editor-focus)))
  (define lang (editor-document->language doc-id))
  (list doc-id (if (string? lang) lang "") (editor->text doc-id) (cursor-position)))

(define (run-snippets auto-only? typed-char)
  (define ctx (current-context))
  (define doc-id (list-ref ctx 0))
  (define lang (list-ref ctx 1))
  (define rope (list-ref ctx 2))
  (define pos (list-ref ctx 3))
  (define all (append (snippets-for lang) (snippets-for "*")))
  (define snips
    (if auto-only? (filter (lambda (s) (Snip-auto s)) all) (filter (lambda (s) (not (Snip-auto s))) all)))
  (unless (null? snips)
    (define start (max 0 (- pos (max-trigger-len snips))))
    (define before (text.rope->string (text.rope->slice rope start pos)))
    ;; on auto expansion the slice must end with the char that was just
    ;; typed, otherwise our idea of the cursor position is off
    (when (or (not typed-char)
              (ends-with? before (list->string (list typed-char))))
      (define cond-ok? (make-condition-checker doc-id lang rope pos))
      (define best (find-best snips before cond-ok?))
      (when best
        (expand! (list-ref best 0) (list-ref best 1) (list-ref best 2) rope pos)))))

(define (handle-post-insert-char char)
  (when (and *enabled* (not *expanding*))
    (run-snippets #t char)))

;; ---------------------------------------------------------------------------
;; Commands

;;@doc
;; Store the visual selection for the next snippet's `<VISUAL>` field, delete
;; it, and enter insert mode. This is LuaSnip's `store_selection_keys = <Tab>`
;; workflow.
(define (snippet-store-selection)
  (define selected (helix.static.current-highlighted-text!))
  (if (equal? "" selected)
      (set-error! "snippet selection is empty")
      (begin
        (set! *stored-selection* selected)
        (helix.static.delete_selection)
        (helix.static.insert_mode))))

;;@doc
;; Expand a manual (non-auto) snippet whose trigger ends at the cursor.
(define (snippet-expand)
  (run-snippets #f #f))

;; jump to the next marker; returns #t when a marker was found
(define (mirror-indices text)
  (let loop ([from 0] [found '()])
    (define tail (substring text from (string-length text)))
    (define relative (substring-index tail MIRROR))
    (if relative
        (let ([absolute (+ from relative)])
          (loop (+ absolute (string-length MIRROR)) (cons absolute found)))
        found)))

(define (resolve-mirrors!)
  (when (and *mirror-start* *mirror-doc-id*)
    (define doc-id (editor->doc-id (editor-focus)))
    (when (equal? doc-id *mirror-doc-id*)
      (define rope (editor->text doc-id))
      (define end (cursor-position))
      (when (>= end *mirror-start*)
        (define value
          (text.rope->string (text.rope->slice rope *mirror-start* end)))
        ;; `mirror-indices` is newest-first, so replacements run from the end
        ;; of the document and do not invalidate earlier indices.
        (for-each
         (lambda (idx)
           (helix.static.replace-document-range!
            doc-id (editor-focus) idx (+ idx (string-length MIRROR)) value))
         (mirror-indices (text.rope->string rope))))))
  (set! *mirror-start* #f)
  (set! *mirror-doc-id* #f))

(define (jump-to-position target)
  (helix.static.set-current-selection-object!
   (helix.static.range->selection (helix.static.range target target)))
  (helix.static.insert_mode))

(define (remember-current-jump-position!)
  (when (pair? *jump-history*)
    (set! *jump-history*
          (cons (cursor-position) (cdr *jump-history*)))))

(define (try-snippet-jump)
  (remember-current-jump-position!)
  (resolve-mirrors!)
  (if (pair? *jump-forward*)
      (let ([target (car *jump-forward*)])
        (set! *jump-forward* (cdr *jump-forward*))
        (set! *jump-history* (cons target *jump-history*))
        (jump-to-position target)
        #t)
      (try-new-snippet-jump)))

(define (try-new-snippet-jump)
  (define doc-id (editor->doc-id (editor-focus)))
  (define rope (editor->text doc-id))
  (define pos (cursor-position))
  (define full (text.rope->string rope))
  (define idx
    (or (substring-index-from full MARKER pos)
        (substring-index full MARKER)))
  (if idx
      (begin
        (helix.static.set-current-selection-object!
         (helix.static.range->selection (helix.static.range idx (+ idx (string-length MARKER)))))
        (helix.static.delete_selection)
        (helix.static.insert_mode)
        (set! *jump-history* (cons (cursor-position) *jump-history*))
        (set! *jump-forward* '())
        #t)
      #f))

;;@doc
;; Jump to the next <++> marker, remove it, and enter insert mode.
;; Searches forward from the cursor, wrapping around at the end.
(define (snippet-jump)
  (unless (try-snippet-jump)
    (set-status! "no <++> marker in buffer")))

;;@doc
;; Jump to the previous field position in the active snippet (`C-b` in the
;; Neovim LuaSnip setup).
(define (snippet-jump-backward)
  (remember-current-jump-position!)
  (resolve-mirrors!)
  (if (pair? (cdr *jump-history*))
      (let ([current (car *jump-history*)]
            [previous (car (cdr *jump-history*))])
        (set! *jump-history* (cdr *jump-history*))
        (set! *jump-forward* (cons current *jump-forward*))
        (jump-to-position previous))
      (set-status! "no previous snippet field")))

;;@doc
;; Like snippet-jump, but inserts a tab when there is no <++> marker in
;; the buffer - suitable for binding to tab / C-i in insert mode.
(define (snippet-jump-or-tab)
  (unless (try-snippet-jump)
    (helix.static.insert_tab)))

;;@doc
;; Start listening for autosnippet triggers. Call once from init.scm,
;; after registering snippets (hooks cannot be unregistered; use
;; :autosnippets-toggle to turn expansion off at runtime).
(define (setup-autosnippets!)
  (register-hook 'post-insert-char handle-post-insert-char))

;;@doc
;; Enable autosnippet expansion
(define (autosnippets-enable)
  (set! *enabled* #t)
  (set-status! "autosnippets: enabled"))

;;@doc
;; Disable autosnippet expansion
(define (autosnippets-disable)
  (set! *enabled* #f)
  (set-status! "autosnippets: disabled"))

;;@doc
;; Toggle autosnippet expansion on/off
(define (autosnippets-toggle)
  (if *enabled* (autosnippets-disable) (autosnippets-enable)))
