-- GRID inventory interface. This file is client-only and loaded after the shared
-- inventory definitions and the framework's base UI controls.
if not CLIENT then return end

Psalm = Psalm or {}
Psalm.Inv = Psalm.Inv or {}
Psalm.Items = Psalm.Items or {}
Psalm.Containers = Psalm.Containers or {}

local INV = Psalm.Inv
local DRAG_NAME = "Psalm.Inventory.Item"
local CELL = 64
local palette = {
    background = Color(9, 13, 18, 248),
    panel = Color(16, 22, 29, 245),
    panelLight = Color(22, 30, 38, 245),
    line = Color(86, 105, 117, 100),
    text = Color(220, 229, 233),
    muted = Color(134, 151, 161),
    accent = Color(91, 190, 173),
    danger = Color(205, 90, 83)
}

local function send(action, writer)
    net.Start("Psalm.Inv.Action")
        net.WriteString(action)
        if writer then writer() end
    net.SendToServer()
end

local function refresh()
    if IsValid(INV.Frame) and INV.Refresh then INV.Refresh() end
end

local function getSize(item)
    local definition = Psalm.Items[item.id] or {}
    return math.max(1, definition.gridW or 1), math.max(1, definition.gridH or 1)
end

local function actionFor(item, grid)
    local menu = DermaMenu()
    local definition = Psalm.Items[item.id] or {}
    local permanent = definition.itemType == "permanent" or item.id:sub(1, 7) == "weapon_"
    if grid.kind == "player" then
        menu:AddOption(permanent and (item.used and "Снять" or "Надеть") or "Использовать", function()
            send("use", function() net.WriteString(item.uid) end)
        end)
        menu:AddOption("Выбросить", function()
            send("drop", function() net.WriteString(item.uid) end)
        end)
    elseif grid.kind == "container" and IsValid(grid.container) then
        menu:AddOption("Забрать", function()
            send("take", function()
                net.WriteEntity(grid.container); net.WriteString(item.uid); net.WriteUInt(0, 8); net.WriteUInt(0, 8)
            end)
        end)
    end
    menu:Open()
end

local ITEM = {}
function ITEM:Init()
    self:SetText("")
    self:Droppable(DRAG_NAME)
end

function ITEM:Configure(item, index, grid)
    self.item = item
    self.index = index
    self.grid = grid
    local definition = Psalm.Items[item.id] or {}
    self.definition = definition
    local w, h = getSize(item)
    self:SetSize(w * CELL - 6, h * CELL - 6)
    self:SetPos((item.x - 1) * CELL + 3, (item.y - 1) * CELL + 3)
    self.iconMaterial = isstring(definition.image) and Material(definition.image) or definition.image
end

function ITEM:DoClick()
    actionFor(self.item, self.grid)
end

function ITEM:DoRightClick()
    actionFor(self.item, self.grid)
end

