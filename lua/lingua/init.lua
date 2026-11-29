local M = {}

function M.setup(opts)
	if opts then
		require("lingua.config").update(opts)
	end
end

function M.translate(scope, force)
	local translate = require("lingua.translate")
	if scope == "word" then
		return translate.word(force)
	end
	if scope == "visual" or vim.fn.mode():find("[vV\22]") then
		return translate.visual(force)
	end
	translate.paragraph(force)
end

function M.config()
	require("lingua.config_ui").open()
end

function M.key(id)
	require("lingua.key").set(id)
end

function M.copy()
	require("lingua.translate").copy()
end

return M
