util.AddNetworkString("Psalm.Tree.Sync")
util.AddNetworkString("Psalm.Tree.RequestUnlock")

local Tree = Psalm.Tree
local NET_SYNC = "tree.snapshot"
local NET_UNLOCK = "tree.unlock"

local function sendSnapshot(ply)
    if not IsValid(ply) then return end
    local snapshot = Tree.Snapshot(ply)
    if Psalm.Net and Psalm.Net.Start then
        Psalm.Net:Start(ply, NET_SYNC, snapshot)
        return
    end
    net.Start("Psalm.Tree.Sync")
    net.WriteTable(snapshot.unlocked)
    net.Send(ply)
end

local function syncPlayer(ply)
    sendSnapshot(ply)
end

function Tree.Sync(ply) syncPlayer(ply) end

local function ensureState(ply)
    ply.PsTreeUnlocked = ply.PsTreeUnlocked or {}
    return ply.PsTreeUnlocked
end

local function ensurePoints(ply)
    ply.PsTreePoints = ply.PsTreePoints or {}
    return ply.PsTreePoints
end

local function savePoints(ply)
    if ply.SetData then ply:SetData("treePoints", ensurePoints(ply), true) end
end

local function saveUnlocked(ply)
    if ply.SetData then ply:SetData("treeUnlocked", ply.PsTreeUnlocked or {}, true) end
end

local function restoreNodeEffects(ply)
    local restored = {}
    for id in pairs(ensureState(ply)) do restored[id] = true end
    for id, node in pairs(Tree.Nodes) do
        if node.default then restored[id] = true end
    end
    for id in pairs(restored) do
        local node = Tree.Nodes[id]
        if node and node.OnRestore then
            local ok, err = pcall(node.OnRestore, ply)
            if not ok then ErrorNoHalt("[Psalm.Tree] OnRestore error '" .. id .. "': " .. tostring(err) .. "\n") end
        end
    end
end

function Tree.GetPoints(ply, pointType)
    if not IsValid(ply) or not pointType then return 0 end
    return tonumber(ensurePoints(ply)[pointType]) or 0
end

function Tree.SetPoints(ply, pointType, amount)
    if not IsValid(ply) or not Tree.PointTypes[pointType] then return false end
    amount = tonumber(amount)
    if not amount or amount < 0 then return false end
    ensurePoints(ply)[pointType] = math.floor(amount)
    savePoints(ply)
    Tree.TouchState()
    syncPlayer(ply)
    hook.Run("Psalm.Tree.OnPointsChanged", ply, pointType, ensurePoints(ply)[pointType])
    return true
end

function Tree.AddPoints(ply, pointType, amount)
    if not IsValid(ply) or not Tree.PointTypes[pointType] then return false end
    amount = tonumber(amount)
    if not amount then return false end
    return Tree.SetPoints(ply, pointType, math.max(0, Tree.GetPoints(ply, pointType) + amount))
end

local function cascadeLock(ply, id)
    local state = ensureState(ply)
    if not state[id] then return false end
    state[id] = nil

    local changed
    repeat
        changed = false
        for _, nodeId in ipairs(Tree.NodeOrder) do
            if state[nodeId] and not Tree.HasPrereqs(ply, nodeId) then
                state[nodeId] = nil
                changed = true
            end
        end
    until not changed
    return true
end

local function result(ok, code, id, extra)
    local value = {ok = ok, code = code, id = id}
    for key, item in pairs(extra or {}) do value[key] = item end
    return value
end

