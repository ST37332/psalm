ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Psalm Item"
ENT.Category = "Psalm"
ENT.Spawnable = false
ENT.AdminOnly = true

function ENT:SetupDataTables()
    self:NetworkVar("String", 0, "ItemID")
    self:NetworkVar("Int", 0, "Amount")
end

function ENT:Initialize()
    if SERVER then
        self:SetModel("models/props_junk/garbage_metalcan001a.mdl")
        self:PhysicsInit(SOLID_VPHYSICS)
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetUseType(SIMPLE_USE)
        self:SetAmount(math.max(1, self:GetAmount()))
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then phys:Wake() end
    end
end

function ENT:Use(activator)
    if not SERVER or not IsValid(activator) or not activator:IsPlayer() then return end
    local inventory = Psalm and Psalm.Inv
    if not inventory or not inventory.AddItem then return end
    if inventory.AddItem(activator, self:GetItemID(), self:GetAmount(), self.ItemData) then self:Remove() end
end
