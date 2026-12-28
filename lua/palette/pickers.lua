local M = {}

M.adapters = {
	["mini.pick"] = function(items, opts, on_choice)
		local chosen = require("mini.pick").start({
			source = { items = items, name = opts.title, choose = function() end },
		})
		on_choice(chosen)
	end,

	snacks = function(items, opts, on_choice)
		require("snacks").picker.select(items, { prompt = opts.title }, on_choice)
	end,

	["fzf-lua"] = function(items, opts, on_choice)
		require("fzf-lua").fzf_exec(items, {
			prompt = opts.title .. "> ",
			actions = {
				default = function(selected)
					on_choice(selected and selected[1] or nil)
				end,
			},
		})
	end,

	telescope = function(items, opts, on_choice)
		local pickers = require("telescope.pickers")
		local finders = require("telescope.finders")
		local conf = require("telescope.config").values
		local actions = require("telescope.actions")
		local action_state = require("telescope.actions.state")
		pickers
			.new({}, {
				prompt_title = opts.title,
				finder = finders.new_table({ results = items }),
				sorter = conf.generic_sorter({}),
				attach_mappings = function(prompt_bufnr)
					actions.select_default:replace(function()
						actions.close(prompt_bufnr)
						local entry = action_state.get_selected_entry()
						on_choice(entry and entry[1] or nil)
					end)
					return true
				end,
			})
			:find()
	end,

	ui_select = function(items, opts, on_choice)
		vim.ui.select(items, { prompt = opts.title }, on_choice)
	end,
}

local auto_order = {
	{
		name = "snacks",
		check = function()
			return _G.Snacks and _G.Snacks.picker ~= nil
		end,
	},
	{
		name = "mini.pick",
		check = function()
			return package.loaded["mini.pick"] ~= nil
		end,
	},
	{
		name = "fzf-lua",
		check = function()
			return package.loaded["fzf-lua"] ~= nil
		end,
	},
	{
		name = "telescope",
		check = function()
			return package.loaded["telescope"] ~= nil
		end,
	},
}

function M.resolve(picker)
	if type(picker) == "function" then
		return picker
	end
	if picker == nil or picker == "auto" then
		for _, candidate in ipairs(auto_order) do
			if candidate.check() then
				return M.adapters[candidate.name]
			end
		end
		return M.adapters.ui_select
	end
	local adapter = M.adapters[picker]
	assert(adapter, "Unknown palette picker: " .. tostring(picker))
	return adapter
end

return M
