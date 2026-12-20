-- Psalm inventory core.
--
-- The server owns every item instance.  Clients receive sanitized snapshots and
-- may only request actions by item UID; positions, weights, passwords and item
-- definitions are checked again on the server.

Psalm = Psalm or {}
Psalm.Inv = Psalm.Inv or {}
Psalm.Items = Psalm.Items or {}
Psalm.Containers = Psalm.Containers or {}

local INV = Psalm.Inv

INV.VERSION = 2
INV.GRID_W = INV.GRID_W or 5
INV.GRID_H = INV.GRID_H or 4
INV.CONTAINER_DIST = 150
INV.CONTAINER_DIST_SQR = INV.CONTAINER_DIST * INV.CONTAINER_DIST
INV.MAX_ITEM_ID_LENGTH = 96
INV.MAX_ITEM_DATA_DEPTH = 3

function INV.GetItemDef(id)
    return type(id) == "string" and Psalm.Items[id] or nil
end

function INV.GetContainerDef(id)
    return type(id) == "string" and Psalm.Containers[id] or nil
end

function INV.RegisterItem(id, data)
    if type(id) ~= "string" or id == "" or #id > INV.MAX_ITEM_ID_LENGTH or type(data) ~= "table" then
        return false
    end

    data.gridW = math.Clamp(math.floor(tonumber(data.gridW) or 1), 1, 16)
    data.gridH = math.Clamp(math.floor(tonumber(data.gridH) or 1), 1, 16)
    data.stackSize = math.Clamp(math.floor(tonumber(data.stackSize or data.maxStack) or 1), 1, 10000)
    data.weight = math.max(0, tonumber(data.weight) or 0)
    Psalm.Items[id] = data
    return true
end

function INV.RegisterContainer(id, data)
    if type(id) ~= "string" or id == "" or #id > INV.MAX_ITEM_ID_LENGTH or type(data) ~= "table" then
        return false
    end

    data.gridW = math.Clamp(math.floor(tonumber(data.gridW) or INV.GRID_W), 1, 32)
    data.gridH = math.Clamp(math.floor(tonumber(data.gridH) or INV.GRID_H), 1, 32)
    data.maxWeight = math.max(0, tonumber(data.maxWeight or data.weight) or 100)
    Psalm.Containers[id] = data
    return true
end

function INV.GetItemType(item)
    local def = INV.GetItemDef(item and item.id)
    if def and def.itemType then return def.itemType end
    if item and type(item.id) == "string" and item.id:sub(1, 7) == "weapon_" then return "permanent" end
    return "consumable"
end

function INV.GetItemSize(item)
    local def = INV.GetItemDef(item and item.id)
    return math.Clamp(math.floor(tonumber(def and def.gridW) or 1), 1, 16), math.Clamp(math.floor(tonumber(def and def.gridH) or 1), 1, 16)
end

function INV.GetStackSize(item)
    local def = INV.GetItemDef(item and item.id)
    return math.Clamp(math.floor(tonumber(def and (def.stackSize or def.maxStack)) or 1), 1, 10000)
end

function INV.GetItemWeight(item)
    local def = INV.GetItemDef(item and item.id)
    return (def and def.weight or 0) * math.max(1, tonumber(item and item.amount) or 1)
end

function INV.GetInventoryWeight(items)
    local weight = 0
    for _, item in ipairs(items or {}) do weight = weight + INV.GetItemWeight(item) end
    return weight
end

function INV.IsAreaFree(items, x, y, w, h, ignore, gridW, gridH)
    x, y = tonumber(x), tonumber(y)
    w, h = math.max(1, math.floor(tonumber(w) or 1)), math.max(1, math.floor(tonumber(h) or 1))
    gridW, gridH = tonumber(gridW) or INV.GRID_W, tonumber(gridH) or INV.GRID_H
    if not x or not y or x % 1 ~= 0 or y % 1 ~= 0 or x < 1 or y < 1 or x + w - 1 > gridW or y + h - 1 > gridH then
        return false
    end

    for key, item in ipairs(items or {}) do
        if key ~= ignore and item.x and item.y then
            local iw, ih = INV.GetItemSize(item)
            if x < item.x + iw and x + w > item.x and y < item.y + ih and y + h > item.y then
                return false
            end
        end
    end
    return true
