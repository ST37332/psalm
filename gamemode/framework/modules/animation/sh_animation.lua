---@class Psalm.animation
--- Player animation registry, model-class resolver, and weapon raise/holdtype plumbing. Hook delegates live in `src/services/animation/sh_hook.lua`; the shipped activity tables live one-per-class under `src/services/animation/classes/`.
---@field stored table<string, table> Registered animation class tables keyed by lowercased class identifier.
---@field translations table<string, string> Lowercased model path -> animation class identifier bindings.
---@field holdTypeTranslator table<string, string> Maps raw weapon hold type strings to the canonical 8 buckets.
---@field holdTypes table<string, table> Hold types added through `RegisterHoldType`, keyed by lowercased name, each `{ fallback = string, activities = table<string, table> }`.
Psalm.animation = Psalm.animation or {}
Psalm.animation.stored = Psalm.animation.stored or {}
Psalm.animation.translations = Psalm.animation.translations or {}
Psalm.animation.holdTypes = Psalm.animation.holdTypes or {}

--- Maps raw weapon `:GetHoldType()` strings into the canonical 8 buckets the activity tables are keyed by. Mirrors Parallax's `HOLDTYPE_TRANSLATOR`. Addons can extend this table directly for custom hold types.
---@realm shared
Psalm.animation.holdTypeTranslator = Psalm.animation.holdTypeTranslator or {
    [""]         = "normal",
    ["physgun"]  = "smg",
    ["ar2"]      = "ar2",
    ["crossbow"] = "shotgun",
    ["rpg"]      = "rpg",
    ["slam"]     = "grenade",
    ["grenade"]  = "grenade",
    ["fist"]     = "melee",
    ["melee2"]   = "melee",
    ["passive"]  = "normal",
    ["knife"]    = "melee",
    ["duel"]     = "pistol",
    ["camera"]   = "smg",
    ["magic"]    = "normal",
    ["revolver"] = "pistol",
}

local DEFAULT_HOLDTYPE = "normal"
local DEFAULT_CLASS = "citizen_male"

--- Returns a registered hold type's activities for one class with every key it leaves out read from the class's fallback subtable. The result is cached per class and rebuilt only when the fallback subtable changes, so the active table keeps one identity between refreshes.
---@realm shared
---@param registered table Entry from `Psalm.animation.holdTypes`.
---@param class string Animation class identifier.
---@param fallbackTable? table The class's subtable for the fallback hold type.
---@return table activities Activity subtable for the class.
local function getMergedActivities(registered, class, fallbackTable)
    local own = registered.activities[class]
    if ( !istable(fallbackTable) ) then return own end

    registered.merged = registered.merged or {}

    local cached = registered.merged[class]
    if ( cached and cached.source == fallbackTable ) then
        return cached.value
    end

    local value = setmetatable(table.Copy(own), { __index = fallbackTable })
    registered.merged[class] = { source = fallbackTable, value = value }

    return value
end

--- Registers (or replaces) an animation class table. The table should map holdtype strings (`"normal"`, `"pistol"`, `"smg"`, etc.) to subtables of `[ACT_MP_*] = {loweredActivity, raisedActivity}` plus optional scalar keys (`shoot`, `reload`, `land`, `flinch`, `vehicle`).
---@realm shared
---@param class string Class identifier (e.g. `"metrocop"`).
---@param definition table Activity subtable.
---@return boolean bSuccess True when the class was registered.
function Psalm.animation:Register(class, definition)
    if ( !isstring(class) or class == "" ) then
        Psalm.Print:Error("animation:Register: class must be a non-empty string")
        return false
    end

    if ( !istable(definition) ) then
        Psalm.Print:Error("animation:Register: definition must be a table")
        return false
    end

    self.stored[string.lower(class)] = definition

    return true
end

