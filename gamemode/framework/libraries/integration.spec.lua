-- Library regressions; Lua 5.1, first argument is absolute checkout path.
local root = assert(arg[1], 'expected absolute repository path'):gsub('\\', '/')
local function read(relative)
    local file = assert(io.open(root .. '/' .. relative, 'rb'))
    local text = file:read('*a'); file:close(); return text
end
local function noop() end

-- Execute the actual connection method, not a second implementation of it.
local database = read('gamemode/framework/libraries/sv_database.lua')
local method = assert(database:match('(function DB%.Connect%(%).-)%s*function DB%.LoadTables'))
local selected, connected
local db = {config = {adapter = 'sqlite'}}
local env = {DB = db, mysql = {
    SetModule = function(_, adapter) selected = adapter end,
    Connect = function(_, ...) connected = {...} end
}}
local chunk = assert(loadstring(method)); setfenv(chunk, env); chunk()
db.Database = {adapter = 'mysqloo', hostname = 'configured-host', username = 'account', password = 'secret', database = 'configured-db', port = 3307}
db.Connect()
assert(db.config == db.Database and selected == 'mysqloo')
assert(connected[1] == 'configured-host' and connected[2] == 'account' and connected[5] == 3307)
db.Database = {adapter = 'tmysql4', hostname = 'second-host'}
db.Connect()
assert(selected == 'tmysql4' and connected[1] == 'second-host', 'configuration replacement was ignored')
db.Database = nil; db.config = {}; db.Connect()
assert(selected == 'sqlite', 'SQLite fallback changed')
print('PASS DB connection resolves current schema configuration and SQLite fallback')

-- The real logger exposes Ok, not OK; a strict loader must execute locale.
local logs, now = 0, 0
local locale = setmetatable({
    Psalm = {Print = {Ok = function() logs = logs + 1 end, Success = noop}},
    SysTime = function() now = now + 1; return now end,
    hook = {Add = noop, Run = noop},
}, {__index = _G})
local library = assert(loadstring(read('gamemode/framework/libraries/sh_locale.lua')))
setfenv(library, locale); library()
assert(logs == 1 and type(locale.Psalm.RegisterLang) == 'function')
locale.Psalm.RegisterLang('en', 'test.hello', 'Hello, %s')
assert(locale.Psalm.GetLang('test.hello', 'Psalm') == 'Hello, Psalm')
assert(locale.Psalm.GetLang('missing') == 'missing')
print('PASS locale executes with the real logger method name and formats registered phrases')