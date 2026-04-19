local M = {}

function M.find_project_root(start_path)
  local path = start_path or vim.fn.expand("%:p:h")
  local found = vim.fs.find("dbt_project.yml", {
    upward = true,
    path = path,
    type = "file",
  })
  if found and found[1] then
    return vim.fn.fnamemodify(found[1], ":h")
  end
  return nil
end

function M.get_model_name(filepath)
  local name = vim.fn.fnamemodify(filepath or vim.api.nvim_buf_get_name(0), ":t:r")
  return name
end

function M.get_model_path_relative(filepath, project_root)
  filepath = filepath or vim.api.nvim_buf_get_name(0)
  project_root = project_root or M.find_project_root(filepath)
  if not project_root then
    return nil
  end
  return filepath:sub(#project_root + 2)
end

function M.is_sql_model(filepath)
  filepath = filepath or vim.api.nvim_buf_get_name(0)
  return filepath:match("%.sql$") ~= nil
end

function M.notify(msg, level)
  vim.notify("[nvim-dbt] " .. msg, level or vim.log.levels.INFO)
end

function M.notify_err(msg)
  M.notify(msg, vim.log.levels.ERROR)
end

return M
