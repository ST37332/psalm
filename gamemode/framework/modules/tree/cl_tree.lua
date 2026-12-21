Psalm.Tree = Psalm.Tree or {}

local function applySnapshot(snapshot)
    if type(snapshot) ~= "table" then return end
    local unlocked = snapshot.unlocked or snapshot
    if type(unlocked) ~= "table" then unlocked = {} end
    local points = snapshot.points or {}
    if type(points) ~= "table" then points = {} end
    Psalm.Tree.ClientSnapshot = {
        version = tonumber(snapshot.version) or 0,
        unlocked = unlocked,
        points = points,
    }
    Psalm.Tree.ClientUnlocked = unlocked
    Psalm.Tree.ClientPoints = points
    hook.Run("Psalm.Tree.OnClientSync", Psalm.Tree.ClientSnapshot)
end

if Psalm.Net and Psalm.Net.Hook then
    Psalm.Net:Hook("tree.snapshot", function(snapshot)
        applySnapshot(snapshot)
    end)
end

-- Legacy protocol remains readable for older servers and standalone tests.
net.Receive("Psalm.Tree.Sync", function()
    applySnapshot({version = 0, unlocked = net.ReadTable() or {}})
end)

local FONT_NODE = (Psalm.Fonts and Psalm.Fonts.DIN_Pro_22)      or "DermaDefault"
local FONT_HDR  = (Psalm.Fonts and Psalm.Fonts.DIN_Pro_40_BOLD) or "DermaLarge"

local NODE_W, NODE_H     = 190, 100
local LINE_THICK         = 3
local GRID_SIZE          = 50
local MIN_ZOOM, MAX_ZOOM = 0.35, 1.75

local COL_UNLOCKED       = Color( 80, 210, 120)
local COL_UNLOCKED_BG    = Color( 22,  50,  32, 235)
local COL_AVAILABLE      = Color(  0, 160, 255)
local COL_AVAILABLE_BG   = Color( 16,  38,  60, 235)
local COL_LOCKED         = Color( 75,  75,  80)
local COL_LOCKED_BG      = Color( 26,  26,  28, 220)
local COL_BLOCKED        = Color(200,  60,  60)
local COL_BLOCKED_BG     = Color( 55,  20,  22, 230)
local COL_NO_POINTS      = Color(230, 170,  60)
local COL_NO_POINTS_BG   = Color( 62,  48,  20, 230)
local COL_TEXT           = Color(235, 235, 235)
local COL_TEXT_DIM       = Color(145, 145, 150)
local COL_TEXT_BLOCKED   = Color(220, 130, 130)
local COL_BG             = Color( 14,  14,  16, 245)
local COL_LINE_UNLOCKED  = Color( 80, 210, 120, 200)
local COL_LINE_AVAILABLE = Color(  0, 160, 255, 220)
local COL_LINE_LOCKED    = Color( 65,  65,  70, 160)

local MAT_WHITE = Material("vgui/white")

local function ToColor(v, fb)
    if IsColor(v) then return v end
    if type(v) == "table" and v.r then return Color(v.r, v.g, v.b, v.a or 255) end
    return fb
end

local function WrapText(text, font, maxW)
    surface.SetFont(font)
    local lines = {}
    for para in ((text or "") .. "\n"):gmatch("(.-)\n") do
        if para == "" then
            table.insert(lines, "")
        else
            local cur = ""
            for word in para:gmatch("%S+") do
                local test = cur == "" and word or (cur .. " " .. word)
                if surface.GetTextSize(test) > maxW and cur ~= "" then
                    table.insert(lines, cur); cur = word
                else
                    cur = test
                end
            end
            if cur ~= "" then table.insert(lines, cur) end
        end
    end
    if #lines == 0 then lines = { "" } end
    return lines
end

