DeriveGamemode('sandbox')

AddCSLuaFile('cl_init.lua')
AddCSLuaFile('shared.lua')
include('shared.lua')

hook.Add("PlayerNoClip", "DisableNoclip", function(ply, state)
    if ( IsValid(ply) and ply:IsAdmin()) then
        return true
    end

    return false
end)