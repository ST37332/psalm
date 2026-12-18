Psalm = Psalm or {}
Psalm.Booted = false
Psalm.ui = Psalm.ui or {}
Psalm.Meta = Psalm.Meta or {}
Psalm.Gui = Psalm.Gui or {}
Psalm.Type = Psalm.Type or {
    [2] = 'string', [4] = 'text', [8] = 'number', [16] = 'player',
    [32] = 'steamid', [64] = 'character', [128] = 'bool', [1024] = 'color', [2048] = 'vector',
    string = 2, text = 4, number = 8, player = 16, steamid = 32, character = 64,
    bool = 128, optional = 256, array = 512, color = 1024, vector = 2048
}
if SERVER then
    local gm = GM or GAMEMODE
    local root = gm and gm.FolderName and gm.FolderName ~= '' and (gm.FolderName .. '/gamemode/') or ''
    AddCSLuaFile(root .. 'framework/bootstrap/sh_loader.lua')
    AddCSLuaFile(root .. 'framework/bootstrap/sh_manifest.lua')
end
local gm = GM or GAMEMODE
local root = gm and gm.FolderName and gm.FolderName ~= '' and (gm.FolderName .. '/gamemode/') or ''
include(root .. 'framework/bootstrap/sh_loader.lua')
local manifest = Psalm.Loader:Include(root .. 'framework/bootstrap/sh_manifest.lua')
for _, stage in ipairs(manifest) do
    for _, path in ipairs(stage.files or {}) do Psalm.Loader:Include(path) end
    if stage.run then stage.run() end
end
Psalm.Booted = true