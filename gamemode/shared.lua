GM.Name = 'Psalm'
GM.ThemeColor = Color( 225, 225, 225 )

if SERVER then AddCSLuaFile('framework/bootstrap/sh_boot.lua') end
include('framework/bootstrap/sh_boot.lua')

function GM:PlayerSpawn(ply) end

function GM:PlayerLoadout(ply) end

function GM:GetFallDamage(ply, speed) 
	if ply:IsSuperAdmin() then
		return 0
	end
end

function GM:Initialize()
	Psalm.Print:Banner('             Welcome!             ', Color(80, 255 , 80))
end


function GM:OnReloaded()
	Psalm.Print:Banner('             Warning!             ', Color(255, 80 , 80))
	Psalm.Print:Banner('    Psalm has been reloaded!      ', Color(255, 80 , 80))
end