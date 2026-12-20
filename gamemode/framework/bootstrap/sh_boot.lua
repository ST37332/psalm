-- Psalm framework bootstrap
--
-- Boot has three jobs only:
--   1. create the globals used by the framework;
--   2. make the loader available on both realms;
--   3. execute the ordered manifest.

Psalm = Psalm or {}
Psalm.Booted = false
Psalm.ui = Psalm.ui or {}

Psalm.Stage = Psalm.Stage or {}
Psalm.Stage.current = nil
Psalm.Stage.order = Psalm.Stage.order or {}

function Psalm.Stage:Add(name)
    name = tostring(name or 'unnamed stage')
    self.current = name
    self.order[#self.order + 1] = name

    local message = '[Psalm] Starting ' .. name .. '...'
    if Psalm.Print and Psalm.Print.Info then
        Psalm.Print:Info(message)
    elseif MsgC then
        MsgC(Color(150, 200, 255), message .. '\n')
    else
        print(message)
    end

    return name
end

local function markStage(stage)
    return Psalm.Stage:Add(stage.name or 'unnamed stage')
end
Psalm.Meta = Psalm.Meta or {}
Psalm.Gui = Psalm.Gui or {}
Psalm.Type = Psalm.Type or {
    [2] = 'string', [4] = 'text', [8] = 'number', [16] = 'player',
    [32] = 'steamid', [64] = 'character', [128] = 'bool',
    [1024] = 'color', [2048] = 'vector',
    string = 2, text = 4, number = 8, player = 16, steamid = 32,
    character = 64, bool = 128, optional = 256, array = 512,
    color = 1024, vector = 2048
}

local function frameworkPath(path)
    local gamemode = GM or GAMEMODE
    local folder = gamemode and gamemode.FolderName

    if type(folder) ~= 'string' or folder == '' then
        return 'framework/bootstrap/' .. path
    end

    return folder .. '/gamemode/framework/bootstrap/' .. path
end

local function distributeBootstrap()
    if not SERVER then return end

    AddCSLuaFile(frameworkPath('sh_loader.lua'))
    AddCSLuaFile(frameworkPath('sh_manifest.lua'))
end

local function loadBootstrapFiles()
    include(frameworkPath('sh_loader.lua'))

    return Psalm.Loader:Include(frameworkPath('sh_manifest.lua'), 'shared', true)
end

local function hasSchema()
    if CLIENT then
        return Psalm.Loader:Exists('schema/sh_schema.lua')
    end

    return Psalm.Loader:Exists('schema/config') and Psalm.Loader:Exists('schema/sh_schema.lua')
end

local function runManifest(manifest)
    assert(type(manifest) == 'table', 'Psalm bootstrap manifest must return a table')

    local schemaAvailable = hasSchema()
    Psalm.Schema = Psalm.Schema or {}
    Psalm.Schema.Available = schemaAvailable
    Psalm.Schema.TestMode = not schemaAvailable

    for _, stage in ipairs(manifest) do
        assert(type(stage) == 'table', 'Psalm bootstrap stage must be a table')

        if not stage.schema or schemaAvailable then
            markStage(stage)

            for _, directory in ipairs(stage.directories or {}) do
                if stage.recursive == false then
                    Psalm.Loader:Directory(directory, false, stage.exclude, stage.realm)
                else
                    Psalm.Loader:Tree(directory, stage.exclude, stage.realm)
                end
            end

            for _, entry in ipairs(stage.files or {}) do
                local path = type(entry) == 'table' and (entry.path or entry[1]) or entry
                local realm = (type(entry) == 'table' and entry.realm) or stage.realm
                Psalm.Loader:Include(path, realm)
            end

            if stage.run then
                stage.run()
            end
        end
    end
end

distributeBootstrap()
runManifest(loadBootstrapFiles())

Psalm.Booted = true