-- Пересечение луча из центра ноды (cx,cy) в направлении (dirX,dirY)
-- с краем её прямоугольника размером NODE_W × NODE_H.
local function GetEdgePoint(node, dirX, dirY)
    local hw, hh = NODE_W * 0.5, NODE_H * 0.5
    local adx, ady = math.abs(dirX), math.abs(dirY)
    if adx < 1e-6 and ady < 1e-6 then return node.pos.x, node.pos.y end
    local tx = adx > 1e-6 and (hw / adx) or math.huge
    local ty = ady > 1e-6 and (hh / ady) or math.huge
    local t = math.min(tx, ty)
    return node.pos.x + dirX * t, node.pos.y + dirY * t
end

local function DrawNodeConnection(canvas, fromNode, toNode, thickness, color)
    local pdx, pdy = toNode.pos.x - fromNode.pos.x, toNode.pos.y - fromNode.pos.y
    local plen = math.sqrt(pdx * pdx + pdy * pdy)
    if plen < 0.01 then return end
    local dirX, dirY = pdx / plen, pdy / plen

    local fx, fy   = GetEdgePoint(fromNode,  dirX,  dirY)
    local txx, tyy = GetEdgePoint(toNode,   -dirX, -dirY)

    local sx1, sy1 = canvas:WorldToScreen(fx, fy)
    local sx2, sy2 = canvas:WorldToScreen(txx, tyy)

    local dx, dy = sx2 - sx1, sy2 - sy1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.5 then return end

    surface.SetMaterial(MAT_WHITE)
    surface.SetDrawColor(color)
    surface.DrawTexturedRectRotated(
        (sx1 + sx2) * 0.5, (sy1 + sy2) * 0.5,
        len, math.max(1, thickness * canvas.zoom),
        -math.deg(math.atan2(dy, dx))
    )
end

----------------------------------------------------------------
-- CANVAS
----------------------------------------------------------------

local CANVAS = {}

function CANVAS:Init()
    self.zoom      = 1
    self.panX      = 0
    self.panY      = 0
    self.hovered   = nil
    self.clickNode = nil
    self.dragging  = false
    self.dragStart = nil
    self.centered  = false
    self.pending   = {}
    self.treeId    = nil
    self:SetMouseInputEnabled(true)

    hook.Add("Psalm.Tree.OnClientSync", self, function()
        if IsValid(self) then self.pending = {} end
    end)
end

function CANVAS:OnRemove() hook.Remove("Psalm.Tree.OnClientSync", self) end

function CANVAS:SetTree(treeId)
    self.treeId    = treeId
    self.hovered   = nil
    self.clickNode = nil
    self.dragging  = false
    self.centered  = false
end

function CANVAS:WorldToScreen(wx, wy) return wx * self.zoom + self.panX, wy * self.zoom + self.panY end
function CANVAS:ScreenToWorld(sx, sy) return (sx - self.panX) / self.zoom, (sy - self.panY) / self.zoom end

function CANVAS:GetNodeAtWorld(wx, wy)
    local lp = LocalPlayer()
    local hw, hh = NODE_W * 0.5, NODE_H * 0.5
    for i = #Psalm.Tree.NodeOrder, 1, -1 do
        local id = Psalm.Tree.NodeOrder[i]
        local n = Psalm.Tree.Nodes[id]
        if n.tree == self.treeId and Psalm.Tree.IsVisible(lp, id) then
            if wx >= n.pos.x - hw and wx <= n.pos.x + hw
            and wy >= n.pos.y - hh and wy <= n.pos.y + hh then
                return n
            end
        end
    end
end

