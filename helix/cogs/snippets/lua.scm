;; Lua snippets, ported from ~/dotfiles/nvim/LuaSnip/lua.lua

(require "cogs/autosnippets.scm")

(snip! "lua" "pp" "print(<VISUAL>)" 'line-begin)
(snip! "lua" "XX" "do return end" 'line-begin)
