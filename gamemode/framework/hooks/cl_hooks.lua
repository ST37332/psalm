-- Disables the stock pickup history; the engine only skips it when the field is a function.
GM.HUDDrawPickupHistory = function() end

--- Caches the local player on first creation and fires the PlayerReady hook.
---@realm client
---@param entity Entity The newly created entity.
function GM:OnEntityCreated(entity)
    if ( entity == LocalPlayer() and !IsValid(Psalm._P) ) then
        Psalm._P = LocalPlayer()
        LocalPlayer = function()
            if ( !Psalm._P ) then Psalm._P = LocalPlayer() end
            return Psalm._P
        end

        hook.Run("PlayerReady")
    end
end