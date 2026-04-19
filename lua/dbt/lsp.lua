local util = require("dbt.util")
local parser = require("dbt.parser")

local M = {}

local function get_word_under_cursor_in_call(func_names)
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1

  for _, fn in ipairs(func_names) do
    local pattern = fn .. "%s*%(%s*['\"]([^'\"]+)['\"]"
    local s, e, match = line:find(pattern)
    if match and col >= s and col <= e then
      return fn, match
    end
  end

  -- cursor-position fallback: grab first string arg in any ref/source near cursor
  local simple = line:match("['\"]([%w_%-]+)['\"]")
  return nil, simple
end

function M.go_to_ref()
  local project_root = util.find_project_root()
  if not project_root then
    util.notify_err("Not inside a dbt project.")
    return
  end

  local fn_name, arg = get_word_under_cursor_in_call({ "ref", "source" })

  if fn_name == "source" then
    -- source() takes two args; grab both from the line
    local line = vim.api.nvim_get_current_line()
    local src_name, tbl_name = line:match("source%s*%(%s*['\"]([^'\"]+)['\"]%s*,%s*['\"]([^'\"]+)['\"]")
    if src_name and tbl_name then
      local node = parser.find_source(src_name, tbl_name, project_root)
      if node then
        local path = parser.node_file_path(node, project_root)
        if path then
          vim.cmd("edit " .. vim.fn.fnameescape(path))
          return
        end
      end
    end
    util.notify_err("Could not resolve source().")
    return
  end

  if arg then
    local node = parser.find_node(arg, project_root)
    if node then
      local path = parser.node_file_path(node, project_root)
      if path then
        vim.cmd("edit " .. vim.fn.fnameescape(path))
        return
      end
    end
  end

  util.notify_err("Could not resolve ref — is the manifest up to date?")
end

function M.hover_ref()
  local project_root = util.find_project_root()
  if not project_root then
    return
  end

  local _, arg = get_word_under_cursor_in_call({ "ref", "source" })
  if not arg then
    return
  end

  local node = parser.find_node(arg, project_root)
  if not node then
    return
  end

  local lines = {
    "**" .. node.name .. "**",
    "_" .. (node.schema or "") .. "_",
    "",
    node.description ~= "" and node.description or "(no description)",
  }

  vim.lsp.util.open_floating_preview(lines, "markdown", {
    border = require("dbt.config").get().ui.float_border,
    focusable = false,
  })
end

function M.setup_buffer_keymaps(bufnr)
  local cfg = require("dbt.config").get()
  if not cfg.keymaps.enabled then
    return
  end

  local opts = { buffer = bufnr, silent = true }
  vim.keymap.set("n", cfg.keymaps.go_to_ref, M.go_to_ref, opts)
  vim.keymap.set("n", "K", M.hover_ref, opts)
end

return M
