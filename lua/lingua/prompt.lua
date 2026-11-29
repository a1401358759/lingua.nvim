-- Paragraphs come back as plain text so they can stream. A word comes back as
-- one JSON object, rendered only after the response finishes.

local M = {}

local function context_of(text)
	return table.concat({
		"Translate into " .. text.target .. ".",
		"The passage before it: " .. text.before,
		"The passage after it: " .. text.after,
		"Leave code, paths, commands and identifiers unchanged.",
		"Keep the original paragraphs and list markers.",
		"Return only the translation.",
	}, "\n")
end

function M.paragraph(text)
	return context_of(text) .. "\n\n" .. text.body
end

function M.word(text)
	return table.concat({
		"Explain this word for a reader whose language is " .. text.target .. ".",
		"Use the surrounding lines only to choose the sense.",
		"Before: " .. text.before,
		"After: " .. text.after,
		"Return one JSON object and nothing else, with these keys:",
		'{"word":"lemma","ipa":"phonetic","pos":"adj.","definition":"the usual sense, one or two sentences",',
		'"forms":[{"pos":"n.","word":"derived form","meaning":"its sense"}],',
		'"examples":[{"source":"original sentence","target":"translation"}]}',
		"definition states the usual meaning, then where the word is used.",
		"forms lists the other parts of speech and the derived forms, each with a short meaning.",
		"examples has 3 items. Write definition, meaning and target in " .. text.target .. ".",
		"Word: " .. text.body,
	}, "\n")
end

function M.decode_word(text)
	local start_at = text:find("{", 1, true)
	local end_at = text:reverse():find("}", 1, true)
	if not start_at or not end_at then
		return
	end
	local body = text:sub(start_at, #text - end_at + 1)
	local ok, decoded = pcall(vim.json.decode, body, { luanil = { object = true } })
	if ok and type(decoded) == "table" and decoded.word then
		return decoded
	end
end

return M
