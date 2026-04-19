local config = require("dbt.config")
local util = require("dbt.util")

local M = {}

local function calc_float_dims(width_pct, height_pct)
  local width = math.floor(vim.o.columns * width_pct)
  local height = math.floor(vim.o.lines * height_pct)
  local row = math.floor((vim.o.lines - height) / 2)
  local col = math.floor((vim.o.columns - width) / 2)
  return width, height, row, col
end

function M.open_float(content, opts)
  opts = opts or {}
  local cfg = config.get()
  local ui_cfg = cfg.ui

  local width, height, row, col = calc_float_dims(
    opts.width or ui_cfg.compiled_sql_width,
    opts.height or ui_cfg.compiled_sql_height
  )

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(content, "\n", { plain = true }))
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = opts.filetype or "sql"

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
    style = "minimal",
    border = ui_cfg.float_border,
    title = opts.title and (" " .. opts.title .. " ") or nil,
    title_pos = "center",
  })

  vim.keymap.set("n", "q", function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = buf, nowait = true })
  vim.keymap.set("n", "<Esc>", function()
    vim.api.nvim_win_close(win, true)
  end, { buffer = buf, nowait = true })

  return buf, win
end

function M.show_compiled_sql(model_name, sql)
  if not sql or sql == "" then
    util.notify_err("No compiled SQL found for " .. model_name .. ". Run :DbtCompile first.")
    return
  end
  M.open_float(sql, { title = "Compiled SQL: " .. model_name, filetype = "sql" })
end

function M.populate_quickfix(items, title)
  vim.fn.setqflist({}, "r", { title = title or "dbt results", items = items })
  vim.cmd("copen")
end

function M.dbt_output_to_qf(output, label)
  local items = {}
  for _, line in ipairs(output.stdout) do
    local severity = output.ok and "I" or "E"
    table.insert(items, { text = line, type = severity })
  end
  for _, line in ipairs(output.stderr) do
    table.insert(items, { text = line, type = "E" })
  end

  if #items == 0 then
    util.notify(label .. (output.ok and " succeeded." or " failed (no output)."))
    return
  end

  M.populate_quickfix(items, label)
end

function M.show_model_info(model_name, node)
  if not node then
    util.notify_err("Model not found in manifest: " .. model_name)
    return
  end

  local lines = {
    "Model: " .. node.name,
    "Path:  " .. (node.original_file_path or "unknown"),
    "Schema: " .. (node.schema or "unknown"),
    "Materialization: " .. (node.config and node.config.materialized or "unknown"),
    "",
    "Description:",
    node.description ~= "" and node.description or "(no description)",
  }

  if node.columns then
    table.insert(lines, "")
    table.insert(lines, "Columns:")
    for col_name, col in pairs(node.columns) do
      local desc = col.description ~= "" and (" — " .. col.description) or ""
      table.insert(lines, "  " .. col_name .. desc)
    end
  end

  M.open_float(table.concat(lines, "\n"), {
    title = "Model Info: " .. model_name,
    filetype = "markdown",
  })
end

function M.statusline_component()
  local util_mod = require("dbt.util")
  local project_root = util_mod.find_project_root()
  if not project_root then
    return ""
  end

  local model_name = util_mod.get_model_name()
  if not util_mod.is_sql_model() then
    return ""
  end

  local parser = require("dbt.parser")
  local status = parser.get_last_run_status(model_name, project_root)
  if not status then
    return "[dbt]"
  end

  local icon = status == "success" and "✓" or (status == "error" and "✗" or "~")
  return "[dbt:" .. icon .. "]"
end

return M
