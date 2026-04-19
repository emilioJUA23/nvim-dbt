local parser = require("dbt.parser")

describe("parser", function()
  describe("get_manifest", function()
    it("returns nil when no project root found", function()
      -- Override find_project_root to return nil
      local util = require("dbt.util")
      local orig = util.find_project_root
      util.find_project_root = function()
        return nil
      end

      local result = parser.get_manifest()
      assert.is_nil(result)

      util.find_project_root = orig
    end)
  end)

  describe("find_node", function()
    it("returns nil when manifest is nil", function()
      parser.invalidate_cache()
      local util = require("dbt.util")
      local orig = util.find_project_root
      util.find_project_root = function()
        return "/nonexistent"
      end

      local result = parser.find_node("my_model")
      assert.is_nil(result)

      util.find_project_root = orig
    end)
  end)
end)
