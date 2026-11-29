-- Two panes: providers on the left, that provider's models on the right.
-- The cursor column decides which pane j/k and enter act on. e cycles effort.

local M = {}

local state = { buf = nil, win = nil, row = 1, col = 1, rows = 0, width = 0 }

local function opts()
	return require("lingua.config").get()
end

local function close()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_close(state.win, true)
	end
	state.win = nil
end

local function pad(text, width)
	if #text >= width then
		return text:sub(1, width)
	end
	return text .. string.rep(" ", width - #text)
end

local function render()
	local current = opts()
	local providers = require("lingua.providers")
	local selected = providers.get(current.provider)
	local effort = providers.effort(selected, current.effort)
	local key = select(1, require("lingua.credentials").get(selected))
	local key_text = not selected.auth and "not required" or (key and "ready" or "missing")
	local left_w = math.floor(state.width * 0.42)
	local right_w = state.width - left_w - 1
	local rows = math.max(#providers.list, #selected.models, 1)
	state.rows = rows

	local lines = {}
	local function put(text)
		lines[#lines + 1] = text
	end
	put(pad("  Provider", left_w) .. " " .. pad("Model", right_w))
	for index = 1, rows do
		local provider = providers.list[index]
		local model = selected.models[index]
		local left = provider and ((provider.id == current.provider and "* " or "  ") .. provider.name) or ""
		local right = model and ((model == current.model and "* " or "  ") .. model) or ""
		put(pad("  " .. left, left_w) .. " " .. pad(right, right_w))
	end
	put("")
	put(("  %s    %s    %s"):format(selected.name, current.model, key_text))
	local chips = {}
	for _, item in ipairs(selected.efforts) do
		chips[#chips + 1] = item.id == current.effort and ("[" .. item.id .. "]") or item.id
	end
	put("  effort  " .. table.concat(chips, "  "))
	put("  " .. (effort and effort.native or ""))
	put("  target  " .. current.target)

	vim.bo[state.buf].modifiable = true
	vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
	vim.bo[state.buf].modifiable = false

	local ns = vim.api.nvim_create_namespace("lingua.config")
	vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
	local function mark(row, col, text, group)
		pcall(vim.api.nvim_buf_set_extmark, state.buf, ns, row, col, {
			end_col = col + #text,
			hl_group = group,
		})
	end
	mark(0, 2, "Provider", "LinguaAccent")
	mark(0, left_w + 1, "Model", "LinguaAccent")
	for index = 1, rows do
		local line = lines[index + 1]
		if line:sub(3, 3) == "*" then
			mark(index, 2, line:sub(3, left_w):gsub("%s+$", ""), "LinguaAccent")
		end
		local right = line:sub(left_w + 2)
		if right:sub(1, 1) == "*" then
			mark(index, left_w + 1, right:gsub("%s+$", ""), "LinguaAccent")
		end
	end
	local info = rows + 3
	mark(info, 0, lines[info + 1], "LinguaMuted")
	mark(info + 2, 0, lines[info + 3], "LinguaMuted")
end

local function apply(patch)
	require("lingua.config").update(patch)
	render()
end

local function choose()
	local current = opts()
	if state.col == 1 then
		local spec = require("lingua.providers").list[state.row]
		if spec then
			apply({ provider = spec.id, model = spec.default_model, effort = spec.default_effort })
		end
		return
	end
	local model = require("lingua.providers").get(current.provider).models[state.row]
	if model then
		apply({ model = model })
	end
end

local function cycle_effort()
	local current = opts()
	local spec = require("lingua.providers").get(current.provider)
	local index = 1
	for at, effort in ipairs(spec.efforts) do
		if effort.id == current.effort then
			index = at % #spec.efforts + 1
		end
	end
	apply({ effort = spec.efforts[index].id })
end

local function move(delta)
	state.row = math.min(math.max(state.row + delta, 1), state.rows)
	vim.api.nvim_win_set_cursor(state.win, { state.row + 1, 0 })
end

local function pane()
	local col = vim.api.nvim_win_get_cursor(state.win)[2]
	state.col = col >= math.floor(state.width * 0.42) and 2 or 1
end

function M.open()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		return
	end
	state.buf = vim.api.nvim_create_buf(false, true)
	state.width = math.min(78, vim.o.columns - 4)
	local height = math.min(24, vim.o.lines - 4)
	state.win = vim.api.nvim_open_win(state.buf, true, {
		relative = "editor",
		width = state.width,
		height = height,
		row = math.floor((vim.o.lines - height) / 2),
		col = math.floor((vim.o.columns - state.width) / 2),
		border = opts().border,
		title = " lingua ",
		title_pos = "center",
		footer = " j/k move    h/l pane    enter apply    e effort    q close ",
		footer_pos = "left",
	})
	local function opt(name, value)
		vim.api.nvim_set_option_value(name, value, { win = state.win })
	end
	opt("number", false)
	opt("relativenumber", false)
	opt("signcolumn", "no")
	opt("statuscolumn", "")
	opt("cursorline", true)
	opt("wrap", false)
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
	map("h", function()
		state.col = 1
	end)
	map("l", function()
		state.col = 2
	end)
	map("<Left>", function()
		state.col = 1
	end)
	map("<Right>", function()
		state.col = 2
	end)
	map("<CR>", choose)
	map("e", cycle_effort)
	vim.api.nvim_create_autocmd("CursorMoved", {
		buffer = state.buf,
		callback = pane,
	})
	state.row, state.col = 1, 1
	render()
	require("lingua.translate").refresh_models()
end

function M.refresh()
	if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
		render()
	end
end

return M