end

function INV.FindFreeSlot(items, w, h, gridW, gridH)
    gridW, gridH = tonumber(gridW) or INV.GRID_W, tonumber(gridH) or INV.GRID_H
    for y = 1, gridH - h + 1 do
        for x = 1, gridW - w + 1 do
            if INV.IsAreaFree(items, x, y, w, h, nil, gridW, gridH) then return x, y end
        end
    end
end

local uidCounter = 0
local function newUID()
    uidCounter = (uidCounter + 1) % 1000000000
    return string.format("%x_%x_%x", math.floor((CurTime and CurTime() or os.clock()) * 1000), uidCounter, math.random(0, 0xFFFFFF))
end

local function copyValue(value, depth)
    if depth > INV.MAX_ITEM_DATA_DEPTH then return nil end
    local kind = type(value)
    if kind == "string" then return string.sub(value, 1, 256) end
    if kind == "number" or kind == "boolean" then return value end
    if kind ~= "table" then return nil end
    local out = {}
    for key, child in pairs(value) do
        if (type(key) == "string" or type(key) == "number") and #out < 32 then
            out[key] = copyValue(child, depth + 1)
        end
    end
    return out
end

local function normalizeItem(item, keepUID)
    if type(item) ~= "table" or type(item.id) ~= "string" or not INV.GetItemDef(item.id) then return nil end
    local w, h = INV.GetItemSize(item)
    local amount = math.floor(tonumber(item.amount) or 1)
    amount = math.max(1, math.min(INV.GetStackSize(item), amount))
    return {
        uid = keepUID and type(item.uid) == "string" and item.uid or newUID(),
        id = item.id,
        amount = amount,
        x = math.max(1, math.floor(tonumber(item.x) or 1)),
        y = math.max(1, math.floor(tonumber(item.y) or 1)),
        used = item.used == true,
        data = copyValue(item.data, 0),
        _w = w, _h = h
    }
end

local function stripItem(item)
    return {
        uid = item.uid, id = item.id, amount = item.amount or 1,
        x = item.x, y = item.y, used = item.used == true,
        data = copyValue(item.data, 0)
    }
end

