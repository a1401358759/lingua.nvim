if vim.g.loaded_lingua then
	return
end
vim.g.loaded_lingua = true

local function run(scope, bang)
	require("lingua").translate(scope, bang)
end

vim.api.nvim_create_user_command("Lingua", function(args)
	local action = args.fargs[1]
	if action == "config" then
		return require("lingua").config()
	end
	if action == "key" then
		return require("lingua").key(args.fargs[3])
	end
	if action == "word" then
		return run("word", args.bang)
	end
	run(args.fargs[2], args.bang)
end, {
	nargs = "*",
	bang = true,
	desc = "Translate, or open lingua config",
	complete = function(lead, line)
		local words = vim.split(line, "%s+")
		if #words <= 2 then
			return vim.tbl_filter(function(item)
				return vim.startswith(item, lead)
			end, { "translate", "word", "config", "key" })
		end
	end,
})

	local function map(mode, lhs, rhs, desc)
		local modes = type(mode) == "table" and mode or { mode }
		for _, one in ipairs(modes) do
			local existing = vim.fn.maparg(lhs, one, false, true)
			if existing.rhs or existing.callback then
				return
			end
		end
		vim.keymap.set(mode, lhs, rhs, { desc = desc, silent = true })
	end

	map({ "n", "x" }, "<leader>tl", function()
		run(nil, false)
	end, "Translate")
	map("n", "<leader>tw", function()
		run("word", false)
	end, "Translate word")
	map("n", "<leader>tc", "<cmd>Lingua config<cr>", "Lingua config")
	map("n", "<leader>tk", "<cmd>Lingua key set<cr>", "Lingua API key")
	map("n", "<leader>tR", function()
		require("lingua.translate").again()
	end, "Translate again")
	map("n", "<leader>ty", function()
		require("lingua").copy()
	end, "Copy translation")
