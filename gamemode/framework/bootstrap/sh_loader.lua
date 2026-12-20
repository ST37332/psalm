-- Psalm Lua loader
--
-- This is the only place that knows how framework paths are resolved. Every
-- other bootstrap file should use Loader:Include, Loader:Directory or Loader:Tree.

Psalm = Psalm or {}
Psalm.Loader = Psalm.Loader or {}

local Loader = Psalm.Loader

local function pack(...)
    return { n = select('#', ...), ... }
end

local function normalize(path)
    if type(path) ~= 'string' then return nil end

    path = path:gsub('\\', '/'):gsub('/+', '/')
    path = path:gsub('^%./', ''):gsub('/$', '')

    if path == '' or path:find(':', 1, true) or path:sub(1, 1) == '/' then
        return nil
    end

    for part in path:gmatch('[^/]+') do
        if part == '.' or part == '..' then return nil end
    end

    return path
end

local function gamemodeRoot()
    local gamemode = GM or GAMEMODE
    local folder = gamemode and gamemode.FolderName

    if type(folder) ~= 'string' or folder == '' then
        return ''
    end

    return folder .. '/gamemode/'
end

local function appendUnique(list, seen, value)
    if value and not seen[value] then
        seen[value] = true
        list[#list + 1] = value
    end
end

local function sortNames(names)
    table.sort(names or {})
    return names or {}
end

function Loader:IsExcluded(path)
    path = normalize(path)
    if not path then return true end

    path = path:lower()
    for part in path:gmatch('[^/]+') do
        if part == 'test' or part == 'tests' then return true end
    end

    return path:match('%.spec%.lua$') ~= nil or path:match('_test%.lua$') ~= nil
end

function Loader:RefreshBases()
    self._mountBases = nil
end

function Loader:SetAutoBases(enabled)
    self._autoBases = enabled == true
    self:RefreshBases()
end

function Loader:SetBase(path)
    local normalized = path and normalize(path)
    if path and path ~= '' and not normalized then
        error('Invalid loader base: ' .. tostring(path), 2)
    end

    self._forcedBase = normalized and normalized .. '/' or nil
    self:RefreshBases()
end

function Loader:AddBase(path)
    local normalized = normalize(path)
    if not normalized or normalized == '' then return end

    self._extraBases = self._extraBases or {}
    self._extraBases[#self._extraBases + 1] = normalized .. '/'
    self:RefreshBases()
end

function Loader:ClearExtraBases()
    self._extraBases = {}
    self:RefreshBases()
end

function Loader:GetBases()
    if self._mountBases then return self._mountBases end

    local bases, seen = {}, {}
    local function add(base)
        appendUnique(bases, seen, base)
    end

    add(self._forcedBase)
    add('')
    add('framework/')
    add('schema/')

    if self._autoBases == true then
        local _, directories = file.Find(gamemodeRoot() .. '*', 'LUA')
        for _, directory in ipairs(sortNames(directories)) do
            if not self:IsExcluded(directory) then
                add(directory .. '/')
            end
        end
    end

    for _, base in ipairs(self._extraBases or {}) do
        add(base)
    end

    self._mountBases = bases
    return bases
end

function Loader:GetBasesDebug()
    local result = {}
    for index, base in ipairs(self:GetBases()) do
        result[index] = base == '' and '<gamemode root>' or base
    end
    return result
end

function Loader:_Candidates(path, luaRoot)
    path = normalize(path)
    if not path or self:IsExcluded(path) then return {} end
    if luaRoot then return { path } end

    local root = gamemodeRoot()
    if root ~= '' and path:sub(1, #root) == root then
        return { path }
    end

    local candidates, seen = {}, {}
    local function add(candidate)
        appendUnique(candidates, seen, candidate)
    end

    if path:match('^framework/') or path:match('^schema/') then
        add(root .. path)
    else
        for _, base in ipairs(self:GetBases()) do
            add(root .. base .. path)
        end
        -- Keep support for explicitly mounted addon Lua files.
        add(path)
    end

    return candidates
end

function Loader:Resolve(path, luaRoot)
    for _, candidate in ipairs(self:_Candidates(path, luaRoot)) do
        if file.Exists(candidate, 'LUA') then return candidate end
    end
end

function Loader:Exists(path)
    return self:Resolve(path) ~= nil
end

local REALM_ALIASES = {
    sv = 'server', server = 'server',
    sh = 'shared', shared = 'shared',
    cl = 'client', client = 'client'
}

function Loader:GetRealm(path, realm)
    if realm ~= nil then
        return REALM_ALIASES[tostring(realm):lower()] or 'unknown'
    end

    local filename = tostring(path):match('[^/]+$') or ''
    if filename:match('^sv_') or filename:match('_sv%.lua$') then return 'server' end
    if filename:match('^cl_') or filename:match('_cl%.lua$') then return 'client' end
    if filename:match('^sh_') or filename:match('_sh%.lua$') then return 'shared' end
    if filename == 'shared.lua' or filename == 'module.lua' then return 'shared' end

    return 'unknown'
end

function Loader:AddCS(path, luaRoot)
    if self:IsExcluded(path) then return false end

    local resolved = assert(self:Resolve(path, luaRoot), 'Lua file not found: ' .. tostring(path))
    if SERVER then AddCSLuaFile(resolved) end
    return true
end

local function includeFile(loader, path, realm, luaRoot)
    if loader:IsExcluded(path) then return end

    realm = loader:GetRealm(path, realm)
    if realm == 'unknown' then
        error('Unknown Lua realm: ' .. tostring(path), 0)
    end

    -- A server file does not exist on the client and is never distributed.
    if CLIENT and realm == 'server' then return end

    local resolved = assert(loader:Resolve(path, luaRoot), 'Lua file not found: ' .. tostring(path))

    if SERVER and realm ~= 'server' then
        loader:AddCS(resolved, true)
    end

    -- Client files are sent by the server, but execute only on the client.
    if SERVER and realm == 'client' then return end
    if CLIENT and realm == 'client' then return include(resolved) end
    return include(resolved)
end

function Loader:Include(path, realm, luaRoot)
    self._includeDepth = (self._includeDepth or 0) + 1
    self._includeLock = true

    local result = pack(pcall(includeFile, self, path, realm, luaRoot))

    self._includeDepth = self._includeDepth - 1
    self._includeLock = self._includeDepth > 0

    if not result[1] then error(result[2], 0) end
    return unpack(result, 2, result.n)
end

function Loader:TryInclude(path, realm, luaRoot)
    return pcall(self.Include, self, path, realm, luaRoot)
end

function Loader:ListSubdirs(path)
    local resolved = self:Resolve(path)
    if not resolved then return {} end

    local _, directories = file.Find(resolved .. '/*', 'LUA')
    local result = {}
    for _, name in ipairs(directories or {}) do
        if name:sub(1, 1) ~= '.' and not self:IsExcluded(resolved .. '/' .. name) then
            result[#result + 1] = name
        end
    end

    return sortNames(result)
end

function Loader:HasLuaFiles(path)
    local resolved = self:Resolve(path)
    if not resolved then return false end

    local files = file.Find(resolved .. '/*.lua', 'LUA')
    for _, name in ipairs(files or {}) do
        if not self:IsExcluded(resolved .. '/' .. name) then return true end
    end

    for _, directory in ipairs(self:ListSubdirs(resolved)) do
        if self:HasLuaFiles(resolved .. '/' .. directory) then return true end
    end

    return false
end

local FILE_PRIORITIES = {
    ['sh_schema.lua'] = -100,
    ['sh_class.lua'] = -90,
    ['sh_color.lua'] = -80,
    ['sh_print.lua'] = -70,
    ['sh_validation.lua'] = -60,
    ['sh_json.lua'] = -50,
    ['sh_net.lua'] = -40,
}

local function sortLoadFiles(files)
    table.sort(files or {}, function(left, right)
        local leftPriority = FILE_PRIORITIES[left] or 0
        local rightPriority = FILE_PRIORITIES[right] or 0
        if leftPriority ~= rightPriority then
            return leftPriority < rightPriority
        end
        return left < right
    end)
    return files or {}
end

function Loader:_loadDirectory(path, luaRoot, excluded, realm)
    if self:IsExcluded(path) then return 0 end

    local resolved = self:Resolve(path, luaRoot)
    if not resolved then return 0 end

    local files = sortLoadFiles(file.Find(resolved .. '/*.lua', 'LUA'))
    local loaded = 0
    for _, name in ipairs(files) do
        if not (excluded and excluded[name]) and not self:IsExcluded(resolved .. '/' .. name) then
            self:Include(resolved .. '/' .. name, realm, true)
            loaded = loaded + 1
        end
    end

    return loaded
end

function Loader:Directory(path, luaRoot, excluded, realm)
    self._directoryDepth = (self._directoryDepth or self._dirDepth or 0) + 1
    self._dirDepth = self._directoryDepth
    self._directoryLock = true

    local result = pack(pcall(self._loadDirectory, self, path, luaRoot, excluded, realm))

    self._directoryDepth = self._directoryDepth - 1
    self._dirDepth = self._directoryDepth
    self._directoryLock = self._directoryDepth > 0

    if not result[1] then error(result[2], 0) end
    return unpack(result, 2, result.n)
end

function Loader:Tree(path, excluded, realm)
    local loaded = self:Directory(path, false, excluded, realm)
    for _, directory in ipairs(self:ListSubdirs(path)) do
        loaded = loaded + self:Tree(path .. '/' .. directory, excluded, realm)
    end
    return loaded
end

function Loader:IsDirectoryActive()
    return self._directoryLock == true
end

function Loader:IsIncludeActive()
    return self._includeLock == true
end

-- These methods remain as no-op compatibility shims for old framework code.
function Loader:PendingIncludes() return 0 end
function Loader:PendingDirectories() return 0 end
function Loader:DrainIncludeQueue() end
function Loader:DrainDirectoryQueue() end

function Loader:FlushQueues()
    self._includeDepth = 0
    self._directoryDepth = 0
    self._dirDepth = 0
    self._includeLock = false
    self._directoryLock = false
    self._includeQueue = {}
    self._directoryQueue = {}
end

Loader:FlushQueues()
Loader:RefreshBases()
Loader.Loaded = true
