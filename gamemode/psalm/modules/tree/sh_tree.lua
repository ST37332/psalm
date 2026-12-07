Psalm.Tree = Psalm.Tree or {}

Psalm.Tree.Trees          = Psalm.Tree.Trees or {}
Psalm.Tree.Branches       = Psalm.Tree.Branches or {}
Psalm.Tree.Nodes          = Psalm.Tree.Nodes or {}
Psalm.Tree.NodeOrder      = Psalm.Tree.NodeOrder or {}
Psalm.Tree.ClientUnlocked = Psalm.Tree.ClientUnlocked or {}
Psalm.Tree.PendingLinks   = Psalm.Tree.PendingLinks or {}
Psalm.Tree._treeCounter   = Psalm.Tree._treeCounter or 0
Psalm.Tree._branchCounter = Psalm.Tree._branchCounter or 0

Psalm.Tree.STATE_LOCKED    = 0
Psalm.Tree.STATE_AVAILABLE = 1
Psalm.Tree.STATE_UNLOCKED  = 2
Psalm.Tree.STATE_BLOCKED   = 3

-- Лэйаут
local NODE_W, NODE_H   = 190, 100
local NODE_Y_SPACING   = 140
local NODE_X_SPACING   = NODE_W * 1.25
local BRANCH_GAP       = 120

----------------------------------------------------------------
-- TREES
----------------------------------------------------------------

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

----------------------------------------------------------------
-- BRANCHES
----------------------------------------------------------------

function Psalm.Tree.RegisterBranch(data)
    if type(data) ~= "table" or type(data.id) ~= "string" then
        return false, "invalid branch"
    end
    if Psalm.Tree.Branches[data.id] then
        return false, "branch already registered: " .. data.id
    end
    local tree = Psalm.Tree.Trees[data.tree]
    if not tree then
        return false, "unknown tree for branch: " .. tostring(data.tree)
    end

    Psalm.Tree._branchCounter = Psalm.Tree._branchCounter + 1
    data.name  = data.name  or data.id
    data.color = data.color or tree.color or Color(150, 150, 150)
    data.order = data.order or Psalm.Tree._branchCounter
    data.tree  = tree.id

    Psalm.Tree.Branches[data.id] = data
    return true
end

function Psalm.Tree.GetBranch(id) return Psalm.Tree.Branches[id] end

function Psalm.Tree.GetBranchesInTree(treeId)
    local list = {}
    for _, b in pairs(Psalm.Tree.Branches) do
        if b.tree == treeId then table.insert(list, b) end
    end
    table.sort(list, function(a, b) return (a.order or 0) < (b.order or 0) end)
    return list
end

function Psalm.Tree.GetNodesInBranch(branchId)
    local out = {}
    for _, id in ipairs(Psalm.Tree.NodeOrder) do
        if Psalm.Tree.Nodes[id].branch == branchId then
            table.insert(out, id)
        end
    end
    return out
end

----------------------------------------------------------------
-- LAYOUT
----------------------------------------------------------------

local function CalcBranchLayout(branchId)
    local nodes = Psalm.Tree.GetNodesInBranch(branchId)
    if #nodes == 0 then return {}, {} end

    -- Глубина: максимальная длина пути внутри этого бранча
    local depth, visiting = {}, {}
    local function calcDepth(id)
        if depth[id] ~= nil then return depth[id] end
        if visiting[id] then return 0 end
        visiting[id] = true

        local n = Psalm.Tree.Nodes[id]
        local d = 0
        if not n.default then
            local maxD, hasParent = 0, false
            for _, preId in ipairs(n.prerequisites) do
                local pre = Psalm.Tree.Nodes[preId]
                if pre and pre.branch == branchId then
                    hasParent = true
                    maxD = math.max(maxD, calcDepth(preId) + 1)
                end
            end
            for _, preId in ipairs(n.prerequisites_any) do
                local pre = Psalm.Tree.Nodes[preId]
                if pre and pre.branch == branchId then
                    hasParent = true
                    maxD = math.max(maxD, calcDepth(preId) + 1)
                end
            end
            if hasParent then d = maxD end
        end
        depth[id] = d
        return d
    end
    for _, id in ipairs(nodes) do calcDepth(id) end

    -- Группируем по глубинам
    local layers, maxDepth = {}, 0
    for _, id in ipairs(nodes) do
        local d = depth[id] or 0
        layers[d] = layers[d] or {}
        table.insert(layers[d], id)
        maxDepth = math.max(maxDepth, d)
    end

    -- X: раскладка послойно, сортировка по позиции родителей (барицентр)
    local xPos = {}
    local regIndex = {}
    for i, id in ipairs(Psalm.Tree.NodeOrder) do regIndex[id] = i end

    local function barycenter(n)
        local sum, cnt = 0, 0
        for _, p in ipairs(n.prerequisites) do
            if xPos[p] then sum = sum + xPos[p]; cnt = cnt + 1 end
        end
        for _, p in ipairs(n.prerequisites_any) do
            if xPos[p] then sum = sum + xPos[p]; cnt = cnt + 1 end
        end
        return cnt > 0 and sum / cnt or 0
    end

    for d = 0, maxDepth do
        local layer = layers[d]
        if layer and #layer > 0 then
            table.sort(layer, function(a, b)
                local av = barycenter(Psalm.Tree.Nodes[a])
                local bv = barycenter(Psalm.Tree.Nodes[b])
                if math.abs(av - bv) > 0.01 then return av < bv end
                return (regIndex[a] or 0) < (regIndex[b] or 0)
            end)
            local count = #layer
            for i, id in ipairs(layer) do
                xPos[id] = (i - (count + 1) / 2) * NODE_X_SPACING
            end
        end
    end

    -- Сохраняем относительные координаты
    local rel = {}
    for _, id in ipairs(nodes) do
        rel[id] = {
            rx = xPos[id] or 0,
            ry = (depth[id] or 0) * NODE_Y_SPACING,
        }
    end
    return rel, depth
