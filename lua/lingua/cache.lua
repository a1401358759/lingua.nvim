-- The key includes the text, model, effort and target, so a changed setting
-- never reuses an older translation.

local M = {}

local function file_of(key)
	return vim.fs.joinpath(vim.fn.stdpath("cache"), "lingua", key .. ".json")
end

function M.key(parts)
	return vim.fn.sha256(vim.json.encode(parts))
end

function M.get(key)
	local text = vim.fn.filereadable(file_of(key)) == 1 and vim.fn.readfile(file_of(key)) or {}
	local ok, decoded = pcall(vim.json.decode, table.concat(text, "\n"), { luanil = { object = true } })
	if ok and type(decoded) == "table" then
		return decoded
	end
end

function M.put(key, value)
	local path = file_of(key)
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	local encoded = vim.json.encode(value)
	vim.fn.writefile(vim.split(encoded, "\n", { plain = true }), path)
end

return M
