GM.Name = 'Psalm Framework'
GM.ThemeColor = Color( 50, 241, 255)

function GM:PlayerSpawn(ply) end

function GM:PlayerLoadout(ply) end

/*
function GM:GetFallDamage(ply, speed) 
	if ply:IsObserver() then
		return 0
	end
end
*/

function GM:Initialize()
	MsgC(Color(0, 195, 255), 'The framework has been successfully initialized!')
end


function GM:OnReloaded()
	ErrorNoHaltWithStack('The framework has been reloaded! Please enable -disableluarefresh or use "lua_refresh_file <path>". Use Lua Refresh at your own risk.')
end