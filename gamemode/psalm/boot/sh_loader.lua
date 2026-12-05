-- Routes Lua files to the correct realm based on an explicit realm hint
-- or the file's name prefix (`sv_`, `cl_`, `sh_`), and handles
-- `AddCSLuaFile` automatically so client-only and shared files reach
-- connecting clients.
--
-- Calls to `Directory` and `Include` are serialized:
--   * `Directory` — nested calls are queued and executed one after another.
--   * `Include`   — fresh calls are serialized via a lock; re-entrant
--                   calls (from inside another `include()`) run synchronously
--                   to preserve GMod include semantics.
--   * `Include` called from within a `Directory` bypasses the Include lock,
--     because the Directory's sequential iteration already serializes them.
--
-- Paths are resolved against the `LUA` mount with multi-base support:
-- a path like `"engine/libraries/sh_color.lua"` will match any of
--   psalm/gamemode/engine/libraries/sh_color.lua
--   psalm/gamemode/psalm/engine/libraries/sh_color.lua
--   psalm/gamemode/<other-subfolder>/engine/libraries/sh_color.lua
-- in priority order.
-- @module Psalm.Loader

Psalm.Loader = Psalm.Loader or {}

local loader = Psalm.Loader

-- ── Serialization state ──────────────────────────────────────────────────────
loader._dirLock         = loader._dirLock         or false
loader._dirQueue        = loader._dirQueue        or {}
loader._drainingDir     = loader._drainingDir     or false
loader._includeLock     = loader._includeLock     or false
loader._includeQueue    = loader._includeQueue    or {}
loader._includeDepth    = loader._includeDepth    or 0
loader._drainingInclude = loader._drainingInclude or false

--- Emits a colored loader message, using @{Psalm.Print} when available.
local function loaderMsg(col, message)
	if Psalm.Print and Psalm.Print.Custom then
		Psalm.Print:Custom("PSALM | LOADER", col, message)
	else
		MsgC(Color(82, 255, 189), "[PSALM | LOADER] ", col, message, "\n")
	end
end

-- ── Bases & path resolution (unchanged) ─────────────────────────────────────

-- Directories that are never auto-detected as mount bases.
-- They either have dedicated loaders (addons, modules) or contain
-- non-Lua content whose subpaths (e.g. `sound/base/`) would collide
-- with real engine paths.
local AUTO_BASE_EXCLUDE = {
	["addons"]    = true,
	["modules"]   = true,
	["maps"]      = true,
	["materials"] = true,
	["models"]    = true,
	["sound"]     = true,
	["particles"] = true,
	["resource"]  = true,
}

--- Returns the ordered list of candidate base prefixes (each ends with `/`).
-- - Forced base (`:SetBase`) first.
-- - Root (`""`) second, as fallback.
-- - Every sub-folder of `gamemode/` that is not in AUTO_BASE_EXCLUDE
--   (unless disabled via `:SetAutoBases(false)`).
-- - Every explicit extra base (`:AddBase`).
-- Cached until `:RefreshBases()` / setters clear the cache.
-- @realm shared
-- @return table
local function getMountBases()
	if Psalm.Loader._mountBases then return Psalm.Loader._mountBases end

	local bases, seen = {}, {}

	local function push(prefix)
		if prefix and not seen[prefix] then
			seen[prefix] = true
			table.insert(bases, prefix)
		end
	end

	if Psalm.Loader._forcedBase then
		push(Psalm.Loader._forcedBase)
	end
	push("")

	if Psalm.Loader._autoBases ~= false
		and GM and GM.FolderName and GM.FolderName ~= "" then
		local root = GM.FolderName .. "/gamemode/"
		local _, dirs = file.Find(root .. "*", "LUA")
		for _, dir in ipairs(dirs or {}) do
			if not AUTO_BASE_EXCLUDE[dir:lower()] then
				push(dir .. "/")
			end
		end
	end

	for _, extra in ipairs(Psalm.Loader._extraBases or {}) do
		push(extra)
	end

	Psalm.Loader._mountBases = bases
	return bases
end

