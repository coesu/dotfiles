;; pickers.scm
;;
;; fzf-lua compatibility for the mappings in nvim/lua/user/plugins/fzf.lua.
;; The heavy lifting stays in Steel: `fd`/`rg` produce deterministic entries
;; and Helix's native picker supplies fuzzy filtering, preview, split actions,
;; and last-picker resume.

(require "helix/editor.scm")
(require "helix/misc.scm")
(require (prefix-in helix. "helix/commands.scm"))
(require (prefix-in helix.static. "helix/static.scm"))
(require-builtin helix/core/text as text.)

(provide setup-pickers!
         current-buffer-lines
         grep-current-word
         recent-files
         nvim-help
         nvim-config-files
         proximity-files)

(define *pickers-setup?* #f)

;; ---------------------------------------------------------------------------
;; Small process/list/path helpers

(define (picker-process-capture program args)
  (define spawned (spawn-process (with-stdout-piped (command program args))))
  (and (Ok? spawned)
       (let ([out (wait->stdout (Ok->value spawned))])
         (and (Ok? out) (Ok->value out)))))

(define (picker-process-capture-in directory program args)
  (define spawned
    (spawn-process
     (with-stdout-piped
      (with-current-dir (command program args) directory))))
  (and (Ok? spawned)
       (let ([out (wait->stdout (Ok->value spawned))])
         (and (Ok? out) (Ok->value out)))))

(define (picker-lines output)
  (if (string? output)
      (filter (lambda (line) (not (equal? "" (trim line))))
              (split-many output "\n"))
      '()))

(define (picker-take values count)
  (if (or (<= count 0) (null? values))
      '()
      (cons (car values) (picker-take (cdr values) (- count 1)))))

(define (picker-drop values count)
  (if (or (<= count 0) (null? values))
      values
      (picker-drop (cdr values) (- count 1))))

(define (picker-filter-map proc values)
  (if (null? values)
      '()
      (let ([value (proc (car values))])
        (if value
            (cons value (picker-filter-map proc (cdr values)))
            (picker-filter-map proc (cdr values))))))

(define (picker-concat lists)
  (if (null? lists)
      '()
      (append (car lists) (picker-concat (cdr lists)))))

(define (picker-env-or name fallback)
  (define value (maybe-get-env-var name))
  (if (Ok? value) (Ok->value value) fallback))

(define PICKER-HOME (picker-env-or "HOME" ""))
(define PICKER-CONFIG-HOME
  (picker-env-or "XDG_CONFIG_HOME" (string-append PICKER-HOME "/.config")))
(define PICKER-DATA-HOME
  (picker-env-or "XDG_DATA_HOME" (string-append PICKER-HOME "/.local/share")))
(define PICKER-CACHE-HOME
  (picker-env-or "XDG_CACHE_HOME" (string-append PICKER-HOME "/.cache")))

(define (picker-with-trailing-slash path)
  (if (ends-with? path "/") path (string-append path "/")))

(define (picker-relative-path path root)
  (define prefix (picker-with-trailing-slash root))
  (if (starts-with? path prefix)
      (substring path (string-length prefix) (string-length path))
      path))

(define (picker-open-labeled-files paths root)
  (if (null? paths)
      (set-status! "picker: no matching files")
      (push-component!
       (picker/labeled
        (map (lambda (path) (picker-relative-path path root)) paths)
        paths))))

;; ---------------------------------------------------------------------------
;; Persistent oldfiles / MRU picker

(define PICKER-RECENT-DIRECTORY (string-append PICKER-CACHE-HOME "/helix"))
(define PICKER-RECENT-FILE (string-append PICKER-RECENT-DIRECTORY "/recent-files"))

(define (picker-read-recent)
  (if (path-exists? PICKER-RECENT-FILE)
      (picker-lines (picker-process-capture "cat" (list "--" PICKER-RECENT-FILE)))
      '()))

(define (picker-write-recent paths)
  (create-directory! PICKER-RECENT-DIRECTORY)
  (define output (open-output-file PICKER-RECENT-FILE #:exists 'truncate))
  (when (not (null? paths))
    (write-string (string-append (string-join paths "\n") "\n") output))
  (close-output-port output))

(define (picker-normalize-file path)
  (and (string? path)
       (path-exists? path)
       (is-file? path)
       (with-handler (lambda (_) path) (canonicalize-path path))))

(define (picker-record-document! doc-id)
  (define path (picker-normalize-file (editor-document->path doc-id)))
  (when path
    (define rest
      (filter (lambda (item)
                (and (not (equal? item path)) (picker-normalize-file item)))
              (picker-read-recent)))
    (picker-write-recent (picker-take (cons path rest) 100))))

;;@doc
;; Open files seen by Helix in persistent most-recent-first order.
(define (recent-files)
  (define paths
    (picker-filter-map picker-normalize-file (picker-read-recent)))
  (if (null? paths)
      (set-status! "recent files: history is empty")
      (push-component! (picker/labeled paths paths))))

;; ---------------------------------------------------------------------------
;; Fuzzy lines in the current buffer (`fzf.grep_curbuf`)

(define (picker-strip-line-ending value)
  (let loop ([end (string-length value)])
    (if (and (> end 0)
             (let ([c (string-ref value (- end 1))])
               (or (equal? c #\newline) (equal? c #\return))))
        (loop (- end 1))
        (substring value 0 end))))

(define (picker-buffer-line-items rope)
  (let loop ([line 0] [items '()])
    (if (>= line (text.rope-len-lines rope))
        (reverse items)
        (let* ([number (+ line 1)]
               [contents
                (picker-strip-line-ending
                 (text.rope->string (text.rope->line rope line)))]
               [label (string-append (number->string number) " │ " contents)])
          (loop (+ line 1) (cons (cons label number) items))))))

(define (picker-goto-buffer-line _label value)
  (define view-id (editor-focus))
  (define rope (editor->text (editor->doc-id view-id)))
  (define line (max 0 (- (string->number value) 1)))
  (define position
    (text.rope-line->char rope (min line (- (text.rope-len-lines rope) 1))))
  (helix.static.set-current-selection-object!
   (helix.static.range->selection (helix.static.range position position)))
  (helix.static.align_view_center)
  void)

;;@doc
;; Fuzzy picker over the current buffer's lines, with the preview hidden just
;; like the original `<leader>/` fzf-lua mapping.
(define (current-buffer-lines)
  (define view-id (editor-focus))
  (define rope (editor->text (editor->doc-id view-id)))
  (define items (picker-buffer-line-items rope))
  (push-component!
   (picker/labeled-choice
    (map car items)
    (map (lambda (item) (number->string (cdr item))) items)
    picker-goto-buffer-line)))

;; ---------------------------------------------------------------------------
;; Literal grep for the Vim-style word under the cursor (`grep_cword`)

(define (picker-word-char? char)
  (string-contains?
   "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
   (list->string (list char))))

(define (picker-current-word)
  (define view-id (editor-focus))
  (define rope (editor->text (editor->doc-id view-id)))
  (define length (text.rope-len-chars rope))
  (if (= length 0)
      #f
      (let ([cursor (min (cursor-position) (- length 1))])
        (if (not (picker-word-char? (text.rope-char-ref rope cursor)))
            #f
            (let ([start
                   (let loop ([index cursor])
                     (if (and (> index 0)
                              (picker-word-char?
                               (text.rope-char-ref rope (- index 1))))
                         (loop (- index 1))
                         index))]
                  [end
                   (let loop ([index cursor])
                     (if (and (< index length)
                              (picker-word-char? (text.rope-char-ref rope index)))
                         (loop (+ index 1))
                         index))])
              (text.rope->string (text.rope->slice rope start end)))))))

(define (picker-vimgrep-item line)
  (define parts (split-many line ":"))
  (and (>= (length parts) 4)
       (let* ([path (list-ref parts 0)]
              [line-number (list-ref parts 1)]
              [column (list-ref parts 2)]
              [contents (string-join (picker-drop parts 3) ":")]
              [location
               (string-append path ":" line-number ":" column)]
              [label (string-append path ":" line-number ":" column
                                    ": " contents)])
         (cons label location))))

;;@doc
;; Search the workspace for the literal identifier under the cursor.
(define (grep-current-word)
  (define word (picker-current-word))
  (if (not word)
      (set-status! "grep current word: cursor is not on an identifier")
      (let* ([root (helix.static.get-helix-cwd)]
             [output
              (picker-process-capture-in
               root "rg"
               (list "--vimgrep" "--smart-case" "--fixed-strings"
                     "--color" "never" "--" word root))]
             [items (picker-filter-map picker-vimgrep-item (picker-lines output))])
        (if (null? items)
            (set-status! (string-append "grep current word: no matches for " word))
            (push-component!
             (picker/labeled-location (map car items) (map cdr items)))))))

;; ---------------------------------------------------------------------------
;; Neovim config files and C-p proximity ordering

(define (picker-fd-files root hidden?)
  (define base
    (list "--absolute-path" "--color" "never" "--type" "f" "--type" "l"))
  (define args
    (append base
            (if hidden? (list "--hidden" "--exclude" ".git") '())
            (list "." root)))
  (picker-lines (picker-process-capture "fd" args)))

;;@doc
;; File picker rooted at Neovim's config directory (`stdpath("config")`).
(define (nvim-config-files)
  (define configured-root (string-append PICKER-CONFIG-HOME "/nvim"))
  (define root
    (with-handler (lambda (_) configured-root)
                  (canonicalize-path configured-root)))
  (picker-open-labeled-files (picker-fd-files root #f) root))

(define (picker-common-prefix-length left right)
  (let loop ([a left] [b right] [count 0])
    (if (or (null? a) (null? b) (not (equal? (car a) (car b))))
        count
        (loop (cdr a) (cdr b) (+ count 1)))))

(define (picker-proximity-score current candidate)
  (define current-parts (split-many current "/"))
  (define candidate-parts (split-many candidate "/"))
  (define common (picker-common-prefix-length current-parts candidate-parts))
  (+ (- (length current-parts) common)
     (- (length candidate-parts) common)))

(define (picker-insert-scored item values)
  (cond
    [(null? values) (list item)]
    [(< (car item) (car (car values))) (cons item values)]
    [else (cons (car values) (picker-insert-scored item (cdr values)))]))

(define (picker-proximity-sort current paths)
  (map cdr
       (let loop ([remaining paths] [sorted '()])
         (if (null? remaining)
             sorted
             (let* ([path (car remaining)]
                    [item (cons (picker-proximity-score current path) path)])
               (loop (cdr remaining) (picker-insert-scored item sorted)))))))

;;@doc
;; Hidden-file picker ordered by directory distance from the current file. It
;; reproduces the original C-p `proximity-sort` intent even when that external
;; executable is absent.
(define (proximity-files)
  (define root (helix.static.get-helix-cwd))
  (define paths (picker-fd-files root #t))
  (define current (editor-document->path (editor->doc-id (editor-focus))))
  (define ordered
    (if (and (string? current) (path-exists? current))
        (picker-proximity-sort current paths)
        paths))
  (picker-open-labeled-files ordered root))

;; ---------------------------------------------------------------------------
;; Neovim help tags

(define PICKER-TAG-SEPARATOR "::evil-helix-help::")

(define (picker-nvim-runtime)
  (define output
    (picker-process-capture
     "nvim"
     (list "--clean" "--headless" "--cmd"
           "lua io.stdout:write(vim.env.VIMRUNTIME)" "+qa")))
  (if (and (string? output) (not (equal? "" (trim output))))
      (trim output)
      "/usr/share/nvim/runtime"))

(define (picker-tag-files)
  (define roots
    (filter path-exists?
            (list (string-append (picker-nvim-runtime) "/doc")
                  (string-append PICKER-DATA-HOME "/nvim/site/pack"))))
  (if (null? roots)
      '()
      (picker-lines
       (picker-process-capture
        "fd"
        (append (list "--absolute-path" "--color" "never" "--type" "f"
                      "--hidden" "^tags$")
                roots)))))

(define (picker-tag-item tags-path line)
  (define parts (split-many line "\t"))
  (and (>= (length parts) 2)
       (let* ([tag (list-ref parts 0)]
              [filename (list-ref parts 1)]
              [path (string-append (picker-with-trailing-slash
                                    (parent-name tags-path))
                                   filename)])
         (and (path-exists? path)
              (list (string-append tag " — " filename)
                    path
                    (string-append "*" tag "*"))))))

(define (picker-items-from-tags tags-path)
  (picker-filter-map
   (lambda (line) (picker-tag-item tags-path line))
   (picker-lines (picker-process-capture "cat" (list "--" tags-path)))))

;;@doc
;; Search all core and package Neovim help tags and open the selected tag at
;; its literal `*tag*` marker with a centered preview.
(define (nvim-help)
  (define items
    (picker-concat (map picker-items-from-tags (picker-tag-files))))
  (if (null? items)
      (set-status! "Neovim help: no tag files found")
      (push-component!
       (picker/labeled-tag
        (map (lambda (item) (list-ref item 0)) items)
        (map (lambda (item) (list-ref item 1)) items)
        (map (lambda (item) (list-ref item 2)) items)))))

;; Register persistent recent-file tracking once per active Steel generation.
(define (setup-pickers!)
  (unless *pickers-setup?*
    (set! *pickers-setup?* #t)
    (register-hook 'document-opened picker-record-document!))
  void)
