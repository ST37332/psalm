-- The module is the folder `modules/<name>/`with the mandatory `module.lua`,
-- which returns the table:
--
--     return {
--         name        = "Tree's",
--         author      = "Mr.Mono",
--         version     = "1.0.0",
--         config      = true,   -- upload `config/<name>/*.lua` after the module
--         realm       = "shared", -- shared | server | client
--         priority    = 0,       -- more = earlier
--         deps        = {},      -- names of modules loaded before that
--         OnInit      = function(meta) end,
--         OnLoaded    = function(meta) end,
--     }
--
-- The `module.lua` is loaded FIRST, the rest of the `*.lua` in the folder is loaded after.
-- @module Psalm.Modules

Psalm.Modules = Psalm.Modules or {}

local Modules = Psalm.Modules
local Loader  = Psalm.Loader

Modules.list     = Modules.list     or {}
Modules.loaded   = Modules.loaded   or {}
Modules.order    = Modules.order    or {}
Modules._loading = false

--- Log in via @{Psalm.Print} from the fallback to the console if Print is not ready yet.
local function log(level, ...)
	local P = Psalm.Print
	if P and type(P[level]) == "function" then
		P[level](P, ...)
		return
	end
	local parts = { "[Psalm.Modules]" }
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring(select(i, ...))
	end
	MsgC(Color(200, 200, 200), table.concat(parts, " "), "\n")
end

local function findModulesRoot()
	if not GM or not GM.FolderName or GM.FolderName == "" then
		return nil
	end
	local root = GM.FolderName .. "/gamemode/"
	for _, base in ipairs(Loader:GetBases()) do
		local p = root .. base .. "modules"
		if file.Exists(p, "LUA") then
			return p
		end
	end
	return nil
end

local function scanModuleFolders()
	local root = findModulesRoot()
	if not root then return {} end
	local _, dirs = file.Find(root .. "/*", "LUA")
	table.sort(dirs or {})
	return dirs or {}
end

