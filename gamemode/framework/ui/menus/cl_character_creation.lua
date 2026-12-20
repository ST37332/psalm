local menu
local content
local factions = {}
local activeFaction
local selectedJob
local selectedModel = 1

local COLORS = {
    background = Color(13, 16, 22, 250),
    panel = Color(22, 27, 36, 245),
    panelLight = Color(31, 38, 50, 245),
    white = Color(235, 239, 245),
    muted = Color(145, 154, 168),
    accent = Color(91, 145, 255),
    accentHover = Color(116, 164, 255),
    danger = Color(220, 92, 92),
}

local function rounded(panel, color, radius, outline)
    panel.Paint = function(self, width, height)
        Psalm.RX.Draw(radius or 8, 0, 0, width, height, color)
        if outline then
            Psalm.RX.DrawOutlined(radius or 8, 0, 0, width, height, outline, 1)
        end
    end
end

local function buttonPaint(button, color)
    button.Paint = function(self, width, height)
        local fill = self:IsHovered() and COLORS.accentHover or color
        Psalm.RX.Draw(6, 0, 0, width, height, fill)
    end
end

local function addText(parent, text, font, color)
    local label = parent:Add('DLabel')
    label:Dock(TOP)
    label:SetText(text or '')
    label:SetFont(font or 'DermaDefault')
    label:SetTextColor(color or COLORS.white)
    label:SetContentAlignment(4)
    return label
end

local function addButton(parent, text, callback, color)
    local button = parent:Add('DButton')
    button:Dock(TOP)
    button:DockMargin(0, 0, 0, 8)
    button:SetTall(44)
    button:SetText(text)
    button:SetFont('DermaDefaultBold')
    button:SetTextColor(COLORS.white)
    button.DoClick = callback
    buttonPaint(button, color or COLORS.panelLight)
    return button
end

local function clearContent()
    if IsValid(content) then
        content:Clear()
    end
end

local function closeMenu()
    if IsValid(menu) then
        menu:Close()
    end
    menu = nil
    content = nil
end

local function createSiteWindow()
    if IsValid(menu.siteWindow) then
        menu.siteWindow:Remove()
    end

    local site = vgui.Create('DFrame', menu)
    menu.siteWindow = site
    site:SetSize(1100, 700)
    site:Center()
    site:SetTitle('Psalm — monohost.ru')
    site:SetDraggable(true)
    site:ShowCloseButton(true)
    site:MakePopup()
    site.Paint = function(self, width, height)
        Psalm.RX.Draw(8, 0, 0, width, height, COLORS.background)
    end

    local browser = site:Add('DHTML')
    browser:Dock(FILL)
    browser:DockMargin(8, 32, 8, 8)
    browser:OpenURL('https://monohost.ru')
end

local function createFactionStep()
    clearContent()

    addText(content, 'Персонажи', 'DermaLarge', COLORS.white):DockMargin(0, 0, 0, 8)
    addText(content, 'Выберите фракцию для нового персонажа.', 'DermaDefault', COLORS.muted):DockMargin(0, 0, 0, 20)

    local list = content:Add('DScrollPanel')
    list:Dock(FILL)
    list:GetVBar():SetWide(6)

    if #factions == 0 then
        addText(list, 'Нет доступных фракций.', 'DermaLarge', COLORS.danger)
        return
    end

    for _, faction in ipairs(factions) do
        local card = list:Add('DButton')
        card:Dock(TOP)
        card:DockMargin(0, 0, 0, 10)
        card:SetTall(72)
        card:SetText('')
        card.DoClick = function()
            activeFaction = faction
            createDetailsStep()
        end
        card.Paint = function(self, width, height)
            local color = faction.color or COLORS.panelLight
            if self:IsHovered() then
                color = Color(
                    math.min(color.r + 18, 255),
                    math.min(color.g + 18, 255),
                    math.min(color.b + 18, 255),
                    color.a or 255
                )
            end
            Psalm.RX.Draw(8, 0, 0, width, height, color)
            Psalm.RX.Draw(8, 0, 0, 5, height, COLORS.accent)
        end

        local name = card:Add('DLabel')
        name:Dock(TOP)
        name:DockMargin(20, 12, 12, 0)
        name:SetText(faction.name or faction.uniqueID)
        name:SetFont('DermaLarge')
        name:SetTextColor(COLORS.white)

        local description = card:Add('DLabel')
        description:Dock(TOP)
        description:DockMargin(20, 2, 12, 0)
        description:SetText(faction.description or 'Доступная фракция')
        description:SetTextColor(COLORS.muted)
    end
end

