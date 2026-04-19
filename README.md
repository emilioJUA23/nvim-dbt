# nvim-dbt

A Neovim plugin for working with [dbt](https://www.getdbt.com/) projects. Run models, navigate lineage, preview compiled SQL, and jump between `ref()` / `source()` calls — all from inside the editor.

## Requirements

- Neovim 0.9+
- dbt CLI available on `$PATH`

## Installation

The plugin auto-initializes from `plugin/nvim-dbt.lua`, so no explicit `setup()` call is required unless you want to override defaults.

### lazy.nvim

```lua
-- Zero config
{ "your-username/nvim-dbt" }

-- Lazy-load when opening a SQL file
{
  "your-username/nvim-dbt",
  ft = "sql",
}

-- Lazy-load by command
{
  "your-username/nvim-dbt",
  cmd = {
    "DbtRun", "DbtTest", "DbtBuild", "DbtCompile",
    "DbtShowSQL", "DbtLineage", "DbtInfo", "DbtDocs",
    "DbtRunDownstream",
  },
}

-- With custom options (using opts= calls setup() for you)
{
  "your-username/nvim-dbt",
  ft = "sql",
  opts = {
    dbt_command = "dbt",
    keymaps = {
      lineage = "<leader>dl",
    },
  },
}
```

### packer.nvim

```lua
use {
  "your-username/nvim-dbt",
  config = function()
    require("dbt").setup({})
  end,
}
```

### vim-plug

```vim
Plug 'your-username/nvim-dbt'
```

## Configuration

All options and their defaults:

```lua
require("dbt").setup({
  -- dbt executable (path or name on $PATH)
  dbt_command = "dbt",

  -- path to target/ directory relative to dbt_project.yml
  target_path = "target",

  -- optional: pass --profiles-dir to every dbt invocation
  profiles_dir = nil,

  -- optional: override dbt project root detection
  project_dir = nil,

  -- extra flags appended to every dbt command
  flags = {},

  runner = {
    -- timeout in ms for dbt CLI calls
    timeout = 120000,
  },

  ui = {
    float_border = "rounded",  -- see :h nvim_open_win border values
    compiled_sql_width  = 0.8, -- fraction of screen width
    compiled_sql_height = 0.8, -- fraction of screen height
  },

  keymaps = {
    enabled        = true,
    run_model      = "<leader>dr",
    test_model     = "<leader>dt",
    compile_model  = "<leader>dc",
    show_compiled_sql = "<leader>ds",
    lineage        = "<leader>dl",
    go_to_ref      = "gd",   -- jump into ref() / source() target
  },
})
```

Keymaps are buffer-local and only applied to `.sql` files inside a dbt project (detected by walking up to find `dbt_project.yml`).

## Commands

All commands accept an optional model name. When omitted they default to the model in the current buffer.

| Command | Keymap | Description |
|---|---|---|
| `:DbtRun [model]` | `<leader>dr` | `dbt run --select <model>` |
| `:DbtTest [model]` | `<leader>dt` | `dbt test --select <model>` |
| `:DbtBuild [model]` | — | `dbt build --select <model>` (run + test) |
| `:DbtCompile [model]` | `<leader>dc` | `dbt compile --select <model>` |
| `:DbtShowSQL [model]` | `<leader>ds` | Preview compiled SQL in a floating window |
| `:DbtLineage [model]` | `<leader>dl` | Interactive lineage window |
| `:DbtInfo [model]` | — | Show model metadata from manifest |
| `:DbtRunDownstream [model]` | — | `dbt run --select <model>+` |
| `:DbtDocs` | — | `dbt docs generate` |

Output from all CLI commands is sent to the quickfix list. Use `]q` / `[q` to navigate errors.

## Features

### Run, Test, Build

Runs dbt commands asynchronously. Results appear in the quickfix list when the command finishes.

```
:DbtRun                  " run current model
:DbtRun my_orders        " run a specific model
:DbtRunDownstream        " run current model and everything downstream
```

### Compiled SQL Preview

Compile a model then open the rendered SQL in a floating window without leaving the editor.

```
:DbtCompile
:DbtShowSQL
```

### Lineage Window

Opens an interactive floating window showing all upstream and downstream models.

```
:DbtLineage
```

```
╭──────────────────── dbt Lineage ────────────────────╮
│               Lineage: orders                        │
│────────────────────────┬─────────────────────────── │
│  UPSTREAM (3)          │  DOWNSTREAM (2)             │
│────────────────────────┼─────────────────────────── │
│▶ customers             │  revenue_summary            │
│  order_items           │  daily_orders               │
│  stg_orders            │                             │
╰─────────────────────────────────────────────────────╯
```

| Key | Action |
|---|---|
| `h` / `←` | Focus upstream column |
| `l` / `→` | Focus downstream column |
| `j` / `↓` | Move down |
| `k` / `↑` | Move up |
| `<CR>` | Open selected model |
| `q` / `<Esc>` | Close |

Lineage is read from `manifest.json`. Run `dbt compile` or `dbt run` first to generate it.

### ref() / source() Navigation

With the cursor on a `ref('model_name')` or `source('schema', 'table')` call:

- `gd` — jump to the model or source file
- `K` — hover popup with model description and schema

### Model Info

Shows materialization, schema, description, and column documentation pulled from the manifest.

```
:DbtInfo
```

### Statusline Component

Add the current model's last run status to your statusline:

```lua
-- lualine example
require("lualine").setup({
  sections = {
    lualine_x = { require("dbt").statusline },
  },
})
```

Displays `[dbt:✓]` after a successful run, `[dbt:✗]` after a failure, `[dbt:~]` when status is unknown.

## How it works

The plugin reads `manifest.json` and `run_results.json` from the dbt `target/` directory. The manifest is cached in memory per project root and invalidated automatically when the file changes on disk. This means lineage, navigation, and model info all require at least one `dbt compile` or `dbt run` to have been executed.
