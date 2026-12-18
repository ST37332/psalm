--- The privilege registry: what a group can be granted. Privileges are declared, not discovered - anything that wants to gate on one registers it here so the editor can list it, and so an unknown id fails closed instead of quietly resolving to the admin fallback.
---
--- Registration is idempotent and re-entrant: the framework's own catalog is declared at the bottom of this file, commands register one each as they load, and `CAMI.OnPrivilegeRegistered` folds in whatever third-party addons declare.
---@realm shared

Psalm.UG = Psalm.UG or {}
Psalm.UG.privileges = Psalm.UG.privileges or {}

PSALM_USERGROUP_ID_USER       = "user"
PSALM_USERGROUP_ID_ADMIN      = "admin"
PSALM_USERGROUP_ID_SUPERADMIN = "superadmin"

-- Longest a group id or display name may be, matching the `uniqueID` / `name` column widths so a payload can never be silently truncated by the database.
PSALM_USERGROUP_ID_MAX   = 32
PSALM_USERGROUP_NAME_MAX = 64

-- Accounts per page in the assignment browser. The roster can run to tens of thousands of rows on an old server, so it is never sent whole.
PSALM_USERGROUP_PLAYER_PAGE = 40

-- ---------------------------------------------------------------------------
-- Framework privilege ids. Declared in the manifest rather than in sh_privileges.lua because the include sweep runs files alphabetically within a realm, which puts sh_commands.lua ahead of sh_privileges.lua - and those command definitions name these constants in a table literal, i.e. at include time.
-- ---------------------------------------------------------------------------

PSALM_PRIV_MANAGE_USERGROUPS = "admin.usergroups.manage"
PSALM_PRIV_ASSIGN_USERGROUPS = "admin.usergroups.assign"

-- The umbrella for everything that changes what a character owns, earns or may play: items, weapons, money, points, experience, levels, needs and role access. Each of those privileges names this one as its `parent`, so a group granted Management holds them all, while a verdict on one of them still overrides it for that one.
PSALM_PRIV_MANAGEMENT = "general.management"

PSALM_PRIV_IGNORE_IMMUNITY = "general.ignoreImmunity"
PSALM_PRIV_NOCLIP          = "general.noclip"
PSALM_PRIV_OBSERVER        = "general.observer"
PSALM_PRIV_ESP             = "general.esp"
PSALM_PRIV_ESP_INCOGNITO   = "general.esp.incognito"
PSALM_PRIV_RELOAD_LUA      = "general.reloadLua"
PSALM_PRIV_CHAT_ADMIN      = "chat.adminChannel"
PSALM_PRIV_CHAT_EVENT      = "chat.event"
PSALM_PRIV_CHAT_BYPASS_OOC = "chat.bypassCooldown"
PSALM_PRIV_CHAT_BYPASS_SPAM = "chat.bypassSpam"
PSALM_PRIV_STORAGE_ADMIN   = "storage.admin"
PSALM_PRIV_WORKSHOP_EXEMPT = "general.workshopExempt"
PSALM_PRIV_SCOREBOARD_CHARACTERS = "general.scoreboardCharacters"

PSALM_PRIV_EDIT_ZONES      = "edit.zones"
PSALM_PRIV_EDIT_DIRECTOR   = "edit.director"
PSALM_PRIV_EDIT_NPCS       = "edit.npcs"
PSALM_PRIV_EDIT_SPAWNS     = "edit.spawns"
PSALM_PRIV_EDIT_QUIZ       = "edit.quiz"
PSALM_PRIV_EDIT_BUILDER    = "edit.builder"

