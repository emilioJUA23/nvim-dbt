# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

`nvim-dbt` is a Neovim plugin written in Lua that enhances the dbt (data build tool) development experience. It wraps dbt CLI commands, provides navigation between dbt artifacts, and surfaces model/test information directly in the editor.

## Plugin Structure

Standard Neovim Lua plugin layout:

```
plugin/nvim-dbt.lua          -- entry point, loaded by Neovim at startup
lua/dbt/
  init.lua                   -- public API, setup(), re-exports user-facing functions
  config.lua                 -- default config, merges user opts
  commands.lua               -- :Dbt* user commands registration
  runner.lua                 -- async dbt CLI execution (vim.system / plenary job)
  parser.lua                 -- parse dbt JSON artifacts (manifest.json, run_results.json)
  lsp.lua                    -- hover/definition for ref() and source() via vim.lsp.handlers
  lineage.lua                -- interactive lineage floating window (upstream left, downstream right)
  ui.lua                     -- floating windows, quickfix population, statusline component
  util.lua                   -- path helpers, find project root (looks for dbt_project.yml)
doc/nvim-dbt.txt             -- vimdoc help file
```

## Architecture Principles

- **All dbt CLI calls go through `runner.lua`**. It handles async execution, captures stdout/stderr, and fires callbacks. Nothing else spawns processes.
- **`parser.lua` is the source of truth for dbt project state**. It reads `manifest.json` and `run_results.json` from the target directory. Functions in other modules call into parser rather than parsing JSON themselves.
- **`config.lua` owns all defaults**. Modules read `require("dbt.config").get()` — they never hold their own copy of user settings.
- **No global state outside `config.lua` and `parser.lua` cache**. Everything else is stateless or passed by argument.
- **User-facing commands are thin wrappers**. `:DbtRun` calls `runner.run_model()` — the logic lives in runner, not in the command definition.

## Commands Reference

No build step required — this is pure Lua.

```bash
# Run tests (uses plenary test harness)
nvim --headless -c "PlenaryBustedDirectory tests/ {minimal_init = 'tests/minimal_init.lua'}"

# Run a single test file
nvim --headless -c "PlenaryBustedFile tests/unit/parser_spec.lua"

# Lint
luacheck lua/ --globals vim

# Format
stylua lua/ plugin/ --check        # check only
stylua lua/ plugin/                # format in place
```

## User Commands

| Command | Default keymap | Description |
|---|---|---|
| `:DbtRun [model]` | `<leader>dr` | Run model (defaults to current file) |
| `:DbtTest [model]` | `<leader>dt` | Test model |
| `:DbtBuild [model]` | — | Run + test model |
| `:DbtCompile [model]` | `<leader>dc` | Compile model to SQL |
| `:DbtShowSQL [model]` | `<leader>ds` | Open compiled SQL in float |
| `:DbtLineage [model]` | `<leader>dl` | Interactive lineage window |
| `:DbtInfo [model]` | — | Model metadata from manifest |
| `:DbtDocs` | — | Run `dbt docs generate` |
| `:DbtRunDownstream [model]` | — | Run model + all dependents (`model+`) |

All commands default to the current buffer's model name when no argument is given. Keymaps are only set on `FileType=sql` buffers inside a dbt project (detected by `dbt_project.yml`).

## Lineage Window (`lineage.lua`)

The lineage view is a single floating buffer split vertically at the midpoint. Left half = upstream models (parents via `depends_on.nodes`), right half = downstream models (built by reverse-scanning all nodes in the manifest). Navigation:

- `h` / `←` — focus upstream column
- `l` / `→` — focus downstream column
- `j`/`k` or `↑`/`↓` — move within focused column
- `<CR>` — open selected model, close window
- `q` / `<Esc>` — close

`lineage.lua` holds its own module-level `state` table (buf, win, lists, cursor position). `render()` redraws the whole buffer and reapplies extmark highlights on every navigation event. Upstream/downstream resolution requires a valid manifest — prompt user to compile first if absent.

## Key Design Decisions

- **manifest.json is parsed lazily** and cached per-project-root; invalidated when the file mtime changes.
- **Floating windows** are used for compiled SQL preview, model info, and lineage — not splits — to avoid disrupting the user's layout.
- **Quickfix list** is used for test failures and dbt errors so users can navigate with standard `]q`/`[q` bindings.
- **`ref()` and `source()` navigation** uses regex on the current line to extract the argument under cursor, then resolves the file path via the manifest cache.
- Target directory defaults to `./target` relative to `dbt_project.yml`; overridable via config.

## Installation

`plugin/nvim-dbt.lua` calls `require("dbt").setup()` automatically, so the plugin works out of the box with any manager — no explicit `setup()` call required. If the user calls `setup(opts)` themselves, config is merged and the initialization guard prevents double-registration of commands/autocmds.

**lazy.nvim** — all three loading strategies work:

```lua
-- Zero-config (auto-setup from plugin/)
{ "username/nvim-dbt" }

-- Lazy-load by filetype
{ "username/nvim-dbt", ft = "sql" }

-- Lazy-load by command
{ "username/nvim-dbt", cmd = { "DbtRun", "DbtTest", "DbtBuild", "DbtCompile", "DbtShowSQL", "DbtLineage", "DbtInfo", "DbtDocs", "DbtRunDownstream" } }

-- With custom options
{
  "username/nvim-dbt",
  ft = "sql",
  opts = {
    dbt_command = "dbt",
    keymaps = { lineage = "<leader>dl" },
  },
}
```

**packer.nvim**

```lua
use {
  "username/nvim-dbt",
  config = function()
    require("dbt").setup({ dbt_command = "dbt" })
  end,
}
```

## Plugin Entry Points

`require("dbt").setup(opts)` merges opts into config, registers `:Dbt*` commands, and sets up the `FileType=sql` autocmd for buffer-local keymaps. The `_initialized` guard in `init.lua` makes it safe to call multiple times.

## Dependencies

- **Required**: Neovim 0.9+, dbt CLI on `$PATH`
- **Optional**: `nvim-treesitter` (SQL + Jinja grammar) for smarter navigation; `plenary.nvim` for async job utilities and test harness
