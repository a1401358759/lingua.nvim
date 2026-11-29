-- The prompt masks the key. Ctrl-o shows it, and it is stored only after the
-- provider accepts it. Listing models is the probe, so no tokens are spent.
-- The buffer stays modifiable so a terminal paste lands; the pasted text is
-- read back and redrawn as the mask, so the key never stays on screen.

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
	opt("wrap", false)
	opt("list", false)
	vim.bo[buf].buftype = "nofile"

	local function masked()
		if value == "" then
			return ""
		end
		if shown or #value <= 4 then
			return value
		end
		return string.rep("\xe2\x80\xa2", #value - 4) .. value:sub(-4)
	end

	local drawing = false
	local shown_line = ""
	local function normalize(text)
		text = text:gsub("^%s+", ""):gsub("%s+$", "")
		text = text:gsub("^[Bb]earer%s+", "")
		text = text:gsub("%s", "")
		text = text:gsub("^[\'\"]", ""):gsub("[\'\"]$", "")
		text = text:gsub("\xe2\x80\xa2", "")
		return text
	end
	local function draw(note)
		drawing = true
		shown_line = "  " .. masked()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
			"",
			shown_line,
			"",
			"  " .. (note or "paste the key"),
			"",
		})
		drawing = false
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_set_cursor(win, { 2, math.min(#masked() + 2, width - 1) })
		end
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
		value = normalize(value)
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

	-- A paste or a typed character changes the buffer. Read it back, keep only
	-- the new characters, and redraw the mask. The key itself never stays drawn.
	local function take()
		if drawing or not vim.api.nvim_buf_is_valid(buf) then
			return
		end
		local line = vim.api.nvim_buf_get_lines(buf, 1, 2, false)[1] or ""
		-- draw() rewrites this line, and that rewrite fires TextChanged again.
		-- The second pass must not treat the mask, or its last four characters, as more key.
		if line == shown_line then
			return
		end
		if shown_line ~= "" and line:sub(1, #shown_line) == shown_line then
			local added = normalize(line:sub(#shown_line + 1))
			if added ~= "" then
				value = value .. added
			end
		else
			value = normalize(line)
		end
		draw()
	end

	draw()
	local function map(mode, lhs, rhs)
		vim.keymap.set(mode, lhs, rhs, { buffer = buf, silent = true, nowait = true })
	end
	map("n", "<Esc>", shutdown)
	map("n", "q", shutdown)
	map("i", "<Esc>", "<cmd>stopinsert<cr>")
	map("n", "<C-o>", function()
		shown = not shown
		draw()
	end)
	map("n", "<CR>", save)
	map("i", "<CR>", function()
		vim.cmd("stopinsert")
		save()
	end)
	map("n", "i", function()
		vim.cmd("startinsert")
	end)
	map("n", "a", function()
		vim.cmd("startinsert")
	end)
	map("n", "<BS>", function()
		value = value:sub(1, -2)
		draw()
	end)
	map("i", "<BS>", function()
		value = value:sub(1, -2)
		draw()
	end)
	vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
		buffer = buf,
		callback = take,
	})
end

return M