PSALM_PRIV_SPAWNMENU       = "sandbox.spawnmenu"
PSALM_PRIV_CONTEXTMENU     = "sandbox.contextmenu"
PSALM_PRIV_TOOLGUN         = "sandbox.toolgun"
PSALM_PRIV_PHYSGUN         = "sandbox.physgun"
PSALM_PRIV_GRAVGUN         = "sandbox.gravgun"
PSALM_PRIV_PROPERTY        = "sandbox.property"
PSALM_PRIV_DRIVE           = "sandbox.drive"
PSALM_PRIV_EDIT_VARIABLE   = "sandbox.editVariable"
PSALM_PRIV_SPAWN_PROP      = "sandbox.spawn.prop"
PSALM_PRIV_SPAWN_RAGDOLL   = "sandbox.spawn.ragdoll"
PSALM_PRIV_SPAWN_NPC       = "sandbox.spawn.npc"
PSALM_PRIV_SPAWN_SENT      = "sandbox.spawn.sent"
PSALM_PRIV_SPAWN_SWEP      = "sandbox.spawn.swep"
PSALM_PRIV_SPAWN_VEHICLE   = "sandbox.spawn.vehicle"
PSALM_PRIV_SPAWN_EFFECT    = "sandbox.spawn.effect"
PSALM_PRIV_SPAWN_ITEM      = "sandbox.spawn.item"

-- Prefixes for the privilege families that are generated per registered thing rather than declared by hand.
PSALM_PRIV_PREFIX_COMMAND = "command."
PSALM_PRIV_PREFIX_SECTION = "admin.section."
PSALM_PRIV_PREFIX_FACTION = "role.faction."
PSALM_PRIV_PREFIX_CLASS   = "role.class."

-- Category ids, used to group the editor's privilege grid. The five original ones stay because addons and schemas still declare them; `GetPrivilegeCategory` sorts most privileges into the finer set below by id, so a declared category is only the fallback.
PSALM_PRIV_CATEGORY_GENERAL = "General"
PSALM_PRIV_CATEGORY_COMMAND = "Commands"
PSALM_PRIV_CATEGORY_PANEL   = "Admin Panel"
PSALM_PRIV_CATEGORY_SANDBOX = "Sandbox Tools"
PSALM_PRIV_CATEGORY_ROLES   = "Roles & Whitelists"

PSALM_PRIV_CATEGORY_PRESENCE    = "Staff Presence"
PSALM_PRIV_CATEGORY_CHAT        = "Staff Chat"
PSALM_PRIV_CATEGORY_MODERATION  = "Moderation"
PSALM_PRIV_CATEGORY_CONTROL     = "Teleport & Control"
PSALM_PRIV_CATEGORY_BANS        = "Bans"
PSALM_PRIV_CATEGORY_APPEARANCE  = "Appearance"
PSALM_PRIV_CATEGORY_VITALS      = "Vitals & Needs"
PSALM_PRIV_CATEGORY_INVENTORY   = "Inventory & Items"
PSALM_PRIV_CATEGORY_ECONOMY     = "Economy"
PSALM_PRIV_CATEGORY_PROGRESSION = "Progression"
PSALM_PRIV_CATEGORY_STAFF       = "Staff Management"
PSALM_PRIV_CATEGORY_WORLD       = "World Editing"
PSALM_PRIV_CATEGORY_SPAWNING    = "Spawning"
PSALM_PRIV_CATEGORY_SERVER      = "Server"
PSALM_PRIV_CATEGORY_SCHEMA      = "Schema"
PSALM_PRIV_CATEGORY_EXTERNAL    = "External"

-- Display order of the categories. Anything not listed sorts after these, alphabetically.
PSALM_PRIV_CATEGORY_ORDER = {
    PSALM_PRIV_CATEGORY_PRESENCE,
    PSALM_PRIV_CATEGORY_CHAT,
    PSALM_PRIV_CATEGORY_MODERATION,
    PSALM_PRIV_CATEGORY_CONTROL,
    PSALM_PRIV_CATEGORY_BANS,
    PSALM_PRIV_CATEGORY_APPEARANCE,
    PSALM_PRIV_CATEGORY_VITALS,
    PSALM_PRIV_CATEGORY_INVENTORY,
    PSALM_PRIV_CATEGORY_ECONOMY,
    PSALM_PRIV_CATEGORY_PROGRESSION,
    PSALM_PRIV_CATEGORY_ROLES,
    PSALM_PRIV_CATEGORY_STAFF,
    PSALM_PRIV_CATEGORY_WORLD,
    PSALM_PRIV_CATEGORY_SPAWNING,
    PSALM_PRIV_CATEGORY_SANDBOX,
    PSALM_PRIV_CATEGORY_SERVER,
    PSALM_PRIV_CATEGORY_SCHEMA,
    PSALM_PRIV_CATEGORY_GENERAL,
    PSALM_PRIV_CATEGORY_PANEL,
    PSALM_PRIV_CATEGORY_COMMAND,
    PSALM_PRIV_CATEGORY_EXTERNAL,
}

