;; Snippets shared between latex and markdown, ported from
;; ~/dotfiles/nvim/LuaSnip/tex/{greek,math,fonts,delimiter}.lua and the
;; common part of {tex,markdown}/static.lua (the tex and markdown versions
;; of the first four files are identical in the LuaSnip setup).

(require "cogs/autosnippets.scm")

(provide TM)

(define TM '("latex" "markdown"))

;; --- greek.lua --------------------------------------------------------------

(snip! TM ";a" "\\alpha")
(snip! TM ";b" "\\beta")
(snip! TM ";g" "\\gamma")
(snip! TM ";G" "\\Gamma")
(snip! TM ";d" "\\delta")
(snip! TM ";D" "\\Delta")
(snip! TM ";e" "\\epsilon")
(snip! TM ";ve" "\\varepsilon")
(snip! TM ";z" "\\zeta")
(snip! TM ";h" "\\eta")
(snip! TM ";o" "\\theta")
(snip! TM ";vo" "\\vartheta")
(snip! TM ";O" "\\Theta")
(snip! TM ";k" "\\kappa")
(snip! TM ";l" "\\lambda")
(snip! TM ";L" "\\Lambda")
(snip! TM ";m" "\\mu")
(snip! TM ";n" "\\nu")
(snip! TM ";x" "\\xi")
(snip! TM ";X" "\\Xi")
(snip! TM ";i" "\\pi")
(snip! TM ";I" "\\Pi")
(snip! TM ";r" "\\rho")
(snip! TM ";s" "\\sigma")
(snip! TM ";S" "\\Sigma")
(snip! TM ";t" "\\tau")
(snip! TM ";f" "\\phi")
(snip! TM ";vf" "\\varphi")
(snip! TM ";F" "\\Phi")
(snip! TM ";c" "\\chi")
(snip! TM ";p" "\\psi")
(snip! TM ";P" "\\Psi")
(snip! TM ";w" "\\omega")
(snip! TM ";W" "\\Omega")

;; --- math.lua ---------------------------------------------------------------

;; superscript / subscript after an alnum or closing delimiter
(snip! TM "'" "^{$0}" 'alnum-close 'math)
(snip! TM ";" "_{$0}" 'alnum-close 'math)
(snip! TM "__" "^{$0}_{<++>}" 'alnum-close 'math)
;; text subscript
(snip! TM "sd" "_{\\mathrm{<VISUAL>}}" 'no-word 'math)
;; superscript/subscript shortcut: puts the next typed character into the script
(snip! TM "\"" (lambda (c) (string-append "^{" (car c) "}")) 'alnum-close 'tail-alnum 'math)
(snip! TM ":" (lambda (c) (string-append "_{" (car c) "}")) 'alnum-close 'tail-alnum 'math)
;; euler's number
(snip! TM "ee" "e^{<VISUAL>}" 'not-letter 'math)
;; scripted shortcuts after a letter or closing delimiter
(snip! TM "00" "_{0}" 'letter-close 'math)
(snip! TM "dd" "^{\\dagger}" 'letter-close 'math)
(snip! TM "11" "^{-1}" 'letter-close 'math)
(snip! TM "JJ" "_{j}" 'letter-close 'math)
(snip! TM "++" "^{+}" 'letter-close 'math)
(snip! TM "CC" "^{\\complement}" 'letter-close 'math)
(snip! TM "**" "^{*}" 'letter-close 'math)
;; accents and wrappers
(snip! TM "vv" "\\vec{<VISUAL>}" 'not-letter 'math)
(snip! TM "ue" "\\unitvector_{<VISUAL>}" 'not-letter 'math)
(snip! TM "ha" "\\hat{<VISUAL>}" 'not-letter 'math)
(snip! TM "uv" "\\hat{\\vec{<VISUAL>}}" 'not-letter 'math)
(snip! TM "mt" "\\mat{<VISUAL>}" 'not-letter 'math)
;; matrix (manual snippet in the original setup)
(snip! TM "ma" "\\begin{$0matrix} <VISUAL+> \\end{<@>matrix}" 'manual 'math)
;; fractions, common functions
(snip! TM "ff" "\\frac{<VISUAL>}{<++>}" 'not-letter 'math)
(snip! TM "gg" "\\ang{<VISUAL>}" 'not-letter 'math)
(snip! TM "aa" "\\abs{<VISUAL>}" 'not-letter 'math)
(snip! TM "sq" "\\sqrt{<VISUAL>}" 'not-bs 'math)
(snip! TM "bnn" "\\binom{$0}{<++>}" 'not-bs 'math)
(snip! TM "ll" "\\log_{$0}" 'not-letter-bs 'math)
;; derivatives
(snip! TM "dV" "\\frac{\\mathrm{d}}{\\mathrm{d}<VISUAL>}" 'not-letter 'math)
(snip! TM "dvv" "\\frac{\\mathrm{d}$0}{\\mathrm{d}<++>}" 'not-letter 'math)
(snip! TM "ddv" "\\frac{\\mathrm{d}^{$0}<++>}{\\mathrm{d}^{<@>}<++>}" 'not-letter 'math)
(snip! TM "pV" "\\frac{\\partial}{\\partial <VISUAL>}" 'not-letter 'math)
(snip! TM "pvv" "\\ff{\\partial $0}{\\partial <++>}" 'not-letter 'math)
(snip! TM "ppv" "\\frac{\\partial^{$0}<++>}{\\partial^{<@>}<++>}" 'not-letter 'math)
;; quantum mechanics
(snip! TM "bra" "\\Bra{$0}" 'not-letter 'math)
(snip! TM "ket" "\\Ket{$0}" 'not-letter 'math)
(snip! TM "brk" "\\Braket{$0}" 'not-letter 'math)
;; sums and integrals
(snip! TM "sM" "\\sum_{$0}" 'not-letter 'math)
(snip! TM "smm" "\\sum_{$0}^{<++>}" 'not-letter 'math)
(snip! TM "intt" "\\int_{$0}^{<++>}" 'not-letter 'math)
(snip! TM "bb" "\\boxed{<VISUAL>}" 'not-letter 'math)
;; static math snippets
(snip! TM "df" "\\diff" 'math)
(snip! TM "in1" "\\int" 'math)
(snip! TM "in2" "\\iint" 'math)
(snip! TM "in3" "\\iiint" 'math)
(snip! TM "oi1" "\\oint" 'math)
(snip! TM "oi2" "\\oiint" 'math)
(snip! TM "gdd" "\\grad " 'math)
(snip! TM "pp" "^{\\prime}" 'math)
(snip! TM "cll" "\\curl " 'math)
(snip! TM "DI" "\\div " 'math)
(snip! TM "nab" "\\nabla " 'math)
(snip! TM "laa" "\\laplacian " 'math)
(snip! TM "||" "\\parallel")
(snip! TM "cdd" "\\cdots")
(snip! TM "ldd" "\\ldots")
(snip! TM "eqq" "\\equiv ")
(snip! TM "stm" "\\setminus ")
(snip! TM "sbb" "\\subset ")
(snip! TM "px" "\\approx " 'math)
(snip! TM "pt" "\\propto " 'math)
(snip! TM "::" "\\colon " 'math)
(snip! TM ">>" "\\implies ")
(snip! TM ",." "\\cdot ")
(snip! TM "btxx" "\\bigotimes ")
(snip! TM "txx" "\\otimes ")
(snip! TM "xx" "\\times ")

;; --- fonts.lua --------------------------------------------------------------

(snip! TM "sd" "\\texttt{<VISUAL>}" 'not-letter 'text)
(snip! TM "tii" "\\textit{<VISUAL>}" 'not-letter)
(snip! TM "tbb" "\\textbf{<VISUAL>}")
(snip! TM "rmm" "\\mathrm{<VISUAL>}" 'not-letter)
(snip! TM "mcc" "\\mathcal{<VISUAL>}" 'not-letter)
(snip! TM "mbf" "\\mathbf{<VISUAL>}" 'not-letter)
(snip! TM "mbb" "\\mathbb{<VISUAL>}" 'not-letter)
(snip! TM "tee" "\\text{<VISUAL>}" 'not-letter 'math)

;; --- delimiter.lua ----------------------------------------------------------

(snip! TM "l(" "\\left(<VISUAL>\\right)" 'not-letter)
(snip! TM "l<" "\\left\\langle <VISUAL>\\right\\rangle" 'not-letter)
(snip! TM "l[" "\\left[<VISUAL>\\right]" 'not-letter)
(snip! TM "l{" "\\left\\{<VISUAL>\\right\\}" 'not-letter)
(snip! TM "b(" "\\big(<VISUAL>\\big)" 'not-letter)
(snip! TM "b[" "\\big[<VISUAL>\\big]" 'not-letter)
(snip! TM "b{" "\\big\\{<VISUAL>\\big\\}" 'not-letter)
(snip! TM "\\{" "\\{<VISUAL>\\}" 'not-letter)
(snip! TM "``" "``<VISUAL>''")

;; --- static.lua (shared part) -----------------------------------------------

(snip! TM "q" "\\quad " 'manual)
(snip! TM "qq" "\\qquad ")
(snip! TM "npp" "\\newpage\n" 'line-begin)
(snip! TM "which" "\\text{ for which } " 'math)
(snip! TM "all" "\\text{ for all } " 'math)
(snip! TM "and" "\\quad \\text{and} \\quad" 'math)
(snip! TM "forall" "\\text{ for all } " 'math)
(snip! TM "toc" "\\tableofcontents" 'line-begin)
(snip! TM "inff" "\\infty")
(snip! TM "ii" "\\item " 'line-begin)
(snip! TM "--" "% --------------------------------------------- %" 'line-begin)
(snip! TM "hl" "\\hline {\\rule{0pt}{2.5ex}} \\hspace{-7pt}" 'manual 'line-begin)
