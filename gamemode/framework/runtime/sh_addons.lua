-- Schema addon entrypoints run with a scoped ADDON global. Never commit a
-- registry entry until its files and completion hook have all succeeded.
Psalm.Addons = Psalm.Addons or {}
local addon, Loader = Psalm.Addons, Psalm.Loader
addon.root = addon.root or 'schema/addons/'
addon.subfolders = addon.subfolders or { 'libraries', 'gui', 'config' }
addon.registry, addon.order, addon.errors = addon.registry or {}, addon.order or {}, {}
addon.loading, addon.loaded = false, false
addon._loadingFolders = {}
local AddonMeta = {}
AddonMeta.__index = AddonMeta
function AddonMeta:GetPath(sub)
    local base = self.path or (addon.root:gsub('/+$', '') .. '/' .. self.folder)
    return sub and (base .. '/' .. sub) or base
end
function AddonMeta:Include(path, realm) return Loader:Include(self:GetPath(path), realm) end
function AddonMeta:Directory(path, realm) return Loader:Directory(self:GetPath(path), false, nil, realm) end
AddonMeta.__tostring = function(self) return 'Addon[' .. tostring(self.id) .. ']' end
function addon:Scan() return Loader:ListSubdirs(self.root) end
function addon:NewMeta(folder)
    return setmetatable({ id = folder, folder = folder, name = folder, author = 'Unknown',
        description = '', filesLoaded = {}, path = self.root:gsub('/+$', '') .. '/' .. folder }, AddonMeta)
end
function addon:Load(folder)
    if type(folder) ~= 'string' or not folder:match('^[%w_%-]+$') or Loader:IsExcluded(folder) then return nil, 'Invalid addon name' end
    if self.registry[folder] then return self.registry[folder] end
    if self._loadingFolders[folder] then return nil, 'Recursive addon load: ' .. folder end
    if not Loader:Exists(self.root:gsub('/+$', '') .. '/' .. folder) then return nil, 'Addon folder not found: ' .. folder end
    self._loadingFolders[folder] = true
    local meta, previous = self:NewMeta(folder), _G.ADDON
    meta.startedAt = SysTime()
    _G.ADDON = meta
    local ok, err = pcall(function()
        local core = meta:GetPath('sh_core.lua')
        if Loader:Exists(core) then Loader:Include(core, 'shared') end
        if _G.ADDON ~= meta then
            if type(_G.ADDON) ~= 'table' then error('ADDON replacement must be a table', 0) end
            local replacement = _G.ADDON
            replacement.id, replacement.folder, replacement.path = folder, folder, meta.path
            replacement.startedAt, replacement.filesLoaded = meta.startedAt, meta.filesLoaded
            meta = setmetatable(replacement, AddonMeta)
        end
        -- Older schema addons use capitalized metadata keys.
        meta.name, meta.author = meta.Name or meta.name, meta.Author or meta.author
        meta.description, meta.version = meta.Description or meta.description, meta.Version or meta.version
        for _, sub in ipairs(meta.LoadOrder or self.subfolders) do
            meta.filesLoaded[sub] = Loader:Tree(meta:GetPath(sub))
        end
        meta.elapsedMs = (SysTime() - meta.startedAt) * 1000
        hook.Run('Psalm.Addons.Loaded', meta)
    end)
    _G.ADDON = previous -- restore even after nested loads, replacement or error
    self._loadingFolders[folder] = nil
    if not ok then self.errors[folder] = tostring(err); return nil, err end
    self.registry[folder] = meta
    self.order[#self.order + 1] = folder
    self.errors[folder] = nil
    return meta
end
function addon:LoadAll(force)
    if self.loading or (self.loaded and not force) then return self.registry end
    self.loading, self.loaded = true, false
    self.registry, self.order, self.errors = {}, {}, {}
    local ok, err = pcall(function()
        for _, folder in ipairs(self:Scan()) do self:Load(folder) end
        hook.Run('Psalm.Addons.AllLoaded', self.registry, self.order)
    end)
    self.loading = false
    if not ok then self.errors._loader = tostring(err); return self.registry, err end
    self.loaded = next(self.errors) == nil
    return self.registry
end
function addon:Get(id) return self.registry[id] end
function addon:GetAll()
    local out = {}
    for _, id in ipairs(self.order) do out[#out + 1] = self.registry[id] end
    return out
end
function addon:IsLoaded(id) return self.registry[id] ~= nil end
function addon:Count() return #self.order end
if CLIENT then hook.Add('HUDPaint', 'Addons.HUD', function() hook.Run('HUD') end) end