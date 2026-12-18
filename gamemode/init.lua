DeriveGamemode('sandbox')

AddCSLuaFile('cl_init.lua')
AddCSLuaFile('shared.lua')
include('shared.lua')

concommand.Remove("gm_snap")

hook.Add("PlayerNoClip", "DisableNoclip", function(ply, state)
    if ply:IsAdmin() then
        return true 
    else
        return false
    end
end)