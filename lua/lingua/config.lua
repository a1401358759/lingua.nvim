-- config.json holds provider, model, effort and target. The API key never does.

local M = {}

local defaults = {
	provider = "openai",
	model = "gpt-4o-mini",
	effort = "low",
	target = "zh-CN",
	width = 0.6,
	height = 0.5,
	border = "rounded",
}

function M.path()
	return vim.fs.joinpath(vim.fn.stdpath("config"), "lingua", "config.json")
end

function M.load()
	local text = vim.fn.filereadable(M.path()) == 1 and vim.fn.readfile(M.path()) or {}
	local ok, decoded = pcall(vim.json.decode, table.concat(text, "\n"), { luanil = { object = true } })
	if not ok or type(decoded) ~= "table" then
		decoded = {}
	end
	return vim.tbl_extend("force", defaults, decoded)
end

function M.save(opts)
	local path = M.path()
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	local encoded = vim.json.encode(opts)
	vim.fn.writefile(vim.split(encoded, "\n", { plain = true }), path)
end

function M.get()
	M.opts = M.opts or M.load()
	return M.opts
end

function M.update(patch)
	local opts = vim.tbl_extend("force", M.get(), patch)
	M.opts = opts
	M.save(opts)
	return opts
end

return M
