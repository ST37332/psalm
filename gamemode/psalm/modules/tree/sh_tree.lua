Psalm.Tree = Psalm.Tree or {}

Psalm.Tree.Trees          = Psalm.Tree.Trees or {}
Psalm.Tree.Nodes          = Psalm.Tree.Nodes or {}
Psalm.Tree.NodeOrder      = Psalm.Tree.NodeOrder or {}
Psalm.Tree.ClientUnlocked = Psalm.Tree.ClientUnlocked or {}
Psalm.Tree.PendingLinks   = Psalm.Tree.PendingLinks or {}
Psalm.Tree._treeCounter   = Psalm.Tree._treeCounter or 0

Psalm.Tree.STATE_LOCKED    = 0
Psalm.Tree.STATE_AVAILABLE = 1
Psalm.Tree.STATE_UNLOCKED  = 2
Psalm.Tree.STATE_BLOCKED   = 3

----------------------------------------------------------------
-- Tree's
----------------------------------------------------------------

--[[
    Psalm.Tree.RegisterTree({
        id    = "magic",
        name  = "Магия",
        icon  = "materials/icons/magic.png", -- optional
        color = Color(150, 80, 255),          -- optional, для таба
        order = 2,                            -- optional (иначе по порядку регистрации)
    })
]]
function Psalm.Tree.RegisterTree(data)
    if type(data) ~= "table" or type(data.id) ~= "string" then
        return false, "invalid tree"
    end
    if Psalm.Tree.Trees[data.id] then
        return false, "tree already registered: " .. data.id
    end

    Psalm.Tree._treeCounter = Psalm.Tree._treeCounter + 1
    data.name  = data.name  or data.id
    data.icon  = data.icon  or ""
    data.color = data.color or Color(0, 150, 255)
    data.order = data.order or Psalm.Tree._treeCounter

    Psalm.Tree.Trees[data.id] = data
    return true
end

function Psalm.Tree.GetTree(id) return Psalm.Tree.Trees[id] end

function Psalm.Tree.GetTrees()
    local list = {}
    for _, t in pairs(Psalm.Tree.Trees) do table.insert(list, t) end
    table.sort(list, function(a, b) return (a.order or 0) < (b.order or 0) end)
    return list
end

function Psalm.Tree.GetNodesInTree(treeId)
    local out = {}
    for _, id in ipairs(Psalm.Tree.NodeOrder) do
        if Psalm.Tree.Nodes[id].tree == treeId then
            table.insert(out, id)
        end
    end
    return out
end

----------------------------------------------------------------
-- Nodes
----------------------------------------------------------------

local function TryLinkExclusive(aId, bId)
    local a, b = Psalm.Tree.Nodes[aId], Psalm.Tree.Nodes[bId]
    if not a or not b then return false end
    a.mutually_exclusive = a.mutually_exclusive or {}
    b.mutually_exclusive = b.mutually_exclusive or {}
    if not table.HasValue(a.mutually_exclusive, bId) then
        table.insert(a.mutually_exclusive, bId)
    end
    if not table.HasValue(b.mutually_exclusive, aId) then
        table.insert(b.mutually_exclusive, aId)
    end
    return true
end

--[[
    Psalm.Tree.RegisterNode({
        tree               = "magic",       -- required (auto-creates "default" if not specified)
        id                 = "magic_base",  -- GLOBALLY unique
        name               = "...",
        description        = "...",
        icon               = "path.png",
        pos                = { x = 0, y = 0 },
        cost               = 1,
        prerequisites      = { "root" },
        prerequisites_any  = {},
        mutually_exclusive = { "other_id" }, -- you can link to a node in another tree.
        effects            = { "+15% маны", { text = "...", color = Color(...) } },
        canUnlock          = function(ply) return true end,
        onUnlock           = function(ply) end,
        hidden             = false,
    })
]]
function Psalm.Tree.RegisterNode(data)
    if type(data) ~= "table" or type(data.id) ~= "string" then
        return false, "invalid node"
    end
    if Psalm.Tree.Nodes[data.id] then
        return false, "node already registered: " .. data.id
    end

    data.tree = data.tree or "default"
    if not Psalm.Tree.Trees[data.tree] then
        if data.tree == "default" then
            Psalm.Tree.RegisterTree({ id = "default", name = "Default" })
        else
            return false, "unknown tree: " .. data.tree
        end
    end

    data.name               = data.name or data.id
    data.description        = data.description or ""
    data.pos                = data.pos or { x = 0, y = 0 }
    data.cost               = data.cost or 0
    data.hidden             = data.hidden or false
    data.prerequisites      = data.prerequisites or {}
    data.prerequisites_any  = data.prerequisites_any or {}
    data.mutually_exclusive = data.mutually_exclusive or {}
    data.effects            = data.effects or {}

    Psalm.Tree.Nodes[data.id] = data
    table.insert(Psalm.Tree.NodeOrder, data.id)

    for i = #Psalm.Tree.PendingLinks, 1, -1 do
        local pair = Psalm.Tree.PendingLinks[i]
        if pair[1] == data.id or pair[2] == data.id then
            if TryLinkExclusive(pair[1], pair[2]) then
                table.remove(Psalm.Tree.PendingLinks, i)
            end
        end
    end
    for _, exId in ipairs(data.mutually_exclusive) do
        if Psalm.Tree.Nodes[exId] then
            TryLinkExclusive(data.id, exId)
        else
            table.insert(Psalm.Tree.PendingLinks, { data.id, exId })
        end
    end

    if SERVER then hook.Run("Psalm.Tree.OnNodeRegistered", data) end
    return true
