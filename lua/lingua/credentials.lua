-- A key comes from the environment, then the local file, then auth_cmd.
-- The file is mode 600 and lives under stdpath("data"), away from config.

local M = {}

local function path()
	return vim.fs.joinpath(vim.fn.stdpath("data"), "lingua", "credentials.json")
end

local function read_file()
	local text = vim.fn.filereadable(path()) == 1 and vim.fn.readfile(path()) or {}
	local ok, decoded = pcall(vim.json.decode, table.concat(text, "\n"), { luanil = { object = true } })
	if ok and type(decoded) == "table" then
		return decoded
	end
	return {}
	end

function M.get(provider)
	if provider.auth and vim.env[provider.auth] and vim.env[provider.auth] ~= "" then
		return vim.env[provider.auth], "env"
	end
	local stored = read_file()[provider.id]
	if type(stored) == "string" and stored ~= "" then
		return stored, "file"
	end
	local cmd = provider.auth_cmd
	if type(cmd) == "string" and cmd ~= "" then
		local result = vim.system({ "sh", "-c", cmd }, { text = true }):wait()
		if result.code == 0 then
			local value = vim.trim(result.stdout or "")
			if value ~= "" then
				return value, "cmd"
			end
		end
	end
end

function M.store(id, value)
	local file = path()
	local all = read_file()
	all[id] = value
	vim.fn.mkdir(vim.fs.dirname(file), "p")
	local encoded = vim.json.encode(all)
	vim.fn.writefile(vim.split(encoded, "\n", { plain = true }), file)
	vim.uv.fs_chmod(file, 384)
end

return M
