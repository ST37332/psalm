--- Psalm Admin server service: persistent groups, assignments, access hooks, and the first moderation surface.

if ( !SERVER ) then return end

local Admin = Psalm.Admin
local GROUP_TABLE = "ps_admin_groups"
local ASSIGNMENT_TABLE = "ps_admin_assignments"
local LOG_TABLE = "ps_admin_logs"
local DEFAULT_GROUPS = PSALM_CONFIG_USERGROUPS_DEFAULT or {
    user = { name = "User", immunity = 0, inherits = "", allow = {}, deny = {}, color = Color(255, 255, 255) },
    admin = { name = "Administrator", immunity = 50, inherits = "user", allow = {}, deny = {}, color = Color(255, 100, 100) },
    superadmin = { name = "Owner", immunity = 100, inherits = "admin", allow = {}, deny = {}, color = Color(255, 50, 50) },
}

local function encode(value)
    return util.TableToJSON(value or {}, false) or "{}"
end

local function decode(value, fallback)
    if ( !isstring(value) or value == "" ) then return fallback end
    local decoded = util.JSONToTable(value)
    return istable(decoded) and decoded or fallback
end

local function colorToJSON(value)
    if ( !IsColor(value) ) then value = Color(150, 150, 150) end
    return encode({ r = value.r, g = value.g, b = value.b, a = value.a or 255 })
end

local function jsonToColor(value)
    local data = decode(value, {})
    return Color(tonumber(data.r) or 150, tonumber(data.g) or 150, tonumber(data.b) or 150, tonumber(data.a) or 255)
end

local function queryWhere(tableName, key, value, callback)
    local query = mysql:Select(tableName)
    query:Where(key, value)
    query:Callback(callback)
    query:Execute()
end

local function notify(client, message)
    if ( IsValid(client) ) then client:ChatPrint("[Psalm Admin] " .. message) end
end

function Admin:SaveGroup(group, callback)
    if ( !group or !group.id ) then return end

    local query = mysql:Update(GROUP_TABLE)
    query:Update("name", group.name)
    query:Update("color", colorToJSON(group.color))
    query:Update("immunity", tonumber(group.immunity) or 0)
    query:Update("inherits", group.inherits or "")
    query:Update("allow", encode(group.allow))
    query:Update("deny", encode(group.deny))
    query:Where("group_id", group.id)
    query:Callback(callback)
    query:Execute()
end

function Admin:Log(actor, action, target, details)
    local actorID = IsValid(actor) and actor:SteamID64() or "CONSOLE"
    local targetID = IsValid(target) and target:SteamID64() or ""
    local query = mysql:Insert(LOG_TABLE)
    query:Insert("actor", actorID)
    query:Insert("action", action)
    query:Insert("target", targetID)
    query:Insert("details", details or "")
    query:Insert("created", os.time())
    query:Execute(true)
end

function Admin:CreateGroup(groupID, name, inherits)
    groupID = string.lower(string.Trim(groupID or ""))
    if ( !self:IsValidGroupID(groupID) or self:GetGroup(groupID) ) then return false, "Invalid or existing usergroup." end

    local parent = string.lower(string.Trim(inherits or "user"))
    if ( parent != "" and !self:GetGroup(parent) ) then return false, "Unknown parent usergroup." end

    local group = {
        id = groupID,
        name = string.Trim(name or groupID),
        color = Color(150, 150, 150),
        immunity = 0,
        inherits = parent,
        allow = {},
        deny = {},
        protected = false
    }
    self.groups[groupID] = group

    local query = mysql:InsertIgnore(GROUP_TABLE)
    query:Insert("group_id", group.id)
    query:Insert("name", group.name)
    query:Insert("color", colorToJSON(group.color))
    query:Insert("immunity", 0)
    query:Insert("inherits", parent)
    query:Insert("allow", encode(group.allow))
    query:Insert("deny", encode(group.deny))
    query:Insert("protected", 0)
    query:Execute(true)

    return true, group
end

