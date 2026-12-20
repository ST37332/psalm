local FRAME_W, FRAME_H = 1000, 660

local function monochrome(color, minimum, maximum)
    color = color or Color(150, 150, 150)
    local value = math.floor((color.r * 0.299) + (color.g * 0.587) + (color.b * 0.114))
    value = math.Clamp(value, minimum or 45, maximum or 190)
    return Color(value, value, value, color.a or 255)
end

local function fmtMax(job)
    local m = job.max
    if isfunction(m) then
        local ok, res = pcall(m, job)
        m = ok and res or nil
    end
    if m and tonumber(m) and tonumber(m) > 0 then
        return tostring(m)
    end
    return "∞"
end

-- ---------------------------------------------------------------------------
-- Job row
-- ---------------------------------------------------------------------------

local function createJobRow(parent, job)
    local row = parent:Add("DPanel")
    row:Dock(TOP)
    row:DockMargin(0, 0, 0, 4)
    row:SetTall(52)
    row.Paint = function(self, w, h)
        draw.RoundedBox(4, 0, 0, w, h, Color(38, 38, 44))
        draw.RoundedBox(4, 0, 0, 6, h, monochrome(job.color))
    end

    -- Название + ID
    local nameLbl = row:Add("DLabel")
    nameLbl:SetText(job.name)
    nameLbl:SetFont("DermaDefaultBold")
    nameLbl:SetTextColor(Color(255, 255, 255))
    nameLbl:SetPos(16, 6)
    nameLbl:SizeToContents()

    local subLbl = row:Add("DLabel")
    subLbl:SetText(string.format("ID %d  •  %s", job.index, job.uniqueID))
    subLbl:SetFont("DermaDefault")
    subLbl:SetTextColor(Color(140, 140, 150))
    subLbl:SetPos(16, 26)
    subLbl:SizeToContents()

    -- ЗП / Иммунитет
    local salLbl = row:Add("DLabel")
    salLbl:SetText("ЗП: " .. tostring(job.salary or 0))
    salLbl:SetFont("DermaDefault")
    salLbl:SetTextColor(Color(200, 200, 200))
    salLbl:SetPos(260, 8)
    salLbl:SizeToContents()

    local immLbl = row:Add("DLabel")
    immLbl:SetText("Иммунитет: " .. tostring(job.immunity or -1))
    immLbl:SetFont("DermaDefault")
    immLbl:SetTextColor(Color(200, 200, 200))
    immLbl:SetPos(260, 28)
    immLbl:SizeToContents()

    -- Онлайн
    local players = team.GetPlayers(job.index) or {}
    local plyLbl = row:Add("DLabel")
    plyLbl:SetText(string.format("Игроки: %d / %s", #players, fmtMax(job)))
    plyLbl:SetFont("DermaDefault")
    plyLbl:SetTextColor(Color(200, 200, 200))
    plyLbl:SetPos(440, 8)
    plyLbl:SizeToContents()

    -- Требования
    local req = {}
    if job.levelRequired then     req[#req + 1] = "Ур. " .. job.levelRequired end
    if job.pointsRequired then    req[#req + 1] = job.pointsRequired .. " очков" end
    if job.whitelistId then       req[#req + 1] = "WL:" .. tostring(job.whitelistId) end
    if job.registeredRequired then req[#req + 1] = "Рег." end

    if #req > 0 then
        local reqLbl = row:Add("DLabel")
        reqLbl:SetText("Треб: " .. table.concat(req, ", "))
        reqLbl:SetFont("DermaDefault")
        reqLbl:SetTextColor(Color(220, 180, 100))
        reqLbl:SetPos(440, 28)
        reqLbl:SizeToContents()
    end

    -- Бейдж "по умолчанию"
    if job.isDefault then
        local badge = row:Add("DLabel")
        badge:SetText("DEFAULT")
        badge:SetFont("DermaDefaultBold")
        badge:SetTextColor(Color(100, 200, 100))
        badge:SetPos(720, 8)
        badge:SizeToContents()
    end

    return row
end

-- ---------------------------------------------------------------------------
-- Section header (категория)
-- ---------------------------------------------------------------------------

local function createSectionHeader(parent, title, color, count)
    local header = parent:Add("DPanel")
    header:Dock(TOP)
    header:DockMargin(0, 10, 0, 4)
    header:SetTall(30)
    header.Paint = function(self, w, h)
        draw.RoundedBox(4, 0, 0, w, h, Color(52, 52, 60))
        draw.RoundedBox(0, 0, 0, 4, h, monochrome(color))
    end

    local lbl = header:Add("DLabel")
    lbl:SetText(title)
    lbl:SetFont("DermaDefaultBold")
    lbl:SetTextColor(Color(255, 255, 255))
    lbl:SetPos(14, 5)
    lbl:SizeToContents()

    if count then
        local cnt = header:Add("DLabel")
        cnt:SetText("(" .. count .. ")")
        cnt:SetFont("DermaDefault")
        cnt:SetTextColor(Color(160, 160, 170))
        cnt:SetPos(14 + lbl:GetWide() + 8, 5)
        cnt:SizeToContents()
    end

    return header
end

-- ---------------------------------------------------------------------------
-- Контент вкладки фракции
-- ---------------------------------------------------------------------------

local function createFactionContent(parent, faction)
    local scroll = parent:Add("DScrollPanel")
    scroll:Dock(FILL)
    scroll:DockMargin(4, 4, 4, 4)
    scroll:GetVBar():SetWide(8)

    local categories = Psalm.Jobs:GetFactionCategories(faction)
    local loose      = faction.looseJobs or {}

    if #categories == 0 and #loose == 0 then
        local empty = scroll:Add("DLabel")
        empty:SetText("Нет профессий в этой фракции")
        empty:SetTextColor(Color(180, 180, 180))
        empty:Dock(TOP)
        empty:SetTall(60)
        empty:SetContentAlignment(5)
        return
    end

    for _, cat in ipairs(categories) do
        createSectionHeader(scroll, cat.name, cat.color, #cat.jobs)
        for _, slug in ipairs(cat.jobs) do
            local job = Psalm.Jobs.teams[slug]
            if job then createJobRow(scroll, job) end
        end
    end

    if #loose > 0 then
        createSectionHeader(scroll, "Без категории", Color(100, 100, 100), #loose)
        for _, slug in ipairs(loose) do
            local job = Psalm.Jobs.teams[slug]
            if job then createJobRow(scroll, job) end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Кнопка-вкладка фракции в сайдбаре
-- ---------------------------------------------------------------------------

local function createFactionTabButton(parent, faction, onClick, getActiveID)
    local btn = parent:Add("DButton")
    btn:Dock(TOP)
    btn:DockMargin(0, 0, 0, 2)
    btn:SetTall(40)
    btn:SetText("")
    btn.Paint = function(self, w, h)
        local active = getActiveID() == faction.uniqueID
        local bg
        if active then
            bg = Color(68, 68, 88)
        elseif self:IsHovered() then
            bg = Color(54, 54, 62)
        else
            bg = Color(42, 42, 48)
        end
        draw.RoundedBox(4, 0, 0, w, h, bg)
        draw.RoundedBox(4, 0, 0, 4, h, monochrome(faction.color))
    end
    btn.DoClick = onClick

    -- Название
    local lbl = btn:Add("DLabel")
    lbl:SetText(faction.name)
    lbl:Dock(LEFT)
    lbl:DockMargin(14, 0, 0, 0)
    lbl:SetWide(170)
    lbl:SetContentAlignment(4)
    lbl:SetTextColor(Color(255, 255, 255))
    lbl:SetFont("DermaDefaultBold")

    -- Счётчик профессий
    local jobs = Psalm.Jobs:GetFactionJobs(faction)
    local cnt = btn:Add("DLabel")
    cnt:SetText(tostring(#jobs))
    cnt:Dock(RIGHT)
    cnt:SetWide(40)
    cnt:DockMargin(0, 0, 10, 0)
    cnt:SetContentAlignment(6)
    cnt:SetTextColor(Color(170, 170, 180))
    cnt:SetFont("DermaDefault")

    return btn
end

-- ---------------------------------------------------------------------------
-- Построение фрейма
-- ---------------------------------------------------------------------------

local function buildFrame()
    local frame = vgui.Create("DFrame")
    frame:SetSize(FRAME_W, FRAME_H)
    frame:Center()
    frame:SetTitle("Psalm — Профессии")
    frame:MakePopup()
    frame:SetDeleteOnClose(true)
    --frame:SetBackgroundColor(Color(25, 25, 30))

    local activeID
    local contentPanel

    -- Сайдбар (фракции)
    local sidebar = frame:Add("DScrollPanel")
    sidebar:Dock(LEFT)
    sidebar:SetWide(240)
    sidebar:DockMargin(6, 0, 6, 6)
    sidebar:GetVBar():SetWide(8)
    sidebar.Paint = function(self, w, h)
        draw.RoundedBox(4, 0, 0, w, h, Color(32, 32, 38))
    end

    -- Контент
    contentPanel = frame:Add("DPanel")
    contentPanel:Dock(FILL)
    contentPanel:DockMargin(0, 0, 6, 6)
    contentPanel.Paint = function(self, w, h)
        draw.RoundedBox(4, 0, 0, w, h, Color(30, 30, 35))
    end

    local function showFaction(faction)
        activeID = faction.uniqueID
        contentPanel:Clear()

        -- Шапка фракции
        local header = contentPanel:Add("DPanel")
        header:Dock(TOP)
        header:SetTall(56)
        header:DockMargin(4, 4, 4, 0)
        header.Paint = function(self, w, h)
            draw.RoundedBox(4, 0, 0, w, h, Color(44, 44, 52))
            draw.RoundedBox(0, 0, 0, 6, h, monochrome(faction.color))
        end

        local nameLbl = header:Add("DLabel")
        nameLbl:SetText(faction.name)
        nameLbl:SetFont("DermaLarge")
        nameLbl:SetTextColor(Color(255, 255, 255))
        nameLbl:SetPos(18, 4)
        nameLbl:SizeToContents()

        local desc = faction.description or ""
        if desc ~= "" then
            local descLbl = header:Add("DLabel")
            descLbl:SetText(desc)
            descLbl:SetFont("DermaDefault")
            descLbl:SetTextColor(Color(180, 180, 180))
            descLbl:SetPos(18, 32)
            descLbl:SizeToContents()
        end

        -- Скролл со списком
        local container = contentPanel:Add("DPanel")
        container:Dock(FILL)
        container:DockMargin(4, 4, 4, 4)
        container.Paint = nil
        createFactionContent(container, faction)
    end

    local factions = Psalm.Jobs:GetAllFactions() or {}

    if #factions == 0 then
        local empty = sidebar:Add("DLabel")
        empty:SetText("Нет фракций")
        empty:SetTextColor(Color(180, 180, 180))
        empty:Dock(TOP)
        empty:SetTall(40)
        empty:SetContentAlignment(5)
    else
        for _, f in ipairs(factions) do
            createFactionTabButton(sidebar, f,
                function() showFaction(f) end,
                function() return activeID end)
        end
        showFaction(factions[1])
    end

    return frame
end

-- ---------------------------------------------------------------------------
-- Команда
-- ---------------------------------------------------------------------------

concommand.Add("ps_ajobs", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    if not ply:IsSuperAdmin() then
        chat.AddText(Color(255, 80, 80), "[Psalm] ",
                     Color(255, 255, 255), "Требуются права суперадмина.")
        return
    end

    if IsValid(Psalm.AdminJobsFrame) then
        Psalm.AdminJobsFrame:Remove()
    end

    Psalm.AdminJobsFrame = buildFrame()
end)