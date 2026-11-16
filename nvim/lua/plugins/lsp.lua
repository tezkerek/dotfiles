local motion = require('motions')

local M = {}

--- @param client vim.lsp.Client?
--- @param bufnr integer
local function on_lsp_attach(client, bufnr)
    local function map(modes, lhs, rhs, desc)
        vim.keymap.set(modes, lhs, rhs, {
            silent = true,
            buf = bufnr,
            desc = desc,
        })
    end

    vim.lsp.codelens.enable(true, { bufnr = bufnr })

    map('n', 'gD', vim.lsp.buf.declaration, 'Go to declaration')
    map('n', 'gd', vim.lsp.buf.definition, 'Go to definition')
    map({ 'n', 'i' }, '<M-k>', vim.lsp.buf.signature_help, 'Show signature')
    map('n', '<M-CR>', vim.lsp.buf.code_action, 'Code action')
    map('n', '<F2>', vim.lsp.buf.rename, 'Rename')

    motion.map_motion(']d', '[d', function()
        vim.diagnostic.jump { count = 1 }
    end, function()
        vim.diagnostic.jump { count = -1 }
    end, 'diagnostic', { buffer = bufnr })
    map('n', '<space>e', vim.diagnostic.open_float, 'Show diagnostic')
    map('n', '<space>lq', vim.diagnostic.setloclist, 'Diagnostics in qf')

    map('n', '<Space>lwa', vim.lsp.buf.add_workspace_folder, 'Add workspace')
    map(
        'n',
        '<Space>lwr',
        vim.lsp.buf.remove_workspace_folder,
        'Remove workspace'
    )
    map('n', '<Space>lwl', function()
        print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
    end, 'List workspaces')

    if client ~= nil then
        if client.server_capabilities.documentFormattingProvider then
            map('n', '<space>cF', function()
                vim.lsp.buf.format { async = true }
            end, 'Format')
        elseif client.server_capabilities.documentRangeFormattingProvider then
            map('n', '<space>cF', vim.lsp.buf.range_formatting, 'Format')
        end
    end

    require('lsp_signature').on_attach()
end

local capabilities = require('cmp_nvim_lsp').default_capabilities()

--- @param servers string[]
--- @return string?
local function first_available_server(servers)
    for _, server in ipairs(servers) do
        local config = vim.lsp.config[server]
        if type(config.cmd) == 'function' then
            -- No idea how to inspect a function cmd
            return server
        end
        if config and vim.fn.executable(config.cmd[1]) == 1 then
            return server
        end
    end
end

--- @type (string|string[])[]
local servers = {
    { 'pyrefly', 'basedpyright', 'pyright' },
    'rust_analyzer',
    { 'vtsls', 'ts_ls' },
    'clangd',
    'hls',
    'lua_ls',
    'cssls',
}

function M.setup()
    vim.api.nvim_create_autocmd('LspAttach', {
        callback = function(args)
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            on_lsp_attach(client, args.buf)
        end,
    })

    local last_restart = {}
    vim.lsp.config('*', {
        capabilities = capabilities,
        on_exit = function(code, signal, client_id)
            if code == 0 and (signal == 0 or signal == 15) then
                return
            end
            local client = vim.lsp.get_client_by_id(client_id)
            if not client or not vim.lsp.is_enabled(client.name) then
                return
            end
            local name = client.name
            local now = vim.uv.now()
            if now - (last_restart[name] or 0) < 10000 then
                return
            end
            last_restart[name] = now
            vim.defer_fn(function()
                vim.lsp.enable(name)
            end, 1000)
        end,
    })

    vim.lsp.config('lua_ls', {
        settings = {
            Lua = {
                runtime = {
                    version = 'LuaJIT',
                    path = { 'lua/?.lua', 'lua/?/init.lua' },
                },
                diagnostics = { globals = { 'vim' } },
                workspace = {
                    checkThirdParty = false,
                    library = { vim.env.VIMRUNTIME },
                },
            },
        },
    })

    vim.lsp.config(
        'cssls',
        { cmd = { 'vscode-css-languageserver', '--stdio' } }
    )

    vim.lsp.config('hls', {
        filetypes = { 'haskell', 'lhaskell' },
        single_file_support = true,
        settings = {
            haskell = {
                plugin = {
                    semanticTokens = {
                        globalOn = true,
                    },
                    cabal = {
                        globalOn = true,
                    },
                },
            },
        },
    })

    for _, entry in ipairs(servers) do
        local lsp
        if type(entry) == 'table' then
            lsp = first_available_server(entry)
        else
            lsp = entry
        end
        if lsp then
            vim.lsp.enable(lsp)
        end
    end
end

return M
