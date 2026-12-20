--- Psalm Admin shared access API. Groups and assignments are owned by sv_admin.lua; this file contains the realm safe access contract.

Psalm.Admin = Psalm.Admin or {}
local Admin = Psalm.Admin

Admin.groups = Admin.groups or {}
Admin.assignments = Admin.assignments or {}
Admin.ready = Admin.ready or false
Admin.defaultGroup = Admin.defaultGroup or "user"

local function validGroupID(groupID)
    return isstring(groupID) and string.match(groupID, "^[%w_%-]+$") != nil
end

function Admin:IsValidGroupID(groupID)
    return validGroupID(groupID)
end

function Admin:GetGroup(groupID)
    return isstring(groupID) and self.groups[string.lower(groupID)] or nil
end

function Admin:GetGroupForSteamID(steamID64)
    local groupID = self.assignments[steamID64] or self.defaultGroup
    return self:GetGroup(groupID) or self:GetGroup(self.defaultGroup)
end

function Admin:GetGroupForPlayer(client)
    if ( !IsValid(client) or !client:IsPlayer() ) then return self:GetGroup(self.defaultGroup) end
    return self:GetGroupForSteamID(client:SteamID64())
end

function Admin:GetGroupID(client)
    local group = self:GetGroupForPlayer(client)
    return group and group.id or self.defaultGroup
end

function Admin:GetImmunity(client)
    local group = self:GetGroupForPlayer(client)
    return group and tonumber(group.immunity) or 0
end

function Admin:IsStaff(client)
    return self:GetImmunity(client) >= (tonumber(PSALM_CONFIG_USERGROUP_STAFF_IMMUNITY) or 50)
end

local function matchesPrivilege(pattern, privilegeID)
    if ( pattern == privilegeID ) then return true end
    if ( !isstring(pattern) or !isstring(privilegeID) ) then return false end
    if ( string.sub(pattern, -1) != "*" ) then return false end
    return string.StartsWith(privilegeID, string.sub(pattern, 1, -2))
end

function Admin:HasVerdict(groupID, privilegeID, seen)
    local group = self:GetGroup(groupID)
    if ( !group ) then return nil end

    seen = seen or {}
    if ( seen[group.id] ) then return nil end
    seen[group.id] = true

    for _, denied in ipairs(group.deny or {}) do
        if ( matchesPrivilege(denied, privilegeID) ) then return false end
    end

    for _, allowed in ipairs(group.allow or {}) do
        if ( matchesPrivilege(allowed, privilegeID) ) then return true end
    end

    if ( isstring(group.inherits) and group.inherits != "" ) then
        local inherited = self:HasVerdict(group.inherits, privilegeID, seen)
        if ( inherited != nil ) then return inherited end
    end

    return nil
end

function Admin:HasPrivilege(client, privilegeID)
    if ( !isstring(privilegeID) or privilegeID == "" ) then return false end
    if ( !IsValid(client) or !client:IsPlayer() ) then return true end

    for _, steamID64 in ipairs(PSALM_CONFIG_ACCESS_ROOT or {}) do
        if ( steamID64 == client:SteamID64() ) then return true end
    end

    local group = self:GetGroupForPlayer(client)
    local verdict = group and self:HasVerdict(group.id, privilegeID) or nil
    if ( verdict != nil ) then return verdict end

    local privilege = Psalm.UG and Psalm.UG:GetPrivilege(privilegeID)
    local minimum = privilege and privilege.minAccess or "admin"
    local immunity = self:GetImmunity(client)

    if ( minimum == PSALM_USERGROUP_ID_USER ) then return true end
    if ( minimum == PSALM_USERGROUP_ID_SUPERADMIN ) then return immunity >= 100 end
    return immunity >= 50
end

function Admin:CanTarget(actor, target, bIgnoreImmunity)
    if ( !IsValid(target) or !target:IsPlayer() ) then return false, "Invalid target." end
    if ( !IsValid(actor) or actor == target or bIgnoreImmunity ) then return true end
    if ( self:HasPrivilege(actor, PSALM_PRIV_IGNORE_IMMUNITY) ) then return true end

    return self:GetImmunity(actor) > self:GetImmunity(target), "Target has equal or higher immunity."
end

function Admin:CopyGroups()
    local result = {}
    for id, group in pairs(self.groups) do
        result[id] = {
            id = group.id,
            name = group.name,
            color = group.color,
            immunity = group.immunity,
            inherits = group.inherits,
            allow = table.Copy(group.allow or {}),
            deny = table.Copy(group.deny or {}),
            protected = group.protected == true
        }
    end
    return result
end

local PLAYER = FindMetaTable("Player")

function PLAYER:GetUserGroup()
    return Psalm.Admin:GetGroupID(self)
end

function PLAYER:GetPsalmUsergroup()
    return Psalm.Admin:GetGroup(self:GetUserGroup())
end

function PLAYER:HasPrivilege(privilegeID)
    return Psalm.Admin:HasPrivilege(self, privilegeID)
end

function PLAYER:GetImmunity()
    return Psalm.Admin:GetImmunity(self)
end

function PLAYER:IsPsalmStaff()
    return Psalm.Admin:IsStaff(self)
end
