MsgC(Color(82, 255, 189), '[PSALM | BOOT]', Color(184, 184, 184), ' Loading the boot system\n')

Psalm = Psalm or {}

---@class Psalm.ui
--- UI namespace holding references to active panels (main menu, scoreboard, tab, etc.).
Psalm.ui = Psalm.ui or {}


if SERVER then
    AddCSLuaFile('sh_loader.lua')
    include('sh_loader.lua')
else
    include('sh_loader.lua')
end