function CANVAS:CenterView()
    local w, h = self:GetSize()
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    local count = 0
    local lp = LocalPlayer()
    for _, id in ipairs(Psalm.Tree.NodeOrder) do
        local n = Psalm.Tree.Nodes[id]
        if n.tree == self.treeId and Psalm.Tree.IsVisible(lp, id) then
            minX = math.min(minX, n.pos.x); minY = math.min(minY, n.pos.y)
            maxX = math.max(maxX, n.pos.x); maxY = math.max(maxY, n.pos.y)
            count = count + 1
        end
    end
    if count == 0 then
        self.zoom = 1
        self.panX, self.panY = w * 0.5, h * 0.5
        return
    end
    local cx, cy = (minX + maxX) * 0.5, (minY + maxY) * 0.5
    local treeW = (maxX - minX) + NODE_W
    local treeH = (maxY - minY) + NODE_H
    local fitZoom = math.min((w - 100) / treeW, (h - 100) / treeH, 1)
    self.zoom = math.Clamp(fitZoom, MIN_ZOOM, MAX_ZOOM)
    self.panX = w * 0.5 - cx * self.zoom
    self.panY = h * 0.5 - cy * self.zoom
    self.panY = self.panY - 40
end

function CANVAS:Think()
    if not self.centered and self:GetWide() > 0 then
        self.centered = true
        self:CenterView()
    end
    local mx, my = self:CursorPos()
    if self.dragging and self.dragStart then
        self.panX = self.dragStart.panX + (mx - self.dragStart.x)
        self.panY = self.dragStart.panY + (my - self.dragStart.y)
    end
    if not self.dragging then
        local wx, wy = self:ScreenToWorld(mx, my)
        self.hovered = self:GetNodeAtWorld(wx, wy)
    end
end

function CANVAS:OnMousePressed(code)
    if code ~= MOUSE_LEFT then return end
    local mx, my = self:CursorPos()
    local wx, wy = self:ScreenToWorld(mx, my)
    local node   = self:GetNodeAtWorld(wx, wy)
    if node then
        self.clickNode = node
    else
        self.dragging  = true
        self.dragStart = { x = mx, y = my, panX = self.panX, panY = self.panY }
    end
end

function CANVAS:OnMouseReleased(code)
    if code ~= MOUSE_LEFT then return end
    local wasDragging = self.dragging
    self.dragging, self.dragStart = false, nil
    if self.clickNode and not wasDragging then
        local node = self.clickNode
        self.clickNode = nil
        self:TryUnlock(node)
    else
        self.clickNode = nil
    end
end

function CANVAS:TryUnlock(node)
    if self.pending[node.id] then return end
    if Psalm.Tree.GetState(LocalPlayer(), node.id) ~= Psalm.Tree.STATE_AVAILABLE then return end
    self.pending[node.id] = true
    if Psalm.Net and Psalm.Net.Start then
        Psalm.Net:Start("tree.unlock", node.id)
    else
        net.Start("Psalm.Tree.RequestUnlock")
        net.WriteString(node.id)
        net.SendToServer()
    end
    timer.Simple(3, function()
        if IsValid(self) then self.pending[node.id] = nil end
    end)
end

function CANVAS:OnMouseWheel(delta)
    local mx, my = self:CursorPos()
    local wx, wy = self:ScreenToWorld(mx, my)
    local factor  = delta > 0 and 1.15 or (1 / 1.15)
    local newZoom = math.Clamp(self.zoom * factor, MIN_ZOOM, MAX_ZOOM)
    if newZoom == self.zoom then return end
    self.zoom = newZoom
    self.panX = mx - wx * self.zoom
    self.panY = my - wy * self.zoom
end

----------------------------------------------------------------
-- Rendering
----------------------------------------------------------------


function CANVAS:Paint(w, h)
    surface.SetDrawColor(COL_BG)
    surface.DrawRect(0, 0, w, h)
    self:PaintGrid(w, h)
    self:PaintBranchHeaders() -- ← новое
    self:PaintLines()
    self:PaintNodes()
    if self.hovered and not self.dragging then
        self:PaintTooltip(self.hovered, w, h)
    end
end