-- Exact privilege ids and the category each one is shown under. Checked before the prefixes below; a schema may add its own ids to this table from its config.
PSALM_PRIV_CATEGORY_BY_ID = PSALM_PRIV_CATEGORY_BY_ID or {}

for privilegeID, category in pairs({
    ["general.noclip"]               = PSALM_PRIV_CATEGORY_PRESENCE,
    ["general.observer"]             = PSALM_PRIV_CATEGORY_PRESENCE,
    ["general.esp"]                  = PSALM_PRIV_CATEGORY_PRESENCE,
    ["general.workshopExempt"]       = PSALM_PRIV_CATEGORY_PRESENCE,
    ["general.scoreboardCharacters"] = PSALM_PRIV_CATEGORY_PRESENCE,
    ["admin.access.bypass"]          = PSALM_PRIV_CATEGORY_PRESENCE,
    ["general.management"]           = PSALM_PRIV_CATEGORY_ECONOMY,
    ["general.ignoreImmunity"]       = PSALM_PRIV_CATEGORY_STAFF,
    ["general.reloadLua"]            = PSALM_PRIV_CATEGORY_SERVER,
    ["admin.usergroups.manage"]      = PSALM_PRIV_CATEGORY_STAFF,
    ["admin.usergroups.assign"]      = PSALM_PRIV_CATEGORY_STAFF,
    ["admin.access.toggle"]          = PSALM_PRIV_CATEGORY_STAFF,
    ["admin.section.access"]         = PSALM_PRIV_CATEGORY_STAFF,
    ["admin.section.usergroups"]     = PSALM_PRIV_CATEGORY_STAFF,
    ["admin.section.tickets"]        = PSALM_PRIV_CATEGORY_MODERATION,
    ["admin.section.logs"]           = PSALM_PRIV_CATEGORY_MODERATION,
    ["admin.records.view"]           = PSALM_PRIV_CATEGORY_MODERATION,
    ["admin.tickets.open"]           = PSALM_PRIV_CATEGORY_MODERATION,
    ["storage.admin"]                = PSALM_PRIV_CATEGORY_INVENTORY,
    ["sandbox.spawn.item"]           = PSALM_PRIV_CATEGORY_INVENTORY,
    ["sandbox.spawn.swep"]           = PSALM_PRIV_CATEGORY_INVENTORY,
    ["barber.admin"]                 = PSALM_PRIV_CATEGORY_APPEARANCE,
}) do
    PSALM_PRIV_CATEGORY_BY_ID[privilegeID] = PSALM_PRIV_CATEGORY_BY_ID[privilegeID] or category
end

-- Id prefixes and their category, longest-first so `sandbox.spawn.` wins over `sandbox.`.
PSALM_PRIV_CATEGORY_BY_PREFIX = {
    { "admin.moderation.", PSALM_PRIV_CATEGORY_MODERATION },
    { "admin.anticheat.",  PSALM_PRIV_CATEGORY_SERVER },
    { "admin.physgun.",    PSALM_PRIV_CATEGORY_PRESENCE },
    { "sandbox.spawn.",    PSALM_PRIV_CATEGORY_SPAWNING },
    { "admin.section.",    PSALM_PRIV_CATEGORY_PANEL },
    { "admin.ban.",        PSALM_PRIV_CATEGORY_BANS },
    { "industrial.",       PSALM_PRIV_CATEGORY_SCHEMA },
    { "combine.",          PSALM_PRIV_CATEGORY_SCHEMA },
    { "housing.",          PSALM_PRIV_CATEGORY_SCHEMA },
    { "sandbox.",          PSALM_PRIV_CATEGORY_SANDBOX },
    { "chat.",             PSALM_PRIV_CATEGORY_CHAT },
    { "edit.",             PSALM_PRIV_CATEGORY_WORLD },
    { "role.",             PSALM_PRIV_CATEGORY_ROLES },
}

