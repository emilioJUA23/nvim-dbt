local parser = require("dbt.parser")
local util = require("dbt.util")
local config = require("dbt.config")

local M = {}
local ns = vim.api.nvim_create_namespace("dbt_lineage")

local state = {
  buf = nil,
  win = nil,
  upstream = {},
  downstream = {},
  current = nil,
  side = "left",
  idx = 1,
  project_root = nil,
  win_w = 0,
  sep = 0,
}

-- Header rows: title, top-sep, col-headers, content-sep
local HEADER = 4

local function pad(s, w)
  if #s >= w then
    return s:sub(1, w)
  end
  return s .. string.rep(" ", w - #s)
end

local function get_upstream(model_name, manifest)
  for key, node in pairs(manifest.nodes or {}) do
    if key:match("^model%.") and node.name == model_name then
      local out = {}
      for _, dep in ipairs((node.depends_on or {}).nodes or {}) do
        if dep:match("^model%.") then
          local parts = vim.split(dep, ".", { plain = true })
          table.insert(out, parts[#parts])
        end
      end
      table.sort(out)
      return out
    end
  end
  return {}
end

local function get_downstream(model_name, manifest)
  local out = {}
  for key, node in pairs(manifest.nodes or {}) do
    if key:match("^model%.") then
      for _, dep in ipairs((node.depends_on or {}).nodes or {}) do
        local parts = vim.split(dep, ".", { plain = true })
        if parts[#parts] == model_name then
          table.insert(out, node.name)
          break
        end
      end
    end
  end
  table.sort(out)
  return out
end

local function render()
  local s = state
  local buf = s.buf
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then
    return
  end

  local w = s.win_w
  local sep = s.sep
  local right_start = sep + 1
  local right_w = w - right_start

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

  local lines = {}

  -- Title
  local title = "Lineage: " .. s.current
  local title_pad = math.max(0, math.floor((w - #title) / 2))
  table.insert(lines, string.rep(" ", title_pad) .. title)

  -- Top separator
  table.insert(lines, string.rep("─", sep) .. "┬" .. string.rep("─", right_w))

  -- Column headers
  local up_hdr = pad("  UPSTREAM (" .. #s.upstream .. ")", sep)
  local dn_hdr = "  DOWNSTREAM (" .. #s.downstream .. ")"
  table.insert(lines, up_hdr .. "│" .. dn_hdr)

  -- Content separator
  table.insert(lines, string.rep("─", sep) .. "┼" .. string.rep("─", right_w))

  -- Data rows
  local max_rows = math.max(#s.upstream, #s.downstream, 1)
  for i = 1, max_rows do
    local l_name = s.upstream[i] or ""
    local r_name = s.downstream[i] or ""

    local l_sel = s.side == "left" and i == s.idx
    local r_sel = s.side == "right" and i == s.idx

    local l_str = pad((l_sel and "▶ " or "  ") .. l_name, sep)
    local r_str = (r_sel and "▶ " or "  ") .. r_name
    table.insert(lines, l_str .. "│" .. r_str)
  end

  -- Footer
  table.insert(lines, "")
  table.insert(lines, "  h/←: upstream  l/→: downstream  j/k: move  <CR>: open  q: close")

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  -- Highlights
  vim.api.nvim_buf_add_highlight(buf, ns, "Title", 0, 0, -1)
  vim.api.nvim_buf_add_highlight(buf, ns, "Comment", #lines - 1, 0, -1)

  if s.side == "left" and s.idx >= 1 and s.idx <= #s.upstream then
    local row = HEADER + s.idx - 1
    vim.api.nvim_buf_add_highlight(buf, ns, "CursorLine", row, 0, sep)
  elseif s.side == "right" and s.idx >= 1 and s.idx <= #s.downstream then
    local row = HEADER + s.idx - 1
    vim.api.nvim_buf_add_highlight(buf, ns, "CursorLine", row, right_start, -1)
  end

  -- Move actual cursor so scrolling works naturally
  if vim.api.nvim_win_is_valid(s.win) then
    local cur_row = HEADER + math.max(s.idx, 1)
    cur_row = math.min(cur_row, #lines)
    local cur_col = s.side == "left" and 2 or (right_start + 2)
    pcall(vim.api.nvim_win_set_cursor, s.win, { cur_row, cur_col })
  end
end

local function active_list()
  return state.side == "left" and state.upstream or state.downstream
end

local function move(dir)
  local list = active_list()
  if #list == 0 then
    return
  end
  if dir == "down" then
    state.idx = math.min(state.idx + 1, #list)
  else
    state.idx = math.max(state.idx - 1, 1)
  end
  render()
end

local function switch_side(side)
  state.side = side
  local list = active_list()
  if #list > 0 then
    state.idx = math.max(1, math.min(state.idx, #list))
  else
    state.idx = 1
  end
  render()
end

local function open_selected()
  local list = active_list()
  local model_name = list[state.idx]
  if not model_name then
    util.notify_err("No model selected.")
    return
  end

  local node = parser.find_node(model_name, state.project_root)
  if not node then
    util.notify_err("Model not found in manifest: " .. model_name)
    return
  end

  local path = parser.node_file_path(node, state.project_root)
  if not path then
    util.notify_err("Could not resolve path for: " .. model_name)
    return
  end

  if state.win and vim.api.nvim_win_is_valid(state.win) then
    vim.api.nvim_win_close(state.win, true)
  end

  vim.cmd("edit " .. vim.fn.fnameescape(path))
end

local function close()
  if state.win and vim.api.nvim_win_is_valid(state.win) then
    vim.api.nvim_win_close(state.win, true)
  end
end

local function setup_keymaps(buf)
  local o = { buffer = buf, nowait = true, silent = true }
  vim.keymap.set("n", "j", function() move("down") end, o)
  vim.keymap.set("n", "k", function() move("up") end, o)
  vim.keymap.set("n", "<Down>", function() move("down") end, o)
  vim.keymap.set("n", "<Up>", function() move("up") end, o)
  vim.keymap.set("n", "h", function() switch_side("left") end, o)
  vim.keymap.set("n", "l", function() switch_side("right") end, o)
  vim.keymap.set("n", "<Left>", function() switch_side("left") end, o)
  vim.keymap.set("n", "<Right>", function() switch_side("right") end, o)
  vim.keymap.set("n", "<CR>", open_selected, o)
  vim.keymap.set("n", "q", close, o)
  vim.keymap.set("n", "<Esc>", close, o)
end

function M.show(model_name, project_root)
  model_name = model_name or util.get_model_name()
  project_root = project_root or util.find_project_root()

  if not project_root then
    util.notify_err("Not inside a dbt project.")
    return
  end

  local manifest = parser.get_manifest(project_root)
  if not manifest then
    util.notify_err("No manifest found — run dbt compile or dbt run first.")
    return
  end

  local upstream = get_upstream(model_name, manifest)
  local downstream = get_downstream(model_name, manifest)

  -- Window sizing
  local cfg = config.get()
  local win_w = math.min(100, vim.o.columns - 4)
  local data_rows = math.max(#upstream, #downstream, 1)
  local win_h = math.min(data_rows + HEADER + 3, vim.o.lines - 4)
  win_h = math.max(win_h, 8)
  local row = math.floor((vim.o.lines - win_h) / 2)
  local col = math.floor((vim.o.columns - win_w) / 2)

  -- Reset state
  state.upstream = upstream
  state.downstream = downstream
  state.current = model_name
  state.project_root = project_root
  state.side = #upstream > 0 and "left" or "right"
  state.idx = 1
  state.win_w = win_w
  state.sep = math.floor(win_w / 2)

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = win_w,
    height = win_h,
    row = row,
    col = col,
    style = "minimal",
    border = cfg.ui.float_border,
    title = " dbt Lineage ",
    title_pos = "center",
  })

  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false

  state.buf = buf
  state.win = win

  setup_keymaps(buf)
  render()
end

return M
