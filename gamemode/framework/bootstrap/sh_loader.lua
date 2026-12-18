-- Nested loads are synchronous: GLua runs on one thread and dependencies must
-- observe real errors/return values. Paths are relative to explicit mount bases.
Psalm.Loader = Psalm.Loader or {}
local loader = Psalm.Loader
local function pack(...) return { n = select('#', ...), ... } end
local function normalize(path)
    if type(path) ~= 'string' then return nil end
    path = path:gsub('\\', '/'):gsub('/+', '/'):gsub('^%./', ''):gsub('/$', '')
    if path:find(':', 1, true) or path:sub(1, 1) == '/' then return nil end
    for part in path:gmatch('[^/]+') do if part == '..' or part == '.' then return nil end end
    return path
end
function loader:IsExcluded(path)
    path = normalize(path)
    if not path then return true end
    path = path:lower()
    for part in path:gmatch('[^/]+') do if part == 'tests' or part == 'test' then return true end end
    return path:match('%.spec%.lua$') ~= nil or path:match('_test%.lua$') ~= nil
end
local function mountRoot()
    local gm = GM or GAMEMODE
    return gm and gm.FolderName and gm.FolderName ~= '' and (gm.FolderName .. '/gamemode/') or ''
end
function loader:RefreshBases() self._mountBases = nil end
function loader:SetAutoBases(enabled) self._autoBases = enabled == true; self:RefreshBases() end
function loader:SetBase(path)
    local value = path and normalize(path)
    if path and path ~= '' and not value then error('Invalid loader base: ' .. tostring(path), 2) end
    self._forcedBase = value and value ~= '' and (value .. '/') or nil
    self:RefreshBases()
