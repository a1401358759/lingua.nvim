-- Provider sidebar on the left, that provider's models on the right, split by
-- a vertical rule. j/k move inside the focused pane; h/l move between panes.
-- The cursor is drawn, not the window cursor, so a pane switch cannot be
-- undone by CursorMoved. e cycles the effort chips on the footer.

local M = {}

local state = {
	buf = nil,
	win = nil,
	focus = "provider",
	row = 1,
	width = 0,
	side = 0,
	list_rows = 0,
}

local function current()
	return require("lingua.config").get()
end

local saved_cursor

local function close()
	if saved_cursor then
		vim.o.guicursor = saved_cursor
		saved_cursor = nil
	end
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_close(state.win, true)
	end
	state.win = nil
end

local function display_width(text)
	return vim.api.nvim_strwidth(text)
end

local function fit(text, width)
	if display_width(text) <= width then
		return text .. string.rep(" ", width - display_width(text))
	end
	local out = ""
	local used = 0
	for _, char in ipairs(vim.fn.str2list(text)) do
		local piece = vim.fn.nr2char(char)
		local wide = display_width(piece)
		if used + wide > width then
			break
		end
		out = out .. piece
		used = used + wide
	end
	return out .. string.rep(" ", width - used)
end

local function render()
	local opts = current()
	local providers = require("lingua.providers")
	local selected = providers.get(opts.provider)
	local key = select(1, require("lingua.credentials").get(selected))
	local key_text = not selected.auth and "no key" or (key and "key ready" or "key missing")
	state.side = 22
	local body = state.width - state.side - 1
	state.list_rows = math.max(#providers.list, #selected.models)

	local lines = {}
	local marks = {}
	local function put(text, row_marks)
		lines[#lines + 1] = text
		for _, item in ipairs(row_marks or {}) do
			marks[#marks + 1] = { #lines - 1, item[1], item[2], item[3] }
		end
	end

	local function pane_row(entries, index, active_id, focused)
		local entry = entries[index]
		if not entry then
			return "", nil
		end
		local id = type(entry) == "table" and entry.id or entry
		local label = type(entry) == "table" and entry.name or entry
		local on = id == active_id
		local cursor = focused and index == state.row
		local text = (cursor and ">" or " ") .. (on and "*" or " ") .. " " .. label
		return text, (cursor or on) and text or nil
	end

	for index = 1, state.list_rows do
		local left, left_mark = pane_row(providers.list, index, opts.provider, state.focus == "provider")
		local right, right_mark = pane_row(selected.models, index, opts.model, state.focus == "model")
		local left_cell = fit(left, state.side)
		local rule = "│"
		local right_cell = right == "" and "" or (" " .. right)
		local row_marks = { { #left_cell, rule, "LinguaMuted" } }
		if left_mark then
			row_marks[#row_marks + 1] = { 0, left_mark, "LinguaAccent" }
		end
		if right_mark then
			row_marks[#row_marks + 1] = { #left_cell + #rule + 1, right_mark, "LinguaAccent" }
		end
		put(left_cell .. rule .. right_cell, row_marks)
	end

	put(string.rep("\xe2\x94\x80", state.side) .. "\xe2\x94\xbc" .. string.rep("\xe2\x94\x80", body), {
		{ 0, string.rep("\xe2\x94\x80", state.side) .. "\xe2\x94\xbc" .. string.rep("\xe2\x94\x80", body), "LinguaMuted" },
	})

	local chips = {}
	for _, effort in ipairs(selected.efforts) do
		chips[#chips + 1] = effort.id == opts.effort and ("[" .. effort.id .. "]") or effort.id
	end
	local status = selected.name .. "   " .. opts.model .. "   " .. key_text
	put(" " .. status, { { 1, status, "LinguaMuted" } })
	local effort_line = " effort  " .. table.concat(chips, "  ")
	put(effort_line, { { 1, "effort", "LinguaAccent" } })
	local native = providers.effort(selected, opts.effort)
	local native_text = " " .. (native and native.native or "") .. "    target " .. opts.target
	put(native_text, { { 1, native_text:sub(2), "LinguaMuted" } })

	vim.bo[state.buf].modifiable = true
	vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
	vim.bo[state.buf].modifiable = false
	local ns = vim.api.nvim_create_namespace("lingua.config")
	vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
	for _, item in ipairs(marks) do
		local row, col, text, group = item[1], item[2], item[3], item[4]
		if lines[row + 1] and col + #text <= #lines[row + 1] then
			pcall(vim.api.nvim_buf_set_extmark, state.buf, ns, row, col, {
				end_col = col + #text,
				hl_group = group,
			})
		end
	end
	if vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_set_cursor(state.win, { state.row, 0 })
	end
end

local function apply(patch)
	require("lingua.config").update(patch)
	render()
end

local function choose()
	local opts = current()
	if state.focus == "provider" then
		local spec = require("lingua.providers").list[state.row]
		if spec and spec.id ~= opts.provider then
			apply({ provider = spec.id, model = spec.default_model, effort = spec.default_effort })
		end
		return
	end
	local model = require("lingua.providers").get(opts.provider).models[state.row]
	if model then
		apply({ model = model })
	end
end

local function cycle_effort()
	local opts = current()
	local spec = require("lingua.providers").get(opts.provider)
	local index = 1
	for at, effort in ipairs(spec.efforts) do
		if effort.id == opts.effort then
			index = at % #spec.efforts + 1
		end
	end
	apply({ effort = spec.efforts[index].id })
end

local function count()
	local opts = current()
	if state.focus == "provider" then
		return #require("lingua.providers").list
	end
	return #require("lingua.providers").get(opts.provider).models
end

local function move(delta)
	local total = count()
	if total == 0 then
		return
	end
	state.row = (state.row - 1 + delta) % total + 1
	render()
end

local function focus(name)
	if state.focus == name then
		return
	end
	state.focus = name
	state.row = 1
	local opts = current()
	if name == "provider" then
		for index, provider in ipairs(require("lingua.providers").list) do
			if provider.id == opts.provider then
				state.row = index
			end
		end
	else
		local models = require("lingua.providers").get(opts.provider).models
		for index, model in ipairs(models) do
			if model == opts.model then
				state.row = index
			end
		end
	end
	render()
end

function M.open()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		return
	end
	state.buf = vim.api.nvim_create_buf(false, true)
	local spec = require("lingua.providers").get(current().provider)
	local rows = math.max(#require("lingua.providers").list, #spec.models)
	state.width = math.min(72, vim.o.columns - 4)
	local height = math.min(rows + 4, vim.o.lines - 4)
	state.win = vim.api.nvim_open_win(state.buf, true, {
		relative = "editor",
		width = state.width,
		height = height,
		row = math.floor((vim.o.lines - height) / 2),
		col = math.floor((vim.o.columns - state.width) / 2),
		border = current().border,
		title = " lingua ",
		title_pos = "center",
		footer = " j/k move   h/l pane   enter apply   e effort   q close ",
		footer_pos = "left",
	})
	local function opt(name, value)
		vim.api.nvim_set_option_value(name, value, { win = state.win })
	end
	opt("number", false)
	opt("relativenumber", false)
	opt("signcolumn", "no")
	opt("statuscolumn", "")
	opt("cursorline", false)
	opt("wrap", false)
	opt("list", false)
	vim.bo[state.buf].filetype = "lingua"
	local function map(lhs, rhs)
		vim.keymap.set("n", lhs, rhs, { buffer = state.buf, silent = true, nowait = true })
	end
	map("q", close)
	map("<Esc>", close)
	map("j", function()
		move(1)
	end)
	map("k", function()
		move(-1)
	end)
	map("<Down>", function()
		move(1)
	end)
	map("<Up>", function()
		move(-1)
	end)
	map("h", function()
		focus("provider")
	end)
	map("l", function()
		focus("model")
	end)
	map("<Left>", function()
		focus("provider")
	end)
	map("<Right>", function()
		focus("model")
	end)
	map("<CR>", choose)
	map("e", cycle_effort)
	saved_cursor = vim.o.guicursor
	vim.o.guicursor = "a:block-Normal"
	state.focus = "provider"
	state.row = 1
	for index, provider in ipairs(require("lingua.providers").list) do
		if provider.id == current().provider then
			state.row = index
		end
	end
	render()
	require("lingua.translate").refresh_models()
end

function M.refresh()
	if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
		render()
	end
end

return M
