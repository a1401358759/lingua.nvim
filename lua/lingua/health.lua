local M = {}

function M.check()
	vim.health.start("lingua")
	local ok = vim.fn.executable("curl") == 1
	vim.health[ok and "ok" or "error"](ok and "curl is on PATH" or "curl was not found")
	local opts = require("lingua.config").get()
	local provider = require("lingua.providers").get(opts.provider)
	local key, source = require("lingua.credentials").get(provider)
	vim.health.ok(("provider %s, model %s, effort %s, target %s"):format(opts.provider, opts.model, opts.effort, opts.target))
	if not provider.auth then
		return vim.health.ok(provider.name .. " does not need a key")
	end
	if key then
		vim.health.ok(provider.auth .. " from " .. source)
	else
		vim.health.warn(provider.auth .. " is missing. Run :Lingua key set")
	end
end

return M
