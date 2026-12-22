if CLIENT then
    local function sendSpawn(netName, id)
        net.Start(netName)
            net.WriteString(id)
        net.SendToServer()
    end

    local function addButton(parent, title, description, callback)
        local button = parent:Add("DButton")
        button:Dock(TOP)
        button:DockMargin(8, 8, 8, 0)
        button:SetTall(42)
        button:SetText(title)
        button:SetTooltip(description or "")
        button.DoClick = callback
        return button
    end

    local function buildPanel()
        local panel = vgui.Create("DScrollPanel")
        local title = panel:Add("DLabel")
        title:Dock(TOP)
        title:DockMargin(12, 12, 12, 0)
        title:SetText("Psalm // City 17")
        title:SetFont("DermaLarge")
        title:SetTextColor(Color(210, 220, 225))
        title:SizeToContents()

        local hint = panel:Add("DLabel")
        hint:Dock(TOP)
        hint:DockMargin(12, 4, 12, 4)
        hint:SetText("Спавн предметов доступен администраторам. Предмет появится перед вами.")
        hint:SetWrap(true)
        hint:SetAutoStretchVertical(true)

        local itemHeader = panel:Add("DLabel")
        itemHeader:Dock(TOP)
        itemHeader:DockMargin(12, 12, 12, 0)
        itemHeader:SetText("Предметы")
        itemHeader:SetFont("DermaDefaultBold")
        itemHeader:SizeToContents()

        local ids = {}
        for id in pairs(Psalm.Items or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local def = Psalm.Items[id]
            addButton(panel, def.name or id, def.description, function()
                sendSpawn("inventory_spawn_item", id)
            end)
        end

        local containerHeader = panel:Add("DLabel")
        containerHeader:Dock(TOP)
        containerHeader:DockMargin(12, 18, 12, 0)
        containerHeader:SetText("Контейнеры")
        containerHeader:SetFont("DermaDefaultBold")
        containerHeader:SizeToContents()

        local containers = {}
        for id in pairs(Psalm.Containers or {}) do containers[#containers + 1] = id end
        table.sort(containers)
        for _, id in ipairs(containers) do
            local def = Psalm.Containers[id]
            addButton(panel, def.name or id, "Создать контейнер " .. id, function()
                sendSpawn("inventory_spawn_container", id)
            end)
        end

        return panel
    end

    spawnmenu.AddCreationTab("Psalm", buildPanel, "icon16/package.png", 80)
end
