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

- `palette.setup(opts)` — configure `title`, `picker`, `sources`, and `exclude`.
- `palette.add(actions, opts?)` — register top-level functions (`{ name = fn }`) or grouped tables (`{ group = { name = fn } }` → `group_name`). Optional `opts.exclude` hides entries by name. Safe to call in any load order.
- `palette.open(opts?)` — open the Command Palette (optional per-call overrides for `title`, `picker`, `sources`, `selection`).
- `palette.cmd(command)` — returns a function that executes `vim.cmd(command)`.
- `palette.prompt(command)` — returns a function that prefills `:command ` on the command line for interactive completion.
- `palette.func(fn, ...)` — returns a `nil`-safe wrapper binding preset arguments to `fn`.
- `palette.selection` — `{ line_start, line_end }` while an action invoked from Visual mode is running, or `nil` otherwise.

## Picker Backends

By default (`picker = "auto"`), `nvim-palette` uses the first loaded picker in this order:

1. `snacks` (`Snacks.picker.select`)
2. `mini.pick` (`MiniPick.start`)
3. `fzf-lua` (`fzf_exec`)
4. `telescope` (`pickers.new`)
5. `ui_select` (`vim.ui.select`)

You can also pass a custom picker function with signature `function(items, opts, on_choice)`.
