--- Net handlers for `Psalm.animation`. Server-side `RefreshActiveTable` broadcasts `(client, class, holdType)` after every loadout / weapon-switch / model change so every client mirrors the cached activity table. Without this, `TranslateActivity` and `DoAnimationEvent` (which run on both realms) would have no `animations` table to read on the client.

if ( CLIENT ) then
    --- Inbound: server is telling us a player's class+holdType changed. The optional `override` subtable is resolved server-side from the player's `CLASS.animations` / `FACTION.animations`; the client cannot re-resolve it reliably because the character's faction/class may not have synced yet when this packet arrives.
    Psalm.Net:Hook("animation.refresh", function(client, class, holdType, override)
        if ( !IsValid(client) ) then return end

        Psalm.animation:ApplyActiveTable(client, class, holdType, override)
    end)

    return
end

--- Inbound (server): a client is asking for the full snapshot.
Psalm.Net:Hook("animation.refreshAll", function(requester)
    if ( !IsValid(requester) ) then return end

    for _, client in player.Iterator() do
        if ( !Psalm.Util:IsValidPlayer(client) ) then continue end

        local clientTable = client:GetTable()
        local bucket = clientTable.Psalm
        if ( !bucket or !bucket.animClass ) then continue end

        Psalm.Net:Start(requester, "animation.refresh", client, bucket.animClass, bucket.holdType or "normal", bucket.animOverride)
    end
end)

--- Inbound (server): the sender pressed primary fire on a lowered weapon. The press has to be reported rather than read off the command, because the shared fire block strips IN_ATTACK out of it before it is ever sent (see `src/services/animation/sh_keybind.lua`). There is no payload to trust here: the message is a bare press notice, gated server-side by `HandleRaiseTapRequest` (liveness, character, already-raised, its own tap cooldown) and by `PLAYER:RequestRaiseToggle` for the raise itself. Registered with `bNoDelay` because a genuine double-tap can land well inside the net layer's 0.1s per-message cooldown, which would swallow the second press; `MARAUTH_CONFIG_RAISE_TAP_COOLDOWN` is the rate limit that replaces it.
Psalm.Net:Hook("animation.raiseTap", function(client, bPair)
    Psalm.animation:HandleRaiseTapRequest(client, bPair == true)
end, true)
