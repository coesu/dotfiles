;; editing.scm
;;
;; Small behavior-preserving ports of the custom editing mappings in
;; nvim/lua/user/keymaps.lua.

(require "helix/editor.scm")
(require "helix/misc.scm")
(require (only-in "helix/components.scm" area-width area-height))
(require (prefix-in helix.static. "helix/static.scm"))
(require-builtin helix/core/text as text.)

(provide join-lines-keep-cursor
         move-selected-lines-down
         move-selected-lines-up
         focused-view-size)

(define (editing-context)
  (define view-id (editor-focus))
  (list view-id (editor->doc-id view-id)))

;;@doc
;; Join the current line with the next line(s), preserving the original cursor
;; exactly like Vim's `mzJ`z` mapping. A count N joins N lines; plain J joins
;; two.
(define (join-lines-keep-cursor)
  (define cursor (cursor-position))
  (define count (editor-count))
  (define joins (max 1 (- count 1)))
  (let loop ([remaining joins])
    (when (> remaining 0)
      (helix.static.join_selections)
      (loop (- remaining 1))))
  (helix.static.set-current-selection-object!
   (helix.static.range->selection (helix.static.range cursor cursor)))
  void)

(define (editing-primary-range)
  (helix.static.selection->primary-range
   (helix.static.current-selection-object)))

(define (editing-line-end rope line)
  (if (< (+ line 1) (text.rope-len-lines rope))
      (text.rope-line->char rope (+ line 1))
      (text.rope-len-chars rope)))

(define (editing-move-selected-lines direction)
  (define context (editing-context))
  (define view-id (list-ref context 0))
  (define doc-id (list-ref context 1))
  (define rope (editor->text doc-id))
  (define range-value (editing-primary-range))
  (define anchor (helix.static.range-anchor range-value))
  (define head (helix.static.range-head range-value))
  (define from (helix.static.range->from range-value))
  (define to (helix.static.range->to range-value))
  (define start-line (text.rope-char->line rope from))
  (define last-char (if (> to from) (- to 1) from))
  (define end-line (text.rope-char->line rope last-char))
  (define block-start (text.rope-line->char rope start-line))
  (define block-end (editing-line-end rope end-line))
  (define full-length (text.rope-len-chars rope))
  (cond
    [(equal? direction 'down)
     ;; A trailing empty Rope line is not a movable line.
     (when (< block-end full-length)
       (define swap-end (editing-line-end rope (+ end-line 1)))
       (define block
         (text.rope->string (text.rope->slice rope block-start block-end)))
       (define next
         (text.rope->string (text.rope->slice rope block-end swap-end)))
       (define delta (- swap-end block-end))
       (when (helix.static.replace-document-range!
              doc-id view-id block-start swap-end (string-append next block))
         (helix.static.set-current-selection-object!
          (helix.static.range->selection
           (helix.static.range (+ anchor delta) (+ head delta))))))]
    [(equal? direction 'up)
     (when (> start-line 0)
       (define swap-start (text.rope-line->char rope (- start-line 1)))
       (define previous
         (text.rope->string (text.rope->slice rope swap-start block-start)))
       (define block
         (text.rope->string (text.rope->slice rope block-start block-end)))
       (define delta (- block-start swap-start))
       (when (helix.static.replace-document-range!
              doc-id view-id swap-start block-end (string-append block previous))
         (helix.static.set-current-selection-object!
          (helix.static.range->selection
           (helix.static.range (- anchor delta) (- head delta))))))])
  void)

;;@doc
;; Move all lines touched by the visual selection one line down and keep the
;; same text selected (Vim `:m '>+1<CR>gv=gv`).
(define (move-selected-lines-down)
  (editing-move-selected-lines 'down))

;;@doc
;; Move all lines touched by the visual selection one line up and keep the
;; same text selected (Vim `:m '<-2<CR>gv=gv`).
(define (move-selected-lines-up)
  (editing-move-selected-lines 'up))

;;@doc
;; Show the focused split's current width and height. This is also useful when
;; checking the Alt-h/j/k/l resize mappings in a terminal.
(define (focused-view-size)
  (define area (editor-focused-buffer-area))
  (when area
    (set-status!
     (string-append (number->string (area-width area)) "x"
                    (number->string (area-height area)) " view size")))
  void)
