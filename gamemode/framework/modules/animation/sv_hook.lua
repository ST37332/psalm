--- Server-side animation lifecycle. Refreshes the per-player active activity table whenever the model or hold type changes, resets the weapon-raised flag on respawn, and clears any active forced sequence on death/disconnect.

local function refresh(client)
    if ( !Psalm.Util:IsValidPlayer(client) ) then return end

    Psalm.animation:RefreshActiveTable(client)
end

local function clearForcedSequence(client)
    if ( !Psalm.Util:IsValidPlayer(client) ) then return end

    local clientTable = client:GetTable()
    if ( clientTable.Psalm and clientTable.Psalm.forcedSequence ) then
        client:LeaveSequence()
    end
end

local function detectHoldTypeChange(client)
    if ( !Psalm.Util:IsValidPlayer(client) ) then return end

    local clientTable = client:GetTable()
    local previous = clientTable.Psalm and clientTable.Psalm.holdType
    local current = Psalm.animation:GetHoldType(client)
    if ( previous == current ) then return end

    Psalm.animation:RefreshActiveTable(client)
end

local HANDS_WEAPON = "weapon_psalm_hands"
local HANDS_MODEL = "models/weapons/c_arms_citizen.mdl"

local function giveCharacterLoadout(client)
    if ( !Psalm.Util:IsValidPlayer(client) or !client:GetCharacter() ) then return end

    if ( !client:HasWeapon(HANDS_WEAPON) ) then
        client:Give(HANDS_WEAPON)
    end

    if ( client:IsAdmin() ) then
        if ( !client:HasWeapon("weapon_physgun") ) then
            client:Give("weapon_physgun")
        end

        if ( !client:HasWeapon("gmod_tool") ) then
            client:Give("gmod_tool")
        end
    end

    client:SetHandsModel(HANDS_MODEL)
    client:SelectWeapon(HANDS_WEAPON)
    client:SetWeaponRaised(true)
end

hook.Add("PlayerSetHandsModel", "psalm.animation.PlayerSetHandsModel", function(client, hands)
    if ( IsValid(hands) ) then
        hands:SetModel(HANDS_MODEL)
    end
end)

hook.Add("PlayerLoadout", "psalm.animation.CharacterLoadout", function(client)
    timer.Simple(0, function()
        if ( IsValid(client) ) then
            giveCharacterLoadout(client)
        end
    end)
end)

hook.Add("PlayerSpawn", "psalm.animation.PlayerSpawn", function(client)
    timer.Simple(0, function()
        if ( !IsValid(client) ) then return end
        giveCharacterLoadout(client)
        refresh(client)
    end)
end)

hook.Add("OnCharacterLoadout", "psalm.animation.OnCharacterLoadout", function(client)
    if ( !Psalm.Util:IsValidPlayer(client) ) then return end

    client:SetWeaponRaised(false)
    clearForcedSequence(client)
    Psalm.animation:RefreshActiveTable(client)
end)

hook.Add("OnCharacterSet", "psalm.animation.OnCharacterSet", function(client)
    refresh(client)
end)

local function refreshFromCharacter(character)
    if ( !character ) then return end

    refresh(character:GetPlayer())
end

hook.Add("OnCharacterFactionChanged", "psalm.animation.OnCharacterFactionChanged", refreshFromCharacter)
hook.Add("OnCharacterClassChanged", "psalm.animation.OnCharacterClassChanged", refreshFromCharacter)

hook.Add("PlayerSwitchWeapon", "psalm.animation.PlayerSwitchWeapon", function(client, _, newWeapon)
    if ( !IsValid(newWeapon) ) then return end

    if ( Psalm.Util:IsValidPlayer(client) ) then
        client:SetWeaponRaised(client:IsWeaponRaiseForced(newWeapon))
    end

    timer.Simple(0, function()
        refresh(client)
    end)
end)

hook.Add("PlayerNoClip", "psalm.animation.PlayerNoClip", function(client)
    timer.Simple(0, function()
        refresh(client)
    end)
end)

-- Commands between looks at each player's hold type. A weapon switch refreshes straight away through `PlayerSwitchWeapon`; this only catches a weapon that changes its own hold type, and a few commands of lag there cannot be seen.
local HOLD_TYPE_POLL_COMMANDS = 4

-- How many commands each player has run since their hold type was last looked at. Counted per player instead of read off the server tick, because this hook runs once per command and a player's commands do not land on every tick: a rule tied to the tick number could keep skipping one player for as long as their commands arrived on the wrong ticks.
local holdTypePolls = setmetatable({}, { __mode = "k" })

hook.Add("PlayerPostThink", "psalm.animation.PlayerPostThink", function(client)
    local count = ( holdTypePolls[client] or 0 ) + 1

    if ( count < HOLD_TYPE_POLL_COMMANDS ) then
        holdTypePolls[client] = count
        return
    end

    holdTypePolls[client] = 0

    detectHoldTypeChange(client)
end)

hook.Add("PlayerDeath", "psalm.animation.PlayerDeath", function(client)
    clearForcedSequence(client)
end)

hook.Add("PlayerDisconnected", "psalm.animation.PlayerDisconnected", function(client)
    clearForcedSequence(client)
end)
