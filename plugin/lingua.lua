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
	vim.keymap.set(mode, lhs, rhs, { desc = desc, silent = true })
end

if vim.g.lingua_no_maps then
	return
end

map({ "n", "x" }, "<leader>tt", function()
	run(nil, false)
end, "Translate")
map("n", "<leader>tw", function()
	run("word", false)
end, "Translate word")
map("n", "<leader>tc", "<cmd>Lingua config<cr>", "Lingua config")
map("n", "<leader>tk", "<cmd>Lingua key set<cr>", "Lingua API key")
map("n", "<leader>tr", function()
	require("lingua.translate").again()
end, "Translate again")
map("n", "<leader>ty", function()
	require("lingua").copy()
end, "Copy translation")
