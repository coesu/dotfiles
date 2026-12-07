;; C snippets, ported from ~/dotfiles/nvim/LuaSnip/c/*.lua

(require "cogs/autosnippets.scm")

(define C "c")

;; --- c.lua ------------------------------------------------------------------

(snip! C "main" "int main()\n{\n    $0\n    return 0;\n}" 'line-begin)
(snip! C "ff" "/*\n  <VISUAL>\n*/\n<++>(<++>)\n{\n    <++>\n}" 'line-begin)
(snip! C "vv" "/*\n  <VISUAL>\n*/\nvoid <++>(<++>)\n{\n    <++>\n}" 'line-begin)
(snip! C "cc" "/*\n  $0\n*/" 'line-begin)
(snip! C "ss" "struct $0 {\n    <++>\n};")
(snip! C "rr" "return" 'no-word 'line-begin)
(snip! C ">>" "->" 'no-word)
(snip! C "00" "NULL" 'no-word)

;; --- controlflow.lua ----------------------------------------------------------

(snip! C "iff" "if ($0) {\n    <VISUAL+>\n}" 'line-begin)
(snip! C "fll" "for ($0) {\n    <VISUAL+>\n}" 'line-begin)
(snip! C "wll" "while ($0) {\n    <VISUAL+>\n}" 'line-begin)
(snip! C "sc" "switch ($0) {\n    case <++>: {\n        <++>\n    }<++>\n    default: {\n        <++>\n    }\n}" 'line-begin)
(snip! C "cs" "case $0: {\n    <VISUAL+>\n}" 'line-begin)

;; --- headers.lua ----------------------------------------------------------------

(snip! C "hh" "#include <<VISUAL>.h>" 'line-begin)
(snip! C "hio" "#include <stdio.h>" 'line-begin)
(snip! C "hlib" "#include <stdlib.h>" 'line-begin)
(snip! C "hstr" "#include <string.h>" 'line-begin)

;; --- io.lua ----------------------------------------------------------------------

(snip! C "pp" "printf(\"$0\"<++>);" 'line-begin)
(snip! C "gll" "char *line = NULL;\nsize_t len = 0;\nssize_t nread;\nnread = getline(&line, &len, stdin);\n$0\nfree(line);" 'line-begin)