function ITEM:Paint(w, h)
    local item, definition = self.item, self.definition or {}
    local hover = self:IsHovered()
    local fill = item.used and Color(30, 62, 57, 250) or (hover and Color(37, 53, 62, 250) or palette.panelLight)
    draw.RoundedBox(3, 0, 0, w, h, fill)
    surface.SetDrawColor(item.used and palette.accent or (hover and Color(135, 170, 175) or palette.line))
    surface.DrawOutlinedRect(0, 0, w, h, 1)
    local pad = 7
    if self.iconMaterial and not self.iconMaterial:IsError() then
        surface.SetMaterial(self.iconMaterial)
        surface.SetDrawColor(255, 255, 255, 235)
        local iconSize = math.min(w * 0.55, h * 0.55)
        surface.DrawTexturedRect((w - iconSize) / 2, math.max(5, (h - iconSize) / 2 - 5), iconSize, iconSize)
    elseif definition.model then
        draw.SimpleText("◇", "DermaLarge", w / 2, h / 2 - 5, palette.accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    draw.SimpleText(definition.name or item.id, "DermaDefaultBold", pad, h - 8, palette.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
    if (item.amount or 1) > 1 then
        draw.RoundedBox(2, w - 30, 5, 24, 18, Color(7, 10, 13, 220))
        draw.SimpleText(item.amount, "DermaDefaultBold", w - 18, 14, palette.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    if item.used then draw.SimpleText("EQUIPPED", "DermaDefault", pad, 7, palette.accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP) end
end
vgui.Register("Psalm.Inventory.Item", ITEM, "DButton")

local GRID = {}
function GRID:Init()
    self.items = {}
    self.kind = "player"
    self.buttons = {}
    self:SetPaintBackground(false)
    self:Receiver(DRAG_NAME, function(receiver, panels, dropped)
        if not dropped then return end
        local button = panels and panels[1]
        if not IsValid(button) or not button.item or not button.grid then return end
        local mouseX, mouseY = gui.MousePos()
        local localX, localY = self:ScreenToLocal(mouseX, mouseY)
        local itemW, itemH = getSize(button.item)
        local x = math.floor(localX / CELL) + 1
        local y = math.floor(localY / CELL) + 1
        x = math.Clamp(x, 1, math.max(1, self.gridW - itemW + 1))
        y = math.Clamp(y, 1, math.max(1, self.gridH - itemH + 1))
        local source = button.grid
        if source == self then
            if self.kind == "player" then
                send("move", function() net.WriteString("player"); net.WriteString(button.item.uid); net.WriteUInt(x, 8); net.WriteUInt(y, 8) end)
            elseif IsValid(self.container) then
                send("move", function() net.WriteString("container"); net.WriteEntity(self.container); net.WriteString(button.item.uid); net.WriteUInt(x, 8); net.WriteUInt(y, 8) end)
            end
        elseif source.kind == "player" and self.kind == "container" and IsValid(self.container) then
            send("put", function() net.WriteEntity(self.container); net.WriteString(button.item.uid); net.WriteUInt(x, 8); net.WriteUInt(y, 8) end)
        elseif source.kind == "container" and self.kind == "player" and IsValid(source.container) then
            send("take", function() net.WriteEntity(source.container); net.WriteString(button.item.uid); net.WriteUInt(x, 8); net.WriteUInt(y, 8) end)
        end
    end)
end

function GRID:Setup(items, width, height, kind, container)
    self.items = items or {}
    self.gridW = width or INV.GRID_W
    self.gridH = height or INV.GRID_H
    self.kind = kind or "player"
    self.container = container
    self:SetSize(self.gridW * CELL, self.gridH * CELL)
    for _, child in ipairs(self:GetChildren()) do child:Remove() end
    self.buttons = {}
    for index, item in ipairs(self.items) do
        local button = vgui.Create("Psalm.Inventory.Item", self)
        button:Configure(item, index, self)
        self.buttons[#self.buttons + 1] = button
    end
end

function GRID:Paint(w, h)
    draw.RoundedBox(3, 0, 0, w, h, palette.background)
    surface.SetDrawColor(palette.line)
    for x = 0, self.gridW do surface.DrawLine(x * CELL, 0, x * CELL, h) end
    for y = 0, self.gridH do surface.DrawLine(0, y * CELL, w, y * CELL) end
end
vgui.Register("Psalm.Inventory.Grid", GRID, "DPanel")

local function header(parent, text)
    local label = vgui.Create("DLabel", parent)
    label:Dock(TOP)
    label:SetTall(32)
    label:SetFont("DermaDefaultBold")
    label:SetTextColor(palette.text)
    label:SetText(string.upper(text or "INVENTORY"))
    label:DockMargin(0, 0, 0, 7)
    return label
end

local function gridBlock(parent, title, items, width, height, kind, ent)
    local block = vgui.Create("DPanel", parent)
    block:SetWide(width * CELL)
    block:Dock(LEFT)
    block:DockMargin(0, 0, 16, 0)
    block:SetPaintBackground(false)
    header(block, title)
    local grid = vgui.Create("Psalm.Inventory.Grid", block)
    grid:Dock(TOP)
    grid:Setup(items, width, height, kind, ent)
    local footer = vgui.Create("DLabel", block)
    footer:Dock(TOP)
    footer:SetTall(25)
    footer:DockMargin(0, 7, 0, 0)
    footer:SetFont("DermaDefault")
    footer:SetTextColor(palette.muted)
    footer:SetText(string.format("%d × %d CELLS   /   %d ITEMS", width, height, #items))
    return block, grid
end

function INV.OpenMenu()
    if IsValid(INV.Frame) then INV.Frame:Remove(); return end
    local frame = vgui.Create("DFrame")
    frame:SetSize(math.min(ScrW() - 80, 1180), math.min(ScrH() - 80, 760))
    frame:Center()
    frame:SetTitle("")
    frame:ShowCloseButton(false)
    frame:MakePopup()
    frame.Paint = function(_, w, h)
        draw.RoundedBox(5, 0, 0, w, h, palette.background)
        surface.SetDrawColor(palette.line); surface.DrawOutlinedRect(0, 0, w, h)
        draw.SimpleText("FIELD INVENTORY", "DermaLarge", 24, 20, palette.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        draw.SimpleText("PSALM  /  PERSONAL STORAGE", "DermaDefault", 26, 52, palette.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    end
    INV.Frame = frame

    local close = vgui.Create("DButton", frame)
    close:SetSize(36, 32); close:SetPos(frame:GetWide() - 50, 15); close:SetText("×")
    close:SetFont("DermaLarge"); close:SetTextColor(palette.text); close.Paint = function() end
    close.DoClick = function() frame:Close() end

    local body = vgui.Create("DPanel", frame)
    body:Dock(FILL); body:DockMargin(24, 82, 24, 24); body:SetPaintBackground(false)

    local side = vgui.Create("DPanel", body)
    side:Dock(LEFT); side:SetWide(210); side:DockMargin(0, 0, 20, 0)
    side.Paint = function(_, w, h)
        draw.RoundedBox(3, 0, 0, w, h, palette.panel)
        draw.SimpleText("CARRY LOAD", "DermaDefaultBold", 16, 18, palette.muted)
        local weight = INV.GetInventoryWeight(LocalPlayer().Inventory or {})
        draw.SimpleText(string.format("%.1f KG", weight), "DermaLarge", 16, 44, palette.text)
        draw.SimpleText("Drag items to reposition", "DermaDefault", 16, 88, palette.muted)
        draw.SimpleText("Right click for actions", "DermaDefault", 16, 108, palette.muted)
    end

    local area = vgui.Create("DPanel", body)
    area:Dock(FILL); area:SetPaintBackground(false)
    INV.Refresh = function()
        if not IsValid(area) then return end
        for _, child in ipairs(area:GetChildren()) do child:Remove() end
        local inventory = LocalPlayer().Inventory or {}
        if INV.CurrentContainer and IsValid(INV.CurrentContainer.ent) then
            local data = INV.CurrentContainer
            local def = data.def or {}
            gridBlock(area, "PERSONAL", inventory, INV.GRID_W, INV.GRID_H, "player")
            local _, containerGrid = gridBlock(area, data.name or def.name or "CONTAINER", data.items or {}, def.gridW or INV.GRID_W, def.gridH or INV.GRID_H, "container", data.ent)
            local closeContainer = vgui.Create("DButton", area)
            closeContainer:Dock(BOTTOM); closeContainer:SetTall(38); closeContainer:SetText("CLOSE CONTAINER")
            closeContainer:SetTextColor(palette.text); closeContainer.Paint = function(_, w, h) draw.RoundedBox(3, 0, 0, w, h, palette.panelLight) end
            closeContainer.DoClick = function() INV.CurrentContainer = nil; INV.Refresh() end
            INV.ContainerGrid = containerGrid
        else
            gridBlock(area, "PERSONAL STORAGE", inventory, INV.GRID_W, INV.GRID_H, "player")
            INV.ContainerGrid = nil
        end
    end
    INV.Refresh()

    frame.OnRemove = function()
        if INV.Frame == frame then INV.Frame, INV.Refresh, INV.PlayerGrid, INV.ContainerGrid = nil, nil, nil, nil end
    end
end

concommand.Add("inventory_open", INV.OpenMenu)

net.Receive("inventory_sync", function()
    LocalPlayer().Inventory = net.ReadTable() or {}
    refresh()
end)

net.Receive("inventory_use_result", function() net.ReadBool() end)
net.Receive("inventory_drop_result", function() net.ReadBool() end)

net.Receive("container_open", function()
    local ent, needPassword, name = net.ReadEntity(), net.ReadBool(), net.ReadString()
    if needPassword then
        local message = net.ReadString()
        local prompt = vgui.Create("DFrame")
        prompt:SetSize(340, 160); prompt:Center(); prompt:SetTitle(name); prompt:MakePopup()
        local info = vgui.Create("DLabel", prompt); info:Dock(TOP); info:DockMargin(12, 10, 12, 5); info:SetTall(22); info:SetText(message ~= "" and message or "Enter the container password")
        local entry = vgui.Create("DTextEntry", prompt); entry:Dock(TOP); entry:DockMargin(12, 0, 12, 8); entry:SetTall(28); entry:SetUpdateOnType(true)
        local submit = vgui.Create("DButton", prompt); submit:Dock(TOP); submit:DockMargin(12, 0, 12, 0); submit:SetTall(30); submit:SetText("UNLOCK")
        submit.DoClick = function()
            send("open", function() net.WriteEntity(ent); net.WriteString(string.sub(entry:GetValue(), 1, 128)) end)
            prompt:Close()
        end
        return
    end
    local lootOnly, currentWeight, maxWeight, items = net.ReadBool(), net.ReadFloat(), net.ReadFloat(), net.ReadTable()
    local def = IsValid(ent) and Psalm.Containers[ent:GetContainerID()] or {}
    INV.CurrentContainer = {ent = ent, name = name, lootOnly = lootOnly, curWeight = currentWeight, maxWeight = maxWeight, items = items or {}, def = def}
    if not IsValid(INV.Frame) then INV.OpenMenu() else refresh() end
end)

net.Receive("container_sync", function()
    local ent, weight, items = net.ReadEntity(), net.ReadFloat(), net.ReadTable()
    if not INV.CurrentContainer or INV.CurrentContainer.ent ~= ent then return end
    INV.CurrentContainer.curWeight = weight
    INV.CurrentContainer.items = items or {}
    refresh()
end)
