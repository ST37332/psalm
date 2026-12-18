--[[---------------------------------------------------------
    Psalm.Inv — Shared (Complete)
---------------------------------------------------------]]

Psalm         = Psalm or {}
Psalm.Inv     = Psalm.Inv or {}
Psalm.Items   = Psalm.Items or {}
Psalm.Containers = Psalm.Containers or {}
Psalm.Gui     = Psalm.Gui or {}

local INV = Psalm.Inv

----------------------------------------------------------------
-- SHARED CONFIG / HELPERS
----------------------------------------------------------------
INV.GRID_W = INV.GRID_W or 5
INV.GRID_H = INV.GRID_H or 4
INV.CONTAINER_DIST     = 150
INV.CONTAINER_DIST_SQR = INV.CONTAINER_DIST * INV.CONTAINER_DIST

function INV.GetItemDef(id)      return Psalm.Items[id]      end
function INV.GetContainerDef(id) return Psalm.Containers[id] end

function INV.GetItemType(item)
    local def = Psalm.Items[item.id]
    if not def then return "consumable" end
    if def.itemType then return def.itemType end
    if item.id and item.id:sub(1, 7) == "weapon_" then return "permanent" end
    return "consumable"
end

function INV.GetItemSize(item)
    local def = Psalm.Items[item.id]
    if not def then return 1, 1 end
    return def.gridW or 1, def.gridH or 1
end

function INV.GetInventoryWeight(inv)
    local t = 0
    for _, item in ipairs(inv or {}) do
        local def = Psalm.Items[item.id]
        if def then t = t + (def.weight or 0) end
    end
    return t
end

function INV.RegisterItem(id, data)
    if type(id) ~= "string" or type(data) ~= "table" then return end
    Psalm.Items[id] = data
end

function INV.RegisterContainer(id, data)
    if type(id) ~= "string" or type(data) ~= "table" then return end
    Psalm.Containers[id] = data
end

-- Проверка что область свободна (для grid-системы)
function INV.IsAreaFree(inv, x, y, w, h, ignoreIdx, gridW, gridH)
    if x < 1 or y < 1 or x + w - 1 > gridW or y + h - 1 > gridH then
        return false
    end
    for i, item in ipairs(inv) do
        if i ~= ignoreIdx and item.x and item.y then
            local iw, ih = INV.GetItemSize(item)
            if x < item.x + iw and x + w > item.x and
               y < item.y + ih and y + h > item.y then
                return false
            end
        end
    end
    return true
end

function INV.FindFreeSlot(inv, w, h, gridW, gridH)
    for yy = 1, gridH - h + 1 do
        for xx = 1, gridW - w + 1 do
            if INV.IsAreaFree(inv, xx, yy, w, h, nil, gridW, gridH) then
                return xx, yy
            end
        end
    end
end

