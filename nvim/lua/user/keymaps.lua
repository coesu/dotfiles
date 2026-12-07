vim.g.mapleader = " "
vim.g.maplocalleader = " "

vim.keymap.set("v", "J", ":m '>+1<CR>gv=gv", { silent = true })
vim.keymap.set("v", "K", ":m '<-2<CR>gv=gv", { silent = true })

vim.keymap.set("n", "J", "mzJ`z")
vim.keymap.set("n", "<C-d>", "<C-d>zz")
vim.keymap.set("n", "<C-u>", "<C-u>zz")
vim.keymap.set("n", "n", "nzzzv")
vim.keymap.set("n", "N", "Nzzzv")

-- Navigate buffers
vim.keymap.set("n", "<S-l>", vim.cmd.bnext, { silent = true })
vim.keymap.set("n", "<S-h>", vim.cmd.bprevious, { silent = true })

-- Splits
vim.keymap.set("n", "<leader>-", "<cmd>split<CR>", { desc = "split" })
vim.keymap.set("n", "<leader>v", "<cmd>vsplit<CR>", { desc = "split" })

-- resize
vim.keymap.set("n", "<M-j>", "<cmd>resize +10<CR>")
vim.keymap.set("n", "<M-k>", "<cmd>resize -10<CR>")
vim.keymap.set("n", "<M-h>", "<cmd>vertical resize -10<CR>")
vim.keymap.set("n", "<M-l>", "<cmd>vertical resize +10<CR>")

vim.keymap.set("n", "<C-f>", "<cmd>silent !tmux neww tmux-sessionizer<CR>")
-- vim.keymap.set("n", "<M-n>", "<cmd>silent !tmux neww tmux-sessionizer -s 0<CR>")
-- vim.keymap.set("n", "<M-e>", "<cmd>silent !tmux neww tmux-sessionizer -s 1<CR>")
-- vim.keymap.set("n", "<M-i>", "<cmd>silent !tmux neww tmux-sessionizer -s 2<CR>")
-- vim.keymap.set("n", "<M-o>", "<cmd>silent !tmux neww tmux-sessionizer -s 3<CR>")

-- Visual --
-- Stay in indent mode
vim.keymap.set("v", "<", "<gv")
vim.keymap.set("v", ">", ">gv")

-- greatest remap ever
vim.keymap.set("x", "<leader>p", [["_dP]])

-- next greatest remap ever : asbjornHaland
vim.keymap.set({ "n", "v" }, "<leader>y", [["+y]])
vim.keymap.set("n", "<leader>Y", [["+Y]])

vim.keymap.set({ "n", "v" }, "<leader>d", [["_d]])

vim.keymap.set("n", "Q", "<nop>")

vim.keymap.set("n", "<leader>c", function()
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    vim.fn.setreg("+", table.concat(lines, "\n"))
    vim.notify("Copied buffer to clipboard", vim.log.levels.INFO)
end, { desc = "Copy buffer content" })

vim.keymap.set("n", "<leader>r", '<cmd>!tmux send-keys -t 1 Up Enter<CR><CR>')
