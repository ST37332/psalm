Psalm = Psalm or {}
Psalm.Tree = Psalm.Tree or {}

local Tree = Psalm.Tree

Tree.Trees          = Tree.Trees or {}
Tree.PointTypes     = Tree.PointTypes or {}
Tree.Branches       = Tree.Branches or {}
Tree.Nodes          = Tree.Nodes or {}
Tree.NodeOrder      = Tree.NodeOrder or {}
Tree.ClientUnlocked = Tree.ClientUnlocked or {}
Tree.ClientPoints = Tree.ClientPoints or {}
Tree.ClientSnapshot = Tree.ClientSnapshot or {version = 0, unlocked = Tree.ClientUnlocked, points = Tree.ClientPoints}
Tree.PendingLinks   = Tree.PendingLinks or {}
Tree._treeCounter   = Tree._treeCounter or 0
Tree._branchCounter = Tree._branchCounter or 0
Tree._snapshotVersion = Tree._snapshotVersion or 0

Tree.STATE_LOCKED       = 0
Tree.STATE_AVAILABLE    = 1
Tree.STATE_UNLOCKED     = 2
Tree.STATE_BLOCKED      = 3
Tree.STATE_NO_POINTS    = 4

local NODE_W, NODE_H = 190, 100
local NODE_Y_SPACING = 140
local NODE_X_SPACING = NODE_W * 1.25
local BRANCH_GAP = 120

local function contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then return true end
    end
    return false
end

