-- One description per service. `wire` says how a request is built and how a
-- streamed response is read. `models` is only a fallback for when /models fails.

local M = {}

local function levels(ids)
	local list = {}
	for _, id in ipairs(ids) do
		list[#list + 1] = { id = id, native = id }
	end
	return list
end

M.list = {
	{
		id = "openai",
		name = "OpenAI",
		base = "https://api.openai.com/v1",
		auth = "OPENAI_API_KEY",
		wire = "openai",
		default_model = "gpt-4o-mini",
		models = { "gpt-4o", "gpt-4o-mini", "o3", "o4-mini" },
		efforts = levels({ "off", "low", "medium", "high" }),
		default_effort = "low",
	},
	{
		id = "anthropic",
		name = "Anthropic",
		base = "https://api.anthropic.com/v1",
		auth = "ANTHROPIC_API_KEY",
		wire = "anthropic",
		default_model = "claude-sonnet-4-5",
		models = { "claude-opus-4-5", "claude-sonnet-4-5", "claude-haiku-4-5" },
		efforts = {
			{ id = "off", native = "thinking off" },
			{ id = "low", native = "budget_tokens = 2048" },
			{ id = "medium", native = "budget_tokens = 8192" },
			{ id = "high", native = "budget_tokens = 16384" },
			{ id = "max", native = "budget_tokens = 32768" },
		},
		default_effort = "low",
	},
	{
		id = "google",
		name = "Google Gemini",
		base = "https://generativelanguage.googleapis.com/v1beta",
		auth = "GEMINI_API_KEY",
		wire = "gemini",
		default_model = "gemini-2.5-flash",
		models = { "gemini-2.5-pro", "gemini-2.5-flash" },
		efforts = {
			{ id = "off", native = "thinkingBudget = 0" },
			{ id = "low", native = "thinkingBudget = 1024" },
			{ id = "medium", native = "thinkingBudget = 4096" },
			{ id = "high", native = "thinkingBudget = 16384" },
		},
		default_effort = "low",
	},
	{
		id = "deepseek",
		name = "DeepSeek",
		base = "https://api.deepseek.com",
		auth = "DEEPSEEK_API_KEY",
		wire = "openai",
		default_model = "deepseek-flash",
		models = { "deepseek-v4-pro", "deepseek-flash" },
		efforts = {
			{ id = "off", native = "thinking.type = disabled" },
			{ id = "low", native = "reasoning_effort = low" },
			{ id = "high", native = "reasoning_effort = high" },
			{ id = "max", native = "reasoning_effort = max" },
		},
		default_effort = "high",
	},
	{
		id = "xai",
		name = "xAI",
		base = "https://api.x.ai/v1",
		auth = "XAI_API_KEY",
		wire = "openai",
		default_model = "grok-3",
		models = { "grok-3", "grok-3-mini" },
		efforts = levels({ "off", "low", "high" }),
		default_effort = "low",
	},
	{
		id = "openrouter",
		name = "OpenRouter",
		base = "https://openrouter.ai/api/v1",
		auth = "OPENROUTER_API_KEY",
		wire = "openai",
		default_model = "openai/gpt-4o-mini",
		models = { "openai/gpt-4o-mini", "anthropic/claude-sonnet-4.5", "google/gemini-2.5-flash" },
		efforts = levels({ "off", "low", "high" }),
		default_effort = "low",
	},
	{
		id = "dashscope",
		name = "\xe9\x98\xbf\xe9\x87\x8c\xe4\xba\x91\xe7\x99\xbe\xe7\x82\xbc",
		base = "https://dashscope.aliyuncs.com/compatible-mode/v1",
		auth = "DASHSCOPE_API_KEY",
		wire = "openai",
		default_model = "qwen-plus",
		models = { "qwen-max", "qwen-plus", "qwen-turbo" },
		efforts = {
			{ id = "off", native = "enable_thinking = false" },
			{ id = "high", native = "enable_thinking = true" },
		},
		default_effort = "off",
	},
	{
		id = "moonshot",
		name = "Moonshot",
		base = "https://api.moonshot.cn/v1",
		auth = "MOONSHOT_API_KEY",
		wire = "openai",
		default_model = "moonshot-v1-8k",
		models = { "moonshot-v1-8k", "moonshot-v1-32k", "kimi-k2" },
		efforts = levels({ "off", "high" }),
		default_effort = "off",
	},
	{
		id = "zhipu",
		name = "\xe6\x99\xba\xe8\xb0\xb1 GLM",
		base = "https://open.bigmodel.cn/api/paas/v4",
		auth = "ZHIPU_API_KEY",
		wire = "openai",
		default_model = "glm-4.5-air",
		models = { "glm-4.6", "glm-4.5-air" },
		efforts = levels({ "off", "low", "high" }),
		default_effort = "low",
	},
	{
		id = "ollama",
		name = "Ollama",
		base = "http://127.0.0.1:11434/v1",
		auth = nil,
		wire = "openai",
		default_model = "qwen3:8b",
		models = { "qwen3:8b", "llama3.3:70b", "gemma3:12b" },
		efforts = levels({ "off", "low", "high" }),
		default_effort = "off",
	},
}

local by_id = {}
for _, provider in ipairs(M.list) do
	by_id[provider.id] = provider
end

function M.get(id)
	return by_id[id] or M.list[1]
end

function M.effort(provider, id)
	for _, effort in ipairs(provider.efforts) do
		if effort.id == id then
			return effort
		end
	end
end

return M
