;; C++ snippets, ported from ~/dotfiles/nvim/LuaSnip/cpp/*.lua

(require "cogs/autosnippets.scm")

(define CPP "cpp")

;; --- c.lua ------------------------------------------------------------------

(snip! CPP "main" "int main()\n{\n    $0\n    return 0;\n}" 'line-begin)
(snip! CPP "ff" "/*\n  <VISUAL>\n*/\n<++>(<++>)\n{\n    <++>\n}" 'line-begin)
(snip! CPP "vv" "/*\n  <VISUAL>\n*/\nvoid <++>(<++>)\n{\n    <++>\n}" 'line-begin)
(snip! CPP "cc" "/*\n  $0\n*/" 'line-begin)
(snip! CPP "ss" "struct $0 {\n    <++>\n};")
(snip! CPP "rr" "return" 'no-word 'line-begin)

;; --- controlflow.lua ----------------------------------------------------------

(snip! CPP "iff" "if ($0) {\n  <VISUAL+>\n}" 'line-begin)
;; Both later loop-variable occurrences mirror the first field on jump.
(snip! CPP "fli" "for (int $0 = 0; <@> < <++>; <@>++) {\n  <VISUAL+>\n}" 'line-begin)
(snip! CPP "fll" "for ($0) {\n  <VISUAL+>\n}" 'line-begin)
(snip! CPP "wll" "while ($0) {\n  <VISUAL+>\n}" 'line-begin)
(snip! CPP "sc" "switch ($0) {\n    case <++>: {\n        <++>\n    }<++>\n    default: {\n        <++>\n    }\n}" 'line-begin)
(snip! CPP "cs" "case $0: {\n    <VISUAL+>\n}" 'line-begin)

;; --- headers.lua ----------------------------------------------------------------

(snip! CPP "hh" "#include <<VISUAL>>" 'line-begin)
(snip! CPP "hio" "#include <iostream>" 'line-begin)

;; --- io.lua ----------------------------------------------------------------------

(snip! CPP "pp" "std::cout << $0 << \"\\n\";" 'line-begin)
(snip! CPP "ccout" "std::cout << $0 << std::endl;" 'line-begin)
