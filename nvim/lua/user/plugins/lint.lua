-- Formatting (conform.nvim) across all filetypes, with LSP fallback.
vim.pack.add({
    "https://github.com/stevearc/conform.nvim",
})

local conform = require("conform")

-- deno reads from stdin with `-`; `--ext md` tells it to treat it as markdown.
conform.formatters.deno_fmt = {
    command = "deno",
    args = { "fmt", "--ext", "md", "-" },
    stdin = true,
}

conform.setup({
    formatters_by_ft = {
        markdown = { "deno_fmt" },
    },
    format_on_save = {
        timeout_ms = 1000,
        lsp_format = "fallback",
    },
})

-- Manual format (uppercase F; <leader>f is taken by fzf files).
vim.keymap.set({ "n", "v" }, "<leader>F", function()
    conform.format({ async = true, lsp_format = "fallback" })
end, { desc = "[F]ormat buffer" })
