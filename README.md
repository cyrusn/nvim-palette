# nvim-palette

Minimal, picker-agnostic Command Palette for Neovim.

Register actions from anywhere in your config without worrying about plugin load order, and open them through your preferred fuzzy picker (`mini.pick`, `snacks.picker`, `fzf-lua`, `telescope.nvim`, Neovim's built-in `vim.ui.select`, or a custom function).

## Installation

### `vim.pack` (Neovim 0.12+)

```lua
vim.pack.add({ "https://github.com/cyrusn/nvim-palette" })
```

### `lazy.nvim`

```lua
{
  "cyrusn/nvim-palette",
  opts = {},
}
```

## Quickstart

```lua
local palette = require("palette")
local cmd, prompt, func = palette.cmd, palette.prompt, palette.func

palette.setup({
  title = "Command Palette",
  picker = "auto", -- "auto" | "mini.pick" | "snacks" | "fzf-lua" | "telescope" | "ui_select" | fn
  sources = {}, -- optional external action providers (e.g. function() return require("mini.pick").registry end)
  exclude = {}, -- action names to hide
  on_error = nil, -- optional function(err, ctx) error handler (defaults to vim.notify)
})

palette.add({
  health = cmd("checkhealth"),
  restart = cmd("restart"),
  buf = {
    write = cmd("w"),
    delete = func(vim.api.nvim_buf_delete, 0, {}),
  },
  mason = {
    open = cmd("Mason"),
    install = prompt("MasonInstall"),
  },
})

vim.keymap.set({ "n", "x" }, "<leader>p", palette.open, { desc = "Command Palette" })
```

You can also invoke the palette via `:Palette` (including visual range `:'<,'>Palette`).

## API

- `palette.setup(opts)` — configure `title`, `picker`, `sources`, `exclude`, and `on_error`.
- `palette.add(actions, opts?)` — register top-level functions (`{ name = fn }`) or grouped tables (`{ group = { name = fn } }` → `group_name`). Optional `opts.exclude` hides entries by name. Safe to call in any load order.
- `palette.open(opts?)` — open the Command Palette (optional per-call overrides for `title`, `picker`, `sources`, `selection`, `on_error`).
- `palette.cmd(command)` — returns a function that executes `vim.cmd(command)`.
- `palette.prompt(command)` — returns a function that prefills `:command` on the command line for interactive completion.
- `palette.func(fn, ...)` — returns a `nil`-safe wrapper binding preset arguments to `fn`.
- `palette.selection` — `{ line_start, line_end }` while an action invoked from Visual mode is running, or `nil` otherwise.

## Sources

Each item in `sources` is a function `function() -> table<string, function>` called when the palette opens. Non-function values are ignored, source tables are never mutated, and actions registered via `palette.add()` override any colliding source keys. Use `exclude` to hide unwanted entries from a source.

### `mini.pick`

```lua
palette.setup({
  sources = {
    function()
      return require("mini.pick").registry
    end,
  },
  exclude = { "cli", "registry" },
})
```

### `telescope.nvim`

```lua
palette.setup({
  sources = {
    function()
      return require("telescope.builtin")
    end,
  },
  exclude = { "builtin", "reloader" },
})
```

### `fzf-lua`

```lua
palette.setup({
  sources = {
    function()
      local fzf = require("fzf-lua")
      return {
        files = fzf.files,
        grep = fzf.live_grep,
        buffers = fzf.buffers,
        git_status = fzf.git_status,
      }
    end,
  },
})
```

### `snacks.picker`

```lua
palette.setup({
  sources = {
    function()
      return {
        files = Snacks.picker.files,
        grep = Snacks.picker.grep,
        buffers = Snacks.picker.buffers,
        diagnostics = Snacks.picker.diagnostics,
      }
    end,
  },
})
```

### Custom / dynamic source

```lua
palette.setup({
  sources = {
    function()
      if vim.bo.filetype ~= "lua" then
        return {}
      end
      return {
        lua_source_file = palette.cmd("source %"),
      }
    end,
  },
})
```

## Excluding Entries

You can hide entries coming from `sources` (or previously registered entries) either globally in `palette.setup()` or right next to the actions that replace them in `palette.add()`:

```lua
-- Global exclusions in setup()
palette.setup({
  sources = {
    function()
      return require("mini.pick").registry
    end,
  },
  exclude = { "cli", "registry" },
})

-- Replace raw pickers with scoped entries and hide the originals in one call
palette.add({
  history = {
    cmd = palette.cmd('Pick history scope="cmd"'),
    search = palette.cmd('Pick history scope="search"'),
  },
  lsp = {
    definition = palette.cmd('Pick lsp scope="definition"'),
    references = palette.cmd('Pick lsp scope="references"'),
  },
}, { exclude = { "history", "lsp" } })
```

## Error Handling

By default, errors raised by a palette action are caught and passed to `vim.notify(err, ctx.level, { title = ctx.title })` instead of throwing an uncaught Lua error inside the picker callback:

- Internal `vim.cmd` / `nvim_exec2` wrapper prefixes are stripped so routine Ex errors (such as `E5809: Nothing to remove` or `E32: No file name`) display cleanly at `vim.log.levels.WARN`.
- Unexpected Lua errors display at `vim.log.levels.ERROR`.

You can customize error handling globally via `palette.setup({ on_error = ... })` or per call via `palette.open({ on_error = ... })`. The callback receives `(err, ctx)` where `ctx` contains `{ name, raw, level, title }`:

```lua
palette.setup({
  on_error = function(err, ctx)
    vim.notify(ctx.name .. ": " .. err, ctx.level, { title = ctx.title })
  end,
})
```

## Picker Backends

By default (`picker = "auto"`), `nvim-palette` uses the first loaded picker in this order:

1. `snacks` (`Snacks.picker.select`)
2. `mini.pick` (`MiniPick.start`)
3. `fzf-lua` (`fzf_exec`)
4. `telescope` (`pickers.new`)
5. `ui_select` (`vim.ui.select`)

You can also pass a custom picker function with signature `function(items, opts, on_choice)`.