-- Command names and the category their `command.<name>` privilege is shown under. Commands that answer to a shared privilege, such as `warn` to `admin.moderation.warn`, are sorted by that privilege instead. A schema may add its own commands from its config.
PSALM_PRIV_COMMAND_CATEGORY = PSALM_PRIV_COMMAND_CATEGORY or {}

for category, names in pairs({
    [PSALM_PRIV_CATEGORY_CHAT]        = { "ac", "adminchat", "event", "ptc", "offduty", "onduty" },
    [PSALM_PRIV_CATEGORY_MODERATION]  = { "charkick", "charsetname", "blacklist", "unblacklist", "blacklists" },
    [PSALM_PRIV_CATEGORY_CONTROL]     = { "goto", "bring", "spectate", "freeze", "unfreeze", "slay", "respawn", "extinguish", "ignite", "god", "ungod", "setspeed", "resetbones" },
    [PSALM_PRIV_CATEGORY_APPEARANCE]  = { "setmodel", "setcharmodel", "setskin", "setcharskin", "setscale", "setcolor", "setalpha", "setplayercolor", "setbodygroup", "resetbodygroups", "setmaterial", "resetappearance", "setcharhair", "setcharbeard", "setcharhaircolor", "setchareyecolor", "charhairinfo", "setchargender" },
    [PSALM_PRIV_CATEGORY_VITALS]      = { "sethealth", "setmaxhealth", "setarmor", "setmaxarmor", "setneed", "sethunger", "setthirst", "setrest" },
    [PSALM_PRIV_CATEGORY_INVENTORY]   = { "clearinventory", "clearbackpack", "clearillegal", "giveitem", "takeitem", "invlist", "invcount", "giveequipped", "giveworn", "itemlist", "iteminfo", "giveweapon", "stripweapon", "stripweapons", "giveammo", "stripammo", "storageadmin", "lootablerefresh", "lootableregenerate", "lootablelist" },
    [PSALM_PRIV_CATEGORY_ECONOMY]     = { "setmoney", "givemoney", "takemoney" },
    [PSALM_PRIV_CATEGORY_PROGRESSION] = { "progression", "progressiontracks", "resetprogression", "givefactionxp", "setfactionxp", "setfactionlevel", "givefactionlevel", "takefactionlevel", "givepoints", "takepoints", "setpoints", "setpointtier", "giveskillxp", "setskillxp", "setskilllevel", "resetskill", "skillbooster", "clearskillbooster", "giveskillbonus", "skillinfo" },
    [PSALM_PRIV_CATEGORY_ROLES]       = { "setcharfaction", "setcharclass", "setchardata", "chargetdata", "charsave", "charinfo", "factions", "classes", "grantwhitelist", "revokewhitelist", "whitelists", "passclassrequirements" },
    [PSALM_PRIV_CATEGORY_STAFF]       = { "setgroup", "getgroup", "groupadd", "groupremove", "groupreset", "grouplist", "privilegelist", "privilegeaudit", "grouptier", "groupresetconfig", "groupallow", "groupdeny", "groupclear", "groupimmunity", "accessadd", "accessdeny", "accessremove", "accesslist", "accesscheck", "accesstoggle" },
    [PSALM_PRIV_CATEGORY_SERVER]      = { "actoggle", "acflags", "acexempt", "aclink", "acunlink", "accheck" },
}) do
    for i = 1, #names do
        PSALM_PRIV_COMMAND_CATEGORY[names[i]] = PSALM_PRIV_COMMAND_CATEGORY[names[i]] or category
    end
end

