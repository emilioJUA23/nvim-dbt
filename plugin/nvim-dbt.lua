if vim.g.loaded_nvim_dbt then
  return
end
vim.g.loaded_nvim_dbt = true

-- Auto-initialize with defaults so the plugin works without an explicit setup() call
-- and so lazy.nvim can trigger loading via cmd = { "DbtRun", ... }.
-- If the user calls require("dbt").setup(opts) later, it merges and overwrites.
require("dbt").setup()
