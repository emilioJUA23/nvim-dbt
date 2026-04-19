local config = require("dbt.config")
local commands = require("dbt.commands")
local lsp = require("dbt.lsp")
local util = require("dbt.util")

local M = {}
local _initialized = false

function M.setup(opts)
  config.setup(opts)

  if _initialized then
    return
  end
  _initialized = true

  commands.register()

  local cfg = config.get()

  vim.api.nvim_create_autocmd("FileType", {
    pattern = "sql",
    group = vim.api.nvim_create_augroup("DbtSqlBuffers", { clear = true }),
    callback = function(ev)
      local project_root = util.find_project_root(vim.api.nvim_buf_get_name(ev.buf))
      if not project_root then
        return
      end

      if cfg.keymaps.enabled then
        local kopts = { buffer = ev.buf, silent = true }
        local km = cfg.keymaps
        vim.keymap.set("n", km.run_model, function()
          local model = util.get_model_name(vim.api.nvim_buf_get_name(ev.buf))
          require("dbt.runner").run_model(model, {
            cwd = project_root,
            on_exit = require("dbt.ui").dbt_output_to_qf,
          })
        end, kopts)

        vim.keymap.set("n", km.test_model, function()
          local model = util.get_model_name(vim.api.nvim_buf_get_name(ev.buf))
          require("dbt.runner").test_model(model, {
            cwd = project_root,
            on_exit = require("dbt.ui").dbt_output_to_qf,
          })
        end, kopts)

        vim.keymap.set("n", km.compile_model, function()
          local model = util.get_model_name(vim.api.nvim_buf_get_name(ev.buf))
          require("dbt.runner").compile_model(model, { cwd = project_root })
        end, kopts)

        vim.keymap.set("n", km.show_compiled_sql, function()
          local model = util.get_model_name(vim.api.nvim_buf_get_name(ev.buf))
          local sql = require("dbt.parser").get_compiled_sql(model, project_root)
          require("dbt.ui").show_compiled_sql(model, sql)
        end, kopts)

        vim.keymap.set("n", km.lineage, function()
          local model = util.get_model_name(vim.api.nvim_buf_get_name(ev.buf))
          require("dbt.lineage").show(model, project_root)
        end, kopts)
      end

      lsp.setup_buffer_keymaps(ev.buf)
    end,
  })
end

M.go_to_ref = lsp.go_to_ref
M.hover_ref = lsp.hover_ref
M.statusline = require("dbt.ui").statusline_component

return M
