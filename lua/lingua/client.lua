-- Three wires cover the ten providers: OpenAI-compatible, Anthropic, Gemini.
-- One request runs at a time. Starting another cancels the one still streaming.

local M = {}

local current

local function cancel()
	if current and not current:is_closing() then
		current:kill(15)
	end
	current = nil
end

local function effort_body(provider, effort, body)
	if provider.id == "deepseek" and effort == "off" then
		body.thinking = { type = "disabled" }
		return body
	end
	if effort == "off" then
		return body
	end
	if provider.id == "anthropic" then
		local budget = { low = 2048, medium = 8192, high = 16384, max = 32768 }
		body.thinking = { type = "enabled", budget_tokens = budget[effort] or 2048 }
	elseif provider.id == "google" then
		local budget = { low = 1024, medium = 4096, high = 16384 }
		body.generationConfig.thinkingConfig = { thinkingBudget = budget[effort] or 1024 }
	elseif provider.id == "dashscope" then
		body.enable_thinking = effort ~= "off"
	elseif provider.id == "zhipu" then
		body.thinking = { type = "enabled" }
	elseif provider.id == "deepseek" then
		body.thinking = { type = "enabled" }
		body.reasoning_effort = effort
	else
		body.reasoning_effort = effort
	end
	return body
end

local function request_of(provider, model, effort, prompt, stream)
	local body
	if provider.wire == "anthropic" then
		body = {
			model = model,
			max_tokens = 4096,
			stream = stream,
			messages = { { role = "user", content = prompt } },
		}
	elseif provider.wire == "gemini" then
		body = {
			contents = { { role = "user", parts = { { text = prompt } } } },
			generationConfig = {},
		}
	else
		body = {
			model = model,
			stream = stream,
			messages = { { role = "user", content = prompt } },
		}
	end
	return vim.json.encode(effort_body(provider, effort, body))
end

local function url_of(provider, model, stream)
	local base = provider.base:gsub("/+$", "")
	if provider.wire == "gemini" then
		local method = stream and "streamGenerateContent?alt=sse" or "generateContent"
		return base .. "/models/" .. model .. ":" .. method
	end
	if provider.wire == "anthropic" then
		return base .. "/messages"
	end
	return base .. "/chat/completions"
end

local function headers_of(provider, key)
	local headers = { "content-type: application/json", "accept: text/event-stream" }
	if provider.wire == "anthropic" then
		headers[#headers + 1] = "x-api-key: " .. (key or "")
		headers[#headers + 1] = "anthropic-version: 2023-06-01"
	elseif provider.wire == "gemini" then
		headers[#headers + 1] = "x-goog-api-key: " .. (key or "")
	elseif key and key ~= "" then
		headers[#headers + 1] = "authorization: Bearer " .. key
	end
	return headers
end

local function delta_of(provider, event)
	if provider.wire == "anthropic" then
		if event.type == "content_block_delta" and event.delta and event.delta.type == "text_delta" then
			return event.delta.text or ""
		end
		return ""
	end
	if provider.wire == "gemini" then
		local parts = (((event.candidates or {})[1] or {}).content or {}).parts or {}
		local text = ""
		for _, part in ipairs(parts) do
			if not part.thought then
				text = text .. (part.text or "")
			end
		end
		return text
	end
	local choice = (event.choices or {})[1] or {}
	local delta = choice.delta or choice.message or {}
	return delta.content or ""
end

local function parse_stream(provider, chunk, pending, emit)
	pending = pending .. chunk
	while true do
		local cut = pending:find("\n\n", 1, true)
		if not cut then
			break
		end
		local block = pending:sub(1, cut - 1)
		pending = pending:sub(cut + 2)
		local data = block:match("data:%s*(.+)")
		if data and data ~= "[DONE]" then
			local ok, decoded = pcall(vim.json.decode, data, { luanil = { object = true } })
			if ok and type(decoded) == "table" then
				emit(delta_of(provider, decoded))
			end
		end
	end
	return pending
end

local function parse_whole(provider, text)
	local ok, decoded = pcall(vim.json.decode, text, { luanil = { object = true } })
	if not ok or type(decoded) ~= "table" then
		return nil, text
	end
	if decoded.error then
		return nil, decoded.error.message or vim.inspect(decoded.error)
	end
	return delta_of(provider, decoded)
end

local function run(provider, model, effort, prompt, stream, on_delta, on_done)
	cancel()
	local body = request_of(provider, model, effort, prompt, stream)
	local header_args = {}
	for _, header in ipairs(headers_of(provider, provider.key)) do
		header_args[#header_args + 1] = "-H"
		header_args[#header_args + 1] = header
	end
	local args = {
		"curl",
		"--silent",
		"--show-error",
		"--no-buffer",
		"--max-time",
		"120",
		"-X",
		"POST",
		url_of(provider, model, stream),
		unpack(header_args),
	}
	args[#args + 1] = "--data-binary"
	args[#args + 1] = "@-"
	local pending = ""
	local collected = ""
	local stderr = ""
	local handle
	handle = vim.system(args, {
		stdin = body,
		text = true,
		stdout = vim.schedule_wrap(function(_, data)
			if not data or data == "" or handle ~= current then
				return
			end
			if stream then
				pending = parse_stream(provider, data, pending, function(delta)
					collected = collected .. delta
					on_delta(collected)
				end)
			else
				collected = collected .. data
			end
		end),
		stderr = function(_, data)
			stderr = stderr .. (data or "")
		end,
	}, function(result)
		vim.schedule(function()
			if handle ~= current then
				return
			end
			current = nil
			if result.code ~= 0 then
				return on_done(nil, vim.trim(stderr) ~= "" and vim.trim(stderr) or "request failed")
			end
			if not stream then
				local text, err = parse_whole(provider, collected)
				return on_done(text, err)
			end
			on_done(collected)
		end)
	end)
	current = handle
end

function M.cancel()
	cancel()
end

function M.stream(provider, model, effort, prompt, on_delta, on_done)
	run(provider, model, effort, prompt, true, on_delta, on_done)
end

function M.complete(provider, model, effort, prompt, on_done)
	run(provider, model, effort, prompt, false, function() end, on_done)
end

-- A model list is the probe: it confirms the key without spending a completion.
function M.models(provider, on_done)
	cancel()
	local base = provider.base:gsub("/+$", "")
	local url = base .. "/models"
	local header_args = {}
	for _, header in ipairs(headers_of(provider, provider.key)) do
		header_args[#header_args + 1] = "-H"
		header_args[#header_args + 1] = header
	end
	local args = { "curl", "--silent", "--show-error", "--max-time", "20", url, unpack(header_args) }
	local handle
	handle = vim.system(args, { text = true }, function(result)
		vim.schedule(function()
			if handle ~= current then
				return
			end
			current = nil
			if result.code ~= 0 then
				return on_done(nil, vim.trim(result.stderr or "") ~= "" and result.stderr or "request failed")
			end
			local ok, decoded = pcall(vim.json.decode, result.stdout or "", { luanil = { object = true } })
			if not ok or type(decoded) ~= "table" then
				return on_done(nil, "the service did not return a model list")
			end
			if decoded.error then
				return on_done(nil, decoded.error.message or "rejected")
			end
			local names = {}
			for _, item in ipairs(decoded.data or decoded.models or {}) do
				local name = item.id or item.name or ""
				name = name:gsub("^models/", "")
				if name ~= "" and not name:find("embed", 1, true) and not name:find("image", 1, true) then
					names[#names + 1] = name
				end
			end
			on_done(names)
		end)
	end)
	current = handle
end

return M