--- Включает/выключает автоматическое обнаружение подпапок `gamemode/`
-- как баз. Включено по умолчанию. Выключай, если структура каталогов
-- содержит папки-соседи, чьи имена совпадают с подпутями движка.
-- @realm shared
-- @bool enabled
function Psalm.Loader:SetAutoBases(enabled)
	self._autoBases  = enabled ~= false
	self._mountBases = nil
end

--- Явно регистрирует подпапку `gamemode/` как дополнительную базу.
-- Нужен, когда автодискавери выключен, либо когда база лежит вне `gamemode/*/`.
-- @realm shared
-- @string subdir e.g. `"packs/core"`.
function Psalm.Loader:AddBase(subdir)
	if type(subdir) ~= "string" then return end
	local norm = subdir:gsub("^/+", ""):gsub("/+$", "")
	if norm == "" then return end
	self._extraBases = self._extraBases or {}
	table.insert(self._extraBases, norm .. "/")
	self._mountBases = nil
end

--- Сбрасывает все базы, добавленные через @{loader:AddBase}.
-- @realm shared
function Psalm.Loader:ClearExtraBases()
	self._extraBases = {}
	self._mountBases = nil
end

--- Возвращает текущий список баз (для отладки).
-- @realm shared
-- @treturn table
function Psalm.Loader:GetBasesDebug()
	local out = {}
	for i, b in ipairs(getMountBases()) do
		out[i] = (b == "") and "<gamemode root>" or b
	end
	return out
end

function Psalm.Loader:SetBase(path)
	if path == nil or path == "" then
		self._forcedBase = nil
	else
		self._forcedBase = tostring(path):gsub("/+$", "") .. "/"
	end
	self._mountBases = nil
end

function Psalm.Loader:RefreshBases()
	self._mountBases = nil
end

local function resolveLuaPath(sFile)
	if type(sFile) ~= "string" then return nil end
	if file.Exists(sFile, "LUA") then return sFile end

	if GM and GM.FolderName and GM.FolderName ~= "" then
		local folder = GM.FolderName .. "/gamemode/"
		for _, base in ipairs(getMountBases()) do
			local p = folder .. base .. sFile
			if file.Exists(p, "LUA") then return p end
		end
	end

	return nil
end

--- Returns a sorted list of subfolders inside the 'sDir`
-- (merging across all databases, duplicates eliminated).
-- @realm shared
-- @string sDir is the path relative to `gamemode/` (or the Lua root).
-- @return table is an array of subfolder names.
function loader:ListSubdirs(sDir)
	local out, seen = {}, {}
	if type(sDir) ~= "string" then return out end
	if not (GM and GM.FolderName and GM.FolderName ~= "") then return out end

	local folder = GM.FolderName .. "/gamemode/"

	for _, base in ipairs(getMountBases()) do
		local _, dirs = file.Find(folder .. base .. sDir .. "/*", "LUA")
		for _, dir in ipairs(dirs or {}) do
			if not seen[dir] then
				seen[dir] = true
				table.insert(out, dir)
			end
		end
	end

	table.sort(out)
	return out
end

--- Recursively checks if there is at least one `.lua` file in the `sDir`
-- (including in nested subfolders). Combines the result across all databases.
-- @realm shared
-- @string sDir is the path relative to `gamemode/`.
-- @return bool
function loader:HasLuaFiles(sDir)
	if type(sDir) ~= "string" then return false end
	if not (GM and GM.FolderName and GM.FolderName ~= "") then return false end

	local folder = GM.FolderName .. "/gamemode/"

	for _, base in ipairs(getMountBases()) do
		local files, dirs = file.Find(folder .. base .. sDir .. "/*", "LUA")
		for _, f in ipairs(files or {}) do
			if f:match("%.lua$") then return true end
		end
		for _, d in ipairs(dirs or {}) do
			if self:HasLuaFiles(sDir .. "/" .. d) then return true end
		end
	end
	return false
end

function loader:Exists(sFile)
	return resolveLuaPath(sFile) ~= nil
end

function loader:GetBases()
	return getMountBases()
end

