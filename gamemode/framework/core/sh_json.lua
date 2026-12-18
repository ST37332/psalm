--- JSON serialization and file I/O.
-- Writes to / reads from the `data/` folder via @{file.Write} / @{file.Read}.
-- All errors are routed through @{Psalm.Print}.
---@module Psalm.Json

Psalm.Json = Psalm.Json or {}
local Json  = Psalm.Json
local Print = Psalm.Print

--- Sentinel value representing a JSON `null`.
-- Compare with `value == Psalm.Json.Null`.
---@table Json.Null
local NULL = setmetatable({}, { __tostring = function() return "null" end })
Json.Null = NULL

local ARRAY_MT  = { __jsontype = "array"  }
local OBJECT_MT = { __jsontype = "object" }

--- Marks a table to be force-encoded as a JSON array.
-- Useful for empty tables whose type is ambiguous.
---@table tbl
---@return table
function Json.Array(t)  return setmetatable(t or {}, ARRAY_MT)  end

--- Marks a table to be force-encoded as a JSON object.
---@table tbl
---@return table
function Json.Object(t) return setmetatable(t or {}, OBJECT_MT) end

-- ============================================================================
-- Encoding
-- ============================================================================

local ESCAPES = {
	['"']  = '\\"',
	['\\'] = '\\\\',
	['\b'] = '\\b',
	['\f'] = '\\f',
	['\n'] = '\\n',
	['\r'] = '\\r',
	['\t'] = '\\t',
}

local function escapeChar(c)
	return ESCAPES[c] or string.format("\\u%04x", string.byte(c))
end

local function encodeString(s)
	return '"' .. s:gsub('[%c"\\]', escapeChar) .. '"'
end

local function encodeNumber(n)
	if n ~= n or n == math.huge or n == -math.huge then
		return "null"
	end
	if n == math.floor(n) and math.abs(n) < 1e15 then
		return string.format("%d", n)
	end
	return string.format("%.14g", n)
end

local function tableIsArray(t)
	local mt = getmetatable(t)
	if mt == ARRAY_MT  then return true  end
	if mt == OBJECT_MT then return false end

	local maxIndex, count = 0, 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k ~= math.floor(k) then
			return false
		end
		if k > maxIndex then maxIndex = k end
		count = count + 1
	end
	return count == maxIndex
end

local MAX_DEPTH = 64