end
function loader:AddBase(path)
    path = normalize(path)
    if not path or path == '' then return end
    self._extraBases = self._extraBases or {}
    self._extraBases[#self._extraBases + 1] = path .. '/'
    self:RefreshBases()
end
function loader:ClearExtraBases() self._extraBases = {}; self:RefreshBases() end
function loader:GetBases()
    if self._mountBases then return self._mountBases end
    local bases, seen = {}, {}
    local function push(base)
        if base and not seen[base] then seen[base] = true; bases[#bases + 1] = base end
    end
    push(self._forcedBase); push(''); push('framework/'); push('schema/')
    if self._autoBases == true then
        local _, dirs = file.Find(mountRoot() .. '*', 'LUA')
        table.sort(dirs or {})
        for _, dir in ipairs(dirs or {}) do if not self:IsExcluded(dir) then push(dir .. '/') end end
    end
    for _, base in ipairs(self._extraBases or {}) do push(base) end
    self._mountBases = bases
    return bases
end
function loader:GetBasesDebug()
    local out = {}
    for i, base in ipairs(self:GetBases()) do out[i] = base == '' and '<gamemode root>' or base end
    return out
end
function loader:_Candidates(path, luaRoot)
    path = normalize(path)
    if not path or self:IsExcluded(path) then return {} end
    if luaRoot then return { path } end
    local root = mountRoot()
    if root ~= '' and path:sub(1, #root) == root then return { path } end
    local out, seen = {}, {}
    local function push(p) if not seen[p] then seen[p] = true; out[#out + 1] = p end end
    if path:match('^framework/') or path:match('^schema/') then
        push(root .. path)
    else
        for _, base in ipairs(self:GetBases()) do push(root .. base .. path) end
        push(path) -- compatibility for explicitly mounted addon Lua
    end
    return out
end
function loader:Resolve(path, luaRoot)
    for _, candidate in ipairs(self:_Candidates(path, luaRoot)) do
        if file.Exists(candidate, 'LUA') then return candidate end
    end
end
function loader:Exists(path) return self:Resolve(path) ~= nil end
function loader:GetRealm(path, realm)
    local aliases = { sv = 'server', server = 'server', sh = 'shared', shared = 'shared', cl = 'client', client = 'client' }
    if realm ~= nil then return aliases[tostring(realm):lower()] or 'unknown' end
    local name = tostring(path):match('[^/]+$') or ''
    if name:match('^sv_') or name:match('_sv%.lua$') then return 'server' end
    if name:match('^cl_') or name:match('_cl%.lua$') then return 'client' end
    if name:match('^sh_') or name:match('_sh%.lua$') or name == 'shared.lua' or name == 'module.lua' then return 'shared' end
    return 'unknown'
end
function loader:AddCS(path, luaRoot)
    if self:IsExcluded(path) then return false end
    local resolved = assert(self:Resolve(path, luaRoot), 'Lua file not found: ' .. tostring(path))
    if SERVER then AddCSLuaFile(resolved) end
    return true
end
local function rawInclude(self, path, realm, luaRoot)
    if self:IsExcluded(path) then return end
    realm = self:GetRealm(path, realm)
    if realm == 'unknown' then error('Unknown Lua realm: ' .. tostring(path), 0) end
    -- Server-only sources are intentionally absent from the client's mount.
    if CLIENT and realm == 'server' then return end
    local resolved = assert(self:Resolve(path, luaRoot), 'Lua file not found: ' .. tostring(path))
    if SERVER and realm ~= 'server' then self:AddCS(resolved, true) end
    if (SERVER and realm == 'client') or (CLIENT and realm == 'server') then return end
    return include(resolved)
end
-- `false, nil, value` is a valid successful include, not an error status.
function loader:Include(path, realm, luaRoot)
    self._includeDepth = (self._includeDepth or 0) + 1
    self._includeLock = true
    local result = pack(pcall(rawInclude, self, path, realm, luaRoot))
    self._includeDepth = self._includeDepth - 1
    self._includeLock = self._includeDepth > 0
    if not result[1] then error(result[2], 0) end
    return unpack(result, 2, result.n)
end
function loader:TryInclude(path, realm, luaRoot) return pcall(self.Include, self, path, realm, luaRoot) end
function loader:ListSubdirs(path)
    local resolved = self:Resolve(path)
    if not resolved then return {} end
    local _, dirs = file.Find(resolved .. '/*', 'LUA')
    local out = {}
    for _, name in ipairs(dirs or {}) do
        if name:sub(1, 1) ~= '.' and not self:IsExcluded(resolved .. '/' .. name) then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end
function loader:HasLuaFiles(path)
    local resolved = self:Resolve(path)
    if not resolved then return false end
    local files = file.Find(resolved .. '/*.lua', 'LUA')
    for _, name in ipairs(files or {}) do if not self:IsExcluded(resolved .. '/' .. name) then return true end end
    for _, sub in ipairs(self:ListSubdirs(resolved)) do if self:HasLuaFiles(resolved .. '/' .. sub) then return true end end
    return false
end
function loader:_processDirectory(path, luaRoot, exclude, realm)
    if self:IsExcluded(path) then return 0 end
    local resolved = self:Resolve(path, luaRoot)
    if not resolved then return 0 end
    local files = file.Find(resolved .. '/*.lua', 'LUA')
    table.sort(files or {})
    local count = 0
    for _, name in ipairs(files or {}) do
        if not (exclude and exclude[name]) and not self:IsExcluded(resolved .. '/' .. name) then
            self:Include(resolved .. '/' .. name, realm, true)
            count = count + 1
        end
    end
    return count
end
function loader:Directory(path, luaRoot, exclude, realm)
    self._dirDepth = (self._dirDepth or 0) + 1
    self._dirLock = true
    local result = pack(pcall(self._processDirectory, self, path, luaRoot, exclude, realm))
    self._dirDepth = self._dirDepth - 1
    self._dirLock = self._dirDepth > 0
    if not result[1] then error(result[2], 0) end
    return unpack(result, 2, result.n)
end
function loader:Tree(path, exclude, realm)
    local count = self:Directory(path, false, exclude, realm)
    for _, sub in ipairs(self:ListSubdirs(path)) do count = count + self:Tree(path .. '/' .. sub, exclude, realm) end
    return count
end
function loader:IsDirectoryActive() return self._dirLock == true end
function loader:IsIncludeActive() return self._includeLock == true end
function loader:PendingIncludes() return 0 end
function loader:PendingDirectories() return 0 end
function loader:DrainIncludeQueue() end -- compatibility: nested work is synchronous
function loader:DrainDirectoryQueue() end
function loader:FlushQueues()
    self._includeDepth, self._dirDepth = 0, 0
    self._includeLock, self._dirLock = false, false
    self._includeQueue, self._dirQueue = {}, {}
end
loader:FlushQueues()
loader:RefreshBases()
loader.Loaded = true