function loader:GetRealm(sFile, sRealm)
	if type(sRealm) == "string" then
		local r = sRealm:lower()
		if r == "server" or r == "sv" then return "server" end
		if r == "shared" or r == "sh" then return "shared" end
		if r == "client" or r == "cl" then return "client" end
	end

	if type(sFile) ~= "string" then return "unknown" end
	local filename = sFile:match("^.+/(.+)$") or sFile
	if filename:match("^sv_") or filename:match("_sv%.lua$") then
		return "server"
	elseif filename:match("^sh_") or filename:match("_sh%.lua$") or filename:match("^shared%.lua$") then
		return "shared"
	elseif filename:match("^cl_") or filename:match("_cl%.lua$") then
		return "client"
	elseif filename:match("module.lua") then
		return "shared"
	end

	return "unknown"
end

-- ── Raw include (no lock logic) ─────────────────────────────────────────────

--- @local
-- Bare-bones include used by both the public lock-wrapper and Directory.
local function rawInclude(self, sFile, sRealm)
	local resolved = resolveLuaPath(sFile)
	if not resolved then
		loaderMsg(Color(255, 100, 100), "Include skipped: not found: " .. tostring(sFile))
		return
	end

	local realm = self:GetRealm(sFile, sRealm)

	if realm == "server" then
		if not SERVER then return end
		loaderMsg(Color(120, 239, 255), "Loaded: " .. sFile)
		return include(resolved)
	end

	if realm == "shared" then
		loaderMsg(Color(120, 255, 143), "Loaded: " .. sFile)
		if SERVER then AddCSLuaFile(resolved) end
		return include(resolved)
	end

	if realm == "client" then
		if SERVER then
			AddCSLuaFile(resolved)
			return
		end
		local ply  = LocalPlayer()
		local nick = IsValid(ply) and ply:Nick() or "Client"
		loaderMsg(Color(255, 196, 120), nick .. " Loaded: " .. sFile)
		return include(resolved)
	end

	loaderMsg(Color(255, 180, 80), "Skipped (unknown realm): " .. sFile)
end

-- ── Include with serialization ──────────────────────────────────────────────

--- Includes a Lua file on the appropriate realm, serialized against other
--- Includes and (indirectly) against a running Directory.
--
-- Behaviour:
--   * Re-entrant call (from inside another Include) — runs synchronously.
--   * Fresh call while Include lock is held — queued, drained later.
--   * Fresh call otherwise — acquires the lock, runs, then drains the queue.
--   * Any Include while a Directory is active — runs synchronously under
--     the Directory's serialization (never touches the Include lock).
--
-- @realm shared
-- @string sFile Relative path to the Lua file.
-- @string[opt] sRealm Optional realm hint (see @{loader:GetRealm}).
function loader:Include(sFile, sRealm)
	if type(sFile) ~= "string" then
		loaderMsg(Color(255, 100, 100), "Include skipped: expected string, got " .. type(sFile))
		return
	end

	self._includeDepth = self._includeDepth + 1

	-- Re-entrant: run synchronously to preserve include() semantics.
	if self._includeDepth > 1 then
		local ok, r = pcall(rawInclude, self, sFile, sRealm)
		self._includeDepth = self._includeDepth - 1
		if not ok then
			loaderMsg(Color(255, 100, 100), "Include error in " .. sFile .. ": " .. tostring(r))
		end
		return ok and r or nil
	end

	-- Fresh call, but another Include is already running → queue.
	if self._includeLock then
		self._includeDepth = self._includeDepth - 1
		table.insert(self._includeQueue, { sFile, sRealm })
		loaderMsg(Color(220, 200, 120), "Queued Include: " .. sFile)
		return
	end

	self._includeLock = true
	local ok, r = pcall(rawInclude, self, sFile, sRealm)
	self._includeDepth = self._includeDepth - 1
	self._includeLock = false

	if not ok then
		loaderMsg(Color(255, 100, 100), "Include error in " .. sFile .. ": " .. tostring(r))
	end

	self:DrainIncludeQueue()
	return ok and r or nil
end

