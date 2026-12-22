local ADDON = ADDON

ADDON.Name = "City 17 Core"
ADDON.Author = "Psalm Team"
ADDON.Description = "Minimal HL2RP test gameplay definitions"
ADDON.Version = "0.2A"

ADDON:Include("extra/sv_custom.lua")
ADDON:Include("gui/cl_spawnmenu.lua", "client")
