-- Paragraphs stream into the float. A word is one JSON object, shown when the
-- response ends. A repeat of the same text, model, effort and target is cached.

local M = {}

local function selection(scope)
	local source = require("lingua.source")
	if scope == "word" then
		return source.word()
	end
	if scope == "visual" then
		return source.visual()
	end
	return source.paragraph()
end

local function binding()
	local opts = require("lingua.config").get()
	local provider = vim.deepcopy(require("lingua.providers").get(opts.provider))
	provider.key = select(1, require("lingua.credentials").get(provider))
	return provider, opts
end

local function footer(provider, opts)
	return provider.id .. "  " .. opts.model .. "  " .. opts.effort .. "  " .. opts.target
end

local last_scope, last_text

local function run(scope, force, prepared)
	local text = prepared or selection(scope)
	last_scope, last_text = scope, text
	if text.body == "" then
		return vim.notify("nothing to translate", vim.log.levels.WARN)
	end
	local provider, opts = binding()
	if provider.auth and not provider.key then
		return require("lingua.key").set(provider.id)
	end
	local prompt = require("lingua.prompt")
	local cache = require("lingua.cache")
	local view = require("lingua.view")
	local client = require("lingua.client")
	local key = cache.key({
		scope = scope,
		body = text.body,
		provider = provider.id,
		model = opts.model,
		effort = opts.effort,
		target = opts.target,
	})
	local title = (scope == "word" and "word" or "translate") .. "  " .. opts.target
	local cached = not force and cache.get(key)
	if cached then
		if scope == "word" then
			return view.show_word(title, footer(provider, opts) .. "  cached", cached)
		end
		return view.show_text(title, footer(provider, opts) .. "  cached", cached.text or "")
	end

	local function fail(err)
		view.fail(err or "translation failed")
	end

	if scope == "word" then
		view.show_text(title, footer(provider, opts), "\xe2\x80\xa6")
		client.complete(provider, opts.model, opts.effort, prompt.word(text), function(result, err)
			if not result then
				return fail(err)
			end
			local card = prompt.decode_word(result)
			if not card then
				return view.show_text(title, footer(provider, opts), result)
			end
			cache.put(key, card)
			view.show_word(title, footer(provider, opts), card)
		end)
		return
	end

	local update = view.stream(title, footer(provider, opts), function() end)
	client.stream(provider, opts.model, opts.effort, prompt.paragraph(text), update, function(result, err)
		if not result or result == "" then
			return fail(err)
		end
		cache.put(key, { text = result })
		view.show_text(title, footer(provider, opts), result)
	end)
end

function M.paragraph(force)
	run("paragraph", force)
end

function M.visual(force)
	local text = selection("visual")
	local keys = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
	vim.api.nvim_feedkeys(keys, "nx", false)
	vim.schedule(function()
		run("visual", force, text)
	end)
end

function M.again()
	if last_text then
		run(last_scope, true, last_text)
	end
end

function M.word(force)
	run("word", force)
end

function M.copy()
	local text = require("lingua.view").text()
	if text == "" then
		return
	end
	vim.fn.setreg("+", text)
	vim.fn.setreg([["]], text)
	vim.notify("copied", vim.log.levels.INFO)
end

-- Replace the built-in model list when the service answers. Called by the
-- config window, and safe to call when no key is stored yet.
function M.refresh_models()
	local provider, opts = binding()
	if provider.auth and not provider.key then
		return
	end
	require("lingua.client").models(provider, function(names)
		if names and #names > 0 then
			require("lingua.providers").get(opts.provider).models = names
			require("lingua.config_ui").refresh()
		end
	end)
end

return M