--- The category a privilege is shown under. Read at display time rather than stored, so it does not matter whether a command registered before or after the maps above were filled. Exact ids win, then command names, then id prefixes, then whatever the registration declared.
---@realm shared
---@param privilege table|string A privilege definition or its id.
---@return string category
function Psalm.UG:GetPrivilegeCategory(privilege)
    if ( isstring(privilege) ) then
        privilege = self:GetPrivilege(privilege) or { id = privilege }
    end

    if ( !istable(privilege) or !isstring(privilege.id) ) then return PSALM_PRIV_CATEGORY_GENERAL end

    local privilegeID = privilege.id

    local exact = PSALM_PRIV_CATEGORY_BY_ID[privilegeID]
    if ( isstring(exact) ) then return exact end

    if ( string.StartsWith(privilegeID, PSALM_PRIV_PREFIX_COMMAND) ) then
        local command = PSALM_PRIV_COMMAND_CATEGORY[string.sub(privilegeID, #PSALM_PRIV_PREFIX_COMMAND + 1)]
        if ( isstring(command) ) then return command end
    end

    for i = 1, #PSALM_PRIV_CATEGORY_BY_PREFIX do
        local entry = PSALM_PRIV_CATEGORY_BY_PREFIX[i]
        if ( string.StartsWith(privilegeID, entry[1]) ) then return entry[2] end
    end

    return isstring(privilege.category) and privilege.category or PSALM_PRIV_CATEGORY_GENERAL
end

-- ---------------------------------------------------------------------------
-- Registry
-- ---------------------------------------------------------------------------

--- Registers a privilege. Re-registering an id updates the existing entry in place rather than stacking a duplicate, so a hot reload is harmless.
---@realm shared
---@param privilegeID string Stable id, dot-namespaced by family (e.g. `command.kick`).
---@param definition? table Fields: `name` (display), `description`, `category`, `minAccess` (`user`|`admin`|`superadmin`, default `admin`), `parent` (privilege id a group with no verdict on this one falls back to before `minAccess`), `bHidden` (keep out of the editor grid).
---@return table|nil privilege
function Psalm.UG:RegisterPrivilege(privilegeID, definition)
    if ( !isstring(privilegeID) or privilegeID == "" ) then
        Psalm.Print:Error("Psalm.UG:RegisterPrivilege - privilege id must be a non-empty string")
        return nil
    end

    definition = istable(definition) and definition or {}

    local minAccess = definition.minAccess
    if ( minAccess != PSALM_USERGROUP_ID_USER and minAccess != PSALM_USERGROUP_ID_ADMIN and minAccess != PSALM_USERGROUP_ID_SUPERADMIN ) then
        minAccess = PSALM_USERGROUP_ID_ADMIN
    end

    local privilege = self.privileges[privilegeID] or {}

    privilege.id          = privilegeID
    privilege.name        = isstring(definition.name) and definition.name or privilegeID
    privilege.description = isstring(definition.description) and definition.description or ""
    privilege.category    = isstring(definition.category) and definition.category or PSALM_PRIV_CATEGORY_GENERAL
    privilege.minAccess   = minAccess
    privilege.parent      = ( isstring(definition.parent) and definition.parent != "" and definition.parent != privilegeID ) and definition.parent or nil
    privilege.bHidden     = definition.bHidden == true

    self.privileges[privilegeID] = privilege

    if ( istable(CAMI) and isfunction(CAMI.RegisterPrivilege) ) then
        CAMI.RegisterPrivilege({
            Name        = privilegeID,
            MinAccess   = minAccess,
            Description = privilege.description,
        })
    end

    return privilege
end

--- Looks up a privilege definition.
---@realm shared
---@param privilegeID string
---@return table|nil privilege
function Psalm.UG:GetPrivilege(privilegeID)
    if ( !isstring(privilegeID) ) then return nil end

    return self.privileges[privilegeID]
end

--- Every registered privilege as an array, ordered by category then display name, so the editor grid renders the same way every time.
---@realm shared
---@param bIncludeHidden? boolean Include privileges flagged `bHidden`.
---@return table privileges
function Psalm.UG:GetPrivileges(bIncludeHidden)
    local order = {}
    for i = 1, #PSALM_PRIV_CATEGORY_ORDER do
        order[PSALM_PRIV_CATEGORY_ORDER[i]] = i
    end

    local privileges = {}
    for _, privilege in pairs(self.privileges) do
        if ( privilege.bHidden and !bIncludeHidden ) then continue end

        privileges[#privileges + 1] = privilege
    end

    local categories = {}
    for i = 1, #privileges do
        categories[privileges[i]] = self:GetPrivilegeCategory(privileges[i])
    end

    table.sort(privileges, function(a, b)
        local categoryA, categoryB = categories[a], categories[b]
        local rankA = order[categoryA] or ( #PSALM_PRIV_CATEGORY_ORDER + 1 )
        local rankB = order[categoryB] or ( #PSALM_PRIV_CATEGORY_ORDER + 1 )

        if ( rankA != rankB ) then return rankA < rankB end
        if ( categoryA != categoryB ) then return categoryA < categoryB end

        return a.name < b.name
    end)

    return privileges
end

--- Whether a string names a registered privilege. Wildcards are accepted too, because an allow/deny set may legitimately hold `command.*`.
---@realm shared
---@param privilegeID any
---@return boolean bValid
function Psalm.UG:IsValidPrivilege(privilegeID)
    if ( !isstring(privilegeID) or privilegeID == "" ) then return false end
    if ( string.sub(privilegeID, -1) == "*" ) then return true end

    return self.privileges[privilegeID] != nil
end

-- ---------------------------------------------------------------------------
-- The framework's own catalog
-- ---------------------------------------------------------------------------

local FRAMEWORK_PRIVILEGES = {
    { id = PSALM_PRIV_MANAGE_USERGROUPS, name = "Manage Usergroups",   category = PSALM_PRIV_CATEGORY_PANEL, minAccess = "superadmin", description = "Create, edit and delete usergroups and their privileges." },
    { id = PSALM_PRIV_ASSIGN_USERGROUPS, name = "Assign Usergroups",   category = PSALM_PRIV_CATEGORY_PANEL, description = "Move players into a usergroup, online or offline." },

    { id = PSALM_PRIV_MANAGEMENT,       name = "Management",           category = PSALM_PRIV_CATEGORY_GENERAL, minAccess = "superadmin", description = "Change what characters own, earn and may play: items, weapons, money, points, experience, levels, needs and role access. Every privilege of that kind falls back to this one." },
    { id = PSALM_PRIV_IGNORE_IMMUNITY,  name = "Ignore Immunity",      category = PSALM_PRIV_CATEGORY_GENERAL, minAccess = "superadmin", description = "Act on players regardless of their group's immunity." },
    { id = PSALM_PRIV_NOCLIP,           name = "Noclip",               category = PSALM_PRIV_CATEGORY_GENERAL, description = "Toggle noclip." },
    { id = PSALM_PRIV_OBSERVER,         name = "Observer Mode",        category = PSALM_PRIV_CATEGORY_GENERAL, description = "Noclip conceals you: invisible, non-solid, silent and untransmitted. Also decides who can see other observers." },
    { id = PSALM_PRIV_ESP,              name = "Observer ESP",         category = PSALM_PRIV_CATEGORY_GENERAL, description = "See the world overlay while observing, and the settings that configure it." },
    { id = PSALM_PRIV_ESP_INCOGNITO,    name = "Incognito ESP",        category = PSALM_PRIV_CATEGORY_GENERAL, description = "Hide your presence from the ESP overlay." },
    { id = PSALM_PRIV_RELOAD_LUA,       name = "Reload Lua",           category = PSALM_PRIV_CATEGORY_GENERAL, minAccess = "superadmin", description = "Trigger a full Lua hot reload." },
    { id = PSALM_PRIV_WORKSHOP_EXEMPT,  name = "Workshop Exempt",      category = PSALM_PRIV_CATEGORY_GENERAL, description = "Skip the workshop content check on join." },
    { id = PSALM_PRIV_CHAT_ADMIN,       name = "Admin Chat",           category = PSALM_PRIV_CATEGORY_GENERAL, description = "Read and write the staff chat channel." },
    { id = PSALM_PRIV_CHAT_EVENT,       name = "Event Broadcast",      category = PSALM_PRIV_CATEGORY_GENERAL, description = "Send /event announcements that every player sees." },
    { id = PSALM_PRIV_CHAT_BYPASS_OOC,  name = "Bypass OOC Cooldown",  category = PSALM_PRIV_CATEGORY_GENERAL, description = "Ignore the out-of-character chat cooldown." },
    { id = PSALM_PRIV_CHAT_BYPASS_SPAM, name = "Bypass Spam Filter",   category = PSALM_PRIV_CATEGORY_GENERAL, description = "Ignore the chat spam-point mute." },
    { id = PSALM_PRIV_SCOREBOARD_CHARACTERS, name = "Scoreboard Characters", category = PSALM_PRIV_CATEGORY_GENERAL, description = "Hold Alt on the scoreboard to see each player's character model, name and faction instead of their Steam identity." },
    { id = PSALM_PRIV_STORAGE_ADMIN,    name = "Manage Storage",       category = PSALM_PRIV_CATEGORY_GENERAL, minAccess = "superadmin", parent = PSALM_PRIV_MANAGEMENT, description = "Open and edit any storage container." },

    { id = PSALM_PRIV_EDIT_ZONES,       name = "Edit Zones",           category = PSALM_PRIV_CATEGORY_PANEL, description = "Use the zone editor." },
    { id = PSALM_PRIV_EDIT_DIRECTOR,    name = "Edit Director",        category = PSALM_PRIV_CATEGORY_PANEL, description = "Use the cinematic director editor." },
    { id = PSALM_PRIV_EDIT_NPCS,        name = "Edit NPCs",            category = PSALM_PRIV_CATEGORY_PANEL, description = "Use the NPC editor." },
    { id = PSALM_PRIV_EDIT_SPAWNS,      name = "Edit Spawn Points",    category = PSALM_PRIV_CATEGORY_PANEL, description = "Use the spawn point editor." },
    { id = PSALM_PRIV_EDIT_QUIZ,        name = "Start Quizzes",        category = PSALM_PRIV_CATEGORY_PANEL, description = "Force a quiz to start." },
    { id = PSALM_PRIV_EDIT_BUILDER,     name = "Build Mode",           category = PSALM_PRIV_CATEGORY_PANEL, description = "Author the live map layout, groups, prefabs and event layers." },

    { id = PSALM_PRIV_SPAWNMENU,        name = "Spawn Menu",           category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Open the Sandbox spawn menu." },
    { id = PSALM_PRIV_CONTEXTMENU,      name = "Context Menu",         category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Open the Sandbox context menu." },
    { id = PSALM_PRIV_TOOLGUN,          name = "Tool Gun",             category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Carry and fire the tool gun. Which tools are usable is set per group." },
    { id = PSALM_PRIV_PHYSGUN,          name = "Physics Gun",          category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Pick entities up with the physics gun." },
    { id = PSALM_PRIV_GRAVGUN,          name = "Gravity Gun",          category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Pick up and punt entities with the gravity gun." },
    { id = PSALM_PRIV_PROPERTY,         name = "Entity Properties",    category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Apply context-menu properties to entities." },
    { id = PSALM_PRIV_DRIVE,            name = "Drive Entities",       category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Possess an entity with the drive tool." },
    { id = PSALM_PRIV_EDIT_VARIABLE,    name = "Edit Entity Variables", category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Change editable variables on entities." },
    { id = PSALM_PRIV_SPAWN_PROP,       name = "Spawn Props",          category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Spawn props and models." },
    { id = PSALM_PRIV_SPAWN_RAGDOLL,    name = "Spawn Ragdolls",       category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Spawn ragdolls." },
    { id = PSALM_PRIV_SPAWN_NPC,        name = "Spawn NPCs",           category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Spawn NPCs." },
    { id = PSALM_PRIV_SPAWN_SENT,       name = "Spawn Entities",       category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Spawn scripted entities." },
    { id = PSALM_PRIV_SPAWN_SWEP,       name = "Spawn Weapons",        category = PSALM_PRIV_CATEGORY_SANDBOX, minAccess = "superadmin", parent = PSALM_PRIV_MANAGEMENT, description = "Spawn and give scripted weapons." },
    { id = PSALM_PRIV_SPAWN_VEHICLE,    name = "Spawn Vehicles",       category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Spawn vehicles." },
    { id = PSALM_PRIV_SPAWN_EFFECT,     name = "Spawn Effects",        category = PSALM_PRIV_CATEGORY_SANDBOX, description = "Spawn effects." },
    { id = PSALM_PRIV_SPAWN_ITEM,       name = "Spawn Items",          category = PSALM_PRIV_CATEGORY_SANDBOX, minAccess = "superadmin", parent = PSALM_PRIV_MANAGEMENT, description = "Spawn and give inventory items." },
}

for i = 1, #FRAMEWORK_PRIVILEGES do
    local privilege = FRAMEWORK_PRIVILEGES[i]
    Psalm.UG:RegisterPrivilege(privilege.id, privilege)
end