--- Runs any pending Include calls. Safe to call re-entrantly.
function loader:DrainIncludeQueue()
	if self._drainingInclude then return end
	self._drainingInclude = true

	while #self._includeQueue > 0 do
		local item = table.remove(self._includeQueue, 1)
		self._includeDepth = 1
		self._includeLock = true
		local ok, r = pcall(rawInclude, self, item[1], item[2])
		self._includeDepth = 0
		self._includeLock = false
		if not ok then
			loaderMsg(Color(255, 100, 100), "Include error in " .. item[1] .. ": " .. tostring(r))
		end
	end

	self._drainingInclude = false
end

-- ── Directory with serialization ────────────────────────────────────────────

--- Internal iteration body (no locks).
-- @local
function loader:_processDirectory(sDir, bLua, exclude)
	local total, seen = 0, {}

	local function process(files, baseLabel)
		for _, name in ipairs(files) do
			if not seen[name] and not (exclude and exclude[name]) then
				seen[name] = true
				loader:Include(sDir .. "/" .. name)
				total = total + 1
			end
		end
	end

	if bLua then
		process(file.Find(sDir .. "/*.lua", "LUA"), "<lua>")
	elseif GM and GM.FolderName and GM.FolderName ~= "" then
		local folder = GM.FolderName .. "/gamemode/"
		for _, base in ipairs(getMountBases()) do
			local files = file.Find(folder .. base .. sDir .. "/*.lua", "LUA")
			if files and #files > 0 then
				loaderMsg(Color(150, 200, 255),
					("Directory '%s' ← base '%s' (%d file%s)")
					:format(sDir, base == "" and "<root>" or base,
						#files, #files == 1 and "" or "s"))
			end
			process(files, base)
		end
	end

	if total == 0 then
		loaderMsg(Color(200, 180, 120),
			("Directory '%s' — 0 files found in any base"):format(sDir))
	end

	return total
end

--- Loads every Lua file in a directory, serialized against other Directory
--- calls. A nested Directory call (e.g. one made from a file the current
--- Directory is loading) is queued and only runs after the current
--- Directory finishes.
--
-- @realm shared
-- @string sDir Path relative to `gamemode/`, or the Lua mount root when `bLua` is true.
-- @bool[opt=false] bLua When true, search the Lua mount directly instead of `gamemode/`.
-- @table[opt] exclude Table of filenames to skip, e.g. `{ ["module.lua"] = true }`.
-- @return int Number of files iterated.
function loader:Directory(sDir, bLua, exclude)
	if type(sDir) ~= "string" then
		loaderMsg(Color(255, 100, 100), "Directory skipped: bad path")
		return 0
	end

	if self._dirLock then
		table.insert(self._dirQueue, { sDir, bLua, exclude })
		loaderMsg(Color(220, 200, 120), "Queued Directory: " .. sDir)
		return 0
	end

	self._dirLock = true
	local total = self:_processDirectory(sDir, bLua, exclude)
	self._dirLock = false

	self:DrainDirectoryQueue()
	return total
end

--- Runs any pending Directory calls. Safe to call re-entrantly.
function loader:DrainDirectoryQueue()
	if self._drainingDir then return end
	self._drainingDir = true

	while #self._dirQueue > 0 do
		local item = table.remove(self._dirQueue, 1)
		self._dirLock = true
		self:_processDirectory(item[1], item[2], item[3])
		self._dirLock = false
	end

	self._drainingDir = false
end

-- ── Introspection / maintenance ─────────────────────────────────────────────

--- @return bool Whether a Directory is currently being iterated.
function loader:IsDirectoryActive() return self._dirLock end

--- @return bool Whether an Include is currently on the fresh (lock-holding) level.
function loader:IsIncludeActive()   return self._includeLock end

--- @return int Pending Include count.
function loader:PendingIncludes()   return #self._includeQueue end

--- @return int Pending Directory count.
function loader:PendingDirectories() return #self._dirQueue end

--- Drops every pending queue and clears lock state. Useful for hot-reloads.
function loader:FlushQueues()
	self._includeQueue    = {}
	self._dirQueue        = {}
	self._includeLock     = false
	self._dirLock         = false
	self._includeDepth    = 0
	self._drainingDir     = false
	self._drainingInclude = false
end

loader.Loaded = true