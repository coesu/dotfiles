vim.o.clipboard = "unnamedplus"
vim.o.expandtab = true
vim.o.signcolumn = "yes"
vim.o.nu = true
vim.o.relativenumber = true

vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4

vim.o.guicursor = ""

vim.o.swapfile = false
vim.o.backup = false
local undodir = os.getenv("HOME") .. "/.cache/nvim/undodir"
vim.fn.mkdir(undodir, "p")
vim.o.undodir = undodir
vim.o.undofile = true

vim.o.hlsearch = false
vim.o.incsearch = true
vim.o.ignorecase = true
vim.o.smartcase = true

vim.o.splitright = true
vim.o.splitbelow = true
vim.o.updatetime = 250
vim.o.confirm = true

vim.o.termguicolors = true

vim.o.scrolloff = 8
