-- What to translate, plus one line before it and one line after it.
-- Those two lines tell the model which sense was meant and are not translated.

local M = {}

local function line(nr)
	local lines = vim.api.nvim_buf_get_lines(0, nr - 1, nr, false)
	return lines[1] or ""
end

local function pack(body, first, last)
	return {
		body = vim.trim(body),
		before = first > 1 and line(first - 1) or "",
		after = line(last + 1),
		target = require("lingua.config").get().target,
	}
end

function M.paragraph()
	local current = vim.api.nvim_win_get_cursor(0)[1]
	local last = vim.api.nvim_buf_line_count(0)
	local first = current
	while first > 1 and vim.trim(line(first - 1)) ~= "" do
		first = first - 1
	end
	local stop = current
	while stop < last and vim.trim(line(stop + 1)) ~= "" do
		stop = stop + 1
	end
	local lines = vim.api.nvim_buf_get_lines(0, first - 1, stop, false)
	return pack(table.concat(lines, "\n"), first, stop)
end

function M.visual()
	local region = vim.fn.getregion(vim.fn.getpos("."), vim.fn.getpos("v"), { type = vim.fn.mode() })
	local start_at = math.min(vim.fn.getpos(".")[2], vim.fn.getpos("v")[2])
	local end_at = math.max(vim.fn.getpos(".")[2], vim.fn.getpos("v")[2])
	return pack(table.concat(region, "\n"), start_at, end_at)
end

function M.word()
	local body = vim.fn.expand("<cword>")
	local current = vim.api.nvim_win_get_cursor(0)[1]
	return pack(body, current, current)
end

return M