-- @return int The number of successfully uploaded files.
function Modules:LoadAll()
	if self._loading then
		log("Warn", "LoadAll() уже выполняется — пропускаю повтор")
		return 0
	end
	self._loading = true

	local startTime = SysTime()
	local folders   = scanModuleFolders()

	log("Header", "Modules")
	log("Info", string.format("Найдено папок: %d", #folders))

	-- Pass 1: reading metadata of all modules
	local metas = {}
	for _, folderName in ipairs(folders) do
		local meta, err = self:ReadMetadata(folderName)
		if meta then
			metas[folderName] = meta
		elseif err then
			log("Error", string.format("Модуль '%s': %s", folderName, err))
		end
	end

	-- Pass 2: sorting by priority
	local sortedList = {}
	for _, meta in pairs(metas) do
		table.insert(sortedList, meta)
	end
	table.sort(sortedList, function(a, b)
		return (a.priority or 0) > (b.priority or 0)
	end)

	-- Pass 3: dependency-based loading
	local loading = {}
	local function ensure(name)
		if self.loaded[name] then return true end
		if loading[name] then
			log("Warn", "Циклическая зависимость: " .. name)
			return false
		end
		local meta = metas[name]
		if not meta then
			log("Error", "Отсутствует зависимость: " .. name)
			return false
		end
		loading[name] = true
		local ok = true
		for _, dep in ipairs(meta.deps or {}) do
			if not ensure(dep) then ok = false end
		end
		loading[name] = nil
		if not ok then return false end
		local loaded, err = self:DoLoadModule(meta)
		if not loaded then
			log("Error", string.format("Модуль '%s' провален: %s",
				name, tostring(err or "unknown")))
		end
		return loaded
	end

	local success = 0
	for _, meta in ipairs(sortedList) do
		if ensure(meta._folder) then
			success = success + 1
		end
	end

	self.order = sortedList

	local elapsed = (SysTime() - startTime) * 1000
	log("Success", string.format("Загружено %d/%d модулей за %.2fms",
		success, #folders, elapsed))

	self._loading = false
	return success
end

--- Reads and normalizes the `module.lua` of the module.
-- @string folderName is the name of the folder under `modules/`.
-- @return table|nil Metadata or nil.
-- @return string|nil Error message (if it is a "module", but broken).
function Modules:ReadMetadata(folderName)
	local modulePath = "modules/" .. folderName
	local moduleLua  = modulePath .. "/module.lua"

	if not Loader:Exists(moduleLua) then
		return nil  -- это не модуль, тихо пропускаем
	end

	local meta = Loader:Include(moduleLua)
	if type(meta) ~= "table" then
		return nil, "module.lua должен вернуть таблицу (получено " .. type(meta) .. ")"
	end

	meta._folder     = folderName
	meta.path        = modulePath
	meta.name        = meta.name        or folderName
	meta.author      = meta.author      or "Unknown"
	meta.version     = meta.version     or "1.0.0"
	meta.description = meta.description or ""
	meta.priority    = tonumber(meta.priority) or 0
	meta.realm       = meta.realm       or "shared"
	meta.config      = meta.config == true
	meta.deps        = meta.deps        or {}

	return meta
end

--- Loads files of one module (after `ReadMetadata`).
-- @table meta Normalized metadata.
-- @return bool Success.
function Modules:DoLoadModule(meta)
	local folderName = meta._folder
	if self.loaded[folderName] then return true end

	if meta.realm == "client" and SERVER then
		log("Debug", "Модуль '" .. folderName .. "' клиентский — пропуск на сервере")
		return false
	end
	if meta.realm == "server" and CLIENT then
		log("Debug", "Модуль '" .. folderName .. "' серверный — пропуск на клиенте")
		return false
	end

	self.list[folderName]   = meta
	self.loaded[folderName] = true

	log("Info", string.format("Загрузка модуля: %s (v%s by %s)",
		meta.name, meta.version, meta.author))

	if type(meta.OnInit) == "function" then
		local ok, err = pcall(meta.OnInit, meta)
		if not ok then
			log("Error", "OnInit '" .. folderName .. "': " .. tostring(err))
		end
	end

	-- ── Stage 1: files in the root of the module (except module.lua) ─────────────────
	log("Info", "  [1] корень модуля")
	Loader:Directory(meta.path, false, { ["module.lua"] = true })

	-- ── Stage 2: Subdirectories (recursively) ────────────────────────────
	log("Info", "  [2] суб-директории")
	self:_loadSubdirs(meta.path, "    ")

	-- ── Stage 3: Module configuration ──────────────────────────────────────────
	if meta.config then
		local configPath = "config/" .. folderName
		if Loader:Exists(configPath) then
			log("Info", "  [3] конфиг: " .. configPath)
			Loader:Directory(configPath)
		else
			log("Debug", "  [3] нет папки config для модуля: " .. folderName)
		end
	end

	if type(meta.OnLoaded) == "function" then
		local ok, err = pcall(meta.OnLoaded, meta)
		if not ok then
			log("Error", "OnLoaded '" .. folderName .. "': " .. tostring(err))
		end
	end

	log("Success", "Модуль готов: " .. meta.name)
	return true
end

--- Recursively traverses through the `sDir` subfolders.
-- Order on each level:
-- 1) if the subfolder contains .lua (recursively), we load its files + recursion;
-- 2) if empty (none .lua in nested levels) — Warn and skip.
-- @realm shared
-- @string sDir Base folder (for example, `"modules/tree"`).
-- @string[opt=" "] indent Prefix for logs.
function Modules:_loadSubdirs(sDir, indent)
	indent = indent or "  "
	local subdirs = Loader:ListSubdirs(sDir)
	if #subdirs == 0 then return end

	for _, sub in ipairs(subdirs) do
		local subPath = sDir .. "/" .. sub

		if Loader:HasLuaFiles(subPath) then
			log("Info", indent .. "→ " .. sub .. "/")
			-- Сначала файлы этой подпапки, потом рекурсия — та же схема,
			-- что и для корня модуля.
			Loader:Directory(subPath)
			self:_loadSubdirs(subPath, indent .. "  ")
		else
			log("Warn", indent .. "⊘ пустая папка пропущена: " .. subPath)
		end
	end
end

--- Reloads one module (dev helper).
-- @string folderName Folder name.
-- @return table|nil
function Modules:ReloadModule(folderName)
	if not self.loaded[folderName] then
		log("Warn", "Нельзя перезагрузить незагруженный модуль: " .. folderName)
		return
	end
	self.loaded[folderName] = nil
	self.list[folderName]   = nil
	local meta, err = self:ReadMetadata(folderName)
	if not meta then
		if err then log("Error", err) end
		return
	end
	return self:DoLoadModule(meta) and meta or nil
end

--- Metadata of the loaded module.
-- @string name is the folder name.
-- @return table|nil
function Modules:Get(name)        return self.list[name]  end

--- Whether the module is loaded.
-- @string name is the folder name.
-- @return bool
function Modules:IsLoaded(name)   return self.loaded[name] == true end

--- All metadata.
-- @return table
function Modules:GetAll()         return self.list        end

--- A list sorted by priority.
-- @return table
function Modules:GetOrdered()     return self.order       end

Modules.Loaded = true

setmetatable(Modules, {
	__call = function(_, ...) return Modules:LoadAll(...) end,
})