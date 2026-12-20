util.AddNetworkString("Psalm.Tree.Sync")
util.AddNetworkString("Psalm.Tree.RequestUnlock")

local function SyncPlayer(ply)
    if not IsValid(ply) then return end
    net.Start("Psalm.Tree.Sync")
    net.WriteTable(ply.PsTreeUnlocked or {})
    net.Send(ply)
end

function Psalm.Tree.Sync(ply) SyncPlayer(ply) end

hook.Add("PlayerInitialSpawn", "Psalm.Tree.Init", function(ply)
    ply.PsTreeUnlocked = ply.PsTreeUnlocked or {}
    timer.Simple(1, function()
        if IsValid(ply) then SyncPlayer(ply) end
    end)
end)

hook.Add("PlayerLoadout", "Psalm.Tree.Resync", function(ply)
    if IsValid(ply) then SyncPlayer(ply) end
end)

-- Каскадная блокировка: снимает узел и все, что потеряли требования
local function CascadeLock(ply, id)
    if not ply.PsTreeUnlocked or not ply.PsTreeUnlocked[id] then return end
    ply.PsTreeUnlocked[id] = nil

    -- A pass can invalidate nodes visited earlier, so repeat until stable.
    -- Queueing each removed node used to rescan the entire tree once per
    -- removal, even when one pass had already removed the whole subtree.
    local changed
    repeat
        changed = false
        for _, nodeId in ipairs(Psalm.Tree.NodeOrder) do
            if ply.PsTreeUnlocked[nodeId] and not Psalm.Tree.HasPrereqs(ply, nodeId) then
                ply.PsTreeUnlocked[nodeId] = nil
                changed = true
            end
        end
    until not changed
end

local function TryUnlock(ply, id)
    if not IsValid(ply) then return false, "invalid_player" end

    local node = Psalm.Tree.Nodes[id]
    if not node then                       return false, "no_node" end
    if Psalm.Tree.IsUnlocked(ply, id) then return false, "already_unlocked" end
    if Psalm.Tree.IsBlocked(ply, id)  then return false, "blocked" end
    if not Psalm.Tree.HasPrereqs(ply, id) then return false, "missing_prereqs" end

    if node.canUnlock then
        local ok, res = pcall(node.canUnlock, ply)
        if not ok then
            ErrorNoHalt("[Psalm.Tree] canUnlock error '" .. id .. "': " .. tostring(res) .. "\n")
            return false, "error"
        end
        if not res then return false, "conditions_not_met" end
    end

    ply.PsTreeUnlocked = ply.PsTreeUnlocked or {}
    ply.PsTreeUnlocked[id] = true

    if node.onUnlock then
        local ok, err = pcall(node.onUnlock, ply)
        if not ok then
            ErrorNoHalt("[Psalm.Tree] onUnlock error '" .. id .. "': " .. tostring(err) .. "\n")
        end
    end

    SyncPlayer(ply)
    hook.Run("Psalm.Tree.OnUnlocked", ply, id)
    return true
end

function Psalm.Tree.Unlock(ply, id) return TryUnlock(ply, id) end

function Psalm.Tree.Lock(ply, id)
    if not IsValid(ply) or not ply.PsTreeUnlocked then return false end
    if not ply.PsTreeUnlocked[id] then return false end
    CascadeLock(ply, id)
    SyncPlayer(ply)
    hook.Run("Psalm.Tree.OnLocked", ply, id)
    return true
end

function Psalm.Tree.ResetAll(ply)
    if not IsValid(ply) then return end
    ply.PsTreeUnlocked = {}
    SyncPlayer(ply)
    hook.Run("Psalm.Tree.OnReset", ply)
end

local unlockRequests = setmetatable({}, { __mode = "k" })

net.Receive("Psalm.Tree.RequestUnlock", function(_, ply)
    if not IsValid(ply) then return end

    local now = CurTime()
    if (unlockRequests[ply] or 0) > now then return end
    unlockRequests[ply] = now + 0.25

    local id = net.ReadString()
    if #id > 64 then return end
    TryUnlock(ply, id)
end)
