return {
  {
    'folke/lazydev.nvim',
    ft = 'lua',
    opts = {
      library = {
        { path = '${3rd}/luv/library', words = { 'vim%.uv' } },
      },
    },
  },
  {
    'neovim/nvim-lspconfig',
    event = { 'BufReadPre', 'BufNewFile' },
    dependencies = {
      { 'mason-org/mason.nvim', opts = {} }, -- puts Mason's bin/ on PATH
      { 'j-hui/fidget.nvim', opts = {} },
      'saghen/blink.cmp',
    },
    config = function()
      local attach_group = vim.api.nvim_create_augroup('lsp-attach', { clear = true })
      local highlight_group = vim.api.nvim_create_augroup('lsp-highlight', { clear = true })
      local detach_group = vim.api.nvim_create_augroup('lsp-detach', { clear = true })
      local jumps = {
        grd = { vim.lsp.buf.definition, '[G]oto [D]efinition' },
        grD = { vim.lsp.buf.declaration, '[G]oto [D]eclaration' },
        gri = { vim.lsp.buf.implementation, '[G]oto [I]mplementation' },
        grt = { vim.lsp.buf.type_definition, '[G]oto [T]ype Definition' },
        grr = { nil, '[G]oto [R]eferences', 'lsp_references' },
        gO = { nil, '[Document] Symbols', 'lsp_document_symbols' },
        gW = { nil, '[Workspace] Symbols', 'lsp_dynamic_workspace_symbols' },
      }

      vim.api.nvim_create_autocmd('LspAttach', {
        group = attach_group,
        callback = function(event)
          local function map(keys, func, desc, mode)
            vim.keymap.set(mode or 'n', keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
          end

          map('grn', vim.lsp.buf.rename, '[R]e[n]ame')
          map('gra', vim.lsp.buf.code_action, '[G]oto Code [A]ction', { 'n', 'x' })
          for keys, jump in pairs(jumps) do
            map(keys, jump[1] or function()
              require('telescope.builtin')[jump[3]]()
            end, jump[2])
          end

          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_documentHighlight, event.buf) then
            vim.api.nvim_clear_autocmds { group = highlight_group, buffer = event.buf }
            vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
              buffer = event.buf,
              group = highlight_group,
              callback = vim.lsp.buf.document_highlight,
            })
            vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
              buffer = event.buf,
              group = highlight_group,
              callback = vim.lsp.buf.clear_references,
            })
          end

          if client and client:supports_method(vim.lsp.protocol.Methods.textDocument_inlayHint, event.buf) then
            vim.lsp.inlay_hint.enable(false, { bufnr = event.buf })
            map('<leader>th', function()
              vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf })
            end, '[T]oggle Inlay [H]ints')
          end
        end,
      })

      vim.api.nvim_create_autocmd('LspDetach', {
        group = detach_group,
        callback = function(event)
          vim.lsp.util.buf_clear_references(event.buf)
          vim.api.nvim_clear_autocmds { group = highlight_group, buffer = event.buf }
        end,
      })

      vim.diagnostic.config {
        severity_sort = true,
        float = { border = 'rounded', source = 'if_many' },
        underline = false,
        signs = false,
        virtual_text = {
          source = 'if_many',
          spacing = 2,
          format = function(diagnostic)
            local severity = diagnostic.severity
            if severity <= vim.diagnostic.severity.WARN then
              return diagnostic.message
            end
            return (severity == vim.diagnostic.severity.INFO and 'info: ' or 'hint: ') .. diagnostic.message
          end,
        },
      }

      local packages_dir = vim.fn.expand '~/.platformio/packages'
      local pio_drivers = {}
      for _, driver in ipairs { '*-gcc', '*-g++' } do
        vim.list_extend(pio_drivers, vim.fn.glob(packages_dir .. '/toolchain-*/bin/' .. driver, 0, 1))
      end

      local clangd_cmd = {
        'clangd',
        '--header-insertion=never',
        '--pch-storage=memory',
        '--background-index-priority=low',
      }
      if #pio_drivers > 0 then
        clangd_cmd[#clangd_cmd + 1] = '--query-driver=' .. table.concat(pio_drivers, ',')
      end
      vim.lsp.config('*', { capabilities = require('blink.cmp').get_lsp_capabilities() })

      local servers = {
        clangd = {
          cmd = clangd_cmd,
          root_markers = { 'platformio.ini', '.clangd', 'compile_commands.json', '.git' },
        },
        pyright = {
          settings = {
            python = {
              analysis = {
                autoImportCompletions = false,
                autoSearchPaths = true,
                diagnosticMode = 'openFilesOnly',
              },
            },
          },
        },
        lua_ls = {
          settings = {
            Lua = {
              completion = { callSnippet = 'Replace' },
              workspace = { checkThirdParty = false },
            },
          },
        },
      }

      for name, server in pairs(servers) do
        vim.lsp.config(name, server)
      end

      -- Explicit list instead of mason-lspconfig (which loaded the Mason registry on every file open).
      -- Each server only attaches to its own filetypes. Add new ones here.
      vim.lsp.enable {
        'clangd',
        'pyright',
        'ruff',
        'lua_ls',
        'rust_analyzer',
        'bashls',
        'lemminx', -- xml / urdf / xacro
        'neocmake',
        'docker_language_server',
        'foam_ls', -- OpenFOAM dictionaries
      }
    end,
  },
  {
    -- Not loaded during normal editing. On a fresh machine run :MasonToolsInstall once.
    'WhoIsSethDaniel/mason-tool-installer.nvim',
    cmd = { 'MasonToolsInstall', 'MasonToolsInstallSync', 'MasonToolsUpdate', 'MasonToolsClean' },
    dependencies = { { 'mason-org/mason.nvim', opts = {} } },
    opts = {
      ensure_installed = {
        -- LSP servers
        'clangd',
        'pyright',
        'ruff',
        'lua-language-server',
        'rust-analyzer',
        'bash-language-server',
        'lemminx',
        'neocmakelsp',
        'docker-language-server',
        'foam-language-server',
        'shellcheck', -- bashls uses it for diagnostics
        -- formatters
        'stylua',
        'clang-format',
        'prettierd',
      },
      run_on_start = false,
    },
  },
}
