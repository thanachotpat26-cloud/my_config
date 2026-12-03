-- Jupyter-notebook workflow:
--   * .ipynb files open as plain Python with `# %%` cell markers (jupytext) and save back to .ipynb
--   * molten-nvim runs cells in a real Jupyter kernel and shows output under each cell
--   * image.nvim draws plots inline (kitty graphics protocol, works in Ghostty)
-- Also works in any plain .py file that uses `# %%` cells.

local MARKER = '^# %%'

-- Start a kernel for the project's venv ($VIRTUAL_ENV or ./.venv), registering it once as a user kernelspec.
local function init_kernel()
  local venv = vim.env.VIRTUAL_ENV
  if not venv and vim.uv.fs_stat(vim.fn.getcwd() .. '/.venv') then
    venv = vim.fn.getcwd() .. '/.venv'
  end
  if not venv then
    vim.cmd 'MoltenInit' -- no venv: pick a kernel from the list
    return
  end
  local name = (vim.fn.fnamemodify(venv, ':h:t'):lower():gsub('[^%w%-_.]', '-'))
  local spec = vim.fn.expand '~/.local/share/jupyter/kernels/' .. name
  if not vim.uv.fs_stat(spec) then
    local res = vim.system({ venv .. '/bin/python', '-m', 'ipykernel', 'install', '--user', '--name', name, '--display-name', name }):wait()
    if res.code ~= 0 then
      vim.notify('ipykernel missing in ' .. venv .. ' (uv add --dev ipykernel)\n' .. (res.stderr or ''), vim.log.levels.ERROR)
      return
    end
  end
  vim.cmd('MoltenInit ' .. name)
end