end

function Psalm.Tree.GetNode(id) return Psalm.Tree.Nodes[id] end
function Psalm.Tree.GetNodes()  return Psalm.Tree.NodeOrder end

function Psalm.Tree.GetUnlocked(ply)
    if SERVER then
        if not IsValid(ply) then return {} end
        return ply.PsTreeUnlocked or {}
    else
        if not IsValid(ply) or ply == LocalPlayer() then
            return Psalm.Tree.ClientUnlocked or {}
        end
        return {}
    end
end

function Psalm.Tree.IsUnlocked(ply, id)
    return Psalm.Tree.GetUnlocked(ply)[id] == true
end

function Psalm.Tree.HasPrereqs(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return false end
    local u = Psalm.Tree.GetUnlocked(ply)
    for _, pre in ipairs(node.prerequisites) do
        if not u[pre] then return false end
    end
    if #node.prerequisites_any > 0 then
        local ok = false
        for _, pre in ipairs(node.prerequisites_any) do
            if u[pre] then ok = true; break end
        end
        if not ok then return false end
    end
    return true
end

function Psalm.Tree.GetMissingPrereqs(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return {} end
    local u, missing = Psalm.Tree.GetUnlocked(ply), {}
    for _, pre in ipairs(node.prerequisites) do
        if not u[pre] then table.insert(missing, pre) end
    end
    return missing
end

function Psalm.Tree.IsBlocked(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return false end
    local u = Psalm.Tree.GetUnlocked(ply)
    for _, other in ipairs(node.mutually_exclusive) do
        if u[other] then return true end
    end
    return false
end

function Psalm.Tree.GetBlockingNode(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return nil end
    local u = Psalm.Tree.GetUnlocked(ply)
    for _, other in ipairs(node.mutually_exclusive) do
        if u[other] then return other end
    end
    return nil
end

function Psalm.Tree.GetState(ply, id)
    if not Psalm.Tree.Nodes[id]    then return Psalm.Tree.STATE_LOCKED end
    if Psalm.Tree.IsUnlocked(ply, id) then return Psalm.Tree.STATE_UNLOCKED end
    if Psalm.Tree.IsBlocked(ply, id)  then return Psalm.Tree.STATE_BLOCKED  end
    if Psalm.Tree.HasPrereqs(ply, id) then return Psalm.Tree.STATE_AVAILABLE end
    return Psalm.Tree.STATE_LOCKED
end

function Psalm.Tree.IsVisible(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return false end
    if not node.hidden then return true end
    local state = Psalm.Tree.GetState(ply, id)
    if state ~= Psalm.Tree.STATE_LOCKED then return true end
    local u = Psalm.Tree.GetUnlocked(ply)
    for _, pre in ipairs(node.prerequisites) do
        if u[pre] then return true end
    end
    return false
end

function Psalm.Tree.Validate()
    local errors = {}
    for id, node in pairs(Psalm.Tree.Nodes) do
        if not Psalm.Tree.Trees[node.tree] then
            table.insert(errors, ("'%s' -> unknown tree '%s'"):format(id, node.tree))
        end
        for _, pre in ipairs(node.prerequisites) do
            if not Psalm.Tree.Nodes[pre] then
                table.insert(errors, ("'%s' -> missing prerequisite '%s'"):format(id, pre))
            end
        end
        for _, pre in ipairs(node.prerequisites_any) do
            if not Psalm.Tree.Nodes[pre] then
                table.insert(errors, ("'%s' -> missing OR-prerequisite '%s'"):format(id, pre))
            end
        end
        for _, ex in ipairs(node.mutually_exclusive) do
            if not Psalm.Tree.Nodes[ex] then
                table.insert(errors, ("'%s' -> missing exclusive node '%s'"):format(id, ex))
            end
        end
    end
    return errors
end