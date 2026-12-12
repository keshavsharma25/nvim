local function rustfmt_args(_, ctx)
    local manifest = vim.fs.find('Cargo.toml', {
        path = ctx.dirname,
        upward = true,
    })[1]
    assert(manifest, 'No Cargo.toml found')

    local result = vim.system({
        'cargo',
        'metadata',
        '--no-deps',
        '--format-version',
        '1',
        '--manifest-path',
        manifest,
    }, {
        cwd = vim.fs.dirname(manifest),
        text = true,
    }):wait()
    assert(result.code == 0, result.stderr)

    for _, pkg in ipairs(vim.json.decode(result.stdout).packages) do
        if
            vim.fs.normalize(pkg.manifest_path) == vim.fs.normalize(manifest)
        then
            return { '--emit=stdout', '--edition=' .. pkg.edition }
        end
    end

    error('Could not resolve Rust edition')
end

return {
    -- Autoformat
    'stevearc/conform.nvim',
    event = { 'BufReadPre', 'BufNewFile' },
    keys = {
        {
            '<F3>',
            function()
                require('conform').format({ async = false, lsp_fallback = true })
            end,
            mode = { 'n', 'v' },
            desc = 'Conform: Format buffer',
        },
    },
    opts = {
        notify_on_error = true,
        format_on_save = function(bufnr)
            return {
                timeout_ms = 2000,
                lsp_fallback = true,
            }
        end,
        formatters_by_ft = {
            asm = { 'asmfmt' },
            sh = { 'shfmt' },
            bash = { 'shfmt' },
            zsh = { 'shfmt' },
            c = { 'clang_format' },
            lua = { 'stylua' },
            go = { 'goimports', 'gofmt' },
            rust = { 'rustfmt', lsp_format = 'fallback' },
            python = { 'ruff_format' },
            javascript = { 'biome', 'prettierd', stop_after_first = true },
            typescript = { 'biome', 'prettierd', stop_after_first = true },
            typescriptreact = { 'prettierd', 'biome', stop_after_first = true },
            json = { 'biome', 'prettierd', stop_after_first = true },
            jsonc = { 'biome', 'prettierd', stop_after_first = true },
            markdown = { 'prettierd' },
            ocaml = { 'ocamlformat' },
            toml = { 'taplo' },
            yaml = { 'yamlfmt' },
            ['*'] = { 'trim_whitespace' },
        },
        formatters = {
            lean_fmt = {
                command = 'lake',
                args = {
                    'exe',
                    'lean-fmt',
                    'format',
                    '-',
                    '--stdin-filename',
                    '$FILENAME',
                },
                stdin = true,
                cwd = function(_, ctx)
                    return vim.fs.root(ctx.dirname, {
                        'lakefile.lean',
                        'lakefile.toml',
                    })
                end,
                require_cwd = true,
            },
            rustfmt = {
                command = 'rustfmt',
                cwd = function(_, ctx)
                    return vim.fs.root(ctx.dirname, {
                        'rust-toolchain.toml',
                        'rust-toolchain',
                    })
                end,
                args = rustfmt_args,
            },
            biome = {
                require_cwd = true,
                args = { 'format', '--stdin-file-path', '$FILENAME' },
                exit_codes = { 0, 1 },
            },
        },
    },
    config = function(_, opts)
        require('conform').setup(opts)

        vim.api.nvim_create_autocmd('BufWritePre', {
            pattern = '*.lua',
            group = vim.api.nvim_create_augroup(
                'ConformLuaFormat',
                { clear = true }
            ),
            callback = function(args)
                require('conform').format({
                    bufnr = args.buf,
                    async = false, -- Sync for save to avoid partial writes
                    timeout_ms = 1000,
                    lsp_fallback = true,
                })
            end,
        })
    end,
}
