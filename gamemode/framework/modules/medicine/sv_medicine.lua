local Medicine = Psalm.Medicine

local BLEED_INTERVAL = 1
local MAX_BLEED_RATE = 12
local SHOCK_DURATION = 12
local function validPlayer(ply) return IsValid(ply) and ply:IsPlayer() end

local function state(ply)
    ply.PsMedicineInjuries = ply.PsMedicineInjuries or {}
    ply.PsMedicineModifiers = ply.PsMedicineModifiers or {}
    return ply.PsMedicineInjuries
end

local function sync(ply)
    if not validPlayer(ply) then return end
    if ply.SetSyncVar then
        ply:SetSyncVar("medicine.summary", Medicine.GetSummary(ply))
    end
    hook.Run("Psalm.Medicine.Changed", ply, Medicine.GetSummary(ply))
end

function Medicine.AddInjury(ply, kind, data)
    if not validPlayer(ply) or not isstring(kind) then return false end
    data = istable(data) and table.Copy(data) or {}
    data.kind = kind
    data.startedAt = data.startedAt or CurTime()
    local injuries = state(ply)
    local old = injuries[kind]
    if old then
        if kind == Medicine.INJURY_BLEEDING then
            data.rate = math.min(MAX_BLEED_RATE, (old.rate or 0) + (data.rate or 0))
        elseif kind == Medicine.INJURY_PAIN then
            data.amount = math.max(old.amount or 0, data.amount or 0)
        end
    end
    injuries[kind] = data
    sync(ply)
    hook.Run("Psalm.Medicine.InjuryAdded", ply, kind, data)
    return true
end

function Medicine.RemoveInjury(ply, kind)
    if not validPlayer(ply) then return false end
    local injuries = state(ply)
    if not injuries[kind] then return false end
    injuries[kind] = nil
    sync(ply)
    hook.Run("Psalm.Medicine.InjuryRemoved", ply, kind)
    return true
end

function Medicine.Treat(ply, kind, quality)
    if not validPlayer(ply) then return false, "invalid_player" end
    if not state(ply)[kind] then return false, "no_injury" end
    quality = math.Clamp(tonumber(quality) or 1, 0, 1)
    local injury = state(ply)[kind]
    if kind == Medicine.INJURY_BLEEDING then
        injury.rate = math.max(0, (injury.rate or 0) * (1 - quality))
        if injury.rate < 0.1 then Medicine.RemoveInjury(ply, kind) end
    elseif kind == Medicine.INJURY_PAIN then
        injury.amount = math.max(0, (injury.amount or 0) * (1 - quality))
        if injury.amount < 0.1 then Medicine.RemoveInjury(ply, kind) end
    elseif kind == Medicine.INJURY_FRACTURE then
        if quality >= 1 then Medicine.RemoveInjury(ply, kind) end
    else
        Medicine.RemoveInjury(ply, kind)
    end
    sync(ply)
    return true
end

function Medicine.Diagnose(ply)
    if not validPlayer(ply) then return {} end
    local output = {}
    for kind, injury in pairs(state(ply)) do
        output[#output + 1] = {kind = kind, severity = injury.severity or injury.rate or injury.amount or 1, hitgroup = injury.hitgroup}
    end
    return output
end

local function getHitgroup(ply)
    if type(ply.LastHitGroup) ~= "function" then return HITGROUP_GENERIC end

    local ok, hitgroup = pcall(ply.LastHitGroup, ply)
    if not ok or type(hitgroup) ~= "number" then return HITGROUP_GENERIC end
    return hitgroup
end

local function hitgroupName(hitgroup)
    if hitgroup == HITGROUP_HEAD then return "head" end
    if hitgroup == HITGROUP_CHEST then return "chest" end
    if hitgroup == HITGROUP_STOMACH then return "stomach" end
    if hitgroup == HITGROUP_LEFTARM or hitgroup == HITGROUP_RIGHTARM then return "arm" end
    if hitgroup == HITGROUP_LEFTLEG or hitgroup == HITGROUP_RIGHTLEG then return "leg" end
    return "body"
end

hook.Add("EntityTakeDamage", "Psalm.Medicine.Damage", function(ent, info)
    if not validPlayer(ent) or not ent:Alive() then return end
    local damage = info:GetDamage()
    if damage <= 0 then return end
    local hitgroup = getHitgroup(ent)
    local modifiers = ent.PsMedicineModifiers or {}
    local bleedChance = modifiers.bleedChance or 0.35
    local bleedRate = damage * (modifiers.bleedRate or 0.08)
    if hitgroup == HITGROUP_HEAD then bleedRate = bleedRate * 1.5 end
    if bleedChance > 0 and math.Rand(0, 1) <= bleedChance then
        Medicine.AddInjury(ent, Medicine.INJURY_BLEEDING, {rate = bleedRate, hitgroup = hitgroupName(hitgroup), severity = damage})
    end
    if damage >= (modifiers.fractureThreshold or 35) and hitgroup ~= HITGROUP_HEAD then
        Medicine.AddInjury(ent, Medicine.INJURY_FRACTURE, {hitgroup = hitgroupName(hitgroup), severity = damage})
    end
    if damage >= 12 then
        Medicine.AddInjury(ent, Medicine.INJURY_PAIN, {amount = damage, hitgroup = hitgroupName(hitgroup), severity = damage})
    end
    if damage >= 25 then
        Medicine.AddInjury(ent, Medicine.INJURY_SHOCK, {untilTime = CurTime() + SHOCK_DURATION, severity = damage})
    end
end)

hook.Add("Think", "Psalm.Medicine.BleedTick", function()
    local now = CurTime()
    for _, ply in player.Iterator() do
        if validPlayer(ply) and ply:Alive() then
            local injury = state(ply)[Medicine.INJURY_BLEEDING]
            local bucket = ply:GetTable().Psalm or {}
            ply:GetTable().Psalm = bucket
            if injury and now >= (bucket.nextMedicalTick or 0) then
                bucket.nextMedicalTick = now + BLEED_INTERVAL
                local rate = math.min(MAX_BLEED_RATE, injury.rate or 0)
                if rate > 0 then ply:SetHealth(math.max(0, ply:Health() - rate)) end
                if ply:Health() <= 0 then ply:Kill() end
                sync(ply)
            end
        end
    end
end)

hook.Add("PlayerSpawn", "Psalm.Medicine.Reset", function(ply)
    ply.PsMedicineInjuries = {}
    ply.PsMedicineModifiers = ply.PsMedicineModifiers or {}
    sync(ply)
end)

hook.Add("PlayerDeath", "Psalm.Medicine.ClearDeathState", function(ply)
    if not validPlayer(ply) then return end
    ply.PsMedicineInjuries = {}
    sync(ply)
end)
