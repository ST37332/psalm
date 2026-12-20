--- Psalm Admin client panel and snapshot receiver.

if ( !CLIENT ) then return end

local Admin = Psalm.Admin
local panel
local snapshot = {}
local localGroup = "user"

Psalm.Net:Hook("admin.snapshot", function(groups, groupID)
    snapshot = istable(groups) and groups or {}
    Admin.groups = snapshot
    localGroup = groupID or "user"
    if ( IsValid(panel) ) then panel:RefreshGroups() end
end)

local function closePanel()
    if ( IsValid(panel) ) then panel:Remove() end
    panel = nil
end

local function makeLabel(parent, text, font, color)
    local label = parent:Add("DLabel")
    label:Dock(TOP)
    label:DockMargin(16, 10, 16, 0)
    label:SetText(text or "")
    label:SetFont(font or "DermaDefault")
    label:SetTextColor(color or Color(220, 220, 220))
    label:SetContentAlignment(4)
    return label
end

local function makeButton(parent, text, callback)
    local button = parent:Add("DButton")
    button:Dock(TOP)
    button:DockMargin(16, 10, 16, 0)
    button:SetTall(38)
    button:SetText(text)
    button:SetFont("DermaDefaultBold")
    button:SetTextColor(Color(235, 235, 235))
    button.Paint = function(self, width, height)
        local color = self:IsHovered() and Color(70, 70, 70) or Color(42, 42, 42)
        surface.SetDrawColor(color)
        surface.DrawRect(0, 0, width, height)
        surface.SetDrawColor(Color(120, 120, 120))
        surface.DrawOutlinedRect(0, 0, width, height)
    end
    button.DoClick = callback
    return button
end

local function openPanel()
    closePanel()

    panel = vgui.Create("DFrame")
    panel:SetSize(math.min(900, ScrW() - 80), math.min(650, ScrH() - 80))
    panel:Center()
    panel:SetTitle("")
    panel:ShowCloseButton(true)
    panel:MakePopup()
    panel.Paint = function(self, width, height)
        surface.SetDrawColor(Color(12, 12, 12, 248))
        surface.DrawRect(0, 0, width, height)
        surface.SetDrawColor(Color(100, 100, 100))
        surface.DrawOutlinedRect(0, 0, width, height)
        draw.SimpleText("PSALM ADMIN", "DermaLarge", 18, 16, Color(235, 235, 235), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        draw.SimpleText("Usergroups and access", "DermaDefault", 20, 52, Color(145, 145, 145), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
    end

    local content = panel:Add("DPanel")
    local list
    content:Dock(FILL)
    content:DockMargin(12, 80, 12, 12)
    content.Paint = nil

    local header = makeLabel(content, "Current group: " .. localGroup, "DermaDefaultBold", Color(210, 210, 210))
    header:DockMargin(16, 0, 16, 0)

    panel.RefreshGroups = function(self)
        header:SetText("Current group: " .. localGroup)
        if ( IsValid(list) ) then list:Clear() end
        if ( !IsValid(list) ) then return end
        for id, group in SortedPairs(snapshot) do
            local row = list:Add("DPanel")
            row:Dock(TOP)
            row:DockMargin(0, 0, 0, 6)
            row:SetTall(48)
            row.Paint = function(_, width, height)
                surface.SetDrawColor(Color(35, 35, 35))
                surface.DrawRect(0, 0, width, height)
                draw.SimpleText(group.name or id, "DermaDefaultBold", 12, 7, Color(235, 235, 235))
                draw.SimpleText(id .. "  |  immunity " .. tostring(group.immunity or 0), "DermaDefault", 12, 27, Color(150, 150, 150))
            end
        end
    end

    list = content:Add("DScrollPanel")
    list:Dock(FILL)
    list:DockMargin(16, 12, 16, 0)
    list:GetVBar():SetWide(8)

    makeButton(content, "Refresh", function()
        Psalm.Net:Start("admin.snapshot")
    end):Dock(BOTTOM)

    panel.RefreshGroups(panel)
    Psalm.Net:Start("admin.snapshot")
end

concommand.Add("psalm_admin", openPanel)

hook.Add("OnPlayerChat", "Psalm.Admin.ChatCommand", function(client, _, _, text)
    if ( client == LocalPlayer() and string.lower(text) == "/admin" ) then
        openPanel()
        return true
    end
end)
