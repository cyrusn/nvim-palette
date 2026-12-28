vim.api.nvim_create_user_command("Palette", function(opts)
	local selection = opts.range > 0 and { line_start = opts.line1, line_end = opts.line2 } or nil
	require("palette").open({ selection = selection })
end, { range = true, desc = "Open Command Palette" })
