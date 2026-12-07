;; LaTeX-only snippets, ported from
;; ~/dotfiles/nvim/LuaSnip/tex/{environments,system,tmp,static,tensornetworks}.lua

(require "cogs/autosnippets.scm")

(define LX "latex")

;; --- static.lua (latex-only part) -------------------------------------------

(snip! LX "LL" "& ")

;; --- environments.lua -------------------------------------------------------

(snip! LX "new" "\\begin{$0}\n    <VISUAL+>\n\\end{<@>}" 'line-begin)
(snip! LX "nf" "\\begin{frame}{$0}\n    <VISUAL+>\n\\end{frame}" 'line-begin)
(snip! LX "n2" "\\begin{$0}{<++>}\n    <VISUAL+>\n\\end{<@>}" 'line-begin)
(snip! LX "n3" "\\begin{$0}{<++>}{<++>}\n    <VISUAL+>\n\\end{<@>}" 'line-begin)
(snip! LX "nt" "\\begin{topic}{$0}{<++>}\n    <VISUAL+>\n\\end{topic}" 'line-begin)
(snip! LX "nn" "\\begin{equation}\n    $0\n\\end{equation}" 'line-begin)
(snip! LX "ss" "\\begin{equation}\n    \\begin{split}\n        <VISUAL>\n    \\end{split}\n\\end{equation}" 'line-begin)
(snip! LX "all" "\\begin{align}\n    $0\n\\end{align}" 'line-begin)
(snip! LX "itt" "\\begin{itemize}\n\n    \\item $0\n\n\\end{itemize}" 'line-begin)
(snip! LX "enn" "\\begin{enumerate}\n\n    \\item $0\n\n\\end{enumerate}")
;; inline math (covers both the `([^%l])mm` and line-start variants)
(snip! LX "mm" "$$0$" 'not-lower)
;; figure (manual snippet)
(snip! LX "fig" "\\begin{figure}[htb!]\n  \\centering\n  \\includegraphics[width=$0\\linewidth]{<++>}\n  \\caption{<++>}\n  \\label{fig:<++>}\n\\end{figure}" 'manual 'line-begin)

;; --- tmp.lua ----------------------------------------------------------------

;; equation with label (the original uses a choice node; the labelled
;; variant is the first choice)
(snip! LX "beq" "\\begin{equation}\\label{eq:$0}\n  <++>\n\\end{equation}")

;; --- system.lua -------------------------------------------------------------

(snip! LX "ann" "\\annotate{<VISUAL>}{<++>}")
(snip! LX "CC" "\\cite{<VISUAL>}" 'no-word)
(snip! LX "RF" "Fig.~\\ref{<VISUAL>}" 'no-word)
(snip! LX "RE" "Eq.~\\eqref{<VISUAL>}" 'no-word)
(snip! LX "RR" "~\\ref{<VISUAL>}" 'no-word)
(snip! LX "dcc" "\\documentclass[$0]{<++>}" 'line-begin)
(snip! LX "pack" "\\usepackage{<VISUAL>}" 'line-begin)
(snip! LX "inn" "\\input{~/dotfiles/config/latex/templates/$0}" 'line-begin)
(snip! LX "lbl" "\\label{<VISUAL>}")
(snip! LX "hpp" "\\hphantom{<VISUAL>}")
(snip! LX "TODOO" "\\TODO{<VISUAL>}")
(snip! LX "nc" "\\newcommand{$0}{<++>}" 'manual 'line-begin)
(snip! LX "sii" "\\si{$0}")
(snip! LX "SIG" "\\SI{$0}{GPa}" 'manual)
(snip! LX "SIV" "\\SI{$0}{eV}" 'manual)
(snip! LX "SI" "\\SI{$0}{<++>}" 'manual)
(snip! LX "url" "\\url{<VISUAL>}" 'manual)
(snip! LX "vs" "\\vspace{<VISUAL>}" 'manual)
(snip! LX "h1" "\\section{<VISUAL>}")
(snip! LX "h2" "\\subsection{<VISUAL>}")
(snip! LX "h3" "\\subsubsection{<VISUAL>}")

;; --- tensornetworks.lua (all inside tikzpicture) ------------------------------

(snip! LX "tl" "\\node[ltensor]    (A$0) at (<++>) {};" 'tikz)
(snip! LX "ltl" "\\node[ltensor, label=\\($0\\)]    (A<++>) at (<++>) {};" 'tikz)
(snip! LX "tr" "\\node[rtensor]    (A$0) at (<++>) {};" 'tikz)
(snip! LX "ltr" "\\node[rtensor, label=\\($0\\)]    (A<++>) at (<++>) {};" 'tikz)
(snip! LX "tw" "\\node[wtensor]    (A$0) at (<++>) {};" 'tikz)
(snip! LX "ltw" "\\node[widetensor, label=\\($0\\)]    (A<++>) at (<++>) {};" 'tikz)
(snip! LX "te" "\\node[etensor]    (A$0) at (<++>) {};" 'tikz)
(snip! LX "lte" "\\node[etensor, label=\\($0\\)]    (A<++>) at (<++>) {};" 'tikz)
(snip! LX "to" "\\node[notensor]    (A$0) at (<++>) {};" 'tikz)
(snip! LX "ta" "\\node[atensor]    (A$0) at (<++>) {};" 'tikz)
(snip! LX "lta" "\\node[atensor, label=\\($0\\)]    (A<++>) at (<++>) {};" 'tikz)
(snip! LX "td" "\\node[dtensor]    (A$0) at (<++>) {};" 'tikz)
(snip! LX "ltd" "\\node[dtensor, label=\\($0\\)]    (A<++>) at (<++>) {};" 'tikz)
(snip! LX "indr" "\\draw (A$0.east) -- +(0.5, 0) node[right, idx_label] {$<++>$};" 'tikz)
(snip! LX "indl" "\\draw (A$0.west) -- +(-0.5, 0) node[left, idx_label] {$<++>$};" 'tikz)
(snip! LX "indu" "\\draw (A$0.north) -- +(0, 0.5) node[above, idx_label] {$<++>$};" 'tikz)
(snip! LX "indb" "\\draw (A$0.south) -- +(0, -0.5) node[below, idx_label] {$<++>$};" 'tikz)
(snip! LX "drr" "\\draw (A$0.east) -- +(0.5, 0);" 'tikz)
(snip! LX "drl" "\\draw (A$0.west) -- +(-0.5, 0);" 'tikz)
(snip! LX "dru" "\\draw (A$0.north) -- +(0, 0.5);" 'tikz)
(snip! LX "drd" "\\draw (A$0.south) -- +(0, -0.5);" 'tikz)
(snip! LX "drc" "\\draw (A$0) --" 'tikz)
(snip! LX "dco" "(A$0) --" 'tikz)
(snip! LX "dce" "(A$0);" 'tikz)
(snip! LX "rcl" "\\draw[rounded corners] ($0) -- +(-0.5, 0) -- +(-0.5, -2) -- +(0, -2);" 'tikz)
(snip! LX "rcr" "\\draw[rounded corners] ($0) -- +(0.5, 0) -- +(0.5, -2) -- +(0, -2);" 'tikz)
(snip! LX "idu" "node[above, idx_label] {$j$}" 'tikz)
(snip! LX "idr" "node[right, idx_label] {$j$}" 'tikz)
(snip! LX "idd" "node[below, idx_label] {$j$}" 'tikz)
(snip! LX "idl" "node[left, idx_label] {$j$}" 'tikz)
(snip! LX "ttk" "\\begin{tikzpicture}[tensornetwork]\n    $0\n\\end{tikzpicture}")