function INV.BroadcastContainerSync(ent)
    if not IsValid(ent) then return end
    local pos = ent:GetPos()
    local range = (INV.CONTAINER_DIST * 3) ^ 2
    local recipients = {}
    for _, p in player.Iterator() do
        if IsValid(p) and p:GetPos():DistToSqr(pos) < range then
            recipients[#recipients + 1] = p
        end
    end
    if not recipients[1] then return end

    net.Start("container_sync")
        net.WriteEntity(ent)
        net.WriteFloat(ent:GetCurrentWeight())
        net.WriteTable(ent.ContainerItems or {})
    net.Send(recipients)
end

----------------------------------------------------------------
-- SERVER
----------------------------------------------------------------
if SERVER then
    AddCSLuaFile()

    local NET_STRINGS = {
        "inventory_sync", "inventory_use", "inventory_use_result",
        "inventory_drop", "inventory_drop_result",
        "inventory_move",
        "inventory_spawn_item", "inventory_spawn_container",
        "container_open", "container_sync",
        "container_move_to_inv", "container_move_to_cont",
        "container_admin_setpass"
    }
    for _, n in ipairs(NET_STRINGS) do util.AddNetworkString(n) end

    local function Notify(ply, msg)
        if IsValid(ply) then ply:ChatPrint("[Inventory] " .. tostring(msg)) end
    end

    function INV.InitPlayer(ply)
        if not IsValid(ply) then return end
        ply.Inventory       = ply.Inventory or {}
        ply.ContainerAccess = ply.ContainerAccess or {}
    end

    function INV.SyncInventory(ply)
        if not IsValid(ply) then return end
        net.Start("inventory_sync")
            net.WriteTable(ply.Inventory or {})
        net.Send(ply)
    end

    function INV.AddItem(ply, itemOrID)
        if not IsValid(ply) then return false end
        local itemID = type(itemOrID) == "string" and itemOrID or (IsValid(itemOrID) and itemOrID:GetItemID())
        if not itemID or itemID == "" or not Psalm.Items[itemID] then return false end

        local inv = ply.Inventory
        if not inv then INV.InitPlayer(ply); inv = ply.Inventory end

        local w, h   = INV.GetItemSize({ id = itemID })
        local fx, fy = INV.FindFreeSlot(inv, w, h, INV.GRID_W, INV.GRID_H)
        if not fx then return false end

        table.insert(inv, { id = itemID, x = fx, y = fy, used = false })
        INV.SyncInventory(ply)
        return true
    end

    function INV.RemoveItem(ply, index)
        if not IsValid(ply) then return nil end
        local inv = ply.Inventory
        if not inv or not inv[index] then return nil end
        local data = table.remove(inv, index)
        INV.SyncInventory(ply)
        return data
    end

    function INV.HasItem(ply, itemID)
        for _, item in ipairs(ply.Inventory or {}) do
            if item.id == itemID then return true end
        end
        return false
    end

    function INV.EquipItem(ply, item)
        if not IsValid(ply) or not item or item.used then return false end
        local def = Psalm.Items[item.id]
        if not def then return false end
        if def.CanUse and not def.CanUse(ply) then
            if def.CanUseSay then Notify(ply, def.CanUseSay) end
            return false
        end
        if def.EquipFunction then
            def.EquipFunction(ply, item)
        elseif def.UseFunction then
            def.UseFunction(ply, item)
        elseif item.id:sub(1, 7) == "weapon_" then
            ply:Give(item.id)
        end
        item.used = true
        INV.SyncInventory(ply)
        return true
    end

    function INV.UnequipItem(ply, item)
        if not IsValid(ply) or not item or not item.used then return end
        local def = Psalm.Items[item.id]
        if def and def.UnequipFunction then
            def.UnequipFunction(ply, item)
        elseif item.id and item.id:sub(1, 7) == "weapon_" then
            if ply:HasWeapon(item.id) then ply:StripWeapon(item.id) end
        end
        item.used = false
        INV.SyncInventory(ply)
    end

    function INV.SpawnItem(pos, itemID)
        if not Psalm.Items[itemID] then return end
        local e = ents.Create("ps_item")
        if not IsValid(e) then
            print("[Psalm.Inv] Failed to create ps_item — entity registered?")
            return
        end
        e:SetPos(pos)
        e:SetItemID(itemID)
        e:Spawn()
        e:Activate()
        return e
    end

    function INV.SpawnContainer(pos, contID)
        if not Psalm.Containers[contID] then return end
        local e = ents.Create("ps_container")
        if not IsValid(e) then
            print("[Psalm.Inv] Failed to create ps_container — entity registered?")
            return
        end
        e:SetPos(pos)
        e:SetContainerID(contID)
        e:Spawn()
        e:Activate()
        return e
    end

    ------------------------------------------------------------
    -- Containers
    ------------------------------------------------------------

    function INV.OpenContainer(ply, ent, skipPasswordCheck)
        if not IsValid(ply) or not IsValid(ent) then return end
        if ply:GetPos():DistToSqr(ent:GetPos()) > INV.CONTAINER_DIST_SQR then return end

        local def = Psalm.Containers[ent:GetContainerID()]
        if not def then return end

        local pass      = ent.GetPassword and ent:GetPassword() or ""
        local hasAccess = ply.ContainerAccess and ply.ContainerAccess[ent]

        if not skipPasswordCheck and pass ~= "" and not hasAccess then
            net.Start("container_open")
                net.WriteEntity(ent)
                net.WriteBool(true)
                net.WriteString(def.name or "Container")
                net.WriteString("")
            net.Send(ply)
            return
        end

        net.Start("container_open")
            net.WriteEntity(ent)
            net.WriteBool(false)
            net.WriteString(def.name or "Container")
            net.WriteBool(def.loot or false)
            net.WriteFloat(ent:GetCurrentWeight())
            net.WriteFloat(ent:GetMaxWeight())
            net.WriteTable(ent.ContainerItems or {})
        net.Send(ply)
    end

    ------------------------------------------------------------
    -- Hooks
    ------------------------------------------------------------

    hook.Add("PlayerInitialSpawn", "Psalm.Inv_Init", function(ply)
        INV.InitPlayer(ply)
        timer.Simple(0, function() if IsValid(ply) then INV.SyncInventory(ply) end end)
    end)

    hook.Add("PlayerSpawn", "Psalm.Inv_ResetEquipped", function(ply)
        for _, item in ipairs(ply.Inventory or {}) do
            if item.used then INV.UnequipItem(ply, item) end
        end
        INV.SyncInventory(ply)
    end)

    hook.Add("PlayerDisconnected", "Psalm.Inv_Cleanup", function(ply)
        ply.ContainerAccess = nil
    end)

    ------------------------------------------------------------
    -- Concommands
    ------------------------------------------------------------

    concommand.Add("inventory_spawn", function(ply, _, args)
        local pos
        if IsValid(ply) then
            local tr = ply:GetEyeTrace()
            pos = tr.HitPos + tr.HitNormal * 10
        else
            pos = Vector(0, 0, 0)
        end
        INV.SpawnItem(pos, args[1] or "item_healthkit")
    end)

    concommand.Add("container_spawn", function(ply, _, args)
        local pos
        if IsValid(ply) then
            local tr = ply:GetEyeTrace()
            pos = tr.HitPos + tr.HitNormal * 10
        else
            pos = Vector(0, 0, 0)
        end
        local e = INV.SpawnContainer(pos, args[1] or "cont_woodbox")
        print("[DBG] container_spawn →", e, "valid=", IsValid(e))
    end)

    concommand.Add("container_setpass", function(ply, _, args)
        if not IsValid(ply) or not ply:IsAdmin() then return end
        local ent = ply:GetEyeTrace().Entity
        if not IsValid(ent) or not ent.SetPassword then
            Notify(ply, "Look at a container.")
            return
        end
        ent:SetPassword(args[1] or "")
        Notify(ply, "Password updated")
    end)

    ------------------------------------------------------------
    -- Net receivers (SERVER)
    ------------------------------------------------------------

    net.Receive("inventory_spawn_item", function(_, ply)
        if not IsValid(ply) or not ply:IsAdmin() then return end
        local id = net.ReadString()
        if not Psalm.Items[id] then return end
        local tr = ply:GetEyeTrace()
        INV.SpawnItem(tr.HitPos + tr.HitNormal * 10, id)
    end)

    net.Receive("inventory_spawn_container", function(_, ply)
        if not IsValid(ply) or not ply:IsAdmin() then return end
        local id = net.ReadString()
        if not Psalm.Containers[id] then return end
        local tr = ply:GetEyeTrace()
        INV.SpawnContainer(tr.HitPos + tr.HitNormal * 10, id)
    end)

    net.Receive("inventory_use", function(_, ply)
        if not IsValid(ply) then return end
        local idx = net.ReadUInt(16)
        local inv = ply.Inventory
        if not inv or not inv[idx] then return end
        local item = inv[idx]
        local def  = Psalm.Items[item.id]
        if not def then return end

        if INV.GetItemType(item) == "permanent" then
            if item.used then
                INV.UnequipItem(ply, item)
            else
                INV.EquipItem(ply, item)
            end
            INV.SyncInventory(ply)
        else
            if def.CanUse and not def.CanUse(ply) then
                if def.CanUseSay then Notify(ply, def.CanUseSay) end
                return
            end
            if def.UseFunction then def.UseFunction(ply) end
            table.remove(inv, idx)
            INV.SyncInventory(ply)
        end

        net.Start("inventory_use_result"); net.WriteBool(true); net.Send(ply)
    end)

    net.Receive("inventory_move", function(_, ply)
        if not IsValid(ply) then return end
        local idx = net.ReadUInt(16)
        local tx  = net.ReadUInt(8)
        local ty  = net.ReadUInt(8)

        local inv = ply.Inventory
        if not inv or not inv[idx] then return end

        local item = inv[idx]
        local w, h = INV.GetItemSize(item)
        if INV.IsAreaFree(inv, tx, ty, w, h, idx, INV.GRID_W, INV.GRID_H) then
            item.x, item.y = tx, ty
        end
        INV.SyncInventory(ply)
    end)

    net.Receive("inventory_drop", function(_, ply)
        if not IsValid(ply) then return end
        local idx = net.ReadUInt(16)
        local inv = ply.Inventory
        if not inv or not inv[idx] then return end

        local item = inv[idx]
        if item.used then INV.UnequipItem(ply, item) end

        local def = Psalm.Items[item.id]
        if def then
            local tr = ply:GetEyeTrace()
            INV.SpawnItem(tr.HitPos + tr.HitNormal * 10, item.id)
        end

        table.remove(inv, idx)
        INV.SyncInventory(ply)
        net.Start("inventory_drop_result"); net.WriteBool(true); net.Send(ply)
    end)

    net.Receive("container_open", function(_, ply)
        local ent  = net.ReadEntity()
        local pass = net.ReadString()
        if not IsValid(ent) then return end
        if not IsValid(ply) then return end
        if ply:GetPos():DistToSqr(ent:GetPos()) > INV.CONTAINER_DIST_SQR then return end

        local def = Psalm.Containers[ent:GetContainerID()]
        if not def then return end

        if ent:GetPassword() == pass then
            ply.ContainerAccess = ply.ContainerAccess or {}
            ply.ContainerAccess[ent] = true
            INV.OpenContainer(ply, ent, true)
        else
            net.Start("container_open")
                net.WriteEntity(ent)
                net.WriteBool(true)
                net.WriteString(def.name or "Container")
                net.WriteString("Неверный пароль")
            net.Send(ply)
        end
    end)

    net.Receive("container_move_to_inv", function(_, ply)
        if not IsValid(ply) then return end
        local ent = net.ReadEntity()
        local idx = net.ReadUInt(16)
        local tx  = net.ReadUInt(8)
        local ty  = net.ReadUInt(8)
        if not IsValid(ent) then return end
        if ply:GetPos():DistToSqr(ent:GetPos()) > INV.CONTAINER_DIST_SQR then return end

        local inv = ply.Inventory
        if not inv then INV.InitPlayer(ply); inv = ply.Inventory end

        local itemData = ent:RemoveItem(idx)
        if not itemData then return end

        local w, h = INV.GetItemSize(itemData)

        if tx < 1 or ty < 1 or not INV.IsAreaFree(inv, tx, ty, w, h, nil, INV.GRID_W, INV.GRID_H) then
            local fx, fy = INV.FindFreeSlot(inv, w, h, INV.GRID_W, INV.GRID_H)
            if not fx then
                ent:AddItem(itemData)
                Notify(ply, "Инвентарь полон.")
                return
            end
            tx, ty = fx, fy
        end

        itemData.x, itemData.y = tx, ty
        itemData.used = itemData.used or false
        table.insert(inv, itemData)

        INV.SyncInventory(ply)
        INV.BroadcastContainerSync(ent)
    end)

    net.Receive("container_move_to_cont", function(_, ply)
        if not IsValid(ply) then return end
        local ent = net.ReadEntity()
        local idx = net.ReadUInt(16)
        local tx  = net.ReadUInt(8)
        local ty  = net.ReadUInt(8)

        if not IsValid(ent) then return end
        if ply:GetPos():DistToSqr(ent:GetPos()) > INV.CONTAINER_DIST_SQR then return end
        if ent:GetLootMode() then return end

        local inv = ply.Inventory
        if not inv or not inv[idx] then return end

        local itemData = inv[idx]
        local def = Psalm.Items[itemData.id]
        if not def then return end
        if not ent:CanHoldItem(def) then
            Notify(ply, "Контейнер перегружен.")
            return
        end

        if itemData.used then INV.UnequipItem(ply, itemData) end

        local gw, gh = ent:GetGridSize()
        local w, h   = INV.GetItemSize(itemData)

        if tx < 1 or ty < 1 or not INV.IsAreaFree(ent.ContainerItems, tx, ty, w, h, nil, gw, gh) then
            local fx, fy = INV.FindFreeSlot(ent.ContainerItems, w, h, gw, gh)
            if not fx then
                Notify(ply, "Нет места в контейнере.")
                return
            end
            tx, ty = fx, fy
        end

        table.remove(inv, idx)
        itemData.x, itemData.y = tx, ty
        table.insert(ent.ContainerItems, itemData)

        INV.SyncInventory(ply)
        INV.BroadcastContainerSync(ent)
    end)

    net.Receive("container_admin_setpass", function(_, ply)
        if not IsValid(ply) or not ply:IsAdmin() then return end
        local ent  = net.ReadEntity()
        local pass = net.ReadString()
        if IsValid(ent) and ent.SetPassword then ent:SetPassword(pass) end
    end)

----------------------------------------------------------------
-- CLIENT
----------------------------------------------------------------
elseif CLIENT then

    local CELL_SIZE = 64
    INV.CELL_SIZE = CELL_SIZE

    local DRAG_ID = "ps_inv_drag"

    ----------------------------------------------------------------
    -- Fonts
    ----------------------------------------------------------------
    local existing_fonts = {}
    function ARCreateFont(name, font, size, weight, opaque, strike)
        font   = font or "Tahoma"
        weight = weight or 500
        local base = {
            font = font, size = size, weight = weight,
            blursize = 0, scanlines = 0, antialias = true,
            extended = true, rotary = strike,
        }
        surface.CreateFont(name,             table.Merge(table.Copy(base), { additive = false }))
        surface.CreateFont(name .. "_bright", table.Merge(table.Copy(base), { blursize = 4, scanlines = 2 }))
        surface.CreateFont(name .. "_active", table.Merge(table.Copy(base), { blursize = 6, scanlines = 2 }))
        existing_fonts[name] = font
        existing_fonts[name .. "_bright"] = font
        existing_fonts[name .. "_active"] = font
    end

    local OCR, CONDENSED = "OCR A Becker RUS-LAT", "Roboto Condensed Light"
    ARCreateFont("ar_beck16",   OCR,       16)
    ARCreateFont("ar_beck20",   OCR,       20)
    ARCreateFont("ar_tahoma24", "Corbel",  24, 0, true)
    ARCreateFont("ar_holo_14",  CONDENSED, 14, 200)
    ARCreateFont("ar_holo_20",  CONDENSED, 20, 200)

    function CalcFontSize(text, font)
        surface.SetFont(font)
        return surface.GetTextSize(text)
    end

    function ARDrawText(x, y, text, font, color, bright, alignx, aligny, altcol)
        local lw, lh = CalcFontSize(text, font)
        local ofy = 0
        if aligny == TEXT_ALIGN_CENTER then ofy = -lh / 2 end
        if aligny == TEXT_ALIGN_BOTTOM then ofy = -lh end
        if bright and bright > 0 then
            local c = altcol or color
            draw.DrawText(text, font .. "_bright", x, y + ofy,
                Color(c.r, c.g, c.b, 255 * bright), alignx)
        end
        draw.DrawText(text, font, x, y + ofy,
            Color(color.r, color.g, color.b, color.a), alignx)
        return lw, lh
    end

    ----------------------------------------------------------------
    -- ITEM BUTTON
    ----------------------------------------------------------------

    local ITEM_BTN = {}
    function ITEM_BTN:Init()
        self:Droppable(DRAG_ID)
        self:SetText("")
    end

    function ITEM_BTN:Setup(item, index, gridPanel)
        self.itemData    = item
        self.sourceIndex = index
        self.sourceGrid  = gridPanel

        local def = Psalm.Items[item.id] or { name = "?", gridW = 1, gridH = 1 }
        self.def = def
        local w, h = INV.GetItemSize(item)

        self:SetSize(w * CELL_SIZE, h * CELL_SIZE)
        self:SetPos(((item.x or 1) - 1) * CELL_SIZE, ((item.y or 1) - 1) * CELL_SIZE)
        self:InvalidateParent(true)

        self.DoClick = function()
            INV.InspectItem(item, index, gridPanel)
        end
        self.DoRightClick = function()
            INV.ShowItemContext(item, index, gridPanel)
        end
    end

    function ITEM_BTN:Paint(w, h)
        local def = self.def
        if not def then return end

        local isUsed = self.itemData.used
        local isHov  = self:IsHovered()
        local bg
        if isUsed then
            bg = isHov and Color(60, 120, 60, 240) or Color(40, 90, 40, 220)
        else
            bg = isHov and Color(65, 68, 72, 240) or Color(45, 48, 52, 220)
        end

        draw.RoundedBox(4, 2, 2, w - 4, h - 4, bg)
        surface.SetDrawColor(isUsed and Color(120, 255, 120, 200) or Color(80, 85, 90, 200))
        surface.DrawOutlinedRect(2, 2, w - 4, h - 4)

        if def.image then
            surface.SetDrawColor(255, 255, 255, 255)
            surface.SetMaterial(def.image)
            local pad = math.min(w, h) * 0.15
            surface.DrawTexturedRect(pad, pad, w - pad * 2, h - pad * 2)
        end

        draw.SimpleText(def.name or "?", "DermaDefault", w / 2, h - 12,
            Color(240, 240, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        if isUsed then
            draw.SimpleText("ИСПОЛЬЗУЕТСЯ", "DermaDefault", w / 2, 12,
                Color(200, 255, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
    end

    vgui.Register("Psalm.Inv.ItemButton", ITEM_BTN, "DButton")

    ----------------------------------------------------------------
    -- GRID PANEL
    ----------------------------------------------------------------

    local GRID = {}
    function GRID:Init()
        self.gridW    = INV.GRID_W
        self.gridH    = INV.GRID_H
        self.items    = {}
        self.itemBtns = {}
        self.gridKey  = "player"
        self:SetSize(self.gridW * CELL_SIZE, self.gridH * CELL_SIZE)

        self.previewValid = false
        self.showPreview  = false
        self._lastHover   = 0

        self:Receiver(DRAG_ID, function(recv, tbl, dropped, button)
            self:HandleDrop(recv, tbl, dropped, button)
        end)
    end

    function GRID:Setup(items, gw, gh, key, ent)
        self.items   = items or {}
        self.gridW   = gw or INV.GRID_W
        self.gridH   = gh or INV.GRID_H
        self.gridKey = key or "player"
        self.ent     = ent
        self:SetSize(self.gridW * CELL_SIZE, self.gridH * CELL_SIZE)
        self:Rebuild()
    end

    function GRID:Rebuild()
        for _, b in ipairs(self.itemBtns) do
            if IsValid(b) then b:Remove() end
        end
        self.itemBtns = {}
        for i, item in ipairs(self.items) do
            local btn = vgui.Create("Psalm.Inv.ItemButton", self)
            btn:Setup(item, i, self)
            table.insert(self.itemBtns, btn)
        end
    end

    function GRID:HandleDrop(recv, tbl, dropped, button)
        if not button or not button.itemData or not button.sourceGrid then return end

        local info = tbl[1]
        local mx, my = gui.MousePos()
        local ghostX = mx - (info._x or 0)
        local ghostY = my - (info._y or 0)
        local px, py = self:LocalToScreen(0, 0)
        local cx = math.floor((ghostX - px) / CELL_SIZE) + 1
        local cy = math.floor((ghostY - py) / CELL_SIZE) + 1

        local w, h = INV.GetItemSize(button.itemData)

        cx = math.Clamp(cx, 1, math.max(1, self.gridW - w + 1))
        cy = math.Clamp(cy, 1, math.max(1, self.gridH - h + 1))

        local ignoreIdx = (button.sourceGrid == self) and button.sourceIndex or nil
        local valid = INV.IsAreaFree(self.items, cx, cy, w, h, ignoreIdx, self.gridW, self.gridH)

        self._previewX, self._previewY = cx, cy
        self._previewW, self._previewH = w, h
        self.previewValid = valid
        self.showPreview  = not dropped
        self._lastHover   = CurTime()

        if not dropped then return end
        self.showPreview = false
        if not valid then return end

        local source = button.sourceGrid
        if source == self then
            net.Start("inventory_move")
                net.WriteUInt(button.sourceIndex, 16)
                net.WriteUInt(cx, 8)
                net.WriteUInt(cy, 8)
            net.SendToServer()
        elseif source.gridKey == "player" and self.gridKey == "container" then
            net.Start("container_move_to_cont")
                net.WriteEntity(self.ent)
                net.WriteUInt(button.sourceIndex, 16)
                net.WriteUInt(cx, 8)
                net.WriteUInt(cy, 8)
            net.SendToServer()
        elseif source.gridKey == "container" and self.gridKey == "player" then
            net.Start("container_move_to_inv")
                net.WriteEntity(source.ent)
                net.WriteUInt(button.sourceIndex, 16)
                net.WriteUInt(cx, 8)
                net.WriteUInt(cy, 8)
            net.SendToServer()
        end
    end

    function GRID:Paint(w, h)
        draw.RoundedBox(4, 0, 0, w, h, Color(22, 24, 27))

        surface.SetDrawColor(45, 48, 52)
        for x = 0, self.gridW do
            surface.DrawLine(x * CELL_SIZE, 0, x * CELL_SIZE, self.gridH * CELL_SIZE)
        end
        for y = 0, self.gridH do
            surface.DrawLine(0, y * CELL_SIZE, self.gridW * CELL_SIZE, y * CELL_SIZE)
        end

        if self.showPreview and CurTime() - (self._lastHover or 0) > 0.2 then
            self.showPreview = false
        end

        if self.showPreview then
            local color = self.previewValid and Color(100, 200, 100, 100) or Color(220, 80, 80, 100)
            surface.SetDrawColor(color)
            surface.DrawRect((self._previewX - 1) * CELL_SIZE + 2,
                             (self._previewY - 1) * CELL_SIZE + 2,
                             self._previewW * CELL_SIZE - 4,
                             self._previewH * CELL_SIZE - 4)
        end
    end

    vgui.Register("Psalm.Inv.GridPanel", GRID, "DPanel")

    ----------------------------------------------------------------
    -- Context menu (ПКМ)
    ----------------------------------------------------------------

    function INV.ShowItemContext(item, index, gridPanel)
        local def = Psalm.Items[item.id]
        if not def then return end

        local menu = vgui.Create("psOptions")
        menu:SetPos(gui.MousePos())

        if INV.GetItemType(item) == "permanent" then
            if item.used then
                menu:AddOption("Снять", function()
                    net.Start("inventory_use"); net.WriteUInt(index, 16); net.SendToServer()
                end)
            else
                menu:AddOption("Надеть", function()
                    net.Start("inventory_use"); net.WriteUInt(index, 16); net.SendToServer()
                end)
            end
        else
            menu:AddOption("Использовать", function()
                net.Start("inventory_use"); net.WriteUInt(index, 16); net.SendToServer()
            end)
        end

        if gridPanel and gridPanel.gridKey == "player" then
            menu:AddOption("Выбросить", function()
                net.Start("inventory_drop"); net.WriteUInt(index, 16); net.SendToServer()
            end)
        end
    end

    ----------------------------------------------------------------
    -- Inspect (ЛКМ)
    ----------------------------------------------------------------

    function INV.InspectItem(item, index, gridPanel)
        local util = INV.UtilPanel
        if not IsValid(util) then return end
        util:Clear()

        local def = Psalm.Items[item.id]
        if not def then return end

        local icon = vgui.Create("DModelPanel", util)
        icon:Dock(TOP)
        icon:SetTall(160)
        icon:DockMargin(0, 0, 0, 8)
        icon:SetModel(def.model or "models/props_junk/garbage_coffeemug001a.mdl")
        icon:SetFOV(45)
        icon:SetCamPos(Vector(60, 0, 40))
        icon:SetLookAt(Vector(0, 0, 20))
        icon:SetAmbientLight(Color(70, 70, 70))
        icon:SetDirectionalLight(BOX_FRONT, Color(255, 200, 180))
        icon:SetDirectionalLight(BOX_TOP, Color(255, 255, 255))
        icon:SetDirectionalLight(BOX_LEFT, Color(100, 150, 255))
        icon.LayoutEntity = function() end

        local header = vgui.Create("psHeader", util)
        header:Dock(TOP)
        header:SetTall(36)
        header:SetText(string.utf8upper(def.name or "?"))

        local desc = vgui.Create("DLabel", util)
        desc:Dock(TOP)
        desc:SetTall(50)
        desc:SetWrap(true)
        desc:SetText(def.desc or "")
        desc:SetTextColor(Color(180, 180, 180))
        desc:SetFont("DermaDefault")

        local meta = vgui.Create("DLabel", util)
        meta:Dock(TOP)
        meta:SetTall(20)
        meta:DockMargin(0, 0, 0, 8)
        meta:SetText(string.format("Вес: %.1f кг   |   %s",
            def.weight or 0,
            INV.GetItemType(item) == "permanent" and "Постоянный" or "Расходник"))
        meta:SetTextColor(Color(150, 150, 150))

        local actions = vgui.Create("DScrollPanel", util)
        actions:Dock(FILL)

        local function addAction(label, cb)
            local b = vgui.Create("psButton", actions)
            b:Dock(TOP)
            b:DockMargin(0, 2, 0, 2)
            b:SetTall(36)
            b:SetText(label)
            b.DoClick = cb
        end

        if INV.GetItemType(item) == "permanent" then
            if item.used then
                addAction("Снять", function()
                    net.Start("inventory_use"); net.WriteUInt(index, 16); net.SendToServer()
                end)
            else
                addAction("Надеть", function()
                    net.Start("inventory_use"); net.WriteUInt(index, 16); net.SendToServer()
                end)
            end
        else
            addAction("Использовать", function()
                net.Start("inventory_use"); net.WriteUInt(index, 16); net.SendToServer()
            end)
        end

        if gridPanel and gridPanel.gridKey == "player" then
            addAction("Выбросить", function()
                net.Start("inventory_drop"); net.WriteUInt(index, 16); net.SendToServer()
            end)
        end

        if gridPanel and gridPanel.gridKey == "container" then
            addAction("Взять в инвентарь", function()
                net.Start("container_move_to_inv")
                    net.WriteEntity(gridPanel.ent)
                    net.WriteUInt(index, 16)
                    net.WriteUInt(0, 8)
                    net.WriteUInt(0, 8)
                net.SendToServer()
            end)
        end
    end

    ----------------------------------------------------------------
    -- Status panel
    ----------------------------------------------------------------

    local function DrawStatusPanel(parent)
        local status = vgui.Create("psPanel", parent)
        status:Dock(BOTTOM)
        status:SetTall(110)
        status:DockMargin(0, 8, 0, 0)

        status.Paint = function(s, w, h)
            draw.RoundedBox(4, 0, 0, w, h, Color(25, 25, 30, 220))
            surface.SetDrawColor(45, 48, 52)
            surface.DrawOutlinedRect(0, 0, w, h)

            local lp = LocalPlayer()
            local hp, maxhp = lp:Health(), lp:GetMaxHealth()
            local armor = lp:Armor()
            local wgt = INV.GetInventoryWeight(lp.Inventory)
            local pad = 10

            draw.SimpleText("HP", "DermaDefault", pad, 10, Color(200, 200, 200))
            draw.SimpleText(hp .. " / " .. maxhp, "DermaDefault", w - pad, 10,
                Color(200, 200, 200), TEXT_ALIGN_RIGHT)
            draw.RoundedBox(2, pad, 26, w - pad * 2, 8, Color(40, 40, 45))
            draw.RoundedBox(2, pad, 26, (w - pad * 2) * (hp / maxhp), 8, Color(200, 60, 60))

            draw.SimpleText("БРОНЯ", "DermaDefault", pad, 42, Color(200, 200, 200))
            draw.SimpleText(armor, "DermaDefault", w - pad, 42,
                Color(200, 200, 200), TEXT_ALIGN_RIGHT)
            draw.RoundedBox(2, pad, 58, w - pad * 2, 8, Color(40, 40, 45))
            draw.RoundedBox(2, pad, 58, (w - pad * 2) * (armor / 100), 8, Color(60, 150, 200))

            draw.SimpleText(string.format("Вес: %.1f кг", wgt),
                "DermaDefault", pad, 78, Color(180, 180, 180))
        end
    end

    ----------------------------------------------------------------
    -- Main window
    ----------------------------------------------------------------

    INV.Panel           = nil
    INV.UtilPanel       = nil
    INV.CurrentContainer = nil
    INV.RefreshLayout   = nil
    INV.PlayerGrid      = nil
    INV.ContainerGrid   = nil
    INV.DropZone        = nil

    local function BuildInventoryView(center)
        local holder = vgui.Create("DPanel", center)
        holder:Dock(FILL)
        holder.Paint = function() end

        local header = vgui.Create("psHeader", holder)
        header:Dock(TOP)
        header:SetTall(32)
        header:SetText("ИНВЕНТАРЬ")

        local grid = vgui.Create("Psalm.Inv.GridPanel", holder)
        grid:Dock(TOP)
        grid:DockMargin(0, 6, 0, 8)
        grid:Setup(LocalPlayer().Inventory, INV.GRID_W, INV.GRID_H, "player", nil)
        INV.PlayerGrid = grid
        INV.ContainerGrid = nil

        local dropZone = vgui.Create("psButton", holder)
        dropZone:Dock(TOP)
        dropZone:SetTall(70)
        dropZone:DockMargin(0, 4, 0, 4)
        dropZone:SetText("")
        INV.DropZone = dropZone

        dropZone.Paint = function(s, w, h)
            local active = s._lastDrag and (CurTime() - s._lastDrag < 0.15)
            local hov = s:IsHovered()
            local bg
            if active then
                bg = Color(140, 70, 70, 230)
            elseif hov then
                bg = Color(100, 55, 55, 220)
            else
                bg = Color(70, 40, 40, 200)
            end
            draw.RoundedBox(4, 0, 0, w, h, bg)
            surface.SetDrawColor(active and Color(255, 180, 180) or Color(150, 90, 90))
            surface.DrawOutlinedRect(0, 0, w, h)
            draw.SimpleText("ПЕРЕТАЩИ ПРЕДМЕТ СЮДА, ЧТОБЫ ВЫБРОСИТЬ",
                "DermaLarge", w / 2, h / 2, Color(255, 220, 220),
                TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        dropZone:Receiver(DRAG_ID, function(s, tbl, dropped, button)
            s._lastDrag = CurTime()
            if not dropped then return end
            if not button or not button.itemData or not button.sourceGrid then return end
            if button.sourceGrid.gridKey ~= "player" then return end
            net.Start("inventory_drop")
                net.WriteUInt(button.sourceIndex, 16)
            net.SendToServer()
        end)

        local wl = vgui.Create("DLabel", holder)
        wl:Dock(TOP)
        wl:SetTall(20)
        wl:SetTextColor(Color(160, 160, 160))
        wl:SetText(string.format("Предметов: %d / %d",
            #(LocalPlayer().Inventory or {}), INV.GRID_W * INV.GRID_H))
    end

    local function BuildContainerView(center, cData)
        local wrapper = vgui.Create("DPanel", center)
        wrapper:Dock(FILL)
        wrapper.Paint = function() end

        local pWrap = vgui.Create("DPanel", wrapper)
        pWrap:Dock(LEFT)
        pWrap:SetWide(INV.GRID_W * CELL_SIZE + 8)
        pWrap.Paint = function() end

        local pHeader = vgui.Create("psHeader", pWrap)
        pHeader:Dock(TOP)
        pHeader:SetTall(32)
        pHeader:SetText("ИНВЕНТАРЬ")

        local pGrid = vgui.Create("Psalm.Inv.GridPanel", pWrap)
        pGrid:Dock(TOP)
        pGrid:DockMargin(0, 6, 0, 0)
        pGrid:Setup(LocalPlayer().Inventory, INV.GRID_W, INV.GRID_H, "player", nil)
        INV.PlayerGrid = pGrid

        local cWrap = vgui.Create("DPanel", wrapper)
        cWrap:Dock(LEFT)
        cWrap:DockMargin(12, 0, 0, 0)
        cWrap.Paint = function() end

        local cHeader = vgui.Create("psHeader", cWrap)
        cHeader:Dock(TOP)
        cHeader:SetTall(32)
        cHeader:SetText(cData.name or "КОНТЕЙНЕР")

        local def = cData.def or {}
        local gw, gh = def.gridW or 5, def.gridH or 4

        local cGrid = vgui.Create("Psalm.Inv.GridPanel", cWrap)
        cGrid:Dock(TOP)
        cGrid:DockMargin(0, 6, 0, 0)
        cGrid:Setup(cData.items, gw, gh, "container", cData.ent)
        INV.ContainerGrid = cGrid

        local wl = vgui.Create("DLabel", cWrap)
        wl:Dock(TOP)
        wl:SetTall(20)
        wl:DockMargin(0, 4, 0, 0)
        wl:SetTextColor(Color(160, 160, 160))
        wl:SetText(string.format("Вес: %.1f / %.1f кг%s",
            cData.curWeight or 0, cData.maxWeight or 100,
            cData.lootOnly and "   (только забор)" or ""))

        local close = vgui.Create("psButton", wrapper)
        close:Dock(BOTTOM)
        close:SetTall(34)
        close:DockMargin(0, 8, 0, 0)
        close:SetText("ЗАКРЫТЬ КОНТЕЙНЕР")
        close.DoClick = function()
            INV.CurrentContainer = nil
            INV.RefreshLayout()
        end
    end

    function INV.OpenMenu()
        if IsValid(INV.Panel) then
            INV.Panel:Remove()
            return
        end

        local frame = vgui.Create("psFrame")
        frame:SetSize(ScrW(), ScrH())
        frame:MakePopup()

        local root = vgui.Create("DPanel", frame)
        root:Dock(FILL)
        root:DockMargin(32, 48, 32, 32)
        root.Paint = function() end

        local left = vgui.Create("psPanel", root)
        left:Dock(LEFT)
        left:SetWide(320)
        left:DockMargin(0, 0, 8, 0)

        local char = vgui.Create("DModelPanel", left)
        char:Dock(FILL)
        char:SetModel(LocalPlayer():GetModel())
        char:SetFOV(42)
        char:SetCamPos(Vector(55, 0, 55))
        char:SetLookAt(Vector(0, 0, 55))
        char:SetAmbientLight(Color(70, 70, 80))
        char:SetDirectionalLight(BOX_FRONT, Color(255, 200, 180))
        char:SetDirectionalLight(BOX_TOP,   Color(255, 255, 255))
        char:SetDirectionalLight(BOX_LEFT,  Color(100, 150, 255))
        char:SetAnimated(true)
        timer.Simple(0.1, function()
            if IsValid(char) and IsValid(char.Entity) then
                char.Entity:SetSkin(LocalPlayer():GetSkin())
                for i = 0, char.Entity:GetNumBodyGroups() - 1 do
                    char.Entity:SetBodygroup(i, LocalPlayer():GetBodygroup(i))
                end
                char.Entity:SetAngles(Angle(0, 180, 0))
            end
        end)

        DrawStatusPanel(left)

        local right = vgui.Create("psPanel", root)
        right:Dock(RIGHT)
        right:SetWide(380)
        right:DockMargin(8, 0, 0, 0)

        local rHeader = vgui.Create("psHeader", right)
        rHeader:Dock(TOP)
        rHeader:SetTall(36)
        rHeader:SetText("ИНФО / ДЕЙСТВИЯ")

        local util = vgui.Create("DPanel", right)
        util:Dock(FILL)
        util:DockMargin(10, 8, 10, 10)
        util.Paint = function() end
        INV.UtilPanel = util

        local center = vgui.Create("DPanel", root)
        center:Dock(FILL)
        center:DockMargin(8, 0, 8, 0)
        center.Paint = function() end

        INV.RefreshLayout = function()
            if not IsValid(frame) then return end
            for _, c in ipairs(center:GetChildren()) do
                if IsValid(c) then c:Remove() end
            end
            INV.PlayerGrid    = nil
            INV.ContainerGrid = nil
            INV.DropZone      = nil

            if INV.CurrentContainer then
                BuildContainerView(center, INV.CurrentContainer)
            else
                BuildInventoryView(center)
            end

            if IsValid(util) then
                util:Clear()
                local hint = vgui.Create("DLabel", util)
                hint:Dock(TOP)
                hint:SetTall(40)
                hint:SetText("ЛКМ по предмету — подробности\nПКМ — быстрые действия\nDrag — перемещение / выброс")
                hint:SetWrap(true)
                hint:SetTextColor(Color(140, 140, 140))
            end
        end

        INV.RefreshLayout()
        INV.Panel = frame

        frame.OnRemove = function()
            if INV.Panel == frame then
                INV.Panel          = nil
                INV.RefreshLayout  = nil
                INV.UtilPanel      = nil
                INV.PlayerGrid     = nil
                INV.ContainerGrid  = nil
                INV.DropZone       = nil
            end
        end
    end

    concommand.Add("inventory_open", INV.OpenMenu)

    ----------------------------------------------------------------
    -- Net receivers (CLIENT)
    ----------------------------------------------------------------

    net.Receive("inventory_sync", function()
        LocalPlayer().Inventory = net.ReadTable() or {}
        if IsValid(INV.Panel) and INV.RefreshLayout then
            INV.RefreshLayout()
        end
    end)

    net.Receive("inventory_use_result", function() net.ReadBool() end)
    net.Receive("inventory_drop_result", function() net.ReadBool() end)

    net.Receive("container_open", function()
        local ent      = net.ReadEntity()
        local needPass = net.ReadBool()
        local name     = net.ReadString()

        if needPass then
            local errMsg = net.ReadString()

            local pf = vgui.Create("DFrame")
            pf:SetSize(320, 160)
            pf:Center()
            pf:SetTitle("Пароль: " .. name)
            pf:MakePopup()

            if errMsg ~= "" then
                local lbl = vgui.Create("DLabel", pf)
                lbl:SetPos(50, 32); lbl:SetSize(220, 20)
                lbl:SetText(errMsg); lbl:SetColor(Color(255, 100, 100))
            end

            local entry = vgui.Create("DTextEntry", pf)
            entry:SetPos(50, 60); entry:SetSize(220, 26)
            entry:SetText("")

            local btn = vgui.Create("psButton", pf)
            btn:SetPos(100, 100); btn:SetSize(120, 32)
            btn:SetText("ВВЕСТИ")
            btn.DoClick = function()
                net.Start("container_open")
                    net.WriteEntity(ent)
                    net.WriteString(entry:GetValue())
                net.SendToServer()
                pf:Close()
            end
            return
        end

        local lootOnly  = net.ReadBool()
        local curWeight = net.ReadFloat()
        local maxWeight = net.ReadFloat()
        local items     = net.ReadTable()

        INV.CurrentContainer = {
            ent       = ent,
            name      = name,
            lootOnly  = lootOnly,
            curWeight = curWeight,
            maxWeight = maxWeight,
            items     = items,
            def       = Psalm.Containers[ent:GetContainerID()],
        }

        if IsValid(INV.Panel) and INV.RefreshLayout then
            INV.RefreshLayout()
        else
            INV.OpenMenu()
        end
    end)

    net.Receive("container_sync", function()
        local ent       = net.ReadEntity()
        local curWeight = net.ReadFloat()
        local items     = net.ReadTable()

        if INV.CurrentContainer and INV.CurrentContainer.ent == ent then
            INV.CurrentContainer.curWeight = curWeight
            INV.CurrentContainer.items     = items
            if IsValid(INV.Panel) and INV.RefreshLayout then
                INV.RefreshLayout()
            end
        end
    end)

    ----------------------------------------------------------------
    -- Spawn menu
    ----------------------------------------------------------------

    local function DrawCatButton(_, w, h, text, hover)
        draw.RoundedBox(8, 2, 2, w - 4, h - 4, Color(0, 0, 0, 80))
        draw.RoundedBox(8, 0, 0, w, h,
            hover and Color(70, 130, 200, 230) or Color(40, 40, 40, 220))
        surface.SetDrawColor(255, 255, 255, 40)
        surface.DrawOutlinedRect(0, 0, w, h)
        ARDrawText(w / 2, h / 2, text, "ar_beck20",
            hover and Color(255, 255, 255) or Color(200, 200, 200), 0.2, 1, 1)
    end

    local function DrawItemButton(_, w, h, item, hover)
        draw.RoundedBox(6, 4, 4, w - 8, h - 8, Color(0, 0, 0, 100))
        draw.RoundedBox(6, 0, 0, w, h,
            hover and Color(80, 80, 80, 240) or Color(50, 50, 50, 220))
        surface.SetDrawColor(255, 255, 255, 30)
        surface.DrawOutlinedRect(0, 0, w, h)
        if item.image then
            surface.SetDrawColor(255, 255, 255, 255)
            surface.SetMaterial(item.image)
            local sz = math.min(w, h) * 0.6
            surface.DrawTexturedRect((w - sz) / 2, (h - sz) / 2 - 10, sz, sz)
        end
        ARDrawText(w / 2, h - 20, item.name or "?", "ar_beck16",
            Color(255, 255, 255), 0.2, 1, 1)
    end

    local function DrawContButton(_, w, h, def, hover)
        draw.RoundedBox(6, 4, 4, w - 8, h - 8, Color(0, 0, 0, 100))
        draw.RoundedBox(6, 0, 0, w, h,
            hover and Color(80, 80, 80, 240) or Color(50, 50, 50, 220))
        surface.SetDrawColor(255, 255, 255, 30)
        surface.DrawOutlinedRect(0, 0, w, h)
        ARDrawText(w / 2, h / 2, def.name or "?", "ar_beck16",
            Color(255, 255, 255), 0.2, 1, 1)
    end

    local function BuildSpawnMenu(groups, getEntry, onSpawn, drawFn, baseWidth)
        local CPanel = vgui.Create("DPanel")
        CPanel.Paint = function() end

        local CList = vgui.Create("DScrollPanel", CPanel)
        CList:Dock(FILL)

        timer.Simple(0.3, function()
            if not IsValid(CList) then return end
            local counter, curpans = 0, {}
            for catName, list in SortedPairs(groups) do
                local cat = vgui.Create("DButton", CList)
                cat:SetSize(300, 45)
                cat:SetPos(0, 45 * counter)
                cat:SetText("")
                cat.Paint = function(s, w, h) DrawCatButton(s, w, h, catName, s:IsHovered()) end
                cat.DoClick = function()
                    if not LocalPlayer():IsAdmin() then return end
                    local wide = CPanel:GetWide()
                    for _, v in ipairs(curpans) do v:Remove() end
                    curpans = {}

                    local ax, ay, rh = 330, 0, 0
                    for _, id in ipairs(list) do
                        local def = getEntry(id)
                        if def and not def.nospawn then
                            local btn = vgui.Create("DButton", CList)
                            btn:SetText("")
                            btn:SetSize(baseWidth, 94)
                            if ax + btn:GetWide() > wide then
                                ax = 330; ay = ay + rh; rh = 0
                            end
                            btn:SetPos(ax, ay)
                            ax = ax + btn:GetWide() + 5
                            rh = math.max(rh, btn:GetTall())
                            btn.DoClick = function() onSpawn(id) end
                            btn.Paint = function(s, w, h) drawFn(s, w, h, def, s:IsHovered()) end
                            table.insert(curpans, btn)
                        end
                    end
                end
                counter = counter + 1
            end
        end)

        return CPanel
    end

    spawnmenu.AddCreationTab("Предметы C44", function()
        local groups = {}
        for k, v in pairs(Psalm.Items) do
            if istable(v) and v.category then
                groups[v.category] = groups[v.category] or {}
                table.insert(groups[v.category], k)
            end
        end
        return BuildSpawnMenu(
            groups,
            function(id) return Psalm.Items[id] end,
            function(id)
                net.Start("inventory_spawn_item"); net.WriteString(id); net.SendToServer()
            end,
            DrawItemButton, 85)
    end, "icon16/package.png", 200)

    spawnmenu.AddCreationTab("Контейнеры C44", function()
        local groups = {}
        for k, v in pairs(Psalm.Containers) do
            if istable(v) then
                local cat = v.category or "Разное"
                groups[cat] = groups[cat] or {}
                table.insert(groups[cat], k)
            end
        end
        return BuildSpawnMenu(
            groups,
            function(id) return Psalm.Containers[id] end,
            function(id)
                net.Start("inventory_spawn_container"); net.WriteString(id); net.SendToServer()
            end,
            DrawContButton, 150)
    end, "icon16/box.png", 201)

end