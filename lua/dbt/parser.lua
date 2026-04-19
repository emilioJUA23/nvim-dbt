local util = require("dbt.util")
local config = require("dbt.config")

local M = {}

local cache = {}

local function manifest_path(project_root)
  local cfg = config.get()
  return project_root .. "/" .. cfg.target_path .. "/manifest.json"
end

local function run_results_path(project_root)
  local cfg = config.get()
  return project_root .. "/" .. cfg.target_path .. "/run_results.json"
end

local function mtime(path)
  local stat = vim.loop.fs_stat(path)
  return stat and stat.mtime.sec or nil
end

local function load_json(path)
  local fd = io.open(path, "r")
  if not fd then
    return nil
  end
  local raw = fd:read("*a")
  fd:close()
  local ok, decoded = pcall(vim.json.decode, raw)
  return ok and decoded or nil
end

function M.get_manifest(project_root)
  project_root = project_root or util.find_project_root()
  if not project_root then
    return nil
  end

  local path = manifest_path(project_root)
  local mt = mtime(path)
  if cache[project_root] and cache[project_root].mtime == mt then
    return cache[project_root].manifest
  end

  local manifest = load_json(path)
  if manifest then
    cache[project_root] = { manifest = manifest, mtime = mt }
  end
  return manifest
end

function M.get_run_results(project_root)
  project_root = project_root or util.find_project_root()
  if not project_root then
    return nil
  end
  return load_json(run_results_path(project_root))
end

function M.invalidate_cache(project_root)
  if project_root then
    cache[project_root] = nil
  else
    cache = {}
  end
end

function M.find_node(model_name, project_root)
  local manifest = M.get_manifest(project_root)
  if not manifest or not manifest.nodes then
    return nil
  end

  for key, node in pairs(manifest.nodes) do
    if node.name == model_name and key:match("^model%.") then
      return node
    end
  end
  return nil
end

function M.find_source(source_name, table_name, project_root)
  local manifest = M.get_manifest(project_root)
  if not manifest or not manifest.sources then
    return nil
  end

  for _, source in pairs(manifest.sources) do
    if source.source_name == source_name and source.name == table_name then
      return source
    end
  end
  return nil
end

function M.get_compiled_sql(model_name, project_root)
  project_root = project_root or util.find_project_root()
  if not project_root then
    return nil
  end

  local node = M.find_node(model_name, project_root)
  if not node then
    return nil
  end

  local cfg = config.get()
  local rel_path = node.original_file_path
  local compiled_path = project_root
    .. "/"
    .. cfg.target_path
    .. "/compiled/"
    .. node.package_name
    .. "/"
    .. rel_path

  local fd = io.open(compiled_path, "r")
  if not fd then
    return nil
  end
  local sql = fd:read("*a")
  fd:close()
  return sql
end

function M.node_file_path(node, project_root)
  if not node then
    return nil
  end
  return (project_root or "") .. "/" .. node.original_file_path
end

function M.list_models(project_root)
  local manifest = M.get_manifest(project_root)
  if not manifest or not manifest.nodes then
    return {}
  end

  local models = {}
  for key, node in pairs(manifest.nodes) do
    if key:match("^model%.") then
      table.insert(models, { name = node.name, path = node.original_file_path, node = node })
    end
  end
  table.sort(models, function(a, b)
    return a.name < b.name
  end)
  return models
end

function M.get_last_run_status(model_name, project_root)
  local results = M.get_run_results(project_root)
  if not results or not results.results then
    return nil
  end

  for _, result in ipairs(results.results) do
    if result.unique_id and result.unique_id:match("model%." .. model_name .. "$") then
      return result.status, result.execution_time, result.message
    end
  end
  return nil
end

return M
