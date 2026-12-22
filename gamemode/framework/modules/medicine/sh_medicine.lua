Psalm.Medicine = Psalm.Medicine or {}
local Medicine = Psalm.Medicine

Medicine.version = "1.0.0"
Medicine.skillTree = "skills"
Medicine.skillBranch = "medicine"
Medicine._levels = Medicine._levels or {}
Medicine._effects = Medicine._effects or {}

Medicine.INJURY_BLEEDING = "bleeding"
Medicine.INJURY_FRACTURE = "fracture"
Medicine.INJURY_BURN = "burn"
Medicine.INJURY_SHOCK = "shock"
Medicine.INJURY_PAIN = "pain"

Medicine.HITGROUP_HEAD = HITGROUP_HEAD or 1
Medicine.HITGROUP_CHEST = HITGROUP_CHEST or 2
Medicine.HITGROUP_STOMACH = HITGROUP_STOMACH or 3
Medicine.HITGROUP_LEFTARM = HITGROUP_LEFTARM or 4
Medicine.HITGROUP_RIGHTARM = HITGROUP_RIGHTARM or 5
Medicine.HITGROUP_LEFTLEG = HITGROUP_LEFTLEG or 6
Medicine.HITGROUP_RIGHTLEG = HITGROUP_RIGHTLEG or 7

function Medicine.GetLevel(ply, id)
    local levels = IsValid(ply) and ply.PsMedicineLevels or nil
    return tonumber(levels and levels[id]) or 0
end

function Medicine.SetLevel(ply, id, level)
    if not IsValid(ply) or type(id) ~= "string" then return false end
    level = math.max(0, math.floor(tonumber(level) or 0))
    ply.PsMedicineLevels = ply.PsMedicineLevels or {}
    ply.PsMedicineLevels[id] = level
    hook.Run("Psalm.Medicine.LevelChanged", ply, id, level)
    return true
end

function Medicine.Has(ply, id)
    if not IsValid(ply) then return false end
    local levels = ply.PsMedicineLevels or {}
    return (levels[id] or 0) > 0
end

function Medicine.GetSkillModifier(ply, key, fallback)
    local modifiers = IsValid(ply) and ply.PsMedicineModifiers or nil
    if modifiers and modifiers[key] ~= nil then return modifiers[key] end
    return fallback
end

function Medicine.SetSkillModifier(ply, key, value)
    if not IsValid(ply) then return false end
    ply.PsMedicineModifiers = ply.PsMedicineModifiers or {}
    ply.PsMedicineModifiers[key] = value
    hook.Run("Psalm.Medicine.ModifierChanged", ply, key, value)
    return true
end

function Medicine.GetInjuries(ply)
    if not IsValid(ply) then return {} end
    ply.PsMedicineInjuries = ply.PsMedicineInjuries or {}
    return ply.PsMedicineInjuries
end

function Medicine.HasInjury(ply, kind)
    return Medicine.GetInjuries(ply)[kind] ~= nil
end

function Medicine.GetInjury(ply, kind)
    return Medicine.GetInjuries(ply)[kind]
end

function Medicine.GetSummary(ply)
    local injuries = Medicine.GetInjuries(ply)
    local bleeding, pain, fractures = 0, 0, 0
    for _, injury in pairs(injuries) do
        if injury.kind == Medicine.INJURY_BLEEDING then bleeding = bleeding + (injury.rate or 0) end
        if injury.kind == Medicine.INJURY_PAIN then pain = pain + (injury.amount or 0) end
        if injury.kind == Medicine.INJURY_FRACTURE then fractures = fractures + 1 end
    end
    return {bleeding = bleeding, pain = pain, fractures = fractures}
end
