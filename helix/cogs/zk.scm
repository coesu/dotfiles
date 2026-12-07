;; zk.scm
;;
;; Zettelkasten note-taking for Helix, a port of the zk-nvim keymaps from the
;; Neovim config. Talks to the `zk` CLI (https://github.com/zk-org/zk) the same
;; way zk-nvim does, and browses notes by title in Helix's native picker.
;;
;; The `zk` CLI finds the notebook on its own via $ZK_NOTEBOOK_DIR (or the
;; notebook enclosing the current file), so these commands work from anywhere.
;;
;; Commands (also usable as :typed-commands):
;;   zk-new [title...]  create a note (prompts for a title when called with no
;;                      args, e.g. from a keybinding) and open it
;;   zk-journal         create/open today's journal note (dir "journal")
;;   zk-notes           picker over all notes, most-recently-modified first
;;   zk-tag [tag...]    picker over notes carrying a tag (prompts when no arg)
;;   zk-grep [query...] full-text search notes, picker over matches (prompts)
;;   zk-orphans         picker over notes nothing links to
;;   zk-literature      create/open a literature note from a Zotero entry
;;   zk-open-pdf        open the current literature note's `pdf` frontmatter
;;
;; The picker shows note *titles* and opens the corresponding file. Helix's
;; built-in `picker` can only display and open a path, so the browsing commands
;; use a small custom list component (see below) rendered over note titles.

;; `command`, `spawn-process`, `with-stdout-piped`, `wait->stdout`, `Ok?` and
;; `Ok->value` come from the steel prelude (steel/process, steel/core/result),
;; so they're available unprefixed.
(require (prefix-in helix. "helix/commands.scm"))
(require (prefix-in helix.static. "helix/static.scm")) ;; insert_string
(require "helix/misc.scm") ;; push-component!, set-status!, set-error!, enqueue-thread-local-callback
(require "helix/editor.scm") ;; editor-focus, editor->doc-id, editor-document->path
(require "helix/keymaps.scm") ;; document-specific notebook keymaps
(require-builtin helix/core/text as text.)
;; `picker/labeled`, `picker/labeled-select`, and `picker/labeled-choice` are
;; global builtins added to the Steel engine (see helix-term/.../steel/mod.rs):
;; the real built-in Picker
;; (fuzzy match, native syntax-highlighted preview) with a display label that
;; differs from the path that gets opened / passed to a callback.

(provide zk-new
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
         setup-zk-notebook-keymaps!)

(define *zk-notebook-keymaps-setup?* #f)
(define ZK-NOTEBOOK-KEYMAP "zk-notebook")

;; ---------------------------------------------------------------------------
;; Running the zk CLI

;; Run a command with the given argument list, returning stdout as a string, or
;; #f if the process could not be spawned or exited without usable output.
(define (process-capture program args)
  (define spawned (spawn-process (with-stdout-piped (command program args))))
  (and (Ok? spawned)
       (let ([out (wait->stdout (Ok->value spawned))])
         (and (Ok? out) (Ok->value out)))))

;; Capture stdout while feeding exact input through a file-backed stdin. This
;; avoids shell quoting and supports `zk new --interactive` for content notes.
(define (process-capture-with-input program args input)
  (define temp-output (process-capture "mktemp" (list "/tmp/evil-helix-zk.XXXXXX")))
  (and temp-output
       (let* ([temp (trim temp-output)]
              [output-port (open-output-file temp #:exists 'truncate)])
         (write-string input output-port)
         (close-output-port output-port)
         (define input-port (open-input-file temp))
         (define spawned
           (spawn-process
            (with-stdout-piped
             (with-stdin (command program args) input-port))))
         (define result
           (and (Ok? spawned)
                (let ([out (wait->stdout (Ok->value spawned))])
                  (and (Ok? out) (Ok->value out)))))
         (process-capture "rm" (list "-f" "--" temp))
         result)))

(define (zk-capture args)
  (process-capture "zk" args))

;; Separator between the title and path fields in a `zk list --format` line.
;; Chosen to be vanishingly unlikely to appear in a title or path.
(define ZK-SEP "::zksep::")

(define (zk-basename path)
  (let ([parts (split-many path "/")])
    (if (null? parts) path (list-ref parts (- (length parts) 1)))))

;; Parse a two-field separator-delimited line into a pair.
(define (zk-parse-pair-line line)
  (if (equal? "" (trim line))
      #f
      (let ([parts (split-many line ZK-SEP)])
        (if (>= (length parts) 2)
            (cons (trim (list-ref parts 0)) (trim (list-ref parts 1)))
            #f))))

(define (zk-substring-index s needle)
  (let loop ([i 0])
    (cond
      [(> (+ i (string-length needle)) (string-length s)) #f]
      [(equal? (substring s i (+ i (string-length needle))) needle) i]
      [else (loop (+ i 1))])))

(define (zk-strip-heading lead)
  (let loop ([s (trim lead)])
    (if (starts-with? s "#")
        (loop (trim (substring s 1 (string-length s))))
        s)))

(define (zk-paper-title lead)
  (let ([idx (zk-substring-index lead " — ")])
    (if idx
        (substring lead (+ idx (string-length " — ")) (string-length lead))
        lead)))

;; Parse title, lead, and path. Literature-note labels mirror zk-nvim's picker:
;; the short YAML title is followed by the paper title from the first heading.
(define (zk-parse-note-line line)
  (if (equal? "" (trim line))
      #f
      (let ([parts (split-many line ZK-SEP)])
        (if (>= (length parts) 3)
            (let* ([title (trim (list-ref parts 0))]
                   [lead (zk-strip-heading (list-ref parts 1))]
                   [path (trim (list-ref parts 2))]
                   [base-title (if (equal? "" title) (zk-basename path) title)]
                   [label (if (and (string-contains? path "/lit/")
                                   (not (equal? "" lead))
                                   (not (equal? lead base-title)))
                              (string-append base-title " — " (zk-paper-title lead))
                              base-title)])
              (cons label path))
            #f))))

;; Run `zk list ...`, returning a list of (title . path) pairs.
(define (zk-note-items extra-args)
  (define out
    (zk-capture (append (list "list" "--quiet" "--no-pager"
                              "--format" (string-append "{{title}}" ZK-SEP
                                                        "{{lead}}" ZK-SEP
                                                        "{{abs-path}}")
                              "--sort" "modified")
                        extra-args)))
  (if out
      (filter (lambda (x) x) (map zk-parse-note-line (split-many out "\n")))
      '()))

;; ---------------------------------------------------------------------------
;; Title picker
;;
;; Uses the real built-in Helix Picker via the `picker/labeled` engine
;; primitive: note titles are shown and fuzzy-matched, while the file path is
;; what gets opened and shown in the (syntax-highlighted) preview.
(define (zk-open-picker items)
  (if (null? items)
      (set-status! "zk: no matching notes")
      (push-component! (picker/labeled (map car items) (map cdr items)))))

;; ---------------------------------------------------------------------------
;; Current file + relative paths (for links)

;; Absolute path of the focused document, or #f if it has none (unsaved buffer).
(define (zk-current-path)
  (let ([p (editor-document->path (editor->doc-id (editor-focus)))])
    (if (string? p) p #f)))

(define (zk-current-directory)
  (define path (zk-current-path))
  (and path
       (let ([parts (split-many path "/")])
         (if (<= (length parts) 1)
             "/"
             (string-join (zk-drop-last parts) "/")))))

(define (zk-drop-last lst)
  (if (or (null? lst) (null? (cdr lst))) '() (cons (car lst) (zk-drop-last (cdr lst)))))

;; Path of `to-file` relative to the directory containing `from-file` (both
;; absolute), e.g. "/nb/sub/a.md" + "/nb/b.md" -> "../b.md".
(define (zk-relative-link from-file to-file)
  (let loop ([a (zk-drop-last (split-many from-file "/"))]
             [b (split-many to-file "/")])
    (if (and (pair? a) (pair? b) (equal? (car a) (car b)))
        (loop (cdr a) (cdr b))
        (string-join (append (map (lambda (_) "..") a) b) "/"))))

;; ---------------------------------------------------------------------------
;; Note creation

(define (zk-create-path title dir content)
  (define base (list "new" "--no-input" "--print-path"))
  (define interactive (if content (append base (list "--interactive")) base))
  (define with-title
    (if (equal? "" (trim title))
        interactive
        (append interactive (list "--title" title))))
  (define args (if dir (append with-title (list dir)) with-title))
  (define output
    (if content
        (process-capture-with-input "zk" args content)
        (zk-capture args)))
  (and output (not (equal? "" (trim output))) (trim output)))

(define (zk-create title dir)
  (define path (zk-create-path title dir #f))
  (if (and path (not (equal? "" (trim path))))
      (helix.open path)
      (set-error! "zk: failed to create note")))

;;@doc
;; Create a new note and open it. With arguments, they are joined into the
;; title (`:zk-new some title`). With no arguments (e.g. from a keybinding),
;; prompts for a title first.
(define (zk-new . words)
  (if (null? words)
      (push-component! (prompt "Title: " (lambda (title) (zk-create title #f))))
      (zk-create (string-join words " ") #f)))

;;@doc
;; Create/open today's journal note (in the "journal" group/dir).
(define (zk-journal)
  (zk-create "" "journal"))

;;@doc
;; Create a note in the current note's directory (not merely the notebook
;; root), matching the notebook-local Neovim `<leader>on` override.
(define (zk-new-here)
  (define directory (zk-current-directory))
  (if directory
      (push-component!
       (prompt "Title: " (lambda (title) (zk-create title directory))))
      (set-error! "zk: current buffer has no file")))

;; ---------------------------------------------------------------------------
;; Browsing / searching

;;@doc
;; Picker over all notes, most recently modified first.
(define (zk-notes)
  (zk-open-picker (zk-note-items '())))

;;@doc
;; Picker over notes carrying the given tag. Prompts for the tag when called
;; with no argument.
(define (zk-tag . words)
  (if (null? words)
      (push-component!
       (prompt "Tag: " (lambda (tag) (zk-open-picker (zk-note-items (list "--tag" tag))))))
      (zk-open-picker (zk-note-items (list "--tag" (string-join words " "))))))

;;@doc
;; Full-text search notes and open a picker over the matches. Prompts for the
;; query when called with no argument.
(define (zk-grep . words)
  (if (null? words)
      (push-component!
       (prompt "Search: " (lambda (q) (zk-open-picker (zk-note-items (list "--match" q))))))
      (zk-open-picker (zk-note-items (list "--match" (string-join words " "))))))

;;@doc
;; Open notes matching the current visual selection (`ZkMatch`).
(define (zk-match)
  (define selected (helix.static.current-highlighted-text!))
  (if (equal? "" (trim selected))
      (set-error! "zk: selection is empty")
      (zk-open-picker (zk-note-items (list "--match" selected)))))

;;@doc
;; Picker over orphan notes (notes nothing links to).
(define (zk-orphans)
  (zk-open-picker (zk-note-items (list "--orphan"))))

;;@doc
;; Picker over the notes that link TO the current note (its backlinks).
(define (zk-backlinks)
  (let ([cur (zk-current-path)])
    (if cur
        (zk-open-picker (zk-note-items (list "--link-to" cur)))
        (set-error! "zk: current buffer has no file"))))

;;@doc
;; Picker over the notes linked FROM the current note (its outgoing links).
(define (zk-links)
  (let ([cur (zk-current-path)])
    (if cur
        (zk-open-picker (zk-note-items (list "--linked-by" cur)))
        (set-error! "zk: current buffer has no file"))))

;; ---------------------------------------------------------------------------
;; Insert a link

(define (zk-do-insert-link title path)
  (define cur (zk-current-path))
  (define target (if cur (zk-relative-link cur path) (zk-basename path)))
  (helix.static.insert_string (string-append "[" title "](" target ")")))

(define (zk-selection-link title path)
  (define current (zk-current-path))
  (define target (if current (zk-relative-link current path) (zk-basename path)))
  (string-append "[" title "](" target ")"))

(define (zk-create-from-selection title content)
  (define directory (zk-current-directory))
  (if (not directory)
      (set-error! "zk: current buffer has no file")
      (let ([path (zk-create-path title directory content)])
        (if path
            (begin
              ;; Apply the link before opening the new note so it lands in the
              ;; originating buffer/selection, just like insertLinkAtLocation.
              (helix.static.replace-selection-with
               (zk-selection-link (trim title) path))
              (helix.open path))
            (set-error! "zk: failed to create note from selection")))))

;;@doc
;; Create a same-directory note whose title is the visual selection, replace
;; that selection with a link, and open the note.
(define (zk-new-from-title-selection)
  (define selected (trim (helix.static.current-highlighted-text!)))
  (if (equal? "" selected)
      (set-error! "zk: selection is empty")
      (zk-create-from-selection selected #f)))

;;@doc
;; Prompt for a title, create a same-directory note with the visual selection
;; as its content, replace the selection with a link, and open the note.
(define (zk-new-from-content-selection)
  (define selected (helix.static.current-highlighted-text!))
  (if (equal? "" (trim selected))
      (set-error! "zk: selection is empty")
      (push-component!
       (prompt "Title: "
               (lambda (title)
                 (zk-create-from-selection title selected))))))

;;@doc
;; Pick a note and insert a markdown link to it (`[title](relative-path)`) at
;; the cursor. The note is shown in the preview while you pick.
(define (zk-insert-link)
  (let ([items (zk-note-items '())])
    (if (null? items)
        (set-status! "zk: no notes")
        (push-component!
         (picker/labeled-select
          (map car items) (map cdr items)
          ;; run after the picker closes, so the insert lands in the buffer
          (lambda (title path)
            (enqueue-thread-local-callback
             (lambda () (zk-do-insert-link title path)))))))))

;; ---------------------------------------------------------------------------
;; Zotero literature notes

(define (zk-parse-literature-line line)
  (if (equal? "" (trim line))
      #f
      (let ([parts (split-many line "\t")])
        (if (>= (length parts) 2)
            (cons (trim (list-ref parts 0)) (trim (list-ref parts 1)))
            #f))))

(define (zk-literature-items)
  (define out
    (process-capture
     "sh"
     (list "-c" "zk-lit --list | jq -r '.[] | [.label, .citekey] | @tsv'")))
  (if out
      (filter (lambda (x) x) (map zk-parse-literature-line (split-many out "\n")))
      '()))

(define (zk-last-output-line output)
  (define lines
    (filter (lambda (line) (not (equal? "" (trim line))))
            (split-many output "\n")))
  (and (pair? lines) (trim (list-ref lines (- (length lines) 1)))))

(define (zk-create-literature _label citekey)
  (define out (process-capture "zk-lit" (list "--create" citekey)))
  (define path (and out (zk-last-output-line out)))
  (if path
      (helix.open path)
      (set-error! "zk-lit: failed to create literature note")))

;;@doc
;; Pick a Zotero entry, create or find its literature note with `zk-lit`, and
;; open the resulting note. Port of the Neovim `<leader>oL` workflow.
(define (zk-literature)
  (let ([items (zk-literature-items)])
    (if (null? items)
        (set-error! "zk-lit: no Zotero entries (or zk-lit/jq failed)")
        (push-component!
         (picker/labeled-choice
          (map car items) (map cdr items)
          (lambda (label citekey)
            (enqueue-thread-local-callback
             (lambda () (zk-create-literature label citekey)))))))))

;; ---------------------------------------------------------------------------
;; Literature PDF opener

(define (zk-unquote value)
  (define v (trim value))
  (define n (string-length v))
  (if (and (>= n 2)
           (or (and (starts-with? v "\"") (ends-with? v "\""))
               (and (starts-with? v "'") (ends-with? v "'"))))
      (substring v 1 (- n 1))
      v))

(define (zk-frontmatter-field field)
  (define rope (editor->text (editor->doc-id (editor-focus))))
  (define body (and rope (text.rope->string rope)))
  (and body
       (let ([lines (split-many body "\n")]
             [prefix (string-append field ":")])
         (and (pair? lines)
              (equal? "---" (trim (car lines)))
              (let loop ([remaining (cdr lines)])
                (cond
                  [(null? remaining) #f]
                  [(equal? "---" (trim (car remaining))) #f]
                  [(starts-with? (trim (car remaining)) prefix)
                   (let ([line (trim (car remaining))])
                     (zk-unquote
                      (substring line (string-length prefix) (string-length line))))]
                  [else (loop (cdr remaining))]))))))

(define (zk-open-external target)
  (define spawned (spawn-process (command "xdg-open" (list target))))
  (if (Ok? spawned)
      (set-status! (string-append "opening " target))
      (set-error! (string-append "could not open " target))))

;;@doc
;; Open the current note's `pdf` YAML field (a local path, URL, or zotero URI)
;; with the desktop opener. Port of the Neovim `<leader>op` workflow.
(define (zk-open-pdf)
  (let ([pdf (zk-frontmatter-field "pdf")])
    (if (and pdf (not (equal? "" pdf)))
        (zk-open-external pdf)
        (set-error! "zk: no pdf field found in this note"))))

;; ---------------------------------------------------------------------------
;; Notebook-local keymaps

(define ZK-FIND-ROOT-SCRIPT
  (string-append
   "p=$1; if [ ! -d \"$p\" ]; then p=${p%/*}; fi; "
   "while [ -n \"$p\" ]; do "
   "if [ -d \"$p/.zk\" ]; then printf '%s\\n' \"$p\"; exit 0; fi; "
   "[ \"$p\" = / ] && break; p=${p%/*}; [ -n \"$p\" ] || p=/; done"))

(define (zk-notebook-root path)
  (define output
    (and path
         (process-capture "sh" (list "-c" ZK-FIND-ROOT-SCRIPT "evil-helix-zk" path))))
  (and output (not (equal? "" (trim output))) (trim output)))

(define (zk-mark-notebook-document! doc-id)
  (define path (editor-document->path doc-id))
  (define language (editor-document->language doc-id))
  (when (and (string? path)
             (equal? language "markdown")
             (zk-notebook-root path))
    (*reverse-buffer-map-insert* (doc-id->usize doc-id) ZK-NOTEBOOK-KEYMAP)))

(define (zk-register-notebook-keymap!)
  ;; A document keymap falls through to the global map for keys not listed
  ;; here. This precisely mirrors after/ftplugin/markdown.lua's buffer-local
  ;; mappings without affecting Markdown outside a notebook.
  (keymap
   (buffer "zk-notebook")
   (normal
    (ret "goto_definition")
    (K "hover")
    (space
     (o
      (n ":zk-new-here")
      (b ":zk-backlinks")
      (l ":zk-links"))))
   (insert
    (C-l ":zk-insert-link"))
   (select
    (space
     (o
      (s ":zk-match")
      (a "code_action")
      (n
       (t ":zk-new-from-title-selection")
       (c ":zk-new-from-content-selection")))))))

;;@doc
;; Install the zk notebook buffer map and attach it to existing/new Markdown
;; documents whose path has a `.zk` ancestor.
(define (setup-zk-notebook-keymaps!)
  (unless *zk-notebook-keymaps-setup?*
    (set! *zk-notebook-keymaps-setup?* #t)
    (zk-register-notebook-keymap!)
    (for-each zk-mark-notebook-document! (editor-all-documents))
    (register-hook 'document-opened zk-mark-notebook-document!)))
