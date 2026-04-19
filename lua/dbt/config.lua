local M = {}

local defaults = {
  dbt_command = "dbt",
  target_path = "target",
  profiles_dir = nil,
  project_dir = nil,
  flags = {},
  runner = {
    timeout = 120000,
  },
  ui = {
    float_border = "rounded",
    compiled_sql_width = 0.8,
    compiled_sql_height = 0.8,
  },
  keymaps = {
    enabled = true,
    run_model = "<leader>dr",
    test_model = "<leader>dt",
    compile_model = "<leader>dc",
    show_compiled_sql = "<leader>ds",
    lineage = "<leader>dl",
    go_to_ref = "gd",
  },
}

local current = {}

function M.setup(opts)
  current = vim.tbl_deep_extend("force", defaults, opts or {})
end

function M.get()
  if vim.tbl_isempty(current) then
    current = vim.deepcopy(defaults)
  end
  return current
end

return M
