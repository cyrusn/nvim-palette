local pickers = require("palette.pickers")

local M = {}
local entries = {}
local excluded = {}
local config = {
	title = "Command Palette",
	picker = "auto",
	sources = {},
}

function M.setup(opts)
	opts = opts or {}
	if opts.title ~= nil then
		config.title = opts.title
	end
	if opts.picker ~= nil then
		config.picker = opts.picker
	end
	if opts.sources ~= nil then
		config.sources = opts.sources
	end
	for _, name in ipairs(opts.exclude or {}) do
		excluded[name] = true
	end
end

-- Action wrappers (all return a function)
function M.cmd(command)
	assert(type(command) == "string" and command:match("%S"), "Expected a non-empty command")
	return function()
		return vim.cmd(command)
	end
end

function M.prompt(command)
	assert(type(command) == "string" and command:match("%S"), "Expected a non-empty command")
	return function()
		vim.schedule(function()
			vim.api.nvim_feedkeys(":" .. command .. " ", "n", false)
		end)
	end
end

function M.func(fn, ...)
	assert(type(fn) == "function", "Expected a function")
	local n_args, args = select("#", ...), { ... }
	return function(...)
		local n_extra = select("#", ...)
		if n_extra == 0 then
			return fn(unpack(args, 1, n_args))
		end
		local call_args = {}
		for i = 1, n_args do
			call_args[i] = args[i]
		end
		for i = 1, n_extra do
			call_args[n_args + i] = select(i, ...)
		end
		return fn(unpack(call_args, 1, n_args + n_extra))
	end
end

-- Register actions into the Command Palette
function M.add(actions, opts)
	for prefix, action in pairs(actions) do
		if type(action) == "function" then
			entries[prefix] = action
		else
			assert(type(action) == "table", "Expected function or table for: " .. prefix)
			for name, fn in pairs(action) do
				assert(type(fn) == "function", "Expected function for: " .. prefix .. "_" .. name)
				entries[prefix .. "_" .. name] = fn
			end
		end
	end
	for _, name in ipairs(opts and opts.exclude or {}) do
		excluded[name] = true
	end
end

function M.open(opts)
	opts = vim.tbl_extend("force", config, opts or {})

	if opts.selection then
		M.selection = opts.selection
	else
		local mode = vim.fn.mode()
		if mode == "v" or mode == "V" or mode == "\22" then
			local l1, l2 = vim.fn.line("v"), vim.fn.line(".")
			M.selection = { line_start = math.min(l1, l2), line_end = math.max(l1, l2) }
			vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
		else
			M.selection = nil
		end
	end

	local all = {}
	for _, source in ipairs(opts.sources) do
		for name, fn in pairs(source()) do
			if type(fn) == "function" then
				all[name] = fn
			end
		end
	end
	for name, fn in pairs(entries) do
		all[name] = fn
	end

	local items = vim.tbl_filter(function(name)
		return not excluded[name]
	end, vim.tbl_keys(all))
	table.sort(items)

	local pick = pickers.resolve(opts.picker)
	pick(items, { title = opts.title }, function(chosen)
		local selection = M.selection
		M.selection = nil
		if not chosen or not all[chosen] then
			return
		end
		M.selection = selection
		local ok, err = pcall(all[chosen])
		M.selection = nil
		if not ok then
			error(err)
		end
	end)
end

return M
