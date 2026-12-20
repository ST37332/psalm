util.AddNetworkString("Psalm.Squad.Sync") 
util.AddNetworkString("Psalm.Squad.Invite") 
util.AddNetworkString("Psalm.Squad.Request")
util.AddNetworkString("Psalm.Squad.Create")
util.AddNetworkString("Psalm.Squad.Leave")

local MAX_SQUAD_NAME = 48
local requestCooldowns = setmetatable({}, { __mode = "k" })

local function CanProcess(ply, action, delay)
    local now = CurTime()
    local bucket = requestCooldowns[ply]
    if not bucket then
        bucket = {}
        requestCooldowns[ply] = bucket
    end

    if (bucket[action] or 0) > now then return false end
    bucket[action] = now + delay
    return true
end

net.Receive("Psalm.Squad.Request", function(_, ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    if not CanProcess(ply, "request", 0.25) then return end

    local squadID = net.ReadUInt(32)
    local accept = net.ReadBool()
    if accept then Psalm.Squad:AcceptInvite(ply, squadID) end
end)

net.Receive("Psalm.Squad.Create", function(_, ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    if not CanProcess(ply, "create", 1) then return end

    local name = string.Trim(string.gsub(net.ReadString(), "[%z\1-\31\127]", " "))
    if #name < 1 or #name > MAX_SQUAD_NAME then return end
    Psalm.Squad:Create(ply, name)
end)

net.Receive("Psalm.Squad.Leave", function(_, ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    if not CanProcess(ply, "leave", 1) then return end
    Psalm.Squad:Leave(ply)
end)