local function copyList(list)
    local out = {}
    for _, value in ipairs(list or {}) do out[#out + 1] = value end
    return out
end

local function copyState(state)
    local out = {}
    for id, value in pairs(state or {}) do
        if value == true then out[id] = true end
    end
    return out
end

local function sortedValues(source, comparator)
    local out = {}
    for _, value in pairs(source) do out[#out + 1] = value end
    table.sort(out, comparator)
    return out
end

function Tree.RegisterPoints(data)
    if type(data) ~= "table" or type(data.id) ~= "string" or data.id == "" then
        return false, "invalid point type"
    end
    if Tree.PointTypes[data.id] then return false, "point type already registered: " .. data.id end

    data.name = data.name or data.id
    data.color = data.color or Color(160, 160, 160)
    Tree.PointTypes[data.id] = data
    return true
end

function Tree.GetPointsType(id) return Tree.PointTypes[id] end
Tree.RegisterPointType = Tree.RegisterPoints
Tree.GetPointType = Tree.GetPointsType

function Tree.RegisterTree(data)
    if type(data) ~= "table" or type(data.id) ~= "string" or data.id == "" then
        return false, "invalid tree"
    end
    if Tree.Trees[data.id] then return false, "tree already registered: " .. data.id end

    local pointType = data.points or data.pointType or data.pointsId
    if type(pointType) == "table" then pointType = pointType.id end
    if pointType ~= nil and (type(pointType) ~= "string" or not Tree.PointTypes[pointType]) then
        return false, "unknown point type for tree: " .. tostring(pointType)
    end

    Tree._treeCounter = Tree._treeCounter + 1
    data.name = data.name or data.id
    data.icon = data.icon or ""
    data.color = data.color or Color(0, 150, 255)
    data.points = pointType
    data.startingPoints = math.max(0, math.floor(tonumber(data.startingPoints) or 0))
    data.branches = data.branches or {}
    data.order = data.order or Tree._treeCounter
    data.nodes = data.nodes or {}
    Tree.Trees[data.id] = data
    return true
end

function Tree.GetTree(id) return Tree.Trees[id] end
function Tree.GetTrees()
    return sortedValues(Tree.Trees, function(a, b)
        if (a.order or 0) == (b.order or 0) then return a.id < b.id end
        return (a.order or 0) < (b.order or 0)
    end)
end

function Tree.RegisterBranch(data)
    if type(data) ~= "table" or type(data.id) ~= "string" or data.id == "" then
        return false, "invalid branch"
    end
    if Tree.Branches[data.id] then return false, "branch already registered: " .. data.id end
    local tree = Tree.Trees[data.tree]
    if not tree then return false, "unknown tree for branch: " .. tostring(data.tree) end

    Tree._branchCounter = Tree._branchCounter + 1
    data.tree = tree.id
    data.name = data.name or data.id
    data.color = data.color or tree.color or Color(150, 150, 150)
    data.order = data.order or Tree._branchCounter
    data.nodes = data.nodes or {}
    Tree.Branches[data.id] = data
    tree.branches[#tree.branches + 1] = data.id
    return true
end

function Tree.GetBranch(id) return Tree.Branches[id] end
function Tree.GetBranchesInTree(treeId)
    local tree = Tree.Trees[treeId]
    if not tree then return {} end
    local out = {}
    for _, id in ipairs(tree.branches or {}) do
        if Tree.Branches[id] then out[#out + 1] = Tree.Branches[id] end
    end
    table.sort(out, function(a, b)
        if (a.order or 0) == (b.order or 0) then return a.id < b.id end
        return (a.order or 0) < (b.order or 0)
    end)
    return out
end

function Tree.GetNodesInBranch(branchId)
    local branch = Tree.Branches[branchId]
    if not branch then return {} end
    local out = {}
    for _, id in ipairs(branch.nodes or {}) do
        if Tree.Nodes[id] then out[#out + 1] = id end
    end
    return out
end

local function rebuildTreeLayout(treeId)
    local branches = Tree.GetBranchesInTree(treeId)
    local tree = Tree.Trees[treeId]
    if not tree then return end
    local relPos, bounds = {}, {}

    for _, branch in ipairs(branches) do
        local ids = Tree.GetNodesInBranch(branch.id)
        local depth, visiting = {}, {}
        local function getDepth(id)
            if depth[id] ~= nil then return depth[id] end
            if visiting[id] then return 0 end
            visiting[id] = true
            local value = 0
            local node = Tree.Nodes[id]
            local parents = {}
            for _, pre in ipairs(node.prerequisites) do parents[#parents + 1] = pre end
            for _, pre in ipairs(node.prerequisites_any) do parents[#parents + 1] = pre end
            for _, pre in ipairs(parents) do
                local parent = Tree.Nodes[pre]
                if parent and parent.branch == branch.id then
                    value = math.max(value, getDepth(pre) + 1)
                end
            end
            visiting[id] = nil
            depth[id] = value
            return value
        end

        local layers, maxDepth = {}, 0
        for _, id in ipairs(ids) do
            local d = getDepth(id)
            layers[d] = layers[d] or {}
            layers[d][#layers[d] + 1] = id
            maxDepth = math.max(maxDepth, d)
        end
        local xPos, registration = {}, {}
        for index, id in ipairs(Tree.NodeOrder) do registration[id] = index end
        local function barycenter(id)
            local node, total, count = Tree.Nodes[id], 0, 0
            for _, pre in ipairs(node.prerequisites) do
                if xPos[pre] then total, count = total + xPos[pre], count + 1 end
            end
            for _, pre in ipairs(node.prerequisites_any) do
                if xPos[pre] then total, count = total + xPos[pre], count + 1 end
            end
            return count > 0 and total / count or 0
        end
        for d = 0, maxDepth do
            local layer = layers[d]
            if layer then
                table.sort(layer, function(a, b)
                    local aa, bb = barycenter(a), barycenter(b)
                    if math.abs(aa - bb) > 0.01 then return aa < bb end
                    return (registration[a] or 0) < (registration[b] or 0)
                end)
                for index, id in ipairs(layer) do
                    xPos[id] = (index - (#layer + 1) / 2) * NODE_X_SPACING
                end
            end
        end
        local minX, maxX = math.huge, -math.huge
        for _, id in ipairs(ids) do
            local x, y = xPos[id] or 0, (depth[id] or 0) * NODE_Y_SPACING
            relPos[id] = {x = x, y = y}
            minX, maxX = math.min(minX, x - NODE_W * 0.5), math.max(maxX, x + NODE_W * 0.5)
        end
        if minX == math.huge then minX, maxX = 0, 0 end
        bounds[branch.id] = {minX = minX, maxX = maxX}
    end

    local cursor, offsets = 0, {}
    for _, branch in ipairs(branches) do
        local bound = bounds[branch.id]
        offsets[branch.id] = cursor - bound.minX
        cursor = cursor + bound.maxX - bound.minX + BRANCH_GAP
    end
    local center = -(cursor - BRANCH_GAP) * 0.5
    for _, branch in ipairs(branches) do
        local bound = bounds[branch.id]
        local offset = (offsets[branch.id] or 0) + center
        branch._bounds = {
            minX = bound.minX + offset, maxX = bound.maxX + offset,
            centerX = (bound.minX + bound.maxX) * 0.5 + offset,
        }
        for _, id in ipairs(Tree.GetNodesInBranch(branch.id)) do
            local position = relPos[id]
            if position then Tree.Nodes[id].pos = {x = position.x + offset, y = position.y} end
        end
    end
end

function Tree.RebuildTreeLayout(treeId) rebuildTreeLayout(treeId) end
function Tree.RebuildLayout() for id in pairs(Tree.Trees) do rebuildTreeLayout(id) end end

local function linkExclusive(aId, bId)
    local a, b = Tree.Nodes[aId], Tree.Nodes[bId]
    if not a or not b then return false end
    if not contains(a.mutually_exclusive, bId) then a.mutually_exclusive[#a.mutually_exclusive + 1] = bId end
    if not contains(b.mutually_exclusive, aId) then b.mutually_exclusive[#b.mutually_exclusive + 1] = aId end
    return true
end

function Tree.RegisterNode(data)
    if type(data) ~= "table" or type(data.id) ~= "string" or data.id == "" then return false, "invalid node" end
    if Tree.Nodes[data.id] then return false, "node already registered: " .. data.id end
    local branchId = data.branch or data.tree
    if not branchId then return false, "branch not specified" end
    if not Tree.Branches[branchId] then
        local tree = Tree.Trees[branchId]
        if not tree then return false, "unknown branch: " .. tostring(branchId) end
        branchId = branchId .. "_default"
        if not Tree.Branches[branchId] then
            local ok, err = Tree.RegisterBranch({id = branchId, tree = tree.id, name = tree.name, color = tree.color, order = 1})
            if not ok then return false, err end
        end
    end
    local branch = Tree.Branches[branchId]
    data.branch, data.tree = branchId, branch.tree
    data.name = data.name or data.id
    data.description = data.description or ""
    data.default = data.default == true
    data.cost = tonumber(data.cost) or 0
    if data.cost < 0 then return false, "node cost cannot be negative: " .. data.id end
    data.OnReceipt = data.OnReceipt or data.onUnlock
    data.onUnlock = data.OnReceipt
    data.OnRestore = data.OnRestore or data.onRestore
    data.hidden = data.hidden == true
    data.pos = data.pos or {x = 0, y = 0}
    data.prerequisites = copyList(data.prerequisites)
    data.prerequisites_any = copyList(data.prerequisites_any)
    data.mutually_exclusive = copyList(data.mutually_exclusive)
    data.effects = data.effects or {}
    if data.default then
        for _, id in ipairs(branch.nodes) do
            if Tree.Nodes[id] and Tree.Nodes[id].default then return false, "branch already has default: " .. id end
        end
        data.cost = 0
    end

    Tree.Nodes[data.id] = data
    Tree.NodeOrder[#Tree.NodeOrder + 1] = data.id
    branch.nodes[#branch.nodes + 1] = data.id
    branch.tree = branch.tree
    local tree = Tree.Trees[branch.tree]
    tree.nodes[#tree.nodes + 1] = data.id

    for index = #Tree.PendingLinks, 1, -1 do
        local pair = Tree.PendingLinks[index]
        if pair[1] == data.id or pair[2] == data.id then
            if linkExclusive(pair[1], pair[2]) then table.remove(Tree.PendingLinks, index) end
        end
    end
    for _, other in ipairs(data.mutually_exclusive) do
        if Tree.Nodes[other] then linkExclusive(data.id, other)
        else Tree.PendingLinks[#Tree.PendingLinks + 1] = {data.id, other} end
    end
    rebuildTreeLayout(data.tree)
    if SERVER then hook.Run("Psalm.Tree.OnNodeRegistered", data) end
    return true
end

function Tree.GetNode(id) return Tree.Nodes[id] end
function Tree.GetNodes() return Tree.NodeOrder end

function Tree.GetUnlocked(ply)
    if SERVER then
        if not IsValid(ply) then return {} end
        ply.PsTreeUnlocked = ply.PsTreeUnlocked or {}
        return ply.PsTreeUnlocked
    end
    return Tree.ClientUnlocked or {}
end

function Tree.GetPoints(ply, pointType)
    if not pointType then return 0 end
    if SERVER then
        if not IsValid(ply) then return 0 end
        ply.PsTreePoints = ply.PsTreePoints or {}
        return tonumber(ply.PsTreePoints[pointType]) or 0
    end
    return tonumber(Tree.ClientPoints[pointType]) or 0
end

function Tree.GetTreePoints(ply, treeId)
    local tree = Tree.Trees[treeId]
    return tree and Tree.GetPoints(ply, tree.points) or 0
end

function Tree.CanAfford(ply, nodeId)
    local node = Tree.Nodes[nodeId]
    if not node or node.cost <= 0 then return true end
    local tree = Tree.Trees[node.tree]
    if not tree or not tree.points then return true end
    return Tree.GetPoints(ply, tree.points) >= node.cost
end

function Tree.IsUnlocked(ply, id)
    local node = Tree.Nodes[id]
    if node and node.default then return true end
    return Tree.GetUnlocked(ply)[id] == true
end

function Tree.HasPrereqs(ply, id)
    local node = Tree.Nodes[id]
    if not node then return false end
    if node.default then return true end
    for _, pre in ipairs(node.prerequisites) do
        if not Tree.IsUnlocked(ply, pre) then return false end
    end
    if #node.prerequisites_any > 0 then
        for _, pre in ipairs(node.prerequisites_any) do
            if Tree.IsUnlocked(ply, pre) then return true end
        end
        return false
    end
    return true
end

function Tree.GetMissingPrereqs(ply, id)
    local node = Tree.Nodes[id]
    if not node then return {} end
    local missing = {}
    for _, pre in ipairs(node.prerequisites) do
        if not Tree.IsUnlocked(ply, pre) then missing[#missing + 1] = pre end
    end
    if #node.prerequisites_any > 0 then
        local satisfied = false
        for _, pre in ipairs(node.prerequisites_any) do
            if Tree.IsUnlocked(ply, pre) then satisfied = true break end
        end
        if not satisfied then
            for _, pre in ipairs(node.prerequisites_any) do missing[#missing + 1] = pre end
        end
    end
    return missing
end

function Tree.IsBlocked(ply, id)
    local node = Tree.Nodes[id]
    if not node or node.default then return false end
    for _, other in ipairs(node.mutually_exclusive) do
        if Tree.IsUnlocked(ply, other) then return true end
    end
    return false
end

function Tree.GetBlockingNode(ply, id)
    local node = Tree.Nodes[id]
    if not node then return nil end
    for _, other in ipairs(node.mutually_exclusive) do
        if Tree.IsUnlocked(ply, other) then return other end
    end
end

function Tree.GetState(ply, id)
    local node = Tree.Nodes[id]
    if not node then return Tree.STATE_LOCKED end
    if Tree.IsUnlocked(ply, id) then return Tree.STATE_UNLOCKED end
    if Tree.IsBlocked(ply, id) then return Tree.STATE_BLOCKED end
    if not Tree.HasPrereqs(ply, id) then return Tree.STATE_LOCKED end
    if not Tree.CanAfford(ply, id) then return Tree.STATE_NO_POINTS end
    return Tree.STATE_AVAILABLE
end

function Tree.IsVisible(ply, id)
    local node = Tree.Nodes[id]
    if not node then return false end
    if not node.hidden then return true end
    if Tree.GetState(ply, id) ~= Tree.STATE_LOCKED then return true end
    for _, pre in ipairs(node.prerequisites) do
        if Tree.IsUnlocked(ply, pre) then return true end
    end
    return false
end

function Tree.Snapshot(ply)
    local points = {}
    if SERVER and IsValid(ply) then
        for id in pairs(Tree.PointTypes) do points[id] = Tree.GetPoints(ply, id) end
    elseif not SERVER then
        for id, value in pairs(Tree.ClientPoints) do points[id] = value end
    end
    return {
        version = Tree._snapshotVersion,
        unlocked = copyState(Tree.GetUnlocked(ply)),
        points = points,
    }
end

function Tree.Validate()
    local errors = {}
    for id, node in pairs(Tree.Nodes) do
        if not Tree.Branches[node.branch] then errors[#errors + 1] = ("'%s' -> unknown branch '%s'"):format(id, node.branch) end
        for _, pre in ipairs(node.prerequisites) do
            if not Tree.Nodes[pre] then errors[#errors + 1] = ("'%s' -> missing prerequisite '%s'"):format(id, pre) end
            if pre == id then errors[#errors + 1] = ("'%s' -> prerequisite cycle"):format(id) end
        end
        for _, pre in ipairs(node.prerequisites_any) do
            if not Tree.Nodes[pre] then errors[#errors + 1] = ("'%s' -> missing OR-prerequisite '%s'"):format(id, pre) end
            if pre == id then errors[#errors + 1] = ("'%s' -> OR prerequisite cycle"):format(id) end
        end
        for _, ex in ipairs(node.mutually_exclusive) do
            if not Tree.Nodes[ex] then errors[#errors + 1] = ("'%s' -> missing exclusive node '%s'"):format(id, ex) end
        end
    end
    for _, branch in pairs(Tree.Branches) do
        local hasDefault = false
        for _, id in ipairs(branch.nodes) do
            if Tree.Nodes[id] and Tree.Nodes[id].default then hasDefault = true break end
        end
        if not hasDefault then errors[#errors + 1] = ("branch '%s' has no default node (inaccessible at start)"):format(branch.id) end
    end
    return errors
end

function Tree.TouchState()
    Tree._snapshotVersion = Tree._snapshotVersion + 1
    return Tree._snapshotVersion
end

function Tree.SetStoredState(ply, state)
    if not IsValid(ply) then return false end
    ply.PsTreeUnlocked = copyState(state)
    return true
end
