;; Markdown-only snippets, ported from
;; ~/dotfiles/nvim/LuaSnip/markdown/{markdown,code-blocks,hugo,math}.lua
;; (the parts not shared with latex).
;;
;; NOTE: this module must be required BEFORE cogs/snippets/tex-and-markdown.scm
;; so that markdown's tbb/tii (**bold**/*italic*) win over the shared
;; \textbf/\textit variants on equal-length trigger ties.

(require "cogs/autosnippets.scm")

(define MD "markdown")

;; --- markdown.lua -----------------------------------------------------------

(snip! MD "h1" "# ")
(snip! MD "h2" "## ")
(snip! MD "h3" "### ")
(snip! MD "h4" "#### ")
(snip! MD "TODOO" "**TODO:** ")
;; Visual selections are captured with select-mode Tab before typing the
;; trigger, matching LuaSnip's get_visual dynamic nodes.
(snip! MD "LL" "[<VISUAL>](<++>)")
(snip! MD "LU" "[$0](<VISUAL+>)")
(define (md-clipboard)
  (define spawned
    (spawn-process (with-stdout-piped (command "wl-paste" (list "-n")))))
  (if (Ok? spawned)
      (let ([out (wait->stdout (Ok->value spawned))])
        (if (Ok? out) (trim (Ok->value out)) ""))
      ""))
(snip! MD "LP" (lambda (_) (string-append "[<VISUAL>](" (md-clipboard) ")")))
(snip! MD "tbb" "**<VISUAL>**")
(snip! MD "tii" "*<VISUAL>*")
(snip! MD "uu" "<u><VISUAL></u>")
;; inline and display math
(snip! MD "mm" "$$0$")
(snip! MD "dm" "$$ <VISUAL> $$")
(snip! MD "alm" "\n$$\n\\begin{align}\n    <VISUAL>\n\\end{align}\n$$\n")
(snip! MD "csm" "\n$$\n\\begin{cases}\n    <VISUAL>\n\\end{cases}\n$$\n")
(snip! MD "alim" "\n$$\n\\begin{align}\n    <VISUAL>\n\\end{align}\n$$\n")
(snip! MD "qa" "**Q$0:** <VISUAL+>\n**A:** <++>\n\n*Answer:*")
(snip! MD "fll" "[[./$0|<VISUAL+>]]")

;; --- math.lua (markdown-only extras) ------------------------------------------

(snip! MD "bls" "\\boldsymbol{$0}" 'math)
(snip! MD "1q2" "\\frac{1}{\\sqrt{2}} ")

;; --- code-blocks.lua ----------------------------------------------------------

(snip! MD "cc" "```$0\n<VISUAL+>\n```" 'line-begin)
(snip! MD "html" "```html\n<VISUAL>\n```" 'manual 'line-begin)
(snip! MD "php" "```php\n<?php\n<VISUAL>\n```" 'manual 'line-begin)
(snip! MD "py" "```python\n<VISUAL>\n```" 'manual 'line-begin)
(snip! MD "bc" "```beancount\n<VISUAL>\n```" 'manual 'line-begin)
(snip! MD "sh" "```bash\n<VISUAL>\n```" 'manual 'line-begin)
(snip! MD "qq" "```sql\n<VISUAL>\n```" 'manual 'line-begin)
(snip! MD "js" "```javascript\n<VISUAL>\n```" 'manual 'line-begin)

;; --- hugo.lua -----------------------------------------------------------------

(snip! MD "rll" "{{< relref \"<VISUAL>\" >}}")
(snip! MD "scc" "{{< <VISUAL> >}}")
(snip! MD "toc" "\n{{< toc level=\"$0\" title=\"<++>\" >}}" 'manual)
(snip! MD "date" "{{< date-last-mod >}}" 'manual)
(snip! MD "dtt" "{{< details summary=\"<VISUAL>\" >}}\n<++>\n{{< /details >}}")
(snip! MD "imc" "{{< img-centered src=\"<VISUAL>\" width=\"100%\" >}}")