end

function Psalm.Tree.RebuildTreeLayout(treeId)
    local tree = Psalm.Tree.Trees[treeId]
    if not tree then return end

    local branches = Psalm.Tree.GetBranchesInTree(treeId)
    if #branches == 0 then return end

    -- Относительные позиции + ширины бранчей
    local relPos, branchBounds = {}, {}
    for _, branch in ipairs(branches) do
        local rel = CalcBranchLayout(branch.id)
        local minX, maxX = math.huge, -math.huge
        for id, r in pairs(rel) do
            relPos[id] = r
            minX = math.min(minX, r.rx - NODE_W * 0.5)
            maxX = math.max(maxX, r.rx + NODE_W * 0.5)
        end
        if minX == math.huge then minX, maxX = 0, 0 end
        branchBounds[branch.id] = { minX = minX, maxX = maxX }
    end

    -- Собираем бранчи в один ряд
    local cursorX, branchOffset = 0, {}
    for _, branch in ipairs(branches) do
        local b = branchBounds[branch.id]
        local width = b.maxX - b.minX
        branchOffset[branch.id] = cursorX - b.minX
        cursorX = cursorX + width + BRANCH_GAP
    end

    local totalWidth   = cursorX - BRANCH_GAP
    local centerOffset = -totalWidth * 0.5

    -- Применяем финальные координаты
    for _, branch in ipairs(branches) do
        local bOff = (branchOffset[branch.id] or 0) + centerOffset
        for _, id in ipairs(Psalm.Tree.GetNodesInBranch(branch.id)) do
            local r = relPos[id]
            if r then
                Psalm.Tree.Nodes[id].pos = {
                    x = r.rx + bOff,
                    y = r.ry,
                }
            end
        end
        local b = branchBounds[branch.id]
        branch._bounds = {
            minX    = b.minX + bOff,
            maxX    = b.maxX + bOff,
            centerX = (b.minX + b.maxX) * 0.5 + bOff,
        }
    end
end

function Psalm.Tree.RebuildLayout()
    for id in pairs(Psalm.Tree.Trees) do
        Psalm.Tree.RebuildTreeLayout(id)
    end
end

----------------------------------------------------------------
-- NODES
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
        branch             = "medicine",   -- обязательно (ID бранча)
        id                 = "medicine_root",  -- ГЛОБАЛЬНО уникальный
        name               = "...",
        description        = "...",
        default            = false,        -- true = стартовая нода, cost=0, сразу изучена
        icon               = "path.png",
        cost               = 1,
        prerequisites      = { "..." },    -- AND
        prerequisites_any  = { "..." },    -- OR
        mutually_exclusive = { "..." },
        effects            = { "..." , { text = "...", color = Color(...) } },
        canUnlock          = function(ply) end,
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

    -- Разрешаем branch: должен быть ID бранча. Если передали ID трея — авто-бранч.
    local branchId = data.branch or data.tree
    if not branchId then return false, "branch not specified" end

    if not Psalm.Tree.Branches[branchId] then
        local tree = Psalm.Tree.Trees[branchId]
        if tree then
            -- Если "branch" указывает на трей — создаём дефолтный бранч
            local defBranchId = branchId .. "_default"
            if not Psalm.Tree.Branches[defBranchId] then
                Psalm.Tree.RegisterBranch({
                    tree  = branchId,
                    id    = defBranchId,
                    name  = tree.name,
                    color = tree.color,
                    order = 1,
                })
            end
            branchId = defBranchId
        else
            return false, "unknown branch: " .. tostring(branchId)
        end
    end

    local branch = Psalm.Tree.Branches[branchId]

    data.branch             = branchId
    data.tree               = branch.tree
    data.name               = data.name or data.id
    data.description        = data.description or ""
    data.default            = data.default or false
    data.pos                = data.pos or { x = 0, y = 0 } -- перезапишется лэйаутом
    data.cost               = data.cost or 0
    data.hidden             = data.hidden or false
    data.prerequisites      = data.prerequisites or {}
    data.prerequisites_any  = data.prerequisites_any or {}
    data.mutually_exclusive = data.mutually_exclusive or {}
    data.effects            = data.effects or {}

    if data.default then
        -- Проверка: только один default на бранч
        for _, id in ipairs(Psalm.Tree.NodeOrder) do
            local n = Psalm.Tree.Nodes[id]
            if n.branch == branchId and n.default then
                return false, "branch already has default: " .. id
            end
        end
        data.cost = 0
    end

    Psalm.Tree.Nodes[data.id] = data
    table.insert(Psalm.Tree.NodeOrder, data.id)

    -- Взаимоисключения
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

    -- Пересчитать лэйаут трея
    Psalm.Tree.RebuildTreeLayout(data.tree)

    if SERVER then hook.Run("Psalm.Tree.OnNodeRegistered", data) end
    return true
