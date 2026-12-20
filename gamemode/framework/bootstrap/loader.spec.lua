-- Standalone Lua 5.1: lua <absolute path>/loader.spec.lua [absolute repo root]
-- Real loader/runtime/entrypoint code executes against an in-memory LUA mount.
-- GLua subsystem bodies are not emulated: the optional source audit checks their
-- existence, coverage and ordering contracts, not engine/rendering behavior.
local script = debug.getinfo(1, 'S').source:sub(2):gsub('\\', '/')
local root = (arg[1] or script:match('^(.*)/gamemode/framework/bootstrap/loader%.spec%.lua$') or '.') :gsub('\\', '/'):gsub('/$', '')
local function read(path)
    local f = assert(io.open(root .. '/' .. path, 'rb'), path)
    local text = f:read('*a'); f:close(); return text
end
local sources = {}
for _, path in ipairs({ 'framework/bootstrap/sh_loader.lua', 'framework/runtime/sh_modules.lua',
    'framework/runtime/sh_addons.lua', 'framework/bootstrap/sh_boot.lua', 'framework/bootstrap/sh_manifest.lua',
    'init.lua', 'cl_init.lua', 'shared.lua' }) do sources[path] = read('gamemode/' .. path) end
local function pack(...) return { n = select('#', ...), ... } end
local passed = 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if not ok then error('FAIL ' .. name .. ': ' .. tostring(err), 0) end
    passed = passed + 1; print('ok ' .. passed .. ' - ' .. name)
