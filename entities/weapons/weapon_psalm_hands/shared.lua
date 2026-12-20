SWEP.Base = "weapon_base"
SWEP.PrintName = "Hands"
SWEP.Author = "Psalm"
SWEP.Instructions = "ЛКМ: ударить"
SWEP.Category = "Psalm"
SWEP.Spawnable = false
SWEP.AdminOnly = false
SWEP.UseHands = true
SWEP.HoldType = "fist"
SWEP.AlwaysRaised = true
SWEP.FireWhenLowered = true
SWEP.ViewModel = "models/weapons/c_arms_citizen.mdl"
SWEP.WorldModel = ""
SWEP.ViewModelFOV = 62
SWEP.ViewModelFlip = false
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true
SWEP.Slot = 0
SWEP.SlotPos = 1
SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "none"
SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

function SWEP:Initialize()
    self:SetHoldType(self.HoldType)
end

function SWEP:Deploy()
    local owner = self:GetOwner()
    if SERVER and IsValid(owner) and owner:IsPlayer() then
        owner:SetWeaponRaised(true)
    end

    self:SendWeaponAnim(ACT_VM_DRAW)
    return true
end

function SWEP:PrimaryAttack()
    local owner = self:GetOwner()
    if not IsValid(owner) then return end

    self:SetNextPrimaryFire(CurTime() + 0.55)
    self:SendWeaponAnim(ACT_VM_HITCENTER)
    owner:SetAnimation(PLAYER_ATTACK1)

    if SERVER then
        owner:EmitSound("WeaponFrag.Throw", 65, 100, 0.45)
    end

    if ( !SERVER ) then return end

    owner:LagCompensation(true)
    local trace = owner:GetEyeTrace()
    if trace.Hit and trace.Entity and IsValid(trace.Entity) then
        local damage = DamageInfo()
        damage:SetAttacker(owner)
        damage:SetInflictor(self)
        damage:SetDamage(8)
        damage:SetDamageType(DMG_CLUB)
        damage:SetDamageForce(owner:GetAimVector() * 350)
        damage:SetDamagePosition(trace.HitPos)
        trace.Entity:TakeDamageInfo(damage)
    end
    owner:LagCompensation(false)
end

function SWEP:SecondaryAttack()
    self:SetNextSecondaryFire(CurTime() + 0.5)
end

if CLIENT then
    function SWEP:DrawWorldModel()
    end
end