local function encodeValue(v, indent, pretty, seen, depth)
	if depth > MAX_DEPTH then
		Print:Error("Json.Encode - maximum nesting depth exceeded, aborting")
		return "null"
	end

	if v == nil or v == NULL then return "null" end

	local t = type(v)
	if t == "boolean" then return tostring(v) end
	if t == "number"  then return encodeNumber(v) end
	if t == "string"  then return encodeString(v) end

	if t ~= "table" then
		Print:Warning("Json.Encode - unsupported type '" .. t .. "' encoded as null")
		return "null"
	end

	if seen[v] then
		Print:Warning("Json.Encode - circular reference detected, encoded as null")
		return "null"
	end
	seen[v] = true

	local result

	if tableIsArray(v) then
		if #v == 0 then
			result = "[]"
		else
			local parts = {}
			for i = 1, #v do
				parts[i] = encodeValue(v[i], indent + 1, pretty, seen, depth + 1)
			end
			if pretty then
				local pad  = string.rep("  ", indent + 1)
				local tail = string.rep("  ", indent)
				result = "[\n" .. pad .. table.concat(parts, ",\n" .. pad) .. "\n" .. tail .. "]"
			else
				result = "[" .. table.concat(parts, ",") .. "]"
			end
		end
	else
		local entries = {}
		for k, val in pairs(v) do
			if type(k) == "string" then
				entries[#entries + 1] = { key = k, val = val }
			elseif type(k) == "number" then
				entries[#entries + 1] = { key = tostring(k), val = val }
			end
		end

		if #entries == 0 then
			result = "{}"
		else
			table.sort(entries, function(a, b) return a.key < b.key end)
			local sep   = pretty and ": " or ":"
			local parts = {}
			for i, e in ipairs(entries) do
				parts[i] = encodeString(e.key) .. sep
					.. encodeValue(e.val, indent + 1, pretty, seen, depth + 1)
			end
			if pretty then
				local pad  = string.rep("  ", indent + 1)
				local tail = string.rep("  ", indent)
				result = "{\n" .. pad .. table.concat(parts, ",\n" .. pad) .. "\n" .. tail .. "}"
			else
				result = "{" .. table.concat(parts, ",") .. "}"
			end
		end
	end

	seen[v] = nil
	return result
end

--- Encodes a Lua table as a JSON string.
---@realm shared
---@table tbl The table to encode.
---@bool[opt=false] pretty Whether to pretty-print.
---@return string|nil # nil on failure.
function Json.Encode(tbl, pretty)
	if type(tbl) ~= "table" then
		Print:Error("Json.Encode - expected table, got " .. type(tbl))
		return nil
	end
	local ok, result = pcall(encodeValue, tbl, 0, not not pretty, {}, 0)
	if not ok then
		Print:Error("Json.Encode - " .. tostring(result))
		return nil
	end
	return result
end

Json.TableToJSON = Json.Encode

-- ============================================================================
-- Decoding
-- ============================================================================

local function decodeError(src, pos, msg)
	local from = math.max(1, pos - 20)
	local to   = math.min(#src, pos + 20)
	local ctx  = src:sub(from, to):gsub("\n", " ")
	error(string.format("at %d: %s (near %q)", pos, msg, ctx), 0)
end

local function skipWhitespace(s, pos)
	local _, e = s:find("^[ \t\n\r]*", pos)
	return e + 1
end

local function codepointToUtf8(cp)
	if cp < 0x80 then
		return string.char(cp)
	elseif cp < 0x800 then
		return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
	elseif cp < 0x10000 then
		return string.char(0xE0 + math.floor(cp / 0x1000),
		                   0x80 + math.floor(cp / 0x40) % 0x40,
		                   0x80 + cp % 0x40)
	else
		return string.char(0xF0 + math.floor(cp / 0x40000),
		                   0x80 + math.floor(cp / 0x1000) % 0x40,
		                   0x80 + math.floor(cp / 0x40) % 0x40,
		                   0x80 + cp % 0x40)
	end
end

local parseValue, parseObject, parseArray

local function parseString(s, pos)
	local buf = {}
	while true do
		local c = s:sub(pos, pos)
		if c == "" then decodeError(s, pos, "unterminated string") end
		if c == '"' then
			return table.concat(buf), pos + 1
		elseif c == "\\" then
			local esc = s:sub(pos + 1, pos + 1)
			if     esc == '"'  then buf[#buf + 1] = '"';  pos = pos + 2
			elseif esc == "\\" then buf[#buf + 1] = "\\"; pos = pos + 2
			elseif esc == "/"  then buf[#buf + 1] = "/";  pos = pos + 2
			elseif esc == "b"  then buf[#buf + 1] = "\b"; pos = pos + 2
			elseif esc == "f"  then buf[#buf + 1] = "\f"; pos = pos + 2
			elseif esc == "n"  then buf[#buf + 1] = "\n"; pos = pos + 2
			elseif esc == "r"  then buf[#buf + 1] = "\r"; pos = pos + 2
			elseif esc == "t"  then buf[#buf + 1] = "\t"; pos = pos + 2
			elseif esc == "u"  then
				local hex = s:sub(pos + 2, pos + 5)
				if #hex < 4 then decodeError(s, pos, "invalid \\u escape") end
				local cp = tonumber(hex, 16)
				if not cp then decodeError(s, pos, "invalid \\u escape") end
				if cp >= 0xD800 and cp <= 0xDBFF and s:sub(pos + 6, pos + 7) == "\\u" then
					local cp2 = tonumber(s:sub(pos + 8, pos + 11), 16)
					if cp2 and cp2 >= 0xDC00 and cp2 <= 0xDFFF then
						cp  = 0x10000 + (cp - 0xD800) * 0x400 + (cp2 - 0xDC00)
						pos = pos + 6
					end
				end
				buf[#buf + 1] = codepointToUtf8(cp)
				pos = pos + 6
			else
				decodeError(s, pos, "invalid escape '\\" .. esc .. "'")
			end
		else
			buf[#buf + 1] = c
			pos = pos + 1
		end
	end
end

local function parseNumber(s, pos)
	local start = pos
	if s:sub(pos, pos) == "-" then pos = pos + 1 end
	while s:sub(pos, pos):match("%d") do pos = pos + 1 end
	if s:sub(pos, pos) == "." then
		pos = pos + 1
		while s:sub(pos, pos):match("%d") do pos = pos + 1 end
	end
	local c = s:sub(pos, pos)
	if c == "e" or c == "E" then
		pos = pos + 1
		c = s:sub(pos, pos)
		if c == "+" or c == "-" then pos = pos + 1 end
		while s:sub(pos, pos):match("%d") do pos = pos + 1 end
	end
	local numStr = s:sub(start, pos - 1)
	local num    = tonumber(numStr)
	if not num then decodeError(s, start, "invalid number '" .. numStr .. "'") end
	return num, pos
end

local function parseLiteral(s, pos, lit, value)
	if s:sub(pos, pos + #lit - 1) == lit then
		return value, pos + #lit
	end
	decodeError(s, pos, "expected '" .. lit .. "'")
end

function parseValue(s, pos)
	pos = skipWhitespace(s, pos)
	local c = s:sub(pos, pos)
	if     c == ""  then decodeError(s, pos, "unexpected end of input") end
	if     c == "{" then return parseObject(s, pos + 1) end
	if     c == "[" then return parseArray(s, pos + 1)  end
	if     c == '"' then return parseString(s, pos + 1) end
	if     c == "t" then return parseLiteral(s, pos, "true",  true)  end
	if     c == "f" then return parseLiteral(s, pos, "false", false) end
	if     c == "n" then return parseLiteral(s, pos, "null",  NULL)  end
	if     c == "-" or c:match("%d") then return parseNumber(s, pos) end
	decodeError(s, pos, "unexpected character '" .. c .. "'")
end

function parseObject(s, pos)
	local obj = {}
	pos = skipWhitespace(s, pos)
	if s:sub(pos, pos) == "}" then return obj, pos + 1 end
	while true do
		pos = skipWhitespace(s, pos)
		if s:sub(pos, pos) ~= '"' then decodeError(s, pos, "expected string key") end
		local key
		key, pos = parseString(s, pos + 1)
		pos = skipWhitespace(s, pos)
		if s:sub(pos, pos) ~= ":" then decodeError(s, pos, "expected ':'") end
		pos = pos + 1
		local val
		val, pos = parseValue(s, pos)
		obj[key] = val
		pos = skipWhitespace(s, pos)
		local c = s:sub(pos, pos)
		if c == "}" then return obj, pos + 1 end
		if c ~= "," then decodeError(s, pos, "expected ',' or '}'") end
		pos = pos + 1
	end
end

function parseArray(s, pos)
	local arr = {}
	pos = skipWhitespace(s, pos)
	if s:sub(pos, pos) == "]" then return arr, pos + 1 end
	local i = 1
	while true do
		local val
		val, pos = parseValue(s, pos)
		arr[i]   = val
		i        = i + 1
		pos = skipWhitespace(s, pos)
		local c = s:sub(pos, pos)
		if c == "]" then return arr, pos + 1 end
		if c ~= "," then decodeError(s, pos, "expected ',' or ']'") end
		pos = pos + 1
	end
end

--- Decodes a JSON string into a Lua table.
---@realm shared
---@string str JSON string.
---@return table|nil
---@return string|nil # Error message on failure.
function Json.Decode(str)
	if type(str) ~= "string" then
		Print:Error("Json.Decode - expected string, got " .. type(str))
		return nil, "expected string"
	end
	if str == "" then return nil, "empty input" end

	local ok, result = pcall(function()
		local val, pos = parseValue(str, 1)
		pos = skipWhitespace(str, pos)
		if pos <= #str then
			decodeError(str, pos, "trailing characters")
		end
		return val
	end)

	if not ok then
		Print:Error("Json.Decode - " .. tostring(result))
		return nil, tostring(result)
	end
	return result
end

Json.JSONToTable = Json.Decode

-- ============================================================================
-- File I/O (data/ folder)
-- ============================================================================

local function ensureDirectory(path)
	local dir = path:match("^(.*)/[^/]+$")
	if not dir or dir == "" then return end

	local current = ""
	for part in dir:gmatch("[^/]+") do
		current = current == "" and part or (current .. "/" .. part)
		if not file.IsDir(current, "DATA") then
			file.CreateDir(current)
		end
	end
end

--- Writes a table as JSON to `data/<path>`.
-- Creates missing directories automatically.
---@realm shared
---@string path Relative path from the `data/` folder (e.g. `"psalm/chatbox.json"`).
---@table tbl The table to encode and write.
---@table[opt] opts Options: `{ pretty = bool (default true), verbose = bool }`.
---@return bool # success
function Json:Write(path, tbl, opts)
	if type(path) ~= "string" or path == "" then
		Print:Error("Json:Write - invalid path")
		return false
	end
	if type(tbl) ~= "table" then
		Print:Error("Json:Write - expected table for '" .. path .. "', got " .. type(tbl))
		return false
	end

	opts = opts or {}
	local pretty = opts.pretty
	if pretty == nil then pretty = true end

	local encoded = Json.Encode(tbl, pretty)
	if not encoded then return false end

	ensureDirectory(path)

	local ok, err = pcall(file.Write, path, encoded)
	if not ok then
		Print:Error("Json:Write - file.Write failed for '" .. path .. "': " .. tostring(err))
		return false
	end

	if opts.verbose then
		Print:Success("Json:Write -> " .. path .. " (" .. #encoded .. " bytes)")
	end
	return true
end

--- Reads and decodes JSON from `data/<path>`.
---@realm shared
---@string path Relative path from the `data/` folder.
---@param[opt] default Value returned when the file is missing / empty / invalid.
---@return table|nil
function Json:Read(path, default)
	if type(path) ~= "string" or path == "" then
		Print:Error("Json:Read - invalid path")
		return default
	end
	if not file.Exists(path, "DATA") then
		Print:Debug("Json:Read - file does not exist: " .. path)
		return default
	end

	local data = file.Read(path, "DATA")
	if not data then
		Print:Error("Json:Read - file.Read failed for '" .. path .. "'")
		return default
	end
	if data == "" then return default end

	local decoded, err = Json.Decode(data)
	if not decoded then
		Print:Error("Json:Read - failed to decode '" .. path .. "': " .. tostring(err))
		return default
	end
	return decoded
end

--- Returns whether the given JSON file exists in `data/`.
---@realm shared
---@string path Relative path from the `data/` folder.
---@return bool
function Json:Exists(path)
	return file.Exists(path, "DATA")
end

--- Deletes the given JSON file from `data/`.
---@realm shared
---@string path Relative path from the `data/` folder.
---@return bool # true if the file existed and was removed.
function Json:Delete(path)
	if file.Exists(path, "DATA") then
		file.Delete(path)
		return true
	end
	return false
end

Json.Loaded = true

Print:Debug("Psalm.Json loaded")