local function sanitizeList(items)
    local result = {}
    for _, item in ipairs(items or {}) do
        if item.uid and item.id then result[#result + 1] = stripItem(item) end
    end
    return result
end

local function ensureList(items)
    items = type(items) == "table" and items or {}
    for index = #items, 1, -1 do
        local item = normalizeItem(items[index], true)
        if item then items[index] = item else table.remove(items, index) end
    end
    return items
end

local function findIndex(items, reference)
    if type(reference) == "number" then return items[reference] and reference or nil end
    if type(reference) ~= "string" then return nil end
    for index, item in ipairs(items or {}) do
        if item.uid == reference then return index end
    end
end

function INV.GetItem(items, reference)
    local index = findIndex(items, reference)
    return index and items[index], index
end

local function initInventory(ply)
    ply.Inventory = ensureList(ply.Inventory)
    ply.ContainerAccess = ply.ContainerAccess or setmetatable({}, {__mode = "k"})
    ply.InventoryRevision = tonumber(ply.InventoryRevision) or 0
    return ply.Inventory
end

if SERVER then
    local NET = {
        "inventory_sync", "inventory_use_result", "inventory_drop_result",
        "inventory_spawn_item", "inventory_spawn_container", "container_open", "container_sync",
        "container_move_to_inv", "container_move_to_cont", "container_admin_setpass",
        "Psalm.Inv.Action"
    }
    for _, name in ipairs(NET) do util.AddNetworkString(name) end

    local cooldowns = setmetatable({}, {__mode = "k"})
    local function allowed(ply, key, delay)
        local now = CurTime()
        cooldowns[ply] = cooldowns[ply] or {}
        if (cooldowns[ply][key] or 0) > now then return false end
        cooldowns[ply][key] = now + delay
        return true
    end

    local function notify(ply, text)
        if IsValid(ply) then ply:ChatPrint("[Inventory] " .. tostring(text)) end
    end

    local function sync(ply)
        if not IsValid(ply) then return end
        local items = initInventory(ply)
        ply.InventoryRevision = ply.InventoryRevision + 1
        net.Start("inventory_sync")
            net.WriteTable(sanitizeList(items))
        net.Send(ply)
    end
    INV.SyncInventory = sync

    function INV.InitPlayer(ply)
        if not IsValid(ply) then return end
        initInventory(ply)
    end

    local function itemFromInput(itemOrID, amount, data)
        if type(itemOrID) == "table" then
            local item = normalizeItem(itemOrID, true)
            if item then item.amount = math.max(1, math.floor(tonumber(amount) or item.amount)) end
            return item
        end
        if IsValid(itemOrID) and itemOrID.GetItemID then
            local entity = itemOrID
            itemOrID = entity:GetItemID()
            amount = amount or (entity.GetAmount and entity:GetAmount())
            data = data or entity.ItemData
        end
        if type(itemOrID) ~= "string" or not INV.GetItemDef(itemOrID) then return nil end
        return normalizeItem({id = itemOrID, amount = amount or 1, data = data}, false)
    end

    local function mergeInto(items, item)
        local maxStack = INV.GetStackSize(item)
        for _, target in ipairs(items) do
            if target.id == item.id and not target.used and not item.used and target.amount < maxStack then
                local moved = math.min(item.amount, maxStack - target.amount)
                target.amount = target.amount + moved
                item.amount = item.amount - moved
                if item.amount <= 0 then return true end
            end
        end
        return item.amount <= 0
    end

    function INV.AddItem(ply, itemOrID, amount, data)
        if not IsValid(ply) then return false end
        local item = itemFromInput(itemOrID, amount, data)
        if not item then return false end
        local items = initInventory(ply)
        local before = {}
        for index, current in ipairs(items) do before[index] = table.Copy(current) end
        mergeInto(items, item)
        while item.amount > 0 do
            local chunk = math.min(item.amount, INV.GetStackSize(item))
            local copy = normalizeItem({id = item.id, amount = chunk, data = item.data}, false)
            local w, h = INV.GetItemSize(copy)
            local x, y = INV.FindFreeSlot(items, w, h, INV.GRID_W, INV.GRID_H)
            if not x then
                for index = #items, 1, -1 do items[index] = nil end
                for index, current in ipairs(before) do items[index] = current end
                return false
            end
            copy.x, copy.y = x, y
            items[#items + 1] = copy
            item.amount = item.amount - chunk
        end
        sync(ply)
        return true
    end

    function INV.RemoveItem(ply, reference, amount)
        if not IsValid(ply) then return nil end
        local items = initInventory(ply)
        local index = findIndex(items, reference)
        if not index then return nil end
        local item = items[index]
        amount = math.max(1, math.floor(tonumber(amount) or item.amount or 1))
        local removed = stripItem(item)
        removed.amount = math.min(amount, item.amount or 1)
        item.amount = (item.amount or 1) - removed.amount
        if item.amount <= 0 then table.remove(items, index) end
        sync(ply)
        return removed
    end

    function INV.HasItem(ply, itemID, amount)
        local total = 0
        for _, item in ipairs(ply.Inventory or {}) do
            if item.id == itemID then
                total = total + (item.amount or 1)
                if not amount or total >= amount then return true end
            end
        end
        return false
    end

    local function useItem(ply, item)
        local def = INV.GetItemDef(item.id)
        if not def then return false end
        if def.CanUse and def.CanUse(ply, item) == false then
            if def.CanUseSay then notify(ply, def.CanUseSay) end
            return false
        end
        if INV.GetItemType(item) == "permanent" then
            if item.used then
                if def.UnequipFunction then def.UnequipFunction(ply, item)
                elseif item.id:sub(1, 7) == "weapon_" and ply:HasWeapon(item.id) then ply:StripWeapon(item.id) end
                item.used = false
            else
                if def.EquipFunction then def.EquipFunction(ply, item)
                elseif def.UseFunction then def.UseFunction(ply, item)
                elseif item.id:sub(1, 7) == "weapon_" then ply:Give(item.id) end
                item.used = true
            end
            return true
        end
        if def.UseFunction and def.UseFunction(ply, item) == false then return false end
        return true
    end

    function INV.EquipItem(ply, item)
        return item and useItem(ply, item) or false
    end

    function INV.UnequipItem(ply, item)
        if item and item.used then item.used = true; return useItem(ply, item) end
        return false
    end

    function INV.SpawnItem(pos, itemID, amount, data)
        if not INV.GetItemDef(itemID) then return end
        local entity = ents.Create("ps_item")
        if not IsValid(entity) then return end
        entity:SetPos(pos)
        entity:SetItemID(itemID)
        entity:SetAmount(math.max(1, math.floor(tonumber(amount) or 1)))
        entity.ItemData = copyValue(data, 0)
        entity:Spawn(); entity:Activate()
        return entity
    end

    function INV.SpawnContainer(pos, containerID)
        if not INV.GetContainerDef(containerID) then return end
        local entity = ents.Create("ps_container")
        if not IsValid(entity) then return end
        entity:SetPos(pos); entity:SetContainerID(containerID)
        entity:Spawn(); entity:Activate()
        return entity
    end

    local function containerItems(ent)
        if not IsValid(ent) then return nil end
        ent.ContainerItems = ensureList(ent.ContainerItems or ent.Inventory)
        ent.Inventory = ent.ContainerItems
        return ent.ContainerItems
    end

    local function validContainer(ply, ent, requireAccess)
        if not IsValid(ply) or not IsValid(ent) or not ent.GetContainerID or not ent.GetPos then return false end
        if ply:GetPos():DistToSqr(ent:GetPos()) > INV.CONTAINER_DIST_SQR then return false end
        local def = INV.GetContainerDef(ent:GetContainerID())
        if not def or not containerItems(ent) then return false end
        local password = ent.GetPassword and ent:GetPassword() or ""
        if requireAccess and password ~= "" and not (ply.ContainerAccess and ply.ContainerAccess[ent]) then return false end
        return true, def
    end

    function INV.BroadcastContainerSync(ent)
        if not IsValid(ent) or not ent.GetPos or not ent.GetCurrentWeight then return end
        local pos, recipients = ent:GetPos(), {}
        local password = ent.GetPassword and ent:GetPassword() or ""
        for _, ply in player.Iterator() do
            if IsValid(ply) and ply:GetPos():DistToSqr(pos) < (INV.CONTAINER_DIST * 3) ^ 2 and
                (password == "" or (ply.ContainerAccess and ply.ContainerAccess[ent])) then
                recipients[#recipients + 1] = ply
            end
        end
        if not recipients[1] then return end
        net.Start("container_sync")
            net.WriteEntity(ent)
            net.WriteFloat(ent:GetCurrentWeight())
            net.WriteTable(sanitizeList(containerItems(ent) or {}))
        net.Send(recipients)
    end

    function INV.OpenContainer(ply, ent, skipPassword)
        local ok, def = validContainer(ply, ent, false)
        if not ok then return false end
        local password = ent.GetPassword and ent:GetPassword() or ""
        local hasAccess = ply.ContainerAccess and ply.ContainerAccess[ent]
        if not skipPassword and password ~= "" and not hasAccess then
            net.Start("container_open")
                net.WriteEntity(ent); net.WriteBool(true); net.WriteString(def.name or "Container"); net.WriteString("")
            net.Send(ply)
            return false
        end
        ply.ContainerAccess = ply.ContainerAccess or setmetatable({}, {__mode = "k"})
        ply.ContainerAccess[ent] = true
        net.Start("container_open")
            net.WriteEntity(ent); net.WriteBool(false); net.WriteString(def.name or "Container")
            net.WriteBool(def.loot == true); net.WriteFloat(ent:GetCurrentWeight())
            net.WriteFloat(ent.GetMaxWeight and ent:GetMaxWeight() or def.maxWeight or 100)
            net.WriteTable(sanitizeList(containerItems(ent)))
        net.Send(ply)
        return true
    end

    local function sendResult(ply, name, value)
        net.Start(name); net.WriteBool(value == true); net.Send(ply)
    end

    local function moveItem(ply, sourceItems, targetItems, item, targetW, targetH, x, y, targetEnt)
        local sourceIndex = findIndex(sourceItems, item.uid)
        if not sourceIndex then return false end
        local source = sourceItems[sourceIndex]
        local def = INV.GetItemDef(source.id)
        if not def or source.used then return false end

        if targetEnt and targetEnt.CanHoldItem and not targetEnt:CanHoldItem(def, source.amount) then
            notify(ply, "Контейнер перегружен.")
            return false
        end

        local w, h = INV.GetItemSize(source)
        if not INV.IsAreaFree(targetItems, x, y, w, h, nil, targetW, targetH) then return false end
        local movedItem = normalizeItem({id = source.id, amount = source.amount, x = x, y = y, data = source.data}, false)
        targetItems[#targetItems + 1] = movedItem
        table.remove(sourceItems, sourceIndex)
        return true
    end

    local function transfer(ply, ent, uid, x, y, toContainer)
        local ok = validContainer(ply, ent, true)
        if not ok then return false end
        if toContainer and ent.GetLootMode and ent:GetLootMode() then return false end
        local inventory = initInventory(ply)
        local target = containerItems(ent)
        local gw, gh = INV.GRID_W, INV.GRID_H
        if ent.GetGridSize then gw, gh = ent:GetGridSize() end
        local sourceItems, targetItems = toContainer and inventory or target, toContainer and target or inventory
        local item = INV.GetItem(sourceItems, uid)
        if not item then return false end
        local tw, th = toContainer and gw or INV.GRID_W, toContainer and gh or INV.GRID_H
        if x < 1 or y < 1 then
            local w, h = INV.GetItemSize(item)
            x, y = INV.FindFreeSlot(targetItems, w, h, tw, th)
        end
        if not x then notify(ply, "Нет места."); return false end
        if not moveItem(ply, sourceItems, targetItems, item, tw, th, x, y, toContainer and ent or nil) then return false end
        sync(ply); INV.BroadcastContainerSync(ent)
        return true
    end

    local function dropItem(ply, uid)
        local items = initInventory(ply)
        local item, index = INV.GetItem(items, uid)
        if not item or not index then return false end
        local tr = ply:GetEyeTrace()
        if not tr or not tr.HitPos then return false end
        local dropped = INV.SpawnItem(tr.HitPos + tr.HitNormal * 10, item.id, item.amount, item.data)
        if not IsValid(dropped) then return false end
        if item.used then useItem(ply, item) end
        table.remove(items, index); sync(ply)
        return true
    end

    local function processAction(ply, action)
        if not IsValid(ply) or not allowed(ply, action, action == "move" and 0.08 or 0.15) then return false end
        if action == "move" then
            local scope = net.ReadString(); local ent = scope == "container" and net.ReadEntity() or nil
            local uid, x, y = net.ReadString(), net.ReadUInt(8), net.ReadUInt(8)
            if scope == "player" then
                local item = INV.GetItem(initInventory(ply), uid)
                if item then
                    local w, h = INV.GetItemSize(item)
                    if INV.IsAreaFree(ply.Inventory, x, y, w, h, findIndex(ply.Inventory, uid), INV.GRID_W, INV.GRID_H) then
                        item.x, item.y = x, y; sync(ply); return true
                    end
                end
            elseif scope == "container" then
                local item = ent and containerItems(ent) and INV.GetItem(containerItems(ent), uid)
                local gw, gh = INV.GRID_W, INV.GRID_H
                if ent and ent.GetGridSize then gw, gh = ent:GetGridSize() end
                if item and validContainer(ply, ent, true) then
                    local w, h = INV.GetItemSize(item)
                    if INV.IsAreaFree(containerItems(ent), x, y, w, h, findIndex(containerItems(ent), uid), gw, gh) then
                        item.x, item.y = x, y; INV.BroadcastContainerSync(ent); return true
                    end
                end
            end
        elseif action == "use" then
            local item = INV.GetItem(initInventory(ply), net.ReadString())
            if item and useItem(ply, item) then
                if INV.GetItemType(item) ~= "permanent" then INV.RemoveItem(ply, item.uid, 1) else sync(ply) end
                sendResult(ply, "inventory_use_result", true); return true
            end
        elseif action == "drop" then
            local ok = dropItem(ply, net.ReadString()); sendResult(ply, "inventory_drop_result", ok); return ok
        elseif action == "take" or action == "put" then
            local ent, uid, x, y = net.ReadEntity(), net.ReadString(), net.ReadUInt(8), net.ReadUInt(8)
            return transfer(ply, ent, uid, x, y, action == "put")
        elseif action == "open" then
            local ent, password = net.ReadEntity(), net.ReadString()
            if not allowed(ply, "password", 0.5) then return false end
            local ok, def = validContainer(ply, ent, false)
            if not ok then return false end
            local actual = ent.GetPassword and ent:GetPassword() or ""
            if actual ~= "" and actual ~= password then
                net.Start("container_open"); net.WriteEntity(ent); net.WriteBool(true); net.WriteString(def.name or "Container"); net.WriteString("Неверный пароль"); net.Send(ply)
                return false
            end
            ply.ContainerAccess = ply.ContainerAccess or setmetatable({}, {__mode = "k"}); ply.ContainerAccess[ent] = true
            return INV.OpenContainer(ply, ent, true)
        end
        return false
    end

    net.Receive("Psalm.Inv.Action", function(_, ply) processAction(ply, net.ReadString()) end)

    -- Legacy wire format retained for schema addons and older client files.
    net.Receive("inventory_use", function(_, ply)
        local index = net.ReadUInt(16)
        local item = IsValid(ply) and initInventory(ply)[index]
        if not item or not allowed(ply, "use", 0.15) or not useItem(ply, item) then return end
        if INV.GetItemType(item) ~= "permanent" then INV.RemoveItem(ply, item.uid, 1) else sync(ply) end
        sendResult(ply, "inventory_use_result", true)
    end)
    net.Receive("inventory_move", function(_, ply)
        local index, x, y = net.ReadUInt(16), net.ReadUInt(8), net.ReadUInt(8)
        local items = IsValid(ply) and initInventory(ply)
        local item = items and items[index]
        if item and allowed(ply, "move", 0.08) then
            local w, h = INV.GetItemSize(item)
            if INV.IsAreaFree(items, x, y, w, h, index, INV.GRID_W, INV.GRID_H) then item.x, item.y = x, y; sync(ply) end
        end
    end)
    net.Receive("inventory_drop", function(_, ply)
        local index = net.ReadUInt(16)
        local item = IsValid(ply) and initInventory(ply)[index]
        if item and allowed(ply, "drop", 0.15) then sendResult(ply, "inventory_drop_result", dropItem(ply, item.uid)) end
    end)
    net.Receive("container_open", function(_, ply)
        local ent, password = net.ReadEntity(), net.ReadString()
        if not allowed(ply, "password", 0.5) then return end
        local ok, def = validContainer(ply, ent, false); if not ok then return end
        local actual = ent.GetPassword and ent:GetPassword() or ""
        if actual ~= "" and actual ~= password then
            net.Start("container_open"); net.WriteEntity(ent); net.WriteBool(true); net.WriteString(def.name or "Container"); net.WriteString("Неверный пароль"); net.Send(ply); return
        end
        ply.ContainerAccess = ply.ContainerAccess or setmetatable({}, {__mode = "k"}); ply.ContainerAccess[ent] = true; INV.OpenContainer(ply, ent, true)
    end)
    net.Receive("container_move_to_inv", function(_, ply)
        local ent, index, x, y = net.ReadEntity(), net.ReadUInt(16), net.ReadUInt(8), net.ReadUInt(8)
        local items = IsValid(ent) and containerItems(ent)
        local item = items and items[index]
        if item and allowed(ply, "take", 0.15) then transfer(ply, ent, item.uid, x, y, false) end
    end)
    net.Receive("container_move_to_cont", function(_, ply)
        local ent, index, x, y = net.ReadEntity(), net.ReadUInt(16), net.ReadUInt(8), net.ReadUInt(8)
        local items = IsValid(ply) and initInventory(ply)
        local item = items and items[index]
        if item and allowed(ply, "put", 0.15) then transfer(ply, ent, item.uid, x, y, true) end
    end)

    net.Receive("inventory_spawn_item", function(_, ply)
        if not IsValid(ply) or not ply:IsAdmin() then return end
        local id = net.ReadString(); if not INV.GetItemDef(id) then return end
        local tr = ply:GetEyeTrace(); INV.SpawnItem(tr.HitPos + tr.HitNormal * 10, id)
    end)
    net.Receive("inventory_spawn_container", function(_, ply)
        if not IsValid(ply) or not ply:IsAdmin() then return end
        local id = net.ReadString(); if not INV.GetContainerDef(id) then return end
        local tr = ply:GetEyeTrace(); INV.SpawnContainer(tr.HitPos + tr.HitNormal * 10, id)
    end)

    concommand.Add("inventory_open", function() end)
    concommand.Add("inventory_spawn", function(ply, _, args)
        if IsValid(ply) and not ply:IsAdmin() then return end
        local pos = IsValid(ply) and (ply:GetEyeTrace().HitPos + ply:GetEyeTrace().HitNormal * 10) or Vector(0, 0, 0)
        INV.SpawnItem(pos, args[1], tonumber(args[2]) or 1)
    end)
    concommand.Add("container_spawn", function(ply, _, args)
        if IsValid(ply) and not ply:IsAdmin() then return end
        local pos = IsValid(ply) and (ply:GetEyeTrace().HitPos + ply:GetEyeTrace().HitNormal * 10) or Vector(0, 0, 0)
        INV.SpawnContainer(pos, args[1])
    end)
    concommand.Add("container_setpass", function(ply, _, args)
        if not IsValid(ply) or not ply:IsAdmin() then return end
        local ent = ply:GetEyeTrace().Entity
        if not IsValid(ent) or not ent.SetPassword then notify(ply, "Посмотрите на контейнер."); return end
        ent:SetPassword(string.sub(args[1] or "", 1, 128))
        for _, target in player.Iterator() do if IsValid(target) and target.ContainerAccess then target.ContainerAccess[ent] = nil end end
    end)

    hook.Add("PlayerInitialSpawn", "Psalm.Inv.Init", function(ply)
        initInventory(ply)
        timer.Simple(0, function() if IsValid(ply) then sync(ply) end end)
    end)
    hook.Add("PlayerSpawn", "Psalm.Inv.ResetEquipped", function(ply)
        for _, item in ipairs(initInventory(ply)) do if item.used then useItem(ply, item) end end
        sync(ply)
    end)
    hook.Add("PlayerDisconnected", "Psalm.Inv.Cleanup", function(ply) ply.ContainerAccess = nil; cooldowns[ply] = nil end)
end