-- All cells in the buffer as { start, finish, markdown } (marker lines excluded).
local function cells()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local list, start, md = {}, 1, false
  for i, l in ipairs(lines) do
    if l:match(MARKER) then
      if i > start then
        list[#list + 1] = { start, i - 1, md }
      end
      start, md = i + 1, l:match '%[markdown%]' ~= nil
    end
  end
  if start <= #lines then
    list[#list + 1] = { start, #lines, md }
  end
  return list
end

local function current_cell()
  local cur = vim.fn.line '.'
  for _, c in ipairs(cells()) do
    if cur <= c[2] then
      return c
    end
  end
end

local function eval(c)
  -- skip markdown cells and cells that are only blank lines
  if c and not c[3] and vim.fn.join(vim.fn.getline(c[1], c[2]), ''):match '%S' then
    vim.fn.MoltenEvaluateRange(c[1], c[2])
  end
end

local function run_cell(advance)
  local c = current_cell()
  eval(c)
  if advance and c and c[2] + 2 <= vim.fn.line '$' then
    vim.api.nvim_win_set_cursor(0, { c[2] + 2, 0 })
  end
end

local function new_cell()
  local c = current_cell()
  local at = c and c[2] or vim.fn.line '$'
  vim.api.nvim_buf_set_lines(0, at, at, false, { '', '# %%', '' })
  vim.api.nvim_win_set_cursor(0, { at + 3, 0 })
  vim.cmd 'startinsert'
end

local function jump(dir)
  if dir < 0 then
    vim.fn.search(MARKER, 'bcW') -- step onto the current cell's marker first
  end
  if vim.fn.search(MARKER, dir > 0 and 'W' or 'bW') > 0 and vim.fn.line '.' < vim.fn.line '$' then
    vim.cmd 'normal! j'
  end
end

return {
  {
    'GCBallesteros/jupytext.nvim',
    lazy = false, -- must be loaded before an .ipynb is read
    opts = {
      style = 'percent',
      output_extension = 'auto',
      force_ft = nil,
      -- explicit format for Python: `auto` fails on notebooks without language_info metadata
      custom_language_formatting = { python = { extension = 'py', style = 'percent' } },
    },
    config = function(_, opts)
      -- jupytext.nvim crashes on empty/new notebooks and on ones without kernelspec metadata:
      -- turn empty/missing files into a blank Python notebook and default the language to Python.
      local utils = require 'jupytext.utils'
      local get_metadata = utils.get_ipynb_metadata
      utils.get_ipynb_metadata = function(filename)
        local path = vim.fn.expand(filename)
        if vim.fn.getfsize(path) <= 0 then
          vim.fn.writefile({
            vim.json.encode {
              cells = { { cell_type = 'code', metadata = vim.empty_dict(), source = {}, outputs = {}, execution_count = vim.NIL } },
              metadata = { kernelspec = { name = 'python3', display_name = 'Python 3', language = 'python' } },
              nbformat = 4,
              nbformat_minor = 5,
            },
          }, path)
        end
        local ok, meta = pcall(get_metadata, filename)
        if ok and meta.language then
          return meta
        end
        return { language = 'python', extension = 'py' }
      end

      -- Run conversions through one warm jupytext process instead of spawning the CLI on
      -- every open/save (~0.2 s each). Falls back to the CLI if the worker can't be used.
      local commands = require 'jupytext.commands'
      local run_cli = commands.run_jupytext_command
      local worker = { job = nil, partial = '', replies = {}, next_id = 0 }

      local function start_worker()
        if worker.job then
          return true
        end
        local exe = vim.fn.exepath 'jupytext'
        local shebang = exe ~= '' and (vim.fn.readfile(exe, '', 1)[1] or '') or ''
        local python = shebang:match '^#!(%S+python%S*)$'
        local script = vim.fn.stdpath 'config' .. '/scripts/jupytext_server.py'
        if not python or vim.fn.filereadable(script) == 0 then
          return false
        end
        local job = vim.fn.jobstart({ python, script }, {
          on_stdout = function(_, data)
            data[1] = worker.partial .. data[1]
            worker.partial = table.remove(data)
            for _, line in ipairs(data) do
              local ok, reply = pcall(vim.json.decode, line)
              if ok and type(reply) == 'table' and reply.id then
                worker.replies[reply.id] = reply
              end
            end
          end,
          on_exit = function()
            worker.job, worker.partial = nil, ''
          end,
        })
        worker.job = job > 0 and job or nil
        return worker.job ~= nil
      end

      local function unescape(s) -- jupytext.nvim passes shellescape()d paths
        local inner = s:match "^'(.*)'$"
        return inner and inner:gsub("'\\''", "'") or s
      end

      commands.run_jupytext_command = function(input_file, options)
        if not start_worker() then
          return run_cli(input_file, options)
        end
        local args = { unescape(input_file) }
        for name, value in pairs(options) do
          args[#args + 1] = value == '' and name or (name .. '=' .. unescape(value))
        end
        worker.next_id = worker.next_id + 1
        local id = worker.next_id
        vim.fn.chansend(worker.job, vim.json.encode { id = id, args = args } .. '\n')
        if not vim.wait(30000, function() return worker.replies[id] ~= nil or worker.job == nil end, 2) or not worker.replies[id] then
          return run_cli(input_file, options) -- worker died or hung: do it the slow way
        end
        local reply = worker.replies[id]
        worker.replies[id] = nil
        if reply.code ~= 0 then
          print(reply.output)
          vim.api.nvim_err_writeln('jupytext ' .. table.concat(args, ' ') .. ': ' .. reply.code)
        end
      end

      -- warm the worker up in the background when starting in a folder with notebooks
      vim.api.nvim_create_autocmd('VimEnter', {
        once = true,
        callback = function()
          if vim.fn.glob('*.ipynb', false, true)[1] then
            vim.defer_fn(start_worker, 100)
          end
        end,
      })

      require('jupytext').setup(opts)
    end,
  },
  {
    '3rd/image.nvim',
    lazy = true,
    opts = {
      backend = 'kitty', -- Ghostty speaks the kitty graphics protocol
      processor = 'magick_cli', -- needs the `magick`/`convert` CLI (no luarocks)
      integrations = {}, -- only used by molten, not for markdown files
      max_width = 100,
      max_height = 20,
      max_height_window_percentage = math.huge,
      max_width_window_percentage = math.huge,
      window_overlap_clear_enabled = true,
      tmux_show_only_in_active_window = true,
      -- hide plots when switching tmux panes (needs `focus-events on` in tmux.conf)
      editor_only_render_when_focused = true,
    },
  },
  {
    'benlubas/molten-nvim',
    version = '^1.0.0',
    -- loads on the first <leader>j / ]j / [j press, so opening .py files stays as fast as before
    keys = {
      { '<leader>ji', init_kernel, desc = 'Jupyter: [I]nit kernel' },
      { '<leader>jr', function() run_cell(false) end, desc = 'Jupyter: [R]un cell' },
      { '<leader>jn', function() run_cell(true) end, desc = 'Jupyter: Run cell and go to [N]ext' },
      {
        '<leader>ja',
        function()
          for _, c in ipairs(cells()) do
            eval(c)
          end
        end,
        desc = 'Jupyter: Run [A]ll cells',
      },
      { '<leader>jl', '<cmd>MoltenEvaluateLine<cr>', desc = 'Jupyter: Run [L]ine' },
      { '<leader>jr', ':<C-u>MoltenEvaluateVisual<cr>gv<Esc>', mode = 'x', silent = true, desc = 'Jupyter: [R]un selection' },
      { '<leader>jo', '<cmd>noautocmd MoltenEnterOutput<cr>', desc = 'Jupyter: Open [O]utput window' },
      { '<leader>jh', '<cmd>MoltenHideOutput<cr>', desc = 'Jupyter: [H]ide output' },
      { '<leader>jd', '<cmd>MoltenDelete<cr>', desc = 'Jupyter: [D]elete cell output' },
      { '<leader>jc', new_cell, desc = 'Jupyter: New [C]ell below' },
      { '<leader>jx', '<cmd>MoltenInterrupt<cr>', desc = 'Jupyter: Interrupt kernel' },
      { '<leader>jR', '<cmd>MoltenRestart!<cr>', desc = 'Jupyter: [R]estart kernel (clear outputs)' },
      { ']j', function() jump(1) end, desc = 'Jupyter: Next cell' },
      { '[j', function() jump(-1) end, desc = 'Jupyter: Previous cell' },
    },
    dependencies = { '3rd/image.nvim' },
    build = ':UpdateRemotePlugins',
    init = function()
      -- inline plots need ImageMagick; without it, text output still works
      local has_magick = vim.fn.executable 'magick' == 1 or vim.fn.executable 'convert' == 1
      vim.g.molten_image_provider = has_magick and 'image.nvim' or 'none'
      vim.g.molten_output_win_max_height = 20
      vim.g.molten_auto_open_output = false -- show output as virtual text below the cell instead
      vim.g.molten_virt_text_output = true
      -- keep false: true pushes output under the next cell's `# %%` and makes plots cover the
      -- "Out[n]" text (image.nvim draws right under the cell while molten's text sits there)
      vim.g.molten_virt_lines_off_by_1 = false
      vim.g.molten_wrap_output = true
    end,
  },
}
