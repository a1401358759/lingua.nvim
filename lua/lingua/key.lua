-- The prompt masks the pasted key. Ctrl-o shows it, and it is stored only after
-- the provider accepts it. Listing models is the probe, so no tokens are spent.

local M = {}

function M.set(id)
	local provider = vim.deepcopy(require("lingua.providers").get(id or require("lingua.config").get().provider))
	if not provider.auth then
		return vim.notify(provider.name .. " does not use a key", vim.log.levels.INFO)
	end
	local value = ""
	local shown = false
	local buf = vim.api.nvim_create_buf(false, true)
	local width = math.min(64, vim.o.columns - 4)
	local win = vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		width = width,
		height = 5,
		row = math.floor((vim.o.lines - 5) / 2),
		col = math.floor((vim.o.columns - width) / 2),
		border = require("lingua.config").get().border,
		title = " " .. provider.auth .. " ",
		title_pos = "left",
		footer = " enter save    ctrl-o reveal    esc cancel ",
		footer_pos = "left",
	})
	local function opt(name, setting)
		vim.api.nvim_set_option_value(name, setting, { win = win })
	end
	opt("number", false)
	opt("signcolumn", "no")
	opt("statuscolumn", "")
	opt("cursorline", false)

	local function masked()
		if value == "" then
			return ""
		end
		if shown or #value <= 4 then
			return value
		end
		return string.rep("\xe2\x80\xa2", #value - 4) .. value:sub(-4)
	end

	local function draw(note)
		vim.bo[buf].modifiable = true
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
			"",
			"  " .. masked(),
			"",
			"  " .. (note or "paste the key"),
			"",
		})
		vim.bo[buf].modifiable = false
	end

	local function shutdown()
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
	end

	local function save()
		if value == "" then
			return
		end
		provider.key = value
		draw("checking")
		require("lingua.client").models(provider, function(names, err)
			if not names then
				provider.key = nil
				return draw(err or "rejected")
			end
			require("lingua.credentials").store(provider.id, value)
			shutdown()
			vim.notify(provider.name .. " key saved (" .. #names .. " models)", vim.log.levels.INFO)
		end)
	end

	draw()
	local function map(lhs, rhs)
		vim.keymap.set("n", lhs, rhs, { buffer = buf, silent = true, nowait = true })
	end
	map("<Esc>", shutdown)
	map("q", shutdown)
	map("<C-o>", function()
		shown = not shown
		draw()
	end)
	map("<CR>", save)
	map("<C-r>", function()
		value = value .. vim.fn.getreg("+")
		draw()
	end)
	for _, char in ipairs(vim.split("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_./+=", "")) do
		map(char, function()
			value = value .. char
			draw()
		end)
	end
	map("<BS>", function()
		value = value:sub(1, -2)
		draw()
	end)
end

return M
