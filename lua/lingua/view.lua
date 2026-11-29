-- The translation floats next to the cursor. A word waits for the whole JSON
-- response; a paragraph redraws on a short timer so tokens do not repaint each.

local M = {}

local ns = vim.api.nvim_create_namespace("lingua")
local state = { buf = nil, win = nil, kind = nil, text = "", timer = nil }

local function set(name, value)
	vim.api.nvim_set_hl(0, name, value)
end

local function colors()
	local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
	local accent = vim.api.nvim_get_hl(0, { name = "DiagnosticWarn", link = false }).fg or 0xf2b544
	set("LinguaAccent", { fg = accent, bold = true })
	set("LinguaMuted", { link = "Comment", default = true })
	set("LinguaText", { fg = normal.fg })
end

local function close_window()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_close(state.win, true)
	end
	state.win = nil
end

function M.close()
	if state.timer then
		state.timer:stop()
		state.timer:close()
		state.timer = nil
	end
	close_window()
	require("lingua.client").cancel()
end

local function open(title, footer)
	close_window()
	colors()
	local opts = require("lingua.config").get()
	local width = math.max(math.floor(vim.o.columns * opts.width), 46)
	local height = math.max(math.floor(vim.o.lines * opts.height), 8)
	state.buf = vim.api.nvim_create_buf(false, true)
	local cursor = vim.api.nvim_win_get_cursor(0)
	local below = vim.fn.screenrow() + 1
	local room = vim.o.lines - below - 2
	local top = room >= 6 and below or math.max(vim.fn.screenrow() - height - 1, 0)
	state.win = vim.api.nvim_open_win(state.buf, false, {
		relative = "editor",
		width = math.min(width, vim.o.columns - 2),
		height = math.min(height, vim.o.lines - 4),
		row = top,
		col = math.max(vim.fn.screencol() - 1, 0),
		border = opts.border,
		title = " " .. title .. " ",
		title_pos = "left",
		footer = " " .. footer .. " ",
		footer_pos = "left",
		focusable = true,
	})
	vim.api.nvim_set_current_win(state.win)
	local function opt(name, value)
		vim.api.nvim_set_option_value(name, value, { win = state.win })
	end
	opt("number", false)
	opt("relativenumber", false)
	opt("signcolumn", "no")
	opt("statuscolumn", "")
	opt("cursorline", false)
	opt("wrap", true)
	opt("linebreak", true)
	vim.bo[state.buf].filetype = "lingua"
	vim.keymap.set("n", "q", M.close, { buffer = state.buf, silent = true, nowait = true })
	vim.keymap.set("n", "<Esc>", M.close, { buffer = state.buf, silent = true, nowait = true })
	return cursor
end

local function write(lines)
	if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then
		return
	end
	vim.bo[state.buf].modifiable = true
	vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
	vim.bo[state.buf].modifiable = false
end

local function mark(line, col, text, group)
	pcall(vim.api.nvim_buf_set_extmark, state.buf, ns, line, col, {
		end_col = col + #text,
		hl_group = group,
	})
end

local function paint_paragraph(text)
	local lines = vim.split(text == "" and "\xe2\x80\xa6" or text, "\n", { plain = true })
	write(lines)
end

local function paint_word(card)
	local lines = {}
	local marks = {}
	local function add(text, group)
		lines[#lines + 1] = text
		if group then
			marks[#marks + 1] = { #lines - 1, group, #text }
		end
	end
	add(card.word or "", "LinguaAccent")
	local ipa = card.ipa and card.ipa ~= "" and ("/" .. card.ipa .. "/") or ""
	add(ipa .. (card.pos and ("   " .. card.pos) or ""), "LinguaMuted")
	add("")
	add(card.definition or "")
	local forms = card.forms or {}
	if #forms > 0 then
		add("")
		add("FORMS", "LinguaMuted")
		for _, form in ipairs(forms) do
			add((form.pos or "") .. "  " .. (form.word or "") .. "  " .. (form.meaning or ""))
		end
	end
	local examples = card.examples or {}
	if #examples > 0 then
		add("")
		add("EXAMPLES", "LinguaMuted")
		for index, example in ipairs(examples) do
			add(index .. "  " .. (example.source or ""))
			add("   " .. (example.target or ""), "LinguaMuted")
		end
	end
	write(lines)
	vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
	for _, item in ipairs(marks) do
		mark(item[1], 0, lines[item[1] + 1], item[2])
	end
end

function M.show_text(title, footer, text)
	open(title, footer)
	state.kind = "text"
	state.text = text
	paint_paragraph(text)
end

function M.stream(title, footer, on_text)
	open(title, footer)
	state.kind = "text"
	state.text = ""
	paint_paragraph("")
	return function(text)
		state.text = text
		on_text(text)
		if state.timer then
			return
		end
		state.timer = vim.uv.new_timer()
		state.timer:start(
			60,
			0,
			vim.schedule_wrap(function()
				if state.timer then
					state.timer:stop()
					state.timer:close()
					state.timer = nil
				end
				paint_paragraph(state.text)
			end)
		)
	end
end

function M.show_word(title, footer, card)
	open(title, footer)
	state.kind = "word"
	state.card = card
	paint_word(card)
end

function M.fail(message)
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		paint_paragraph(message)
	else
		vim.notify(message, vim.log.levels.ERROR)
	end
end

function M.text()
	return state.kind == "word" and (state.card and state.card.definition or "") or state.text or ""
end

return M
