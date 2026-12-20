--- Psalm Admin client panel with live players, groups, privileges, and logs.

if ( !CLIENT ) then return end

local Admin = Psalm.Admin
local panel
local snapshot = {
    groups = {},
    players = {},
    privileges = {},
    logs = {}
}
local localGroup = "user"

Psalm.Net:Hook("admin.snapshot", function(groups, players, privileges, logs, groupID)
    snapshot.groups = istable(groups) and groups or {}
    snapshot.players = istable(players) and players or {}
    snapshot.privileges = istable(privileges) and privileges or {}
    snapshot.logs = istable(logs) and logs or {}
    Admin.groups = snapshot.groups
    localGroup = groupID or "user"

    if ( IsValid(panel) and panel.Refresh ) then
        panel:Refresh()
    end
end)

local function closePanel()
    if ( IsValid(panel) ) then panel:Remove() end
    panel = nil
end

local function styleButton(button)
    button:SetTall(34)
    button:SetTextColor(Color(235, 235, 235))
    button.Paint = function(self, width, height)
        local color = self:IsHovered() and Color(70, 70, 70) or Color(42, 42, 42)
        surface.SetDrawColor(color)
        surface.DrawRect(0, 0, width, height)
        surface.SetDrawColor(Color(105, 105, 105))
        surface.DrawOutlinedRect(0, 0, width, height)
    end
end

local function addButton(parent, text, callback)
    local button = parent:Add("DButton")
    button:Dock(TOP)
    button:DockMargin(0, 0, 0, 6)
    button:SetText(text)
    styleButton(button)
    button.DoClick = callback
    return button
end

local function addHeader(parent, text)
    local label = parent:Add("DLabel")
    label:Dock(TOP)
    label:DockMargin(0, 0, 0, 8)
    label:SetTall(24)
    label:SetText(text)
    label:SetFont("DermaDefaultBold")
    label:SetTextColor(Color(220, 220, 220))
    return label
end

local function clearPanel(parent)
    for _, child in ipairs(parent:GetChildren()) do child:Remove() end
end

local function sendAction(action, steamid, value)
    Psalm.Net:Start("admin.action", action, steamid, value or "")
end

local function createPlayerRow(parent, data, refresh)
    local row = parent:Add("DPanel")
    row:Dock(TOP)
    row:DockMargin(0, 0, 0, 6)
    row:SetTall(76)
    row.Paint = function(_, width, height)
        surface.SetDrawColor(Color(34, 34, 34))
        surface.DrawRect(0, 0, width, height)
        draw.SimpleText(data.name or "Unknown", "DermaDefaultBold", 12, 8, Color(235, 235, 235))
        draw.SimpleText((data.group or "user") .. "  |  immunity " .. tostring(data.immunity or 0) .. "  |  ping " .. tostring(data.ping or 0), "DermaDefault", 12, 28, Color(155, 155, 155))
        draw.SimpleText(data.alive and (data.health or 0) .. " HP" or "Dead", "DermaDefault", 12, 47, Color(155, 155, 155))
    end

    local freeze = row:Add("DButton")
    freeze:Dock(RIGHT)
    freeze:DockMargin(0, 8, 8, 8)
    freeze:SetWide(82)
    freeze:SetText(data.frozen and "Unfreeze" or "Freeze")
    styleButton(freeze)
    freeze.DoClick = function()
        sendAction(data.frozen and "unfreeze" or "freeze", data.steamid)
        timer.Simple(0.15, refresh)
    end

    local slay = row:Add("DButton")
    slay:Dock(RIGHT)
    slay:DockMargin(0, 8, 8, 8)
    slay:SetWide(58)
    slay:SetText("Slay")
    styleButton(slay)
    slay.DoClick = function()
        Derma_Query("Slay " .. (data.name or "this player") .. "?", "Confirm action", "Slay", function()
            sendAction("slay", data.steamid)
            timer.Simple(0.15, refresh)
        end, "Cancel")
    end

    local setgroup = row:Add("DButton")
    setgroup:Dock(RIGHT)
    setgroup:DockMargin(0, 8, 8, 8)
    setgroup:SetWide(82)
    setgroup:SetText("Set group")
    styleButton(setgroup)
    setgroup.DoClick = function()
        Derma_StringRequest("Set usergroup", "Group id:", data.group or "user", function(groupID)
            sendAction("setgroup", data.steamid, groupID)
            timer.Simple(0.15, refresh)
        end)
    end

    local kick = row:Add("DButton")
    kick:Dock(RIGHT)
    kick:DockMargin(0, 8, 8, 8)
    kick:SetWide(58)
    kick:SetText("Kick")
    styleButton(kick)
    kick.DoClick = function()
        Derma_StringRequest("Kick player", "Reason:", "Kicked by an administrator.", function(reason)
            sendAction("kick", data.steamid, reason)
            timer.Simple(0.15, refresh)
        end)
    end

    return row