local function tryUnlock(ply, id)
    if not IsValid(ply) then return result(false, "invalid_player", id) end
    if type(id) ~= "string" or #id > 64 then return result(false, "invalid_id", id) end
    local node = Tree.Nodes[id]
    if not node then return result(false, "no_node", id) end
    if Tree.IsUnlocked(ply, id) then return result(false, "already_unlocked", id) end
    if Tree.IsBlocked(ply, id) then
        return result(false, "blocked", id, {blocking = Tree.GetBlockingNode(ply, id)})
    end
    if not Tree.HasPrereqs(ply, id) then
        return result(false, "missing_prereqs", id, {missing = Tree.GetMissingPrereqs(ply, id)})
    end
    if not Tree.CanAfford(ply, id) then
        local tree = Tree.Trees[node.tree]
        return result(false, "not_enough_points", id, {
            points = tree and tree.points,
            balance = tree and Tree.GetPoints(ply, tree.points) or 0,
            cost = node.cost,
        })
    end

    if node.canUnlock then
        local ok, allowed = pcall(node.canUnlock, ply)
        if not ok then
            ErrorNoHalt("[Psalm.Tree] canUnlock error '" .. id .. "': " .. tostring(allowed) .. "\n")
            return result(false, "error", id)
        end
        if not allowed then return result(false, "conditions_not_met", id) end
    end

    local tree = Tree.Trees[node.tree]
    if tree and tree.points and node.cost > 0 then
        local points = Tree.GetPoints(ply, tree.points)
        ensurePoints(ply)[tree.points] = points - node.cost
        savePoints(ply)
        Tree.TouchState()
        hook.Run("Psalm.Tree.OnPointsChanged", ply, tree.points, points - node.cost)
    end

    ensureState(ply)[id] = true
    saveUnlocked(ply)
    Tree.TouchState()
    if node.OnReceipt then
        local ok, err = pcall(node.OnReceipt, ply)
        if not ok then ErrorNoHalt("[Psalm.Tree] OnReceipt error '" .. id .. "': " .. tostring(err) .. "\n") end
    end
    syncPlayer(ply)
    hook.Run("Psalm.Tree.OnUnlocked", ply, id)
    return result(true, "unlocked", id)
end

function Tree.Unlock(ply, id)
    local outcome = tryUnlock(ply, id)
    if outcome.ok then return true, nil, outcome end
    return false, outcome.code, outcome
end

function Tree.Lock(ply, id)
    if not IsValid(ply) or not ply.PsTreeUnlocked then return false end
    if not ply.PsTreeUnlocked[id] then return false end
    cascadeLock(ply, id)
    saveUnlocked(ply)
    Tree.TouchState()
    syncPlayer(ply)
    hook.Run("Psalm.Tree.OnLocked", ply, id)
    return true
end

function Tree.ResetAll(ply)
    if not IsValid(ply) then return false end
    ply.PsTreeUnlocked = {}
    saveUnlocked(ply)
    Tree.TouchState()
    syncPlayer(ply)
    hook.Run("Psalm.Tree.OnReset", ply)
    return true
end

local function initPlayer(ply)
    ensureState(ply)
    timer.Simple(1, function()
        if not IsValid(ply) then return end
        local stored = ply.GetData and ply:GetData("treePoints", nil)
        if type(stored) == "table" then ply.PsTreePoints = stored end
        local storedUnlocked = ply.GetData and ply:GetData("treeUnlocked", nil)
        if type(storedUnlocked) == "table" then ply.PsTreeUnlocked = storedUnlocked end
        local points = ensurePoints(ply)
        local changed = false
        for _, tree in ipairs(Tree.GetTrees()) do
            if tree.points and points[tree.points] == nil then
                points[tree.points] = tree.startingPoints
                changed = true
            end
        end
        if changed or type(stored) ~= "table" then savePoints(ply) end
        restoreNodeEffects(ply)
        syncPlayer(ply)
    end)
end

hook.Add("PlayerInitialSpawn", "Psalm.Tree.Init", initPlayer)
hook.Add("PlayerLoadout", "Psalm.Tree.Resync", function(ply)
    if IsValid(ply) then syncPlayer(ply) end
end)

local requestCooldown = setmetatable({}, {__mode = "k"})
if Psalm.Net and Psalm.Net.Hook then
    Psalm.Net:Hook(NET_UNLOCK, function(ply, id)
        if not IsValid(ply) then return end
        local now = CurTime()
        if (requestCooldown[ply] or 0) > now then return end
        requestCooldown[ply] = now + 0.25
        tryUnlock(ply, id)
    end)
end

net.Receive("Psalm.Tree.RequestUnlock", function(_, ply)
    if not IsValid(ply) then return end
    local now = CurTime()
    if (requestCooldown[ply] or 0) > now then return end
    requestCooldown[ply] = now + 0.25
    tryUnlock(ply, net.ReadString())
end)
