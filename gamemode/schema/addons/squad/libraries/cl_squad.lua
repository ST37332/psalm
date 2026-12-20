
local squad = Psalm.Squad

net.Receive("Psalm.Squad.Invite", function()
    local id = net.ReadUInt(32)
    local name = net.ReadString()

    Derma_Query(
        "Приглашение в сквад '" .. name .. "'",
        "Сквад",
        "Принять", function() net.Start("Psalm.Squad.Request") net.WriteUInt(id, 32) net.WriteBool(true) net.SendToServer() end,
        "Отклонить", function() end
    )
end)

net.Receive("Psalm.Squad.Sync", function()
    local id = net.ReadUInt(32)
    local removed = net.ReadBool()
    if removed then
        Psalm.Squad.ClientList[id] = nil
        return
    end

    local sq = net.ReadTable()

    if not istable(sq) then
        Psalm.Squad.ClientList[id] = nil
        return
    end

    Psalm.Squad.ClientList[id] = sq
end)

concommand.Add("psalm_squad_create", function(_, _, args)
    if not IsFirstTimePredicted() then return end
    net.Start("Psalm.Squad.Create")
    net.WriteString(args[1] or "Unnamed Squad")
    net.SendToServer()
end)

concommand.Add("psalm_squad_leave", function()
    if not IsFirstTimePredicted() then return end
    net.Start("Psalm.Squad.Leave")
    net.SendToServer()
end)