end
local prefix = 'psalm/gamemode/'
local function environment(server, fs)
    fs = fs or {}
    local env = setmetatable({ SERVER = server, CLIENT = not server, Psalm = {}, GM = { FolderName = 'psalm' },
        executed = {}, sent = {}, events = {}, fs = fs }, { __index = _G })
    env._G = env
    local function exists(path)
        if fs[path] ~= nil then return true end
        for key in pairs(fs) do if key:sub(1, #path + 1) == path .. '/' then return true end end
        return false
    end
    env.file = { Exists = function(path, mount) assert(mount == 'LUA'); return exists(path) end }
    env.file.Find = function(pattern, mount)
        assert(mount == 'LUA')
        local dir, glob = pattern:match('^(.-)/([^/]*)$')
        if not dir then dir, glob = '', pattern end
        local files, dirs, seen = {}, {}, {}
        local start = dir == '' and '' or dir .. '/'
        local matcher = '^' .. glob:gsub('%.', '%%.'):gsub('%*', '.*') .. '$'
        for path in pairs(fs) do
            if path:sub(1, #start) == start then
                local rest = path:sub(#start + 1)
                local sub = rest:match('^([^/]+)/')
                if sub then
                    if not seen[sub] and sub:match(matcher) then seen[sub] = true; dirs[#dirs + 1] = sub end
                elseif rest:match(matcher) then files[#files + 1] = rest end
            end
        end
        -- Deliberately reverse listing: production must sort, not trust file.Find.
        table.sort(files, function(a,b) return a > b end); table.sort(dirs, function(a,b) return a > b end)
        return files, dirs
    end
    env.include = function(path)
        if not fs[path] and path:sub(1, #prefix) ~= prefix then path = prefix .. path end
        local body = assert(fs[path], 'VFS missing include: ' .. path)
        env.executed[#env.executed + 1] = path
        if type(body) == 'function' then return body(env) end
        return setfenv(assert(loadstring(body, '@' .. path)), env)()
    end
    env.AddCSLuaFile = function(path)
        if not fs[path] and path:sub(1, #prefix) ~= prefix then path = prefix .. path end
        assert(fs[path], 'VFS missing AddCS: ' .. tostring(path))
        env.sent[path] = true
    end
    env.hook = { Add = function() end, Run = function(name, ...)
        env.events[#env.events + 1] = name
        if env.hookCallback then return env.hookCallback(name, ...) end
    end }
    env.SysTime = function() return 1 end
    env.Color = function(...) return {...} end
    env.DeriveGamemode = function(name) assert(name == 'sandbox') end
    env.concommand = { Remove = function() end }
    local function execute(path) return setfenv(assert(loadstring(sources[path], '@' .. path)), env)() end
    execute('framework/bootstrap/sh_loader.lua')
    return env, execute
end
local function put(fs, path, body) fs[prefix .. path] = body end
local function runtimes(env, exec) exec('framework/runtime/sh_modules.lua'); exec('framework/runtime/sh_addons.lua') end

test('realm routing, explicit roots and exact false/nil/multiple returns', function()
    local fs = {}
    put(fs, 'framework/sh_values.lua', 'return false, nil, "tail", nil')
    put(fs, 'framework/cl_only.lua', 'error("server executed client code")')
    put(fs, 'framework/sv_only.lua', 'return 17')
    put(fs, 'surprise/sh_hidden.lua', 'return 99')
    local e = environment(true, fs)
    local values = pack(e.Psalm.Loader:Include('sh_values.lua'))
    assert(values.n == 4 and values[1] == false and values[2] == nil and values[3] == 'tail')
    e.Psalm.Loader:Include('framework/cl_only.lua')
    assert(e.sent[prefix .. 'framework/cl_only.lua'])
    assert(e.Psalm.Loader:Include('framework/sv_only.lua') == 17)
    assert(not e.sent[prefix .. 'framework/sv_only.lua'])
    assert(not e.Psalm.Loader:Exists('sh_hidden.lua'))
    e.Psalm.Loader:AddBase('surprise')
    assert(e.Psalm.Loader:Include('sh_hidden.lua') == 99)
    e.Psalm.Loader:ClearExtraBases()
    assert(not e.Psalm.Loader:Exists('sh_hidden.lua'))
    local c = environment(false, {})
    assert(c.Psalm.Loader:Include('framework/sv_absent.lua') == nil)
end)

test('test exclusion on Include, AddCS, explicit realms and recursive directories', function()
    local fs = {}
    for _, path in ipairs({ 'framework/sh_ok.lua', 'framework/loader.spec.lua', 'framework/sh_bad_test.lua',
        'framework/tests/sh_bad.lua', 'framework/deep/tests/cl_bad.lua', 'framework/deep/cl_ok.lua' }) do
        put(fs, path, 'return true')
    end
    local e = environment(true, fs)
    local l = e.Psalm.Loader
    for path in pairs(fs) do
        if l:IsExcluded(path) then l:Include(path, 'shared'); assert(l:AddCS(path) == false) end
    end
    assert(l:Tree('framework') == 2)
    for path in pairs(e.sent) do assert(not l:IsExcluded(path)) end
    assert(#e.executed == 1) -- cl_ok distributed but not executed
    assert(not l:Exists('../framework/sh_ok.lua'))
end)

test('nested synchronous returns, deterministic order and cleanup after errors', function()
    local fs = {}
    put(fs, 'framework/nested/sh_a.lua', 'assert(Psalm.Loader:IsDirectoryActive()); Psalm.Loader:Directory("framework/inner"); return Psalm.Loader:Include("framework/sh_value.lua")')
    put(fs, 'framework/nested/sh_z.lua', 'return true')
    put(fs, 'framework/inner/sh_one.lua', 'return true')
    put(fs, 'framework/sh_value.lua', 'return false, 7')
    put(fs, 'framework/broken/sh_error.lua', 'Psalm.Loader:Include("framework/missing.lua")')
    local e = environment(true, fs)
    assert(e.Psalm.Loader:Directory('framework/nested') == 2)
    assert(e.executed[1]:match('sh_a.lua$') and e.executed[2]:match('sh_one.lua$') and e.executed[4]:match('sh_z.lua$'))
    assert(not pcall(e.Psalm.Loader.Directory, e.Psalm.Loader, 'framework/broken'))
    assert(not e.Psalm.Loader:IsIncludeActive() and not e.Psalm.Loader:IsDirectoryActive())
    assert(e.Psalm.Loader._includeDepth == 0 and e.Psalm.Loader._dirDepth == 0)
    assert(e.Psalm.Loader:TryInclude('framework/sh_value.lua') == true)
    assert(e.Psalm.Loader:Include('framework/sh_value.lua') == false)
    -- Directory(luaRoot=true) must not redirect to a colliding GM path.
    fs['mount/sh_x.lua'] = 'return 1'; put(fs, 'mount/sh_x.lua', 'error("wrong mount")')
    assert(e.Psalm.Loader:Directory('mount', true) == 1)
end)

test('module dependency sort, cycles, missing dependencies, file and hook failures', function()
    local fs = {}
    local function module(name, metadata, body)
        put(fs, 'framework/modules/' .. name .. '/module.lua', metadata)
        put(fs, 'framework/modules/' .. name .. '/sh_body.lua', body or 'return false')
    end
    module('zbase', 'return { files={"sh_body.lua"} }')
    module('adep', 'return { priority=90, deps={"zbase"}, files={"sh_body.lua"} }', 'assert(Psalm.Modules:IsLoaded("zbase"))')
    module('bad', 'return { files={"sh_body.lua"} }', 'error("file broke")')
    module('blocked', 'return { deps={"bad"}, files={"sh_body.lua"} }', 'error("should not execute")')
    module('initfail', 'return { OnInit=function() error("init broke") end }')
    module('loadedfail', 'return { OnLoaded=function() error("loaded broke") end }')
    module('missing', 'return { deps={"nonexistent"} }')
    module('cyclea', 'return { deps={"cycleb"} }'); module('cycleb', 'return { deps={"cyclea"} }')
    local e, exec = environment(true, fs); runtimes(e, exec)
    assert(e.Psalm.Modules:LoadAll() == 2)
    local m = e.Psalm.Modules
    assert(m.order[1]._folder == 'zbase' and m.order[2]._folder == 'adep')
    for _, name in ipairs({ 'bad', 'blocked', 'initfail', 'loadedfail', 'missing', 'cyclea', 'cycleb' }) do
        assert(not m:IsLoaded(name) and m:Get(name) == nil and m.errors[name], name)
    end
    assert(not m._loading and not e.Psalm.Loader:IsIncludeActive())
    -- Broken metadata on a subsequent load must not leave a stale success flag
    -- or allow a previously successful dependent to survive that failure.
    put(fs, 'framework/modules/zbase/module.lua', 'error("bad metadata refresh")')
    assert(m:LoadAll() == 0)
    assert(not m:IsLoaded('zbase') and not m:IsLoaded('adep'))
end)

test('client-only module distribution and legacy recursive exclusions', function()
    local fs = {}
    put(fs, 'framework/modules/client/module.lua', 'return {realm="client"}')
    put(fs, 'framework/modules/client/ui.lua', 'error("must not execute on server")')
    put(fs, 'framework/modules/client/deep/custom.lua', 'return true')
    put(fs, 'framework/modules/client/deep/tests/ui.lua', 'error("test")')
    put(fs, 'framework/modules/client/deep/ui_test.lua', 'error("test")')
    local e, exec = environment(true, fs); runtimes(e, exec)
    assert(e.Psalm.Modules:LoadAll() == 1)
    assert(e.sent[prefix .. 'framework/modules/client/ui.lua'])
    assert(e.sent[prefix .. 'framework/modules/client/deep/custom.lua'])
    assert(not e.sent[prefix .. 'framework/modules/client/deep/ui_test.lua'])
    -- The same unprefixed files execute as client files on the receiving realm.
    put(fs, 'framework/modules/client/ui.lua', 'clientBody=true')
    local c, cexec = environment(false, fs); runtimes(c, cexec)
    assert(c.Psalm.Modules:LoadAll() == 1 and c.clientBody)
end)

test('addon roots, nested/error ADDON scope and failure never registers success', function()
    local fs = {}
    put(fs, 'schema/addons/outer/sh_core.lua', [[
        local current=ADDON
        assert(ADDON:GetPath('extra/sh_ok.lua') == 'schema/addons/outer/extra/sh_ok.lua')
        ADDON:Include('extra/sh_ok.lua')
        assert(Psalm.Addons:Load('inner'))
        assert(ADDON == current)
        local bad=Psalm.Addons:Load('broken')
        assert(not bad and ADDON == current)
    ]])
    put(fs, 'schema/addons/outer/extra/sh_ok.lua', 'assert(ADDON.folder == "outer")')
    put(fs, 'schema/addons/inner/sh_core.lua', 'assert(ADDON.folder == "inner")')
    put(fs, 'schema/addons/broken/sh_core.lua', 'ADDON = {}; error("bad core")')
    put(fs, 'schema/addons/badlib/sh_core.lua', 'return true')
    put(fs, 'schema/addons/badlib/libraries/deep/sh_fail.lua', 'assert(ADDON.folder=="badlib"); error("bad lib")')
    put(fs, 'schema/addons/replace/sh_core.lua', 'ADDON = { Name="Replacement" }')
    local e, exec = environment(true, fs); runtimes(e, exec)
    local previous = {}; e.ADDON = previous
    assert(e.Psalm.Addons:Load('outer') and e.ADDON == previous)
    assert(not e.Psalm.Addons:IsLoaded('broken'))
    assert(not e.Psalm.Addons:Load('badlib') and e.ADDON == previous)
    assert(e.Psalm.Addons:Load('replace').name == 'Replacement')
    e.hookCallback = function(name, meta) if name == 'Psalm.Addons.Loaded' and meta.folder == 'hookfail' then error('hook broke') end end
    put(fs, 'schema/addons/hookfail/sh_core.lua', 'return true')
    assert(not e.Psalm.Addons:Load('hookfail') and not e.Psalm.Addons:IsLoaded('hookfail'))
    assert(e.ADDON == previous)
    e.Psalm.Addons:LoadAll(true)
    assert(not e.Psalm.Addons.loading and not e.Psalm.Addons.loaded)
end)

-- Full real entrypoint/metadata audit. Only subsystem bodies use explicit
-- dependency contracts; all loader decisions and paths execute real source.
test('real entrypoints + source manifest audit on SERVER and distributed CLIENT', function()
    local fs, covered = {}, {}
    local function real(path) put(fs, path, sources[path] or read('gamemode/' .. path)); covered[path] = true end
    for path in pairs(sources) do real(path) end
    local e = environment(true, fs)
    local manifest = setfenv(assert(loadstring(sources['framework/bootstrap/sh_manifest.lua'])), e)()
    local hasLfs, lfs = pcall(require, 'lfs')
    assert(hasLfs, 'loader audit requires LuaFileSystem')
    local function discover(directory, recursive)
        local absolute = root .. '/gamemode/' .. directory
        for name in lfs.dir(absolute) do
            if name ~= '.' and name ~= '..' then
                local path = directory .. '/' .. name
                local mode = lfs.attributes(root .. '/gamemode/' .. path, 'mode')
                if mode == 'directory' and recursive ~= false then
                    discover(path, true)
                elseif mode == 'file' and path:match('%.lua$') and not e.Psalm.Loader:IsExcluded(path) then
                    read('gamemode/' .. path)
                    covered[path] = true
                    if not sources[path] then put(fs, path, 'return true') end
                end
            end
        end
    end
    for _, stage in ipairs(manifest) do
        for _, directory in ipairs(stage.directories or {}) do
            discover(directory, stage.recursive)
        end
        for _, path in ipairs(stage.files or {}) do
            read('gamemode/' .. path); covered[path] = true
            if not sources[path] then put(fs, path, 'return true') end
        end
    end
    local names = { 'admin', 'animation', 'chat', 'option', 'player', 'sync', 'tree' }
    for _, name in ipairs(names) do
        local path = 'framework/modules/' .. name .. '/module.lua'
        real(path)
        local meta = assert(loadstring(read('gamemode/' .. path)))()
        for _, entry in ipairs(meta.files) do
            local file = 'framework/modules/' .. name .. '/' .. entry
            read('gamemode/' .. file); covered[file] = true; put(fs, file, 'return true')
        end
    end
    for _, path in ipairs({ 'schema/config/tree/sh_skills.lua', 'schema/addons/base/sh_core.lua',
        'schema/addons/base/extra/sv_custom.lua', 'schema/addons/base/gui/cl_hud.lua',
        'schema/addons/squad/sh_core.lua', 'schema/addons/squad/libraries/sh_squad.lua',
        'schema/addons/squad/libraries/sv_squad.lua', 'schema/addons/squad/libraries/cl_squad.lua',
        'schema/addons/squad/gui/cl_hud.lua' }) do
        read('gamemode/' .. path); covered[path] = true; put(fs, path, 'return true')
    end
    -- Exercise the actual custom relative include from the schema entrypoint.
    real('schema/addons/base/sh_core.lua')
    local function contract(path, body) put(fs, path, body) end
    contract('framework/libraries/sv_database.lua', 'assert(Psalm.Type.string == 2); Psalm.DB = {}')
    contract('framework/core/sh_print.lua', 'Psalm.Print={Banner=function() end}')
    contract('framework/libraries/sh_job.lua', 'Psalm.Jobs={RegisterFaction=function() return 1 end, RegisterCategory=function() return 1 end, Register=function() return 1 end}')
    contract('schema/config/sh_jobs.lua', 'assert(Psalm.Jobs); jobsReady=true')
    contract('schema/config/factions/sh_combine.lua', 'assert(Psalm.Jobs and jobsReady); factionReady=true')
    contract('schema/config/sh_config.lua', 'defaultsReady=true; jobsReady=true')
    contract('schema/config/sv_db.lua', 'assert(Psalm.DB)')
    contract('framework/vendor/render/cl_scrcache.lua', 'screenReady=true')
    contract('framework/ui/fonts/cl_fonts.lua', 'assert(screenReady); fontsReady=true')
    contract('framework/modules/sync/sh_sync.lua', 'syncReady=true')
    contract('framework/modules/player/sh_meta.lua', 'assert(syncReady); playerReady=true')
    contract('framework/modules/option/sh_option.lua', 'assert(defaultsReady); optionReady=true')
    contract('framework/modules/option/sh_net.lua', 'assert(optionReady)')
    contract('framework/modules/animation/sh_animation.lua', 'assert(playerReady and optionReady); animationReady=true')
    contract('framework/modules/chat/sh_chat.lua', 'assert(playerReady and optionReady); chatReady=true')
    contract('framework/modules/chat/sh_command.lua', 'assert(chatReady); commandReady=true')
    contract('framework/modules/chat/sh_classes.lua', 'assert(commandReady)')
    contract('framework/modules/chat/cl_ui_box.lua', 'assert(fontsReady); boxReady=true')
    contract('framework/modules/chat/cl_ui_command_preview.lua', 'assert(boxReady)')
    contract('framework/modules/chat/cl_ui_typing.lua', 'assert(boxReady)')
    contract('framework/modules/tree/sh_tree.lua', 'treeReady=true')
    contract('schema/config/tree/sh_skills.lua', 'assert(treeReady)')
    contract('schema/addons/squad/libraries/sh_squad.lua', 'assert(jobsReady)')
    -- Data include remains private to the UTF-8 library, but must distribute.
    local dataPath = 'framework/vendor/text/data/sh_utf8_casemap.lua'
    read('gamemode/' .. dataPath); covered[dataPath] = true; put(fs, dataPath, 'return {}')
    contract('framework/vendor/text/sh_utf8.lua', 'Psalm.Loader:Include("' .. dataPath .. '")')
    -- Test files placed next to production files must never be included/sent.
    put(fs, 'framework/modules/animation/animation-chat.spec.lua', 'error("test leaked")')
    put(fs, 'schema/addons/base/libraries/tests/sh_test.lua', 'error("test leaked")')
    e.include('init.lua')
    assert(e.Psalm.Booted and e.sent[prefix .. 'cl_init.lua'] and e.sent[prefix .. 'shared.lua'])
    assert(e.sent[prefix .. 'framework/bootstrap/sh_loader.lua'])
    assert(e.sent[prefix .. 'framework/bootstrap/sh_manifest.lua'])
    assert(e.executed[1] == prefix .. 'init.lua')
    assert(e.executed[2] == prefix .. 'shared.lua')
    assert(e.executed[3] == prefix .. 'framework/bootstrap/sh_boot.lua')
    assert(e.executed[4] == prefix .. 'framework/bootstrap/sh_loader.lua')
    assert(e.executed[5] == prefix .. 'framework/bootstrap/sh_manifest.lua')
    for path in pairs(e.sent) do assert(not e.Psalm.Loader:IsExcluded(path)) end
    assert(e.sent[prefix .. dataPath])
    local clientFS = {}
    for path in pairs(e.sent) do clientFS[path] = fs[path] end
    local c = environment(false, clientFS)
    c.include('cl_init.lua')
    assert(c.Psalm.Booted and c.boxReady and c.treeReady)
    assert(#c.Psalm.Modules:GetOrdered() == 7)
    -- Optional exhaustive real-file coverage, with no dependency required for
    -- the standalone VFS suite (LuaFileSystem merely enables inventory audit).
    local ok, lfs = pcall(require, 'lfs')
    if ok then
        local function audit(dir)
            for name in lfs.dir(root .. '/gamemode/' .. dir) do
                if name ~= '.' and name ~= '..' then
                    local path = dir == '' and name or dir .. '/' .. name
                    local mode = lfs.attributes(root .. '/gamemode/' .. path, 'mode')
                    if not e.Psalm.Loader:IsExcluded(path) then
                        if mode == 'directory' then audit(path)
                        elseif path:match('%.lua$') then assert(covered[path], 'Unmanifested source: ' .. path) end
                    end
                end
            end
        end
        audit('')
    end
    -- A boot failure must clear the prior success marker.
    put(fs, 'schema/config/sh_config.lua', 'error("bad defaults")')
    assert(not pcall(e.include, 'shared.lua') and not e.Psalm.Booted)
end)

print('loader regression: ' .. passed .. ' tests passed (Lua ' .. _VERSION .. ')')