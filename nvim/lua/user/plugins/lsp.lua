vim.pack.add({
    "https://github.com/neovim/nvim-lspconfig",
})

vim.lsp.config("lua_ls", {
    settings = { Lua = { workspace = { library = vim.api.nvim_get_runtime_file("", true) } } }
})
vim.lsp.config("rust_analyzer", {
    settings = {
        ["rust-analyzer"] = {
            cargo = {
                features = "all",
            },
            checkOnSave = {
                enable = true,
            },
            check = {
                command = "clippy",
            },
            imports = {
                group = {
                    enable = false,
                },
            },
            completion = {
                postfix = {
                    enable = false,
                },
            },
        },
    },
})

vim.lsp.enable({ 'lua_ls', 'julials', 'rust_analyzer', 'texlab', 'clangd', 'pyright', 'ruff' })

vim.diagnostic.config({ virtual_text = true, virtual_lines = false })

vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('my.lsp', { clear = true }),
    callback = function(args)
        local fzf = require("fzf-lua")
        local function map(lhs, rhs, desc)
            vim.keymap.set("n", lhs, rhs, { buffer = args.buf, desc = desc })
        end

        map("gd", fzf.lsp_definitions, "LSP Definition")
        map("gr", fzf.lsp_references, "LSP References")
        map("gI", fzf.lsp_implementations, "LSP Implementations")
        map("gD", fzf.lsp_declarations, "LSP Declarations")
        map("<leader>D", fzf.lsp_typedefs, "LSP Type Definition")
        map("<leader>ca", fzf.lsp_code_actions, "LSP Code Actions")
        map("<leader>ws", fzf.lsp_live_workspace_symbols, "[W]orkspace [S]ymbols")
        map("grn", vim.lsp.buf.rename, "LSP Rename")
        map("K", vim.lsp.buf.hover, "LSP Hover")
    end,
})
