-- Two columns: provider, then its models. e cycles the effort levels that the
-- selected provider actually supports. Enter writes config.json.

local M = {}

local state = { buf = nil, win = nil, providers = {}, models = {}, row = 1, provider = nil }

local function current()
	return require("lingua.config").get()
end

local function provider_of(opts)
	local providers = require("lingua.providers")
	local provider = vim.deepcopy(providers.get(opts.provider))
	provider.key = select(1, require("lingua.credentials").get(provider))
	return provider
end

local function close()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_close(state.win, true)
	end
	state.win = nil
end

local function render()
	local opts = current()
	local providers = require("lingua.providers").list
	local selected = require("lingua.providers").get(opts.provider)
	local lines = {}
	state.providers, state.models = {}, {}
	lines[#lines + 1] = "  Provider"
	for _, provider in ipairs(providers) do
		local mark = provider.id == opts.provider and "*" or " "
		lines[#lines + 1] = ("  %s %s"):format(mark, provider.name)
		state.providers[#lines] = provider.id
	end
	lines[#lines + 1] = ""
	lines[#lines + 1] = "  Model    " .. selected.name
	for _, model in ipairs(selected.models) do
		local mark = model == opts.model and "*" or " "
		lines[#lines + 1] = ("  %s %s"):format(mark, model)
		state.models[#lines] = model
	end
	lines[#lines + 1] = ""
	local effort = require("lingua.providers").effort(selected, opts.effort)
	lines[#lines + 1] = ("  effort %s    %s"):format(opts.effort, effort and effort.native or "")
	lines[#lines + 1] = "  target " .. opts.target
	local key = provider_of(opts).key
	local key_text = not selected.auth and "not required" or (key and "ready" or "missing")
	lines[#lines + 1] = "  key    " .. key_text
	vim.bo[state.buf].modifiable = true
	vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
	vim.bo[state.buf].modifiable = false
	local ns = vim.api.nvim_create_namespace("lingua.config")
	vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
	for index, line in ipairs(lines) do
		if line:find("^  %*") or line:find("^  effort") or line:find("^  Provider") or line:find("^  Model") then
			pcall(vim.api.nvim_buf_set_extmark, state.buf, ns, index - 1, 0, {
				end_col = #line,
				hl_group = "LinguaAccent",
			})
		end
	end
end

local function apply(patch)
	require("lingua.config").update(patch)
	render()
end

local function choose()
	local provider = state.providers[state.row]
	if provider then
		local spec = require("lingua.providers").get(provider)
		return apply({ provider = provider, model = spec.default_model, effort = spec.default_effort })
	end
	local model = state.models[state.row]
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

local function move(delta)
	local count = vim.api.nvim_buf_line_count(state.buf)
	state.row = math.min(math.max(state.row + delta, 1), count)
	vim.api.nvim_win_set_cursor(state.win, { state.row, 0 })
end

function M.open()
	if state.win and vim.api.nvim_win_is_valid(state.win) then
		return
	end
	state.buf = vim.api.nvim_create_buf(false, true)
	local width = math.min(72, vim.o.columns - 4)
	local height = math.min(28, vim.o.lines - 4)
	state.win = vim.api.nvim_open_win(state.buf, true, {
		relative = "editor",
		width = width,
		height = height,
		row = math.floor((vim.o.lines - height) / 2),
		col = math.floor((vim.o.columns - width) / 2),
		border = require("lingua.config").get().border,
		title = " lingua ",
		title_pos = "center",
		footer = " j/k move    enter apply    e effort    q close ",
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
	map("<CR>", choose)
	map("e", cycle_effort)
	state.row = 1
	render()
	require("lingua.translate").refresh_models()
end

function M.refresh()
	if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
		render()
	end
end

return M