function Admin:SetGroupVerdict(groupID, privilegeID, bAllowed)
    local group = self:GetGroup(groupID)
    if ( !group or !isstring(privilegeID) or privilegeID == "" ) then return false, "Unknown group or privilege." end
    if ( !Psalm.UG:IsValidPrivilege(privilegeID) and string.sub(privilegeID, -1) != "*" ) then return false, "Unknown privilege." end

    local source = bAllowed and group.allow or group.deny
    local other = bAllowed and group.deny or group.allow
    for i = #source, 1, -1 do if ( source[i] == privilegeID ) then table.remove(source, i) end end
    for i = #other, 1, -1 do if ( other[i] == privilegeID ) then table.remove(other, i) end end
    source[#source + 1] = privilegeID
    self:SaveGroup(group)
    return true
end

function Admin:ClearGroupVerdict(groupID, privilegeID)
    local group = self:GetGroup(groupID)
    if ( !group or !isstring(privilegeID) ) then return false end
    for _, field in ipairs({ "allow", "deny" }) do
        for i = #group[field], 1, -1 do
            if ( group[field][i] == privilegeID ) then table.remove(group[field], i) end
        end
    end
    self:SaveGroup(group)
    return true
end

function Admin:Assign(client, groupID, callback)
    local group = self:GetGroup(groupID)
    if ( !group or !IsValid(client) ) then return false, "Unknown group or player." end

    local steamID64 = client:SteamID64()
    self.assignments[steamID64] = group.id

    local query = mysql:InsertIgnore(ASSIGNMENT_TABLE)
    query:Insert("steamid", steamID64)
    query:Insert("group_id", group.id)
    query:Insert("updated", os.time())
    query:Callback(function()
        local update = mysql:Update(ASSIGNMENT_TABLE)
        update:Update("group_id", group.id)
        update:Update("updated", os.time())
        update:Where("steamid", steamID64)
        update:Execute()
        if ( callback ) then callback(true) end
    end)
    query:Execute()
    hook.Run("PsalmAdminGroupChanged", client, group)
    return true
end

local function loadAssignments()
    local query = mysql:Select(ASSIGNMENT_TABLE)
    query:Callback(function(rows)
        for _, row in ipairs(rows or {}) do
            if ( isstring(row.steamid) and isstring(row.group_id) ) then
                Admin.assignments[row.steamid] = row.group_id
            end
        end
        Admin.ready = true
        hook.Run("PsalmAdminReady")
    end)
    query:Execute()
end

local function loadGroups()
    local query = mysql:Select(GROUP_TABLE)
    query:Callback(function(rows)
        if ( !rows or #rows == 0 ) then
            for id, seed in pairs(DEFAULT_GROUPS) do
                local group = {
                    id = string.lower(id),
                    name = seed.name or id,
                    color = seed.color or Color(150, 150, 150),
                    immunity = tonumber(seed.immunity) or 0,
                    inherits = string.lower(seed.inherits or ""),
                    allow = table.Copy(seed.allow or {}),
                    deny = table.Copy(seed.deny or {}),
                    protected = id == "user" or id == "admin" or id == "superadmin"
                }
                Admin.groups[group.id] = group
                local insert = mysql:InsertIgnore(GROUP_TABLE)
                insert:Insert("group_id", group.id)
                insert:Insert("name", group.name)
                insert:Insert("color", colorToJSON(group.color))
                insert:Insert("immunity", group.immunity)
                insert:Insert("inherits", group.inherits)
                insert:Insert("allow", encode(group.allow))
                insert:Insert("deny", encode(group.deny))
                insert:Insert("protected", group.protected and 1 or 0)
                insert:Execute(true)
            end
            loadAssignments()
            return
        end

        for _, row in ipairs(rows) do
            Admin.groups[string.lower(row.group_id)] = {
                id = string.lower(row.group_id),
                name = row.name,
                color = jsonToColor(row.color),
                immunity = tonumber(row.immunity) or 0,
                inherits = string.lower(row.inherits or ""),
                allow = decode(row.allow, {}),
                deny = decode(row.deny, {}),
                protected = tonumber(row.protected) == 1
            }
        end
        loadAssignments()
    end)
    query:Execute()
end

local function createTables()
    local groups = mysql:Create(GROUP_TABLE)
    groups:Create("group_id", "VARCHAR(32) NOT NULL")
    groups:Create("name", "VARCHAR(64) NOT NULL")
    groups:Create("color", "TEXT NOT NULL")
    groups:Create("immunity", "INT(11) NOT NULL DEFAULT 0")
    groups:Create("inherits", "VARCHAR(32) NOT NULL DEFAULT ''")
    groups:Create("allow", "TEXT NOT NULL")
    groups:Create("deny", "TEXT NOT NULL")
    groups:Create("protected", "TINYINT(1) NOT NULL DEFAULT 0")
    groups:PrimaryKey("group_id")
    groups:Execute()

    local assignments = mysql:Create(ASSIGNMENT_TABLE)
    assignments:Create("steamid", "VARCHAR(20) NOT NULL")
    assignments:Create("group_id", "VARCHAR(32) NOT NULL")
    assignments:Create("updated", "INT(11) NOT NULL DEFAULT 0")
    assignments:PrimaryKey("steamid")
    assignments:Execute()

    local logs = mysql:Create(LOG_TABLE)
    logs:Create("log_id", "INT(11) NOT NULL AUTO_INCREMENT")
    logs:Create("actor", "VARCHAR(20) NOT NULL")
    logs:Create("action", "VARCHAR(64) NOT NULL")
    logs:Create("target", "VARCHAR(20) NOT NULL")
    logs:Create("details", "TEXT NOT NULL")
    logs:Create("created", "INT(11) NOT NULL DEFAULT 0")
    logs:PrimaryKey("log_id")
    logs:Execute()

    timer.Simple(0.1, loadGroups)
end

hook.Add("DatabaseConnected", "Psalm.Admin.DatabaseConnected", createTables)

hook.Add("PlayerInitialSpawn", "Psalm.Admin.PlayerInitialSpawn", function(client)
    timer.Simple(0, function()
        if ( !IsValid(client) ) then return end
        local group = Admin:GetGroupForPlayer(client)
        hook.Run("PsalmAdminPlayerLoaded", client, group)
    end)
end)

if ( istable(CAMI) and PSALM_CONFIG_USERGROUP_PROVIDE_CAMI ) then
    hook.Add("CAMI.PlayerHasAccess", "Psalm.Admin.CAMI.PlayerHasAccess", function(client, privilege, callback)
        local allowed = Admin:HasPrivilege(client, privilege)
        if ( isfunction(callback) ) then callback(allowed, allowed and nil or "Psalm denied this privilege.") end
        return true
    end)

    hook.Add("CAMI.GetUsergroup", "Psalm.Admin.CAMI.GetUsergroup", function(client)
        return Admin:GetGroupID(client)
    end)
end

local function addCommand(name, data)
    Psalm.command:Add(name, data)
end

addCommand("kick", {
    displayName = "Kick",
    description = "Remove a player from the server.",
    privilege = "admin.moderation.kick",
    bIgnoreImmunity = false,
    arguments = { { name = "target", type = PSALM_TYPE.player }, { name = "reason", type = PSALM_TYPE.text, optional = true } },
    OnRun = function(_, caller, target, reason)
        local message = string.Trim(reason or "No reason provided.")
        target:Kick(message)
        Admin:Log(caller, "kick", target, message)
        return "Kicked " .. target:Nick() .. "."
    end
})

addCommand("freeze", {
    displayName = "Freeze",
    description = "Freeze a player.",
    privilege = "admin.moderation.freeze",
    arguments = { { name = "target", type = PSALM_TYPE.player } },
    OnRun = function(_, caller, target)
        target:Freeze(true)
        Admin:Log(caller, "freeze", target, "")
        return "Froze " .. target:Nick() .. "."
    end
})

addCommand("unfreeze", {
    displayName = "Unfreeze",
    description = "Unfreeze a player.",
    privilege = "admin.moderation.unfreeze",
    arguments = { { name = "target", type = PSALM_TYPE.player } },
    OnRun = function(_, caller, target)
        target:Freeze(false)
        Admin:Log(caller, "unfreeze", target, "")
        return "Unfroze " .. target:Nick() .. "."
    end
})

addCommand("slay", {
    displayName = "Slay",
    description = "Kill a player.",
    privilege = "admin.moderation.slay",
    arguments = { { name = "target", type = PSALM_TYPE.player } },
    OnRun = function(_, caller, target)
        target:Kill()
        Admin:Log(caller, "slay", target, "")
        return "Slayed " .. target:Nick() .. "."
    end
})

addCommand("setgroup", {
    displayName = "Set Usergroup",
    description = "Assign a persistent Psalm usergroup.",
    privilege = PSALM_PRIV_ASSIGN_USERGROUPS,
    arguments = { { name = "target", type = PSALM_TYPE.player }, { name = "group", type = PSALM_TYPE.string } },
    CanRun = function(_, caller, target)
        return Admin:CanTarget(caller, target)
    end,
    OnRun = function(_, caller, target, groupID)
        groupID = string.lower(groupID or "")
        local group = Admin:GetGroup(groupID)
        if ( !group ) then return "Unknown usergroup." end
        if ( Admin:GetImmunity(caller) <= (tonumber(group.immunity) or 0) and caller != target ) then return "You cannot assign a group with equal or higher immunity." end
        Admin:Assign(target, groupID)
        Admin:Log(caller, "setgroup", target, groupID)
        return "Assigned " .. target:Nick() .. " to " .. group.name .. "."
    end
})

addCommand("groupadd", {
    displayName = "Create Usergroup",
    description = "Create a persistent Psalm usergroup.",
    privilege = PSALM_PRIV_MANAGE_USERGROUPS,
    arguments = { { name = "id", type = PSALM_TYPE.string }, { name = "name", type = PSALM_TYPE.text }, { name = "inherits", type = PSALM_TYPE.string, optional = true } },
    bIgnoreImmunity = true,
    OnRun = function(_, caller, groupID, name, inherits)
        local ok, result = Admin:CreateGroup(groupID, name, inherits)
        if ( !ok ) then return result end
        Admin:Log(caller, "groupadd", nil, groupID)
        return "Created usergroup " .. result.id .. "."
    end
})

addCommand("groupallow", {
    displayName = "Allow Group Privilege",
    description = "Allow a privilege or wildcard for a usergroup.",
    privilege = PSALM_PRIV_MANAGE_USERGROUPS,
    arguments = { { name = "group", type = PSALM_TYPE.string }, { name = "privilege", type = PSALM_TYPE.string } },
    bIgnoreImmunity = true,
    OnRun = function(_, caller, groupID, privilegeID)
        local ok, reason = Admin:SetGroupVerdict(groupID, privilegeID, true)
        if ( !ok ) then return reason end
        Admin:Log(caller, "groupallow", nil, groupID .. ":" .. privilegeID)
        return "Allowed " .. privilegeID .. " for " .. groupID .. "."
    end
})

addCommand("groupdeny", {
    displayName = "Deny Group Privilege",
    description = "Deny a privilege or wildcard for a usergroup.",
    privilege = PSALM_PRIV_MANAGE_USERGROUPS,
    arguments = { { name = "group", type = PSALM_TYPE.string }, { name = "privilege", type = PSALM_TYPE.string } },
    bIgnoreImmunity = true,
    OnRun = function(_, caller, groupID, privilegeID)
        local ok, reason = Admin:SetGroupVerdict(groupID, privilegeID, false)
        if ( !ok ) then return reason end
        Admin:Log(caller, "groupdeny", nil, groupID .. ":" .. privilegeID)
        return "Denied " .. privilegeID .. " for " .. groupID .. "."
    end
})

addCommand("groupclear", {
    displayName = "Clear Group Privilege",
    description = "Remove an explicit allow or deny from a usergroup.",
    privilege = PSALM_PRIV_MANAGE_USERGROUPS,
    arguments = { { name = "group", type = PSALM_TYPE.string }, { name = "privilege", type = PSALM_TYPE.string } },
    bIgnoreImmunity = true,
    OnRun = function(_, caller, groupID, privilegeID)
        if ( !Admin:ClearGroupVerdict(groupID, privilegeID) ) then return "Unknown group or privilege." end
        Admin:Log(caller, "groupclear", nil, groupID .. ":" .. privilegeID)
        return "Cleared " .. privilegeID .. " for " .. groupID .. "."
    end
})

addCommand("grouplist", {
    displayName = "List Usergroups",
    description = "List all Psalm usergroups.",
    privilege = "admin.usergroups.view",
    arguments = {},
    bIgnoreImmunity = true,
    OnRun = function(_, caller)
        local rows = {}
        for _, group in pairs(Admin.groups) do rows[#rows + 1] = group.id .. " (" .. group.name .. ", immunity " .. tostring(group.immunity) .. ")" end
        table.sort(rows)
        if ( IsValid(caller) ) then for _, row in ipairs(rows) do caller:ChatPrint(row) end end
        return table.concat(rows, ", ")
    end
})

Psalm.Net:Hook("admin.snapshot", function(client)
    if ( !IsValid(client) or !Admin:HasPrivilege(client, "admin.section.access") ) then return end
    Psalm.Net:Start(client, "admin.snapshot", Admin:CopyGroups(), Admin:GetGroupID(client))
end)

Psalm.Net:Hook("admin.assign", function(client, steamID64, groupID)
    if ( !Admin:HasPrivilege(client, PSALM_PRIV_ASSIGN_USERGROUPS) ) then return end
    local target = nil
    for _, candidate in player.Iterator() do
        if ( IsValid(candidate) and candidate:SteamID64() == steamID64 ) then target = candidate break end
    end
    if ( !target or !Admin:GetGroup(groupID) or !Admin:CanTarget(client, target) ) then return end
    Admin:Assign(target, groupID)
    Admin:Log(client, "setgroup", target, groupID)
end)
