local util = require("dbt.util")
local runner = require("dbt.runner")
local parser = require("dbt.parser")
local ui = require("dbt.ui")
local lineage = require("dbt.lineage")

local M = {}

local function current_model()
  return util.get_model_name(), util.find_project_root()
end

local function on_exit_qf(label)
  return function(output)
    ui.dbt_output_to_qf(output, label)
    parser.invalidate_cache()
  end
end

function M.register()
  vim.api.nvim_create_user_command("DbtRun", function(args)
    local model = args.args ~= "" and args.args or current_model()
    util.notify("Running model: " .. model)
    runner.run_model(model, { on_exit = on_exit_qf("DbtRun " .. model) })
  end, { nargs = "?", desc = "Run a dbt model (defaults to current file)" })

  vim.api.nvim_create_user_command("DbtTest", function(args)
    local model = args.args ~= "" and args.args or current_model()
    util.notify("Testing model: " .. model)
    runner.test_model(model, { on_exit = on_exit_qf("DbtTest " .. model) })
  end, { nargs = "?", desc = "Test a dbt model (defaults to current file)" })

  vim.api.nvim_create_user_command("DbtBuild", function(args)
    local model = args.args ~= "" and args.args or current_model()
    util.notify("Building model: " .. model)
    runner.build_model(model, { on_exit = on_exit_qf("DbtBuild " .. model) })
  end, { nargs = "?", desc = "Build a dbt model (run + test)" })

  vim.api.nvim_create_user_command("DbtCompile", function(args)
    local model = args.args ~= "" and args.args or current_model()
    util.notify("Compiling model: " .. model)
    runner.compile_model(model, {
      on_exit = function(output)
        if not output.ok then
          ui.dbt_output_to_qf(output, "DbtCompile " .. model)
          return
        end
        parser.invalidate_cache()
        util.notify("Compiled " .. model .. ". Use :DbtShowSQL to preview.")
      end,
    })
  end, { nargs = "?", desc = "Compile a dbt model" })

  vim.api.nvim_create_user_command("DbtShowSQL", function(args)
    local model = args.args ~= "" and args.args or current_model()
    local project_root = util.find_project_root()
    local sql = parser.get_compiled_sql(model, project_root)
    ui.show_compiled_sql(model, sql)
  end, { nargs = "?", desc = "Show compiled SQL for a model" })

  vim.api.nvim_create_user_command("DbtInfo", function(args)
    local model = args.args ~= "" and args.args or current_model()
    local project_root = util.find_project_root()
    local node = parser.find_node(model, project_root)
    ui.show_model_info(model, node)
  end, { nargs = "?", desc = "Show model info from manifest" })

  vim.api.nvim_create_user_command("DbtDocs", function(_)
    util.notify("Generating docs...")
    runner.parse_docs({ on_exit = on_exit_qf("DbtDocs") })
  end, { nargs = 0, desc = "Run dbt docs generate" })

  vim.api.nvim_create_user_command("DbtLineage", function(args)
    local model = args.args ~= "" and args.args or current_model()
    lineage.show(model)
  end, { nargs = "?", desc = "Show model lineage (upstream left, downstream right)" })

  vim.api.nvim_create_user_command("DbtRunDownstream", function(args)
    local model = args.args ~= "" and args.args or current_model()
    util.notify("Running model + downstream: " .. model)
    runner.run_model(model, {
      downstream = true,
      on_exit = on_exit_qf("DbtRun +" .. model .. "+"),
    })
  end, { nargs = "?", desc = "Run model and all downstream models" })
end

return M
