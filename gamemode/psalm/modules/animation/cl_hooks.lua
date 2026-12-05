local REFRESH_DELAY = 1.1

--- Asks the server to resend everyone's animation state, folding every request made within the delay into one. Joining a busy server creates every player entity within a few frames, and one request per entity only tripped the server's per-message cooldown and filled its log.
local function RequestRefresh()
    if ( timer.Exists("psalm.animation.RequestRefresh") ) then
        return
    end

    timer.Create("psalm.animation.RequestRefresh", REFRESH_DELAY, 1, function()
        Psalm.Net:Start("animation.refreshAll")
    end)
end

hook.Add("NetworkEntityCreated", "psalm.animation.NetworkEntityCreated", function(entity)
    if ( entity:IsPlayer() ) then
        entity:SetIK(false)

        if ( entity != Psalm._P ) then
            RequestRefresh()
        end
    end
end)

--- Late-join catch-up: ask the server to resend everyone's state once we're fully spawned in. Without this, we'd have no animation data for players who connected before us until they next switch weapons.
hook.Add("InitPostEntity", "psalm.animation.RequestRefresh", function()
    RequestRefresh()
end)