local function getFactionJobs(faction)
    local jobs = {}
    for _, category in ipairs(faction.categories or {}) do
        for _, job in ipairs(category.jobs or {}) do
            job.categoryName = category.name
            jobs[#jobs + 1] = job
        end
    end
    return jobs
end

function createDetailsStep()
    if not IsValid(menu) or not IsValid(content) or not activeFaction then return end
    clearContent()

    addText(content, activeFaction.name .. ' — персонаж', 'DermaLarge', COLORS.white):DockMargin(0, 0, 0, 14)

    local back = content:Add('DButton')
    back:Dock(TOP)
    back:SetTall(28)
    back:SetText('← Назад к фракциям')
    back:SetTextColor(COLORS.muted)
    back.DoClick = createFactionStep
    buttonPaint(back, COLORS.panel)

    addText(content, 'Имя персонажа', 'DermaDefaultBold', COLORS.white):DockMargin(0, 18, 0, 5)
    local name = content:Add('DTextEntry')
    name:Dock(TOP)
    name:SetTall(34)
    name:SetPlaceholderText('Введите имя')

    addText(content, 'Описание персонажа', 'DermaDefaultBold', COLORS.white):DockMargin(0, 14, 0, 5)
    local description = content:Add('DTextEntry')
    description:Dock(TOP)
    description:SetTall(80)
    description:SetMultiline(true)
    description:SetPlaceholderText('Опишите персонажа')

    addText(content, 'Профессия', 'DermaDefaultBold', COLORS.white):DockMargin(0, 14, 0, 5)
    local jobs = content:Add('DComboBox')
    jobs:Dock(TOP)
    jobs:SetTall(34)
    jobs:SetValue('Выберите профессию')

    local availableJobs = getFactionJobs(activeFaction)
    selectedJob = nil
    for _, job in ipairs(availableJobs) do
        local index = jobs:AddChoice(job.categoryName .. ' — ' .. job.name, job)
        if not selectedJob and job.default then
            selectedJob = job
            jobs:ChooseOptionID(index)
        end
    end

    local modelsLabel = addText(content, 'Модель профессии', 'DermaDefaultBold', COLORS.white)
    modelsLabel:DockMargin(0, 14, 0, 5)

    local models = content:Add('DComboBox')
    models:Dock(TOP)
    models:SetTall(34)
    models:SetValue('Сначала выберите профессию')

    local function refreshModels(job)
        models:Clear()
        selectedModel = 1
        if not job then
            models:SetValue('Сначала выберите профессию')
            return
        end

        for index, model in ipairs(job.models or {}) do
            models:AddChoice(model.model or 'Неизвестная модель', index)
        end
        if job.models and job.models[1] then
            models:SetValue(job.models[1].model)
        else
            models:SetValue('Модель не указана')
        end
    end

    jobs.OnSelect = function(_, _, _, data)
        selectedJob = data
        refreshModels(selectedJob)
    end

    models.OnSelect = function(_, _, _, data)
        selectedModel = tonumber(data) or 1
    end

    refreshModels(selectedJob)

    local errorLabel = addText(content, '', 'DermaDefault', COLORS.danger)
    errorLabel:DockMargin(0, 12, 0, 0)

    local submit = content:Add('DButton')
    submit:Dock(BOTTOM)
    submit:SetTall(46)
    submit:SetText('Создать персонажа')
    submit:SetTextColor(COLORS.white)
    buttonPaint(submit, COLORS.accent)
    submit.DoClick = function()
        if not selectedJob then
            errorLabel:SetText('Выберите профессию.')
            return
        end
        if not name:GetValue() or string.Trim(name:GetValue()) == '' then
            errorLabel:SetText('Введите имя персонажа.')
            return
        end

        net.Start('Psalm.Character.Create')
            net.WriteString(activeFaction.uniqueID)
            net.WriteString(selectedJob.uniqueID)
            net.WriteUInt(selectedModel, 8)
            net.WriteString(string.Trim(name:GetValue()))
            net.WriteString(string.Trim(description:GetValue()))
        net.SendToServer()
    end
end

local function createMainMenu()
    if IsValid(menu) then return end

    menu = vgui.Create('DFrame')
    menu:SetSize(820, 560)
    menu:Center()
    menu:SetTitle('Psalm')
    menu:SetDraggable(false)
    menu:ShowCloseButton(false)
    menu:MakePopup()
    menu.Paint = function(self, width, height)
        Psalm.RX.Draw(10, 0, 0, width, height, COLORS.background)
        Psalm.RX.DrawOutlined(10, 0, 0, width, height, Color(80, 105, 150), 1)
    end

    local navigation = menu:Add('DPanel')
    navigation:Dock(LEFT)
    navigation:SetWide(220)
    navigation:DockMargin(12, 12, 10, 12)
    rounded(navigation, COLORS.panel)

    local navTitle = addText(navigation, 'PSALM', 'DermaLarge', COLORS.accent)
    navTitle:DockMargin(18, 20, 18, 28)

    addButton(navigation, 'Персонажи', function()
        createFactionStep()
    end, COLORS.panelLight)

    addButton(navigation, 'Сайт', function()
        createSiteWindow()
    end, COLORS.panelLight)

    content = menu:Add('DPanel')
    content:Dock(FILL)
    content:DockMargin(0, 12, 12, 12)
    content:SetPaintBackground(false)

    addText(content, 'Добро пожаловать в Psalm', 'DermaLarge', COLORS.white):DockMargin(0, 24, 0, 12)
    addText(content, 'Выберите раздел, чтобы продолжить.', 'DermaDefault', COLORS.muted):DockMargin(0, 0, 0, 24)

    local welcome = content:Add('DPanel')
    welcome:Dock(TOP)
    welcome:SetTall(130)
    rounded(welcome, COLORS.panel)

    local hint = addText(welcome, 'Создайте персонажа, выберите фракцию, профессию и модель.', 'DermaLarge', COLORS.white)
    hint:DockMargin(22, 24, 22, 0)

    local subhint = addText(welcome, 'После создания персонаж появится в мире.', 'DermaDefault', COLORS.muted)
    subhint:DockMargin(22, 8, 22, 0)
end

net.Receive('Psalm.Character.Open', function()
    local data = net.ReadTable() or {}
    factions = data.factions or {}
    activeFaction = nil
    selectedJob = nil
    selectedModel = 1
    createMainMenu()
end)

net.Receive('Psalm.Character.Result', function()
    if net.ReadBool() then
        closeMenu()
    end
end)
