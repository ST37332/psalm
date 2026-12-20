DeriveGamemode('sandbox')

AddCSLuaFile('cl_init.lua')
AddCSLuaFile('shared.lua')
include('shared.lua')

concommand.Remove("gm_snap")

hook.Add("PlayerNoClip", "DisableNoclip", function(ply, state)
    if ( IsValid(ply) and isfunction(ply.HasPrivilege) and ply:HasPrivilege(PSALM_PRIV_NOCLIP) ) then
        return true
    end

    return false
end)