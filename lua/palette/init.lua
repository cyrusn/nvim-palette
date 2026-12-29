local pickers = require("palette.pickers")

local M = {}
local entries = {}
local excluded = {}
local function format_error(err)
	if err == nil then
		return "Unknown error", vim.log.levels.ERROR
	end
	if type(err) ~= "string" then
		return vim.inspect(err), vim.log.levels.ERROR
	end

	local first_line = err:match("^([^\r\n]+)") or err

	-- Vim Ex command error: e.g. "... Vim(packdel):E5809: Nothing to remove"
	local vim_cmd_msg = first_line:match(".*Vim%b():(.+)")
	if vim_cmd_msg then
		return vim.trim(vim_cmd_msg), vim.log.levels.WARN
	end

	-- Generic Vim error: e.g. "... Vim:E492: Not an editor command: Foo"
	local vim_err_msg = first_line:match(".*Vim:(E%d+: .+)")
	if vim_err_msg then
		return vim.trim(vim_err_msg), vim.log.levels.WARN
	end

	-- Lua error inside a user :command callback (strip nvim_exec2 wrapper prefix)
	local lua_cmd_msg = first_line:match("Vim:Lua :command callback: (.+)")
	if lua_cmd_msg then
		return vim.trim(lua_cmd_msg), vim.log.levels.ERROR
	end

	-- Other nvim_exec2 errors such as Vim :throw
	local exec_msg = first_line:match("nvim_exec2%(%).-line %d+: (.+)")
	if exec_msg then
		return vim.trim(exec_msg), vim.log.levels.WARN
	end

	return err, vim.log.levels.ERROR
end

local function default_on_error(err, ctx)
	vim.notify(err, ctx.level, { title = ctx.title })
end

local config = {
	title = "Command Palette",
	picker = "auto",
	sources = {},
	on_error = default_on_error,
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
	if opts.on_error ~= nil then
		assert(type(opts.on_error) == "function", "Expected function for on_error")
		config.on_error = opts.on_error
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
	local args = vim.F.pack_len(...)
	return function(...)
		local extra = vim.F.pack_len(...)
		if extra.n == 0 then
			return fn(vim.F.unpack_len(args))
		end
		local call_args = { n = args.n + extra.n }
		for i = 1, args.n do
			call_args[i] = args[i]
		end
		for i = 1, extra.n do
			call_args[args.n + i] = extra[i]
		end
		return fn(vim.F.unpack_len(call_args))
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
	assert(type(opts.on_error) == "function", "Expected function for on_error")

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
			local msg, level = format_error(err)
			opts.on_error(msg, {
				name = chosen,
				raw = err,
				level = level,
				title = opts.title,
			})
		end
	end)
end

return M