end

local function makePlayersPage(parent, refresh)
    clearPanel(parent)
    local search = parent:Add("DTextEntry")
    search:Dock(TOP)
    search:DockMargin(0, 0, 0, 8)
    search:SetTall(32)
    search:SetPlaceholderText("Search players...")

    local list = parent:Add("DScrollPanel")
    list:Dock(FILL)
    list:GetVBar():SetWide(8)

    local function redraw()
        list:Clear()
        local needle = string.lower(search:GetValue() or "")
        for _, data in ipairs(snapshot.players) do
            if ( needle == "" or string.find(string.lower(data.name or ""), needle, 1, true) or string.find(data.steamid or "", needle, 1, true) ) then
                createPlayerRow(list, data, refresh)
            end
        end
    end

    search.OnChange = redraw
    redraw()
end

local function makeGroupsPage(parent, refresh)
    clearPanel(parent)
    local controls = parent:Add("DPanel")
    controls:Dock(TOP)
    controls:SetTall(42)
    controls.Paint = nil

    local add = controls:Add("DButton")
    add:Dock(LEFT)
    add:SetWide(150)
    add:SetText("Create group")
    styleButton(add)
    add.DoClick = function()
        Derma_StringRequest("Create usergroup", "Group id:", "moderator", function(id)
            Derma_StringRequest("Create usergroup", "Display name:", id, function(name)
                Psalm.Net:Start("admin.group", "create", id, name, "admin")
                timer.Simple(0.2, refresh)
            end)
        end)
    end

    local list = parent:Add("DScrollPanel")
    list:Dock(FILL)
    list:GetVBar():SetWide(8)

    for id, group in SortedPairs(snapshot.groups) do
        local row = list:Add("DPanel")
        row:Dock(TOP)
        row:DockMargin(0, 0, 0, 6)
        row:SetTall(72)
        row.Paint = function(_, width, height)
            surface.SetDrawColor(Color(34, 34, 34))
            surface.DrawRect(0, 0, width, height)
            draw.SimpleText(group.name or id, "DermaDefaultBold", 12, 8, Color(235, 235, 235))
            draw.SimpleText(id .. "  |  immunity " .. tostring(group.immunity or 0) .. "  |  inherits " .. tostring(group.inherits or "none"), "DermaDefault", 12, 30, Color(155, 155, 155))
            draw.SimpleText("Allow: " .. tostring(#(group.allow or {})) .. "  Deny: " .. tostring(#(group.deny or {})), "DermaDefault", 12, 49, Color(125, 125, 125))
        end

        local allow = row:Add("DButton")
        allow:Dock(RIGHT)
        allow:DockMargin(0, 18, 8, 18)
        allow:SetWide(70)
        allow:SetText("Allow")
        styleButton(allow)
        allow.DoClick = function()
            Derma_StringRequest("Allow privilege", "Privilege id or wildcard:", "admin.moderation.*", function(privilege)
                Psalm.Net:Start("admin.group", "allow", id, privilege)
                timer.Simple(0.15, refresh)
            end)
        end

        local deny = row:Add("DButton")
        deny:Dock(RIGHT)
        deny:DockMargin(0, 18, 8, 18)
        deny:SetWide(70)
        deny:SetText("Deny")
        styleButton(deny)
        deny.DoClick = function()
            Derma_StringRequest("Deny privilege", "Privilege id or wildcard:", "admin.moderation.*", function(privilege)
                Psalm.Net:Start("admin.group", "deny", id, privilege)
                timer.Simple(0.15, refresh)
            end)
        end

        local clear = row:Add("DButton")
        clear:Dock(RIGHT)
        clear:DockMargin(0, 18, 8, 18)
        clear:SetWide(70)
        clear:SetText("Clear")
        styleButton(clear)
        clear.DoClick = function()
            Derma_StringRequest("Clear privilege", "Privilege id or wildcard:", "admin.moderation.*", function(privilege)
                Psalm.Net:Start("admin.group", "clear", id, privilege)
                timer.Simple(0.15, refresh)
            end)
        end
    end
end

local function makePrivilegesPage(parent)
    clearPanel(parent)
    local search = parent:Add("DTextEntry")
    search:Dock(TOP)
    search:DockMargin(0, 0, 0, 8)
    search:SetTall(32)
    search:SetPlaceholderText("Search privileges...")

    local list = parent:Add("DScrollPanel")
    list:Dock(FILL)
    list:GetVBar():SetWide(8)

    local function redraw()
        list:Clear()
        local needle = string.lower(search:GetValue() or "")
        for _, privilege in ipairs(snapshot.privileges) do
            local haystack = string.lower((privilege.id or "") .. " " .. (privilege.name or "") .. " " .. (privilege.category or ""))
            if ( needle == "" or string.find(haystack, needle, 1, true) ) then
                local row = list:Add("DPanel")
                row:Dock(TOP)
                row:DockMargin(0, 0, 0, 4)
                row:SetTall(52)
                row.Paint = function(_, width, height)
                    surface.SetDrawColor(Color(34, 34, 34))
                    surface.DrawRect(0, 0, width, height)
                    draw.SimpleText(privilege.name or privilege.id, "DermaDefaultBold", 10, 7, Color(235, 235, 235))
                    draw.SimpleText(privilege.id .. "  |  " .. tostring(privilege.category or "General") .. "  |  minimum " .. tostring(privilege.minAccess or "admin"), "DermaDefault", 10, 27, Color(155, 155, 155))
                end
            end
        end
    end

    search.OnChange = redraw
    redraw()
end

local function makeLogsPage(parent)
    clearPanel(parent)
    local list = parent:Add("DScrollPanel")
    list:Dock(FILL)
    list:GetVBar():SetWide(8)

    for _, log in ipairs(snapshot.logs) do
        local row = list:Add("DPanel")
        row:Dock(TOP)
        row:DockMargin(0, 0, 0, 4)
        row:SetTall(52)
        row.Paint = function(_, width, height)
            surface.SetDrawColor(Color(34, 34, 34))
            surface.DrawRect(0, 0, width, height)
            draw.SimpleText(os.date("%Y-%m-%d %H:%M:%S", log.created or 0) .. "  " .. tostring(log.action or ""), "DermaDefaultBold", 10, 7, Color(235, 235, 235))
            draw.SimpleText(tostring(log.actor or "") .. " -> " .. tostring(log.target or "") .. "  " .. tostring(log.details or ""), "DermaDefault", 10, 27, Color(155, 155, 155))
        end
    end
end

local function openPanel()
    closePanel()

    panel = vgui.Create("DFrame")
    panel:SetSize(math.min(1080, ScrW() - 70), math.min(720, ScrH() - 70))
    panel:Center()
    panel:SetTitle("")
    panel:ShowCloseButton(true)
    panel:MakePopup()
    panel.Paint = function(self, width, height)
        surface.SetDrawColor(Color(12, 12, 12, 248))
        surface.DrawRect(0, 0, width, height)
        surface.SetDrawColor(Color(100, 100, 100))
        surface.DrawOutlinedRect(0, 0, width, height)
        draw.SimpleText("PSALM ADMIN", "DermaLarge", 18, 14, Color(235, 235, 235), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        draw.SimpleText("Live administration", "DermaDefault", 20, 50, Color(145, 145, 145), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        draw.SimpleText("Group: " .. localGroup, "DermaDefaultBold", width - 18, 26, Color(210, 210, 210), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
    end

    local body = panel:Add("DPanel")
    body:Dock(FILL)
    body:DockMargin(12, 78, 12, 12)
    body.Paint = nil

    local sheet = body:Add("DPropertySheet")
    sheet:Dock(FILL)
    sheet:SetFadeTime(0)

    local players = vgui.Create("DPanel", sheet)
    players:DockPadding(8, 8, 8, 8)
    players.Paint = nil
    sheet:AddSheet("Players", players, "icon16/user.png")

    local groups = vgui.Create("DPanel", sheet)
    groups:DockPadding(8, 8, 8, 8)
    groups.Paint = nil
    sheet:AddSheet("Usergroups", groups, "icon16/group.png")

    local privileges = vgui.Create("DPanel", sheet)
    privileges:DockPadding(8, 8, 8, 8)
    privileges.Paint = nil
    sheet:AddSheet("Privileges", privileges, "icon16/key.png")

    local logs = vgui.Create("DPanel", sheet)
    logs:DockPadding(8, 8, 8, 8)
    logs.Paint = nil
    sheet:AddSheet("Logs", logs, "icon16/book.png")

    local refreshButton = body:Add("DButton")
    refreshButton:Dock(BOTTOM)
    refreshButton:DockMargin(8, 8, 8, 0)
    refreshButton:SetText("Refresh")
    styleButton(refreshButton)
    refreshButton.DoClick = function() Psalm.Net:Start("admin.snapshot") end

    panel.Refresh = function()
        makePlayersPage(players, function() Psalm.Net:Start("admin.snapshot") end)
        makeGroupsPage(groups, function() Psalm.Net:Start("admin.snapshot") end)
        makePrivilegesPage(privileges)
        makeLogsPage(logs)
    end

    panel:Refresh()
    Psalm.Net:Start("admin.snapshot")
end

concommand.Add("psalm_admin", openPanel)

hook.Add("OnPlayerChat", "Psalm.Admin.ChatCommand", function(client, _, _, text)
    if ( client == LocalPlayer() and string.lower(text) == "/admin" ) then
        openPanel()
        return true
    end
end)