end

function Psalm.Tree.GetNode(id) return Psalm.Tree.Nodes[id] end
function Psalm.Tree.GetNodes()  return Psalm.Tree.NodeOrder end

----------------------------------------------------------------
-- STATE API
----------------------------------------------------------------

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
    local node = Psalm.Tree.Nodes[id]
    if node and node.default then return true end
    return Psalm.Tree.GetUnlocked(ply)[id] == true
end

function Psalm.Tree.HasPrereqs(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return false end
    if node.default then return true end

    for _, pre in ipairs(node.prerequisites) do
        if not Psalm.Tree.IsUnlocked(ply, pre) then return false end
    end
    if #node.prerequisites_any > 0 then
        local ok = false
        for _, pre in ipairs(node.prerequisites_any) do
            if Psalm.Tree.IsUnlocked(ply, pre) then ok = true; break end
        end
        if not ok then return false end
    end
    return true
end

function Psalm.Tree.GetMissingPrereqs(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return {} end
    local missing = {}
    for _, pre in ipairs(node.prerequisites) do
        if not Psalm.Tree.IsUnlocked(ply, pre) then
            table.insert(missing, pre)
        end
    end
    return missing
end

function Psalm.Tree.IsBlocked(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node or node.default then return false end
    for _, other in ipairs(node.mutually_exclusive) do
        if Psalm.Tree.IsUnlocked(ply, other) then return true end
    end
    return false
end

function Psalm.Tree.GetBlockingNode(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return nil end
    for _, other in ipairs(node.mutually_exclusive) do
        if Psalm.Tree.IsUnlocked(ply, other) then return other end
    end
    return nil
end

function Psalm.Tree.GetState(ply, id)
    if not Psalm.Tree.Nodes[id]        then return Psalm.Tree.STATE_LOCKED end
    if Psalm.Tree.IsUnlocked(ply, id)  then return Psalm.Tree.STATE_UNLOCKED end
    if Psalm.Tree.IsBlocked(ply, id)   then return Psalm.Tree.STATE_BLOCKED end
    if Psalm.Tree.HasPrereqs(ply, id)  then return Psalm.Tree.STATE_AVAILABLE end
    return Psalm.Tree.STATE_LOCKED
end

function Psalm.Tree.IsVisible(ply, id)
    local node = Psalm.Tree.Nodes[id]
    if not node then return false end
    if not node.hidden then return true end
    local state = Psalm.Tree.GetState(ply, id)
    if state ~= Psalm.Tree.STATE_LOCKED then return true end
    for _, pre in ipairs(node.prerequisites) do
        if Psalm.Tree.IsUnlocked(ply, pre) then return true end
    end
    return false
end

function Psalm.Tree.Validate()
    local errors = {}
    for id, node in pairs(Psalm.Tree.Nodes) do
        if not Psalm.Tree.Branches[node.branch] then
            table.insert(errors, ("'%s' -> unknown branch '%s'"):format(id, node.branch))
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
    -- Предупреждение: бранч без default ноды
    for _, b in pairs(Psalm.Tree.Branches) do
        local hasDefault = false
        for _, id in ipairs(Psalm.Tree.NodeOrder) do
            local n = Psalm.Tree.Nodes[id]
            if n.branch == b.id and n.default then hasDefault = true; break end
        end
        if not hasDefault then
            table.insert(errors, ("branch '%s' has no default node (inaccessible at start)"):format(b.id))
        end
    end
    return errors
end