-- Metadata is shared. `files` declares ordered relative paths or {path, realm}.
-- Legacy modules without a file list retain sorted recursive discovery.
Psalm.Modules = Psalm.Modules or {}
local Modules, Loader = Psalm.Modules, Psalm.Loader
Modules.root = Modules.root or 'framework/modules/'
Modules.configRoot = Modules.configRoot or 'schema/config/'
Modules.list, Modules.loaded, Modules.order = Modules.list or {}, Modules.loaded or {}, Modules.order or {}
Modules.errors = {}
local function join(root, name) return root:gsub('/+$', '') .. '/' .. name end
local function validName(name)
    return type(name) == 'string' and name:match('^[%w_%-]+$') and not Loader:IsExcluded(name)
end
function Modules:ReadMetadata(name)
    if not validName(name) then return nil, 'Invalid module name' end
    local path = join(self.root, name)
    if not Loader:Exists(path .. '/module.lua') then return nil end
    local ok, meta = Loader:TryInclude(path .. '/module.lua', 'shared')
    if not ok then return nil, meta end
    if type(meta) ~= 'table' then return nil, 'module.lua must return a table' end
    meta._folder, meta.path = name, path
    meta.name, meta.author, meta.version = meta.name or name, meta.author or 'Unknown', meta.version or '1.0.0'
    meta.priority, meta.realm = tonumber(meta.priority) or 0, meta.realm or 'shared'
    meta.deps = meta.deps or meta.depends or {}
    if type(meta.deps) ~= 'table' or (meta.files ~= nil and type(meta.files) ~= 'table') then return nil, 'Invalid deps/files list' end
    if Loader:GetRealm('', meta.realm) == 'unknown' then return nil, 'Invalid module realm' end
    return meta
end
function Modules:_loadSubdirs(path, indent, realm)
    for _, sub in ipairs(Loader:ListSubdirs(path)) do Loader:Tree(path .. '/' .. sub, { ['module.lua'] = true }, realm) end
end
function Modules:DoLoadModule(meta)
    local name = meta._folder
    if self.loaded[name] then return true end
    local realm = Loader:GetRealm('', meta.realm)
    local active = realm == 'shared' or (SERVER and realm == 'server') or (CLIENT and realm == 'client')
    local ok, err = pcall(function()
        if active and type(meta.OnInit) == 'function' then meta:OnInit() end
        if meta.files then
            for _, entry in ipairs(meta.files) do
                local path = type(entry) == 'table' and (entry.path or entry[1]) or entry
                if type(path) ~= 'string' or path:sub(1, 1) == '/' or path:find('..', 1, true) then error('Invalid module file path', 0) end
                local hint = type(entry) == 'table' and entry.realm or nil
                if realm ~= 'shared' then hint = realm end
                -- Client-only module files must still be distributed by SERVER.
                Loader:Include(meta.path .. '/' .. path, hint)
            end
        else
            Loader:Tree(meta.path, { ['module.lua'] = true }, realm ~= 'shared' and realm or nil)
        end
        if meta.config == true then Loader:Tree(join(self.configRoot, name), nil, realm ~= 'shared' and realm or nil) end
        if active and type(meta.OnLoaded) == 'function' then meta:OnLoaded() end
    end)
    if not ok then self.loaded[name], self.list[name] = nil, nil; return false, err end
    self.loaded[name], self.list[name] = true, meta
    return true
end
function Modules:LoadAll()
    if self._loading then return 0 end
    self._loading, self.errors = true, {}
    local success = 0
    local ok, err = pcall(function()
        local metas, sorted = {}, {}
        for _, name in ipairs(Loader:ListSubdirs(self.root)) do
            local meta, why = self:ReadMetadata(name)
            if meta then
                metas[name] = meta; sorted[#sorted + 1] = meta
            elseif why then
                self.loaded[name], self.list[name] = nil, nil
                self.errors[name] = why
            end
        end
        table.sort(sorted, function(a, b)
            if a.priority ~= b.priority then return a.priority > b.priority end
            return a._folder < b._folder
        end)
        local visiting, done, order = {}, {}, {}
        local function ensure(name)
            if done[name] ~= nil then return done[name] end
            if visiting[name] then self.errors[name] = 'Dependency cycle: ' .. name; return false end
            local meta = metas[name]
            if not meta then
                self.loaded[name], self.list[name] = nil, nil
                self.errors[name] = self.errors[name] or ('Missing dependency: ' .. tostring(name))
                return false
            end
            visiting[name] = true
            for _, dep in ipairs(meta.deps) do
                if not ensure(dep) then
                    visiting[name], done[name] = nil, false
                    self.loaded[name], self.list[name] = nil, nil
                    self.errors[name] = self.errors[name] or ('Dependency failed: ' .. tostring(dep))
                    return false
                end
            end
            local loaded, why = self:DoLoadModule(meta)
            visiting[name], done[name] = nil, loaded
            if loaded then order[#order + 1] = meta else self.errors[name] = tostring(why) end
            return loaded
        end
        for _, meta in ipairs(sorted) do if ensure(meta._folder) then success = success + 1 end end
        self.order = order -- actual successful topological order
    end)
    self._loading = false
    if not ok then self.errors._loader = tostring(err); error(err, 0) end
    return success
end
function Modules:ReloadModule(name)
    self.loaded[name], self.list[name] = nil, nil
    self:LoadAll() -- dependency resolution is mandatory even on reload
    return self.list[name]
end
function Modules:Get(name) return self.list[name] end
function Modules:IsLoaded(name) return self.loaded[name] == true end
function Modules:GetAll() return self.list end
function Modules:GetOrdered() return self.order end
Modules.Loaded = true
setmetatable(Modules, { __call = function(self, ...) return self:LoadAll(...) end })