function CANVAS:PaintBranchHeaders()
    local branches = Psalm.Tree.GetBranchesInTree(self.treeId)
    local headerWorldY = -NODE_H * 0.5 - 50

    for _, branch in ipairs(branches) do
        if branch._bounds then
            local cx, cy = self:WorldToScreen(branch._bounds.centerX, headerWorldY)
            local text = branch.name

            surface.SetFont(FONT_NODE)
            local tw, th = surface.GetTextSize(text)
            tw, th = tw * self.zoom, th * self.zoom

            local pad   = 8 * self.zoom
            local barH  = th + pad * 2
            local barW  = math.max(tw + pad * 4, (branch._bounds.maxX - branch._bounds.minX) * self.zoom)
            local bx    = cx - barW * 0.5
            local by    = cy - barH

            local col = branch.color or Color(150, 150, 150)

            -- фон
            surface.SetDrawColor(col.r, col.g, col.b, 220)
            surface.DrawRect(bx, by, barW, barH)

            -- нижняя цветная линия (тонкая, к колонке)
            surface.SetDrawColor(col.r, col.g, col.b, 100)
            local colCenterX = (branch._bounds.centerX) * self.zoom + self.panX
            local topNodeY   = self:WorldToScreen(0, -NODE_H * 0.5)
            surface.DrawRect(colCenterX - 1 * self.zoom, by + barH, math.max(1, 2 * self.zoom), topNodeY - (by + barH))

            -- текст
            draw.SimpleText(
                text, FONT_NODE,
                bx + barW * 0.5, by + barH * 0.5,
                Color(255, 255, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER
            )
        end
    end
end

function CANVAS:PaintGrid(w, h)
    local gs = GRID_SIZE * self.zoom
    if gs < 10 then return end
    surface.SetDrawColor(255, 255, 255, 8)
    local x = self.panX % gs
    while x < w do surface.DrawRect(x, 0, 1, h); x = x + gs end
    local y = self.panY % gs
    while y < h do surface.DrawRect(0, y, w, 1); y = y + gs end
end

function CANVAS:PaintLines()
    local lp = LocalPlayer()
    for _, id in ipairs(Psalm.Tree.NodeOrder) do
        local node = Psalm.Tree.Nodes[id]
        if node.tree == self.treeId and Psalm.Tree.IsVisible(lp, id) then
            if #node.prerequisites > 0 or #node.prerequisites_any > 0 then
                local myState   = Psalm.Tree.GetState(lp, id)
                local myActive  = myState == Psalm.Tree.STATE_AVAILABLE
                local myBlocked = myState == Psalm.Tree.STATE_BLOCKED

                local allPre = {}
                for _, p in ipairs(node.prerequisites)     do table.insert(allPre, p) end
                for _, p in ipairs(node.prerequisites_any) do table.insert(allPre, p) end

                for _, preId in ipairs(allPre) do
                    local preNode = Psalm.Tree.Nodes[preId]
                    -- Рисуем внутри текущего трея (включая cross-branch)
                    if preNode and preNode.tree == self.treeId and Psalm.Tree.IsVisible(lp, preId) then
                        local preDone = Psalm.Tree.IsUnlocked(lp, preId)
                        local col
                        if myBlocked then
                            col = Color(COL_BLOCKED.r, COL_BLOCKED.g, COL_BLOCKED.b, 120)
                        elseif preDone and myActive then
                            col = COL_LINE_AVAILABLE
                        elseif preDone then
                            col = COL_LINE_UNLOCKED
                        else
                            col = COL_LINE_LOCKED
                        end
                        DrawNodeConnection(self, preNode, node, LINE_THICK, col)
                    end
                end
            end
        end
    end
end

function CANVAS:IsHoveredExclusive(node)
    if not self.hovered or self.hovered == node then return false end
    return table.HasValue(self.hovered.mutually_exclusive or {}, node.id)
end

function CANVAS:PaintNodes()
    local lp = LocalPlayer()
    local sw, sh = self:GetSize()
    for _, id in ipairs(Psalm.Tree.NodeOrder) do
        local node = Psalm.Tree.Nodes[id]
        if node.tree == self.treeId and Psalm.Tree.IsVisible(lp, id) then
            local sx, sy = self:WorldToScreen(node.pos.x, node.pos.y)
            local nw, nh = NODE_W * self.zoom, NODE_H * self.zoom
            if not (sx + nw * 0.5 < 0 or sx - nw * 0.5 > sw
                 or sy + nh * 0.5 < 0 or sy - nh * 0.5 > sh) then
                self:PaintNode(node, lp, sx, sy, nw, nh)
            end
        end
    end
end

function CANVAS:PaintNode(node, lp, sx, sy, w, h)
    local state = Psalm.Tree.GetState(lp, node.id)
    local x, y  = sx - w * 0.5, sy - h * 0.5

    local bg, border
    if state == Psalm.Tree.STATE_UNLOCKED then
        bg, border = COL_UNLOCKED_BG, COL_UNLOCKED
    elseif state == Psalm.Tree.STATE_AVAILABLE then
        bg, border = COL_AVAILABLE_BG, COL_AVAILABLE
    elseif state == Psalm.Tree.STATE_BLOCKED then
        bg, border = COL_BLOCKED_BG, COL_BLOCKED
    elseif state == Psalm.Tree.STATE_NO_POINTS then
        bg, border = COL_NO_POINTS_BG, COL_NO_POINTS
    else
        bg, border = COL_LOCKED_BG, COL_LOCKED
    end

    if state == Psalm.Tree.STATE_AVAILABLE then
        local pulse = 0.75 + 0.25 * math.sin(CurTime() * 3)
        border = Color(border.r, border.g, border.b, 255 * pulse)
    end

    if self.hovered == node and not self.dragging then
        border = Color(
            math.min(border.r + 70, 255),
            math.min(border.g + 70, 255),
            math.min(border.b + 70, 255), 255)
    end

    draw.RoundedBox(3, x, y, w, h, bg)
    surface.SetDrawColor(border)
    surface.DrawOutlinedRect(x, y, w, h, math.max(1, math.floor(2 * self.zoom)))

    if state ~= Psalm.Tree.STATE_LOCKED then
        surface.SetDrawColor(border.r, border.g, border.b, 200)
        surface.DrawRect(x, y, w, math.max(2, 4 * self.zoom))
    end

    if self:IsHoveredExclusive(node) then
        surface.SetDrawColor(COL_BLOCKED.r, COL_BLOCKED.g, COL_BLOCKED.b, 90)
        surface.DrawRect(x, y, w, h)
    end

    local pad = 8 * self.zoom
    if node.icon and self.zoom > 0.55 then
        local m = Material(node.icon, "smooth")
        if not m:IsError() then
            local icoSz = h * 0.32
            surface.SetMaterial(m)
            surface.SetDrawColor(255, 255, 255, state == Psalm.Tree.STATE_LOCKED and 110 or 230)
            surface.DrawTexturedRect(x + pad, y + pad + 4, icoSz, icoSz)
        end
    end

    if self.zoom > 0.5 then
        local txtCol = COL_TEXT
        if state == Psalm.Tree.STATE_BLOCKED then txtCol = COL_TEXT_BLOCKED
        elseif state == Psalm.Tree.STATE_LOCKED then txtCol = COL_TEXT_DIM end
        draw.SimpleText(node.name, FONT_NODE,
            x + w * 0.5, y + h - (h * 0.22),
            txtCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local bs = math.max(6, 12 * self.zoom)
    local bx, by = x + w - bs - 6 * self.zoom, y + 6 * self.zoom
    if state == Psalm.Tree.STATE_UNLOCKED then
        draw.RoundedBox(bs * 0.5, bx, by, bs, bs, COL_UNLOCKED)
    elseif state == Psalm.Tree.STATE_AVAILABLE then
        draw.RoundedBox(bs * 0.5, bx, by, bs, bs, COL_AVAILABLE)
    elseif state == Psalm.Tree.STATE_BLOCKED then
        draw.RoundedBox(bs * 0.5, bx, by, bs, bs, COL_BLOCKED)
        surface.SetDrawColor(255, 255, 255, 220)
        surface.DrawRect(bx + bs * 0.2, by + bs * 0.5 - 1, bs * 0.6, 2)
    end
end

----------------------------------------------------------------
-- Tooltip
----------------------------------------------------------------

function CANVAS:PaintTooltip(node, canvasW, canvasH)
    local lp = LocalPlayer()
    local state = Psalm.Tree.GetState(lp, node.id)
    local mx, my = self:CursorPos()

    local TT_W, pad, lineH, headerH = 360, 14, 20, 28
    local descLines = WrapText(node.description, "DermaDefault", TT_W - pad * 2)
    local descH = #descLines * lineH

    local preCount = #node.prerequisites + #node.prerequisites_any
    local preH = (preCount > 0) and (lineH + preCount * lineH + 6) or 0

    local effectsCount = #(node.effects or {})
    local effectsH = (effectsCount > 0) and (lineH + effectsCount * lineH + 6) or 0

    local costH   = (node.cost and node.cost > 0) and (lineH + 4) or 0
    local actionH = lineH + 4

    local TT_H = pad + headerH + 6 + descH + 8
              + preH + 8 + effectsH + costH + 8 + actionH + pad

    local tx, ty = mx + 20, my + 20
    if tx + TT_W > canvasW then tx = mx - TT_W - 20 end
    if ty + TT_H > canvasH then ty = my - TT_H - 20 end
    tx = math.Clamp(tx, 0, canvasW - TT_W)
    ty = math.Clamp(ty, 0, math.max(0, canvasH - TT_H))

    draw.RoundedBox(6, tx, ty, TT_W, TT_H, Color(16, 16, 18, 248))
    local border = state == Psalm.Tree.STATE_UNLOCKED  and COL_UNLOCKED
                or state == Psalm.Tree.STATE_AVAILABLE and COL_AVAILABLE
                or state == Psalm.Tree.STATE_BLOCKED   and COL_BLOCKED
                or state == Psalm.Tree.STATE_NO_POINTS and COL_NO_POINTS
                or COL_LOCKED
    surface.SetDrawColor(border)
    surface.DrawOutlinedRect(tx, ty, TT_W, TT_H, 2)

    local cx, cy = tx + pad, ty + pad

    draw.SimpleText(node.name, "DermaLarge", cx, cy, COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    cy = cy + headerH + 6
    
    local branch = Psalm.Tree.GetBranch(node.branch)
    if branch then
        cy = cy + 18
        draw.SimpleText(
            "[" .. branch.name .. "]",
            "DermaDefault",
            cx, cy,
            branch.color or COL_TEXT_DIM,
            TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP
        )
        cy = cy + lineH - 18
    end
    cy = cy + 6

    for _, line in ipairs(descLines) do
        draw.SimpleText(line, "DermaDefault", cx, cy, COL_TEXT_DIM, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        cy = cy + lineH
    end
    cy = cy + 8

    -- Требования (с пометкой других древ)
    if preCount > 0 then
        draw.SimpleText("Требования:", "DermaDefaultBold", cx, cy, COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        cy = cy + lineH

        local function DrawPreq(preId, orLabel)
            local preNode = Psalm.Tree.Nodes[preId]
            local preName = preNode and preNode.name or preId
            local crossTree = preNode and preNode.tree ~= node.tree
            if crossTree then
                local tn = Psalm.Tree.Trees[preNode.tree]
                preName = preName .. "  [" .. (tn and tn.name or preNode.tree) .. "]"
            end
            local done = Psalm.Tree.IsUnlocked(lp, preId)
            local mark = done and "✓" or "✗"
            local col  = done and COL_UNLOCKED or Color(215, 100, 100)
            draw.SimpleText(mark .. "  " .. preName .. (orLabel and "  (или)" or ""),
                "DermaDefault", cx + 8, cy, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            cy = cy + lineH
        end

        for _, preId in ipairs(node.prerequisites)     do DrawPreq(preId, false) end
        for _, preId in ipairs(node.prerequisites_any) do DrawPreq(preId, true)  end
        cy = cy + 6
    end

    if effectsCount > 0 then
        draw.SimpleText("Даёт:", "DermaDefaultBold", cx, cy, COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        cy = cy + lineH
        for _, ef in ipairs(node.effects) do
            local text, col
            if type(ef) == "table" then
                text = ef.text or ""
                col  = ToColor(ef.color, COL_TEXT)
            else
                text = tostring(ef)
                col  = COL_TEXT
            end
            draw.SimpleText("• " .. text, "DermaDefault", cx + 8, cy, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            cy = cy + lineH
        end
        cy = cy + 6
    end

    if node.cost and node.cost > 0 then
        draw.SimpleText("Стоимость: " .. node.cost, "DermaDefaultBold", cx, cy, COL_TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        cy = cy + lineH + 4
    end
    cy = cy + 4

    local actionText, actionCol
    if state == Psalm.Tree.STATE_UNLOCKED then
        actionText, actionCol = "✔  Изучено", COL_UNLOCKED
    elseif state == Psalm.Tree.STATE_AVAILABLE then
        actionText, actionCol = "▸  Клик — разблокировать", COL_AVAILABLE
    elseif state == Psalm.Tree.STATE_BLOCKED then
        local bid = Psalm.Tree.GetBlockingNode(lp, node.id)
        local bname = bid and (Psalm.Tree.Nodes[bid] and Psalm.Tree.Nodes[bid].name) or "?"
        actionText = "✖  Заблокировано выбором: " .. bname
        actionCol  = COL_BLOCKED
    elseif state == Psalm.Tree.STATE_NO_POINTS then
        local tree = Psalm.Tree.Trees[node.tree]
        local balance = tree and Psalm.Tree.GetPoints(lp, tree.points) or 0
        actionText = "✖  Недостаточно очков: " .. balance .. "/" .. node.cost
        actionCol  = COL_NO_POINTS
    else
        actionText, actionCol = "✖  Требования не выполнены", COL_TEXT_DIM
    end
    draw.SimpleText(actionText, "DermaDefaultBold", cx, cy, actionCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
end

vgui.Register("PsalmTreeCanvas", CANVAS, "DPanel")

----------------------------------------------------------------
-- Frame with a tab bar
----------------------------------------------------------------

local function CreateFrame(initialTreeId)
    if IsValid(Psalm.Tree.Frame) then
        Psalm.Tree.Frame:Remove()
        Psalm.Tree.Frame = nil
    end

    local frame = vgui.Create("psFrame")
    frame:SetSize(ScrW(), ScrH())
    frame:Center()
    frame:MakePopup()

    frame.OnRemove = function(self)
        if Psalm.Tree.Frame == self then Psalm.Tree.Frame = nil end
    end

    frame.OnKeyCodePressed = function(self, key)
        if key == KEY_ESCAPE then self:Remove() end
    end

    local title = vgui.Create("DLabel", frame)
    title:SetFont(FONT_HDR)
    title:SetText("RESEARCH TREE")
    title:SetTextColor(Color(255, 255, 255))
    title:SizeToContents()
    title:SetPos(30, 12)

    local pointsLabel = vgui.Create("DLabel", frame)
    pointsLabel:SetFont("DermaDefaultBold")
    pointsLabel:SetTextColor(Color(220, 190, 90))
    pointsLabel:SetPos(320, 25)
    pointsLabel:SetSize(360, 20)
    local function UpdatePointsLabel(treeId)
        local tree = Psalm.Tree.Trees[treeId]
        if not tree or not tree.points then
            pointsLabel:SetText("")
            return
        end
        local pointType = Psalm.Tree.GetPointsType(tree.points)
        local name = pointType and pointType.name or tree.points
        pointsLabel:SetText(name .. ": " .. Psalm.Tree.GetPoints(LocalPlayer(), tree.points))
    end
    hook.Add("Psalm.Tree.OnClientSync", pointsLabel, function()
        if IsValid(pointsLabel) and IsValid(Psalm.Tree.Frame) and Psalm.Tree.Frame.Canvas then
            UpdatePointsLabel(Psalm.Tree.Frame.Canvas.treeId)
        end
    end)

    local TAB_Y, TAB_H, TAB_W, TAB_GAP = 56, 36, 180, 6
    local tabBar = vgui.Create("DPanel", frame)
    tabBar:SetPos(30, TAB_Y)
    tabBar:SetSize(ScrW() - 60, TAB_H)
    tabBar.Paint = function(this, w, h)
        surface.SetDrawColor(0, 0, 0, 80)
        surface.DrawRect(0, h - 2, w, 2)
    end

    local canvas = vgui.Create("PsalmTreeCanvas", frame)
    canvas:Dock(FILL)
    canvas:DockMargin(20, TAB_Y + TAB_H + 12, 20, 55)
    frame.Canvas = canvas

    local tabs = {}
    local function SwitchTree(treeId)
        if not IsValid(canvas) then return end
        canvas:SetTree(treeId)
        UpdatePointsLabel(treeId)
        for tid, btn in pairs(tabs) do
            if IsValid(btn) then btn:SetActive(tid == treeId) end
        end
    end

    local x = 0
    for _, tree in ipairs(Psalm.Tree.GetTrees()) do
        local btn = vgui.Create("psButton", tabBar)
        btn:SetPos(x, 0)
        btn:SetSize(TAB_W, TAB_H)
        btn:SetText(tree.name)
        if tree.color then btn:ForceColor(tree.color) end
        btn.DoClick = function() SwitchTree(tree.id) end
        tabs[tree.id] = btn
        x = x + TAB_W + TAB_GAP
    end

    local trees = Psalm.Tree.GetTrees()
    local defaultId = initialTreeId
    if not defaultId or not Psalm.Tree.Trees[defaultId] then
        defaultId = trees[1] and trees[1].id
    end
    if defaultId then SwitchTree(defaultId) end

    local centerBtn = vgui.Create("psButton", frame)
    centerBtn:SetSize(140, 32)
    centerBtn:SetPos(20, ScrH() - 42)
    centerBtn:SetText("ЦЕНТР")
    centerBtn.DoClick = function()
        if IsValid(canvas) then canvas:CenterView() end
    end
    centerBtn:SetActive(true)

    local hint = vgui.Create("DLabel", frame)
    hint:Dock(BOTTOM)
    hint:DockMargin(180, 0, 20, 20)
    hint:SetTall(20)
    hint:SetFont("DermaDefault")
    hint:SetTextColor(Color(180, 180, 180))
    hint:SetContentAlignment(6)
    hint:SetText("ЛКМ — выбрать | перетаскивание — панорама | Колесо — зум | ESC — закрыть")

    frame.OnRemove = function(self)
        hook.Remove("Psalm.Tree.OnClientSync", pointsLabel)
        if Psalm.Tree.Frame == self then Psalm.Tree.Frame = nil end
    end

    Psalm.Tree.Frame = frame
    return frame
end

function Psalm.Tree.Open(treeId)  return CreateFrame(treeId) end
function Psalm.Tree.Close()       if IsValid(Psalm.Tree.Frame) then Psalm.Tree.Frame:Remove() end end
function Psalm.Tree.Toggle(treeId)
    if IsValid(Psalm.Tree.Frame) then Psalm.Tree.Close()
    else Psalm.Tree.Open(treeId) end
end

concommand.Add("ps_tree", function(_, _, args)
    Psalm.Tree.Toggle(args and args[1])
end, nil, "Открыть древо исследований. Аргумент — id древа (например: ps_tree magic).")