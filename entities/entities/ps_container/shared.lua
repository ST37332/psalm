ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Psalm Container"
ENT.Category = "Psalm"
ENT.Spawnable = false
ENT.AdminOnly = true

function ENT:SetupDataTables()
    self:NetworkVar("String", 0, "ContainerID")
    self:NetworkVar("Bool", 0, "LootMode")
end

if SERVER then
    function ENT:SetPassword(password)
        self._PsalmPassword = string.sub(tostring(password or ""), 1, 128)
    end

    function ENT:GetPassword()
        return self._PsalmPassword or ""
    end
end

function ENT:Initialize()
    if not SERVER then return end
    local definition = Psalm and Psalm.Containers and Psalm.Containers[self:GetContainerID()] or {}
    self:SetModel(definition.model or "models/props_c17/Lockers001a.mdl")
    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)
    self:SetUseType(SIMPLE_USE)
    self:SetPassword("")
    self:SetLootMode(definition.loot == true)
    self.ContainerItems = self.ContainerItems or {}
    local phys = self:GetPhysicsObject()
    if IsValid(phys) then phys:Wake() end
end

function ENT:GetGridSize()
    local definition = Psalm and Psalm.Containers and Psalm.Containers[self:GetContainerID()] or {}
    return definition.gridW or 5, definition.gridH or 4
end

function ENT:GetMaxWeight()
    local definition = Psalm and Psalm.Containers and Psalm.Containers[self:GetContainerID()] or {}
    return definition.maxWeight or definition.weight or 100
end

function ENT:GetCurrentWeight()
    return Psalm and Psalm.Inv and Psalm.Inv.GetInventoryWeight(self.ContainerItems or {}) or 0
end

function ENT:CanHoldItem(itemDefinition, amount)
    local current = self:GetCurrentWeight()
    local adding = (tonumber(itemDefinition and itemDefinition.weight) or 0) * (tonumber(amount) or 1)
    return current + adding <= self:GetMaxWeight()
end

function ENT:RemoveItem(reference)
    if not SERVER or not Psalm or not Psalm.Inv then return nil end
    local _, index = Psalm.Inv.GetItem(self.ContainerItems or {}, reference)
    if not index then return nil end
    return table.remove(self.ContainerItems, index)
end

function ENT:Use(activator)
    if not SERVER or not IsValid(activator) or not activator:IsPlayer() then return end
    if Psalm and Psalm.Inv then Psalm.Inv.OpenContainer(activator, self) end
end