--- Registers (or replaces) a hold type beyond the canonical 8. Weapons whose `:GetHoldType()` returns `holdType` keep it instead of being translated into a bucket. Each animation class plays its own `[holdType]` subtable when it has one, then the subtable given here in `activities`, then its `fallback` subtable, then `"normal"`. A subtable given in `activities` only needs the keys that differ: any activity or scalar key it leaves out (running, crouching, `land`, `shoot`) is read from the class's `fallback` subtable. Classes may be registered before or after this call.
---@realm shared
---@param holdType string Hold type name (e.g. `"flashlight"`).
---@param fallback? string Hold type played by classes with no activities for this one. Defaults to `"normal"`.
---@param activities? table<string, table> Animation class identifier -> activity subtable, laid out like the subtables passed to `Register`.
---@return boolean bSuccess True when the hold type was registered.
function Psalm.animation:RegisterHoldType(holdType, fallback, activities)
    if ( !isstring(holdType) or holdType == "" ) then
        Psalm.Print:Error("animation:RegisterHoldType: hold type must be a non-empty string")
        return false
    end

    if ( fallback != nil and ( !isstring(fallback) or fallback == "" ) ) then
        Psalm.Print:Error("animation:RegisterHoldType: fallback must be a non-empty string when given")
        return false
    end

    if ( activities != nil and !istable(activities) ) then
        Psalm.Print:Error("animation:RegisterHoldType: activities must be a table when given")
        return false
    end

    holdType = string.lower(holdType)
    fallback = string.lower(fallback or DEFAULT_HOLDTYPE)

    if ( fallback == holdType ) then
        fallback = DEFAULT_HOLDTYPE
    end

    local byClass = {}
    for class, definition in pairs(activities or {}) do
        if ( isstring(class) and istable(definition) ) then
            byClass[string.lower(class)] = definition
        end
    end

    self.holdTypes[holdType] = {
        fallback = fallback,
        activities = byClass
    }

    self.holdTypeTranslator[holdType] = holdType

    return true
end

--- Binds a model path to an animation class. Class must already be registered.
---@realm shared
---@param model string Model path.
---@param class string Registered animation class.
---@return boolean bSuccess True when the binding was applied.
function Psalm.animation:SetModelClass(model, class)
    if ( !isstring(model) or model == "" ) then return false end
    if ( !isstring(class) or class == "" ) then return false end

    class = string.lower(class)

    if ( !self.stored[class] ) then
        Psalm.Print:Error("animation:SetModelClass: class '" .. class .. "' is not registered")
        return false
    end

    self.translations[string.lower(model)] = class

    return true
end

--- Resolves a model path to an animation class via the three-tier lookup: 1. Explicit `translations[model]` binding. 2. Filename pattern (`female`/`alyx`/`mossman` -> citizen_female, `/player/`/`/pm/` -> player). 3. Fallback to `citizen_male`.
---@realm shared
---@param model string Model path.
---@return string class Animation class identifier.
function Psalm.animation:GetModelClass(model)
    if ( !isstring(model) or model == "" ) then return DEFAULT_CLASS end

    model = string.lower(model)

    local explicit = self.translations[model]
    if ( explicit ) then return explicit end

    if ( string.find(model, "/player/", 1, true) or string.find(model, "/pm_", 1, true) or string.find(model, "/pm/", 1, true) ) then
        return "player"
    end

    if ( string.find(model, "female", 1, true) or string.find(model, "alyx", 1, true) or string.find(model, "mossman", 1, true) ) then
        return "citizen_female"
    end

    return DEFAULT_CLASS
end

--- Resolves the canonical hold type for the player's active weapon. Reads `weapon:GetHoldType()`, runs it through `holdTypeTranslator`, and falls back to `"normal"` when no weapon is held.
---@realm shared
---@param client Player Player whose active weapon to inspect.
---@return string holdType Canonical hold type.
function Psalm.animation:GetHoldType(client)
    if ( !IsValid(client) ) then return DEFAULT_HOLDTYPE end

    local weapon = client:GetActiveWeapon()
    if ( !IsValid(weapon) ) then return DEFAULT_HOLDTYPE end

    local raw = isfunction(weapon.GetHoldType) and weapon:GetHoldType() or weapon.HoldType
    if ( !isstring(raw) ) then return DEFAULT_HOLDTYPE end

    raw = string.lower(raw)

    return self.holdTypeTranslator[raw] or raw
end

--- Picks the lowered or raised activity for the player based on raise state. Accepts a two-element array `{lowered, raised}`, a nested array `{{l1, l2}, raised}` (random pick within the lowered set), or a scalar. Lets weapons override via `SWEP:GetWeaponRaisedActivity` and broadcasts a `GetWeaponRaisedActivity` hook for global overrides.
---@realm shared
---@param client Player Player whose raise state to read.
---@param act number The original `ACT_MP_*` activity (used by overrides).
---@param activityData number|string|table Activity entry from the class table.
---@return number|string activity Resolved activity (engine `ACT_*` or sequence name).
function Psalm.animation:ResolveActivity(client, act, activityData)
    if ( !istable(activityData) ) then
        return activityData
    end

    local clientTable = client:GetTable()
    local bRaised = client:IsWeaponRaised()
    local holdType = self:GetHoldType(client)

    local cache = clientTable.Psalm.resolveCache
    if ( cache and cache.act == act and cache.bRaised == bRaised and cache.holdType == holdType and cache.data == activityData ) then
        return cache.value
    end

    local lowered = activityData[1]
    local raised = activityData[2] or lowered

    if ( istable(lowered) ) then
        lowered = lowered[math.random(#lowered)]
    end

    local resolved

    if ( !bRaised ) then
        resolved = lowered
    else
        local weapon = client:GetActiveWeapon()
        local holdType = self:GetHoldType(client)
        local override

        if ( IsValid(weapon) and isfunction(weapon.GetWeaponRaisedActivity) ) then
            override = weapon:GetWeaponRaisedActivity(client, act, lowered, raised, activityData, holdType)
        end

        if ( override == nil ) then
            override = hook.Run("GetWeaponRaisedActivity", client, weapon, act, lowered, raised, activityData, holdType)
        end

        if ( override != nil ) then
            resolved = override
        elseif ( istable(raised) ) then
            resolved = raised[math.random(#raised)]
        else
            resolved = raised
        end
    end

    clientTable.Psalm.resolveCache = {
        act = act,
        bRaised = bRaised,
        holdType = holdType,
        data = activityData,
        value = resolved,
    }

    return resolved
end

--- Returns the flinch gesture sequence for a model class + hitgroup.
---@realm shared
---@param modelClass string Animation class identifier.
---@param hitGroup number `HITGROUP_*` constant.
---@return string|nil gesture Sequence name, or nil when the class has no flinch entry.
function Psalm.animation:GetFlinchGesture(modelClass, hitGroup)
    local classData = self.stored[modelClass]
    if ( !classData or !classData.flinch ) then return nil end

    local gesture = classData.flinch[hitGroup]
    if ( istable(gesture) ) then
        return gesture[math.random(#gesture)]
    end

    return gesture
end

--- Plays an activity- or sequence-named gesture in a gesture slot. Numeric values are activity constants and are converted to a model sequence before being sent to the gesture slot. String values are sequence names and can play even when the sequence has no activity metadata.
---@realm shared
---@param client Player Player to play the gesture on.
---@param slot number `GESTURE_SLOT_*`.
---@param anim number|string|table Activity number, sequence name, or table of names.
---@param bAutoKill? boolean Pass false to keep the gesture playing (defaults to true).
function Psalm.animation:PlayGesture(client, slot, anim, bAutoKill)
    if ( !IsValid(client) ) then return end
    if ( anim == nil ) then return end

    if ( bAutoKill == nil ) then bAutoKill = true end

    if ( istable(anim) ) then
        anim = anim[math.random(#anim)]
    end

    if ( isnumber(anim) ) then
        if ( anim == ACT_INVALID or anim == -1 ) then return end

        if ( !isfunction(client.SelectWeightedSequence) ) then return end

        local sequence = client:SelectWeightedSequence(anim)
        if ( !isnumber(sequence) or sequence < 0 ) then return end

        client:AddVCDSequenceToGestureSlot(slot, sequence, 0, bAutoKill)
        return
    end

    if ( !isstring(anim) or anim == "" ) then return end

    local seq = self:LookupSequence(client, anim)
    if ( seq == -1 ) then return end

    client:AddVCDSequenceToGestureSlot(slot, seq, 0, bAutoKill)
end

--- Resolves the per-player active activity table (the `[holdtype]` subtable of the player's class). Cached on `client.Psalm.animations`; recomputed by the server hooks whenever model or hold type changes.
---@realm shared
---@param client Player Player whose active table to resolve.
---@return table|nil animTable Active activity subtable, or nil when none is cached.
function Psalm.animation:GetActiveTable(client)
    if ( !IsValid(client) ) then return nil end

    local clientTable = client:GetTable()
    local bucket = clientTable.Psalm

    return bucket and bucket.animations or nil
end

--- Resolves a per-character animation override from the player's profession or faction definition, profession taking priority. Override tables mirror the registered definition layout: a holdtype key (`"normal"`, `"pistol"`, ...) maps to the activity subtable. Returns the subtable for the active hold type, or nil if neither definition supplies one. Server-only: the server is authoritative and ships the resolved override to clients via `animation.refresh`.
---@realm server
---@param client Player Player whose character profession/faction to inspect.
---@param holdType string Canonical or raw hold type.
---@return table|nil override Activity subtable override, or nil when no definition supplies one.
function Psalm.animation:GetDefinitionOverride(client, holdType)
    if ( !IsValid(client) ) then return nil end
    if ( !isfunction(client.GetCharacter) ) then return nil end
    if ( !Psalm.Jobs or !isfunction(Psalm.Jobs.ResolveJob) ) then return nil end

    local character = client:GetCharacter()
    if ( !character ) then return nil end

    if ( !isstring(holdType) or holdType == "" ) then
        holdType = DEFAULT_HOLDTYPE
    else
        holdType = string.lower(holdType)
        holdType = self.holdTypeTranslator[holdType] or holdType
    end

    local function getOverride(definition)
        if ( !istable(definition) or !istable(definition.animations) ) then return nil end

        local animations = definition.animations
        if ( istable(animations[holdType]) ) then
            return animations[holdType]
        end

        return nil
    end

    -- Character:GetJob() is the current character API. It may return either the
    -- registered job table or an identifier, so resolve both forms through Jobs.
    local job = isfunction(character.GetJob) and character:GetJob() or nil
    local jobDefinition = Psalm.Jobs:ResolveJob(job)
    local override = getOverride(jobDefinition)
    if ( override ) then return override end

    -- Resolve the faction through the profession first. This keeps the lookup
    -- correct when Character:GetFaction() stores a slug rather than an index.
    local factionDefinition
    if ( jobDefinition and isfunction(Psalm.Jobs.GetJobFaction) ) then
        factionDefinition = Psalm.Jobs:GetJobFaction(jobDefinition)
    end

    if ( !factionDefinition and isfunction(character.GetFaction) ) then
        factionDefinition = Psalm.Jobs:ResolveFaction(character:GetFaction())
    end

    return getOverride(factionDefinition)
end

--- Writes the cached `(animations, animClass, holdType)` triple onto the player. Used by both `RefreshActiveTable` (server-side derivation) and the client-side network receiver in `src/services/animation/sh_net.lua`. When an `override` subtable is supplied (resolved server-side from `CLASS.animations[holdType]` / `FACTION.animations[holdType]`), it replaces the model class's holdtype subtable wholesale; the model's animation class still supplies any non-overridden hold types.
---@realm shared
---@param client Player Player to write the cache onto.
---@param class string Animation class identifier.
---@param holdType string Canonical hold type.
---@param override? table Resolved override subtable, or nil for no override.
function Psalm.animation:ApplyActiveTable(client, class, holdType, override)
    if ( !IsValid(client) ) then return end
    if ( !isstring(class) or class == "" ) then return end

    if ( !isstring(holdType) or holdType == "" ) then holdType = DEFAULT_HOLDTYPE end

    local clientTable = client:GetTable()
    clientTable.Psalm = clientTable.Psalm or {}
    local bucket = clientTable.Psalm
    local model = client:GetModel()
    local changed = bucket.animClass != class or bucket.animModel != model or bucket.holdType != holdType or bucket.animOverride != override

    if ( changed ) then
        bucket.jumping = false
        bucket.groundTime = nil
        bucket.firstJumpFrame = nil
        bucket.wasOnGround = nil
        bucket.translatedActivity = nil
        bucket.translatedResult = nil
        bucket.translatedSequence = nil
        clientTable.Psalm.resolveCache = nil
        clientTable.LastActivity = nil
        clientTable.SeqOverrideTable = nil
    end

    if ( istable(override) ) then
        bucket.animations = override
    else
        local classTable = self.stored[class]
        local registered = self.holdTypes[holdType]

        if ( classTable and classTable[holdType] ) then
            bucket.animations = classTable[holdType]
        elseif ( registered and registered.activities[class] ) then
            bucket.animations = getMergedActivities(registered, class, classTable and classTable[registered.fallback])
        elseif ( registered and classTable and classTable[registered.fallback] ) then
            bucket.animations = classTable[registered.fallback]
        elseif ( classTable and classTable[DEFAULT_HOLDTYPE] ) then
            bucket.animations = classTable[DEFAULT_HOLDTYPE]
        else
            bucket.animations = nil
        end
    end

    bucket.animClass = class
    bucket.animModel = model
    bucket.holdType = holdType
    bucket.animOverride = istable(override) and override or nil
end

--- Recomputes the player's animation class + hold type, applies the cache locally, and (server-side) broadcasts to all clients so they mirror the selection. Called by the loadout / weapon-switch / model-change hooks; safe to call manually after changing a player's model. The broadcast is skipped when nothing clients were last told has changed: a weapon switch reaches this twice and a noclip toggle changes none of it, and a client that missed the first telling asks for everyone's state itself when the player's entity appears.
---@realm shared
---@param client Player Player to refresh.
function Psalm.animation:RefreshActiveTable(client)
    if ( !IsValid(client) ) then return end

    local class = self:GetModelClass(client:GetModel())
    local holdType = self:GetHoldType(client)
    local override = SERVER and self:GetDefinitionOverride(client, holdType) or nil

    local bucket = client:GetTable().Psalm
    local bChanged = !bucket or bucket.animClass != class or bucket.animModel != client:GetModel() or bucket.holdType != holdType or bucket.animOverride != override

    self:ApplyActiveTable(client, class, holdType, override)

    if ( SERVER and bChanged ) then
        Psalm.Net:Start(nil, "animation.refresh", client, class, holdType, override)
    end

    client:SetIK(false)
end
