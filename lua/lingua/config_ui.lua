-- A provider sidebar and the models of the one that is selected, split by a
-- rule. j/k move in the focused pane and h/l change panes. The cursor is a
-- drawn ">", because the window cursor cannot cross the rule. The band under
-- the rule shows the current binding and the effort levels; e cycles them.

local M = {}

local state = { buf = nil, win = nil, focus = "provider", row = 1, width = 0, side = 24 }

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

local function width_of(text)
	return vim.api.nvim_strwidth(text)
end

local function fit(text, width)
	if width_of(text) <= width then
		return text .. string.rep(" ", width - width_of(text))
	end
	local out, used = "", 0
	for _, code in ipairs(vim.fn.str2list(text)) do
		local piece = vim.fn.nr2char(code)
		local wide = width_of(piece)
		if used + wide > width then
			break
		end
		out, used = out .. piece, used + wide
	end
	return out .. string.rep(" ", width - used)
end

local function render()
	local opts = current()
	local providers = require("lingua.providers")
	local selected = providers.get(opts.provider)
	local models = selected.models
	local key = select(1, require("lingua.credentials").get(selected))
	local key_text = not selected.auth and "no key" or (key and "ready" or "missing")
	local body = state.width - state.side - 1
	local rows = math.max(#providers.list, #models, 1)

	local rows_text, marks = {}, {}
	local function put(text, row_marks)
		rows_text[#rows_text + 1] = text
		for _, item in ipairs(row_marks or {}) do
			marks[#marks + 1] = { #rows_text - 1, item[1], item[2], item[3] }
		end
	end

	for index = 1, rows do
		local provider = providers.list[index]
		local model = models[index]
		local left = ""
		if provider then
			local cursor = state.focus == "provider" and index == state.row and ">" or " "
			local mark = provider.id == opts.provider and "*" or " "
			local count = provider.id == opts.provider and tostring(#models) or ""
			local label = cursor .. " " .. mark .. " " .. provider.name
			if count ~= "" then
				label = label .. "  " .. count
			end
			left = fit(label, state.side)
		else
			left = fit("", state.side)
		end
		local right = ""
		local right_mark
		if model then
			local cursor = state.focus == "model" and index == state.row and ">" or " "
			local mark = model == opts.model and "*" or " "
			right = cursor .. " " .. mark .. " " .. model
			if cursor == ">" or mark == "*" then
				right_mark = right
			end
		end
		local rule = "│"
		local row_marks = { { #left, rule, "LinguaMuted" } }
		if provider and (provider.id == opts.provider or (state.focus == "provider" and index == state.row)) then
			row_marks[#row_marks + 1] = { 0, left:gsub("%s+$", ""), "LinguaAccent" }
		end
		if right_mark then
			row_marks[#row_marks + 1] = { #left + #rule + 1, right_mark, "LinguaAccent" }
		end
		put(left .. rule .. (right == "" and "" or (" " .. right)), row_marks)
	end

	local rule = string.rep("─", state.side) .. "┼" .. string.rep("─", body)
	put(rule, { { 0, rule, "LinguaMuted" } })

	local head = " " .. selected.name .. "  ·  " .. opts.model .. "  ·  key " .. key_text
	put(head, { { 1, selected.name, "LinguaAccent" } })
	local chips = {}
	for _, effort in ipairs(selected.efforts) do
		chips[#chips + 1] = effort.id == opts.effort and ("[" .. effort.id .. "]") or effort.id
	end
	local effort = " effort  " .. table.concat(chips, "   ")
	put(effort, { { 1, "effort", "LinguaAccent" } })
	local native = providers.effort(selected, opts.effort)
	local detail = " " .. (native and native.native or "") .. "    target " .. opts.target
	put(detail, { { 1, detail:sub(2), "LinguaMuted" } })

	vim.bo[state.buf].modifiable = true
	vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, rows_text)
	vim.bo[state.buf].modifiable = false
	local ns = vim.api.nvim_create_namespace("lingua.config")
	vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
	for _, item in ipairs(marks) do
		local row, col, text, group = item[1], item[2], item[3], item[4]
		if rows_text[row + 1] and col >= 0 and col + #text <= #rows_text[row + 1] then
			pcall(vim.api.nvim_buf_set_extmark, state.buf, ns, row, col, {
				end_col = col + #text,
				hl_group = group,
			})
		end
	end
	if vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_set_cursor(state.win, { math.min(state.row, #rows_text), 0 })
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

local function cycle(delta)
	local opts = current()
	local efforts = require("lingua.providers").get(opts.provider).efforts
	local index = 1
	for at, effort in ipairs(efforts) do
		if effort.id == opts.effort then
			index = (at - 1 + delta) % #efforts + 1
		end
	end
	apply({ effort = efforts[index].id })
end

local function total()
	if state.focus == "provider" then
		return #require("lingua.providers").list
	end
	return #require("lingua.providers").get(current().provider).models
end

local function move(delta)
	local count = total()
	if count == 0 then
		return
	end
	state.row = (state.row - 1 + delta) % count + 1
	render()
end

local function focus(name)
	if state.focus == name then
		return
	end
	state.focus = name
	state.row = 1
	local opts = current()
	local entries = name == "provider" and require("lingua.providers").list
		or require("lingua.providers").get(opts.provider).models
	for index, entry in ipairs(entries) do
		local id = type(entry) == "table" and entry.id or entry
		if id == (name == "provider" and opts.provider or opts.model) then
			state.row = index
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
	state.width = math.min(78, vim.o.columns - 4)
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
	map("e", function()
		cycle(1)
	end)
	saved_cursor = vim.o.guicursor
	vim.o.guicursor = "a:block-Normal"
	state.focus = ""
	focus("provider")
	require("lingua.translate").refresh_models()
end

function M.refresh()
	if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
		render()
	end
end

return M
