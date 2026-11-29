local M = {}

function M.setup(opts)
	if opts then
		require("lingua.config").update(opts)
	end
end

local function one_word(text)
	if text == "" or text:find("%s") or text:find("\n") then
		return false
	end
	return text:find("^[%w'%-]+$") ~= nil
end

function M.translate(scope, force)
	local translate = require("lingua.translate")
	if scope == "word" then
		return translate.word(force)
	end
	if scope == "visual" or vim.fn.mode():find("[vV\22]") then
		return translate.visual(force)
	end
	-- A single word under the cursor is a card, not a one-line translation.
	if one_word(vim.fn.expand("<cword>")) and one_word(require("lingua.source").paragraph().body) then
		return translate.word(force)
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
