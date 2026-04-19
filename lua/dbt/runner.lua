local config = require("dbt.config")
local util = require("dbt.util")

local M = {}

local function build_args(subcommand, extra_args)
  local cfg = config.get()
  local args = { subcommand }

  if cfg.profiles_dir then
    vim.list_extend(args, { "--profiles-dir", cfg.profiles_dir })
  end

  if cfg.flags and #cfg.flags > 0 then
    vim.list_extend(args, cfg.flags)
  end

  if extra_args then
    vim.list_extend(args, extra_args)
  end

  return args
end

local function run_async(subcommand, extra_args, opts)
  local cfg = config.get()
  opts = opts or {}

  local project_root = opts.cwd or util.find_project_root()
  if not project_root then
    util.notify_err("Could not find dbt_project.yml — are you inside a dbt project?")
    return
  end

  local args = build_args(subcommand, extra_args)
  local stdout_lines = {}
  local stderr_lines = {}

  if opts.on_start then
    opts.on_start()
  end

  vim.system(
    vim.list_extend({ cfg.dbt_command }, args),
    {
      cwd = project_root,
      stdout = function(_, data)
        if data then
          for _, line in ipairs(vim.split(data, "\n", { plain = true })) do
            if line ~= "" then
              table.insert(stdout_lines, line)
            end
          end
        end
      end,
      stderr = function(_, data)
        if data then
          for _, line in ipairs(vim.split(data, "\n", { plain = true })) do
            if line ~= "" then
              table.insert(stderr_lines, line)
            end
          end
        end
      end,
      timeout = cfg.runner.timeout,
    },
    vim.schedule_wrap(function(result)
      local output = {
        stdout = stdout_lines,
        stderr = stderr_lines,
        code = result.code,
        ok = result.code == 0,
      }
      if opts.on_exit then
        opts.on_exit(output)
      end
    end)
  )
end

function M.run_model(model_name, opts)
  opts = opts or {}
  local select = model_name and ("--select " .. model_name) or nil
  local extra = select and vim.split(select, " ", { plain = true }) or {}
  if opts.downstream then
    extra[#extra] = extra[#extra] .. "+"
  end
  run_async("run", extra, opts)
end

function M.test_model(model_name, opts)
  opts = opts or {}
  local extra = model_name and { "--select", model_name } or {}
  run_async("test", extra, opts)
end

function M.compile_model(model_name, opts)
  opts = opts or {}
  local extra = model_name and { "--select", model_name } or {}
  run_async("compile", extra, opts)
end

function M.build_model(model_name, opts)
  opts = opts or {}
  local extra = model_name and { "--select", model_name } or {}
  run_async("build", extra, opts)
end

function M.parse_docs(opts)
  run_async("docs", { "generate" }, opts)
end

function M.run_raw(args, opts)
  run_async(args[1], vim.list_slice(args, 2), opts)
end

return M
