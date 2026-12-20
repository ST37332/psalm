local mainFrame
local characterFrame
local creationFrame
local siteFrame

local showSite
local showCharacterSlots
local showFactionSelection
local showCharacterDetails

local factions = {}
local selectedFaction
local selectedJob
local selectedModel = 1
local creationError

local COLORS = {
    background = Color(8, 8, 8, 255),
    panel = Color(18, 18, 18, 250),
    panelLight = Color(30, 30, 30, 250),
    panelHover = Color(48, 48, 48, 250),
    white = Color(238, 238, 238),
    muted = Color(145, 145, 145),
    accent = Color(190, 190, 190),
    accentHover = Color(225, 225, 225),
    danger = Color(210, 145, 145),
    line = Color(82, 82, 82, 255),
}

local function monochrome(color)
    if ( !color ) then return COLORS.panelLight end
    local value = math.floor((color.r * 0.299) + (color.g * 0.587) + (color.b * 0.114))
    value = math.Clamp(value, 34, 170)
    return Color(value, value, value, color.a or 255)
end

local function removePanel(panel)
    if IsValid(panel) then panel:Remove() end
end

local function drawPanel(panel, color, radius, outline)
    panel.Paint = function(self, width, height)
        Psalm.RX.Draw(radius or 8, 0, 0, width, height, color)
        if outline then
            Psalm.RX.DrawOutlined(radius or 8, 0, 0, width, height, outline, 1)
        end
    end
end

local function drawButton(button, color)
    button.Paint = function(self, width, height)
        Psalm.RX.Draw(7, 0, 0, width, height, self:IsHovered() and COLORS.accentHover or color)
    end
end

local function makeLabel(parent, text, font, color)
    local label = parent:Add('DLabel')
    label:Dock(TOP)
    label:SetText(text or '')
    label:SetFont(font or 'DermaDefault')
    label:SetTextColor(color or COLORS.white)
    label:SetContentAlignment(4)
    return label
end

local function makeButton(parent, text, callback, color)
    local button = parent:Add('DButton')
    button:Dock(TOP)
    button:DockMargin(0, 0, 0, 10)
    button:SetTall(52)
    button:SetText(text)
    button:SetFont('DermaDefaultBold')
    button:SetTextColor(COLORS.white)
    button.DoClick = callback
    drawButton(button, color or COLORS.panelLight)
    return button
end

local function makeFullscreenFrame(title)
    local frame = vgui.Create('DFrame')
    frame:SetSize(ScrW(), ScrH())
    frame:SetPos(0, 0)
    frame.OnScreenSizeChanged = function(self)
        self:SetSize(ScrW(), ScrH())
        self:SetPos(0, 0)
    end
    frame:SetTitle(title or 'Psalm')
    frame:SetDraggable(false)
    frame:ShowCloseButton(false)
    frame:SetDeleteOnClose(true)
    frame:MakePopup()
    frame.Paint = function(self, width, height)
        Psalm.RX.Draw(0, 0, 0, width, height, COLORS.background)
        surface.SetDrawColor(COLORS.line)
        surface.DrawRect(0, 0, width, 2)
    end
    return frame
end

local function makeHeader(parent, title, subtitle, backCallback)
    local header = parent:Add('DPanel')
    header:Dock(TOP)
    header:SetTall(100)
    header:DockMargin(36, 30, 36, 0)
    drawPanel(header, COLORS.panel, 10)

    if backCallback then
        local back = header:Add('DButton')
        back:Dock(LEFT)
        back:DockMargin(18, 18, 18, 18)
        back:SetWide(150)
        back:SetText('Назад')
        back:SetFont('DermaDefaultBold')
        back:SetTextColor(COLORS.white)
        back.DoClick = backCallback
        drawButton(back, COLORS.panelLight)
    end

    local text = header:Add('DPanel')
    text:Dock(FILL)
    text:DockMargin(18, 14, 18, 10)
    text:SetPaintBackground(false)

    makeLabel(text, title, 'DermaLarge', COLORS.white)
    local hint = makeLabel(text, subtitle, 'DermaDefault', COLORS.muted)
    hint:DockMargin(0, 6, 0, 0)

    return header
end

local function showMainMenu()
    removePanel(characterFrame)
    removePanel(creationFrame)
    removePanel(siteFrame)
    removePanel(mainFrame)

    mainFrame = makeFullscreenFrame('Psalm')

    local content = mainFrame:Add('DPanel')
    content:SetWide(math.min(720, ScrW() - 80))
    content:SetTall(math.min(520, ScrH() - 160))
    content:Center()
    drawPanel(content, COLORS.panel, 12, COLORS.line)

    local title = makeLabel(content, 'PSALM', 'DermaLarge', COLORS.accent)
    title:DockMargin(42, 36, 42, 0)

    local subtitle = makeLabel(content, 'Главное меню', 'DermaDefaultBold', COLORS.white)
    subtitle:DockMargin(42, 8, 42, 34)

    local buttons = content:Add('DPanel')
    buttons:Dock(FILL)
    buttons:DockMargin(42, 0, 42, 38)
    buttons:SetPaintBackground(false)

    makeButton(buttons, 'Персонажи', function()
        showCharacterSlots()
    end)

    makeButton(buttons, 'Сайт', function()
        showSite()
    end)

    local disconnect = makeButton(buttons, 'Отключиться', function()
        RunConsoleCommand('disconnect')
    end, Color(62, 62, 62))
    disconnect:Dock(BOTTOM)
end

showSite = function()
    removePanel(mainFrame)
    removePanel(siteFrame)

    siteFrame = makeFullscreenFrame('Psalm — monohost.ru')
    makeHeader(siteFrame, 'Сайт', 'Официальная страница проекта', showMainMenu)

    local browserPanel = siteFrame:Add('DPanel')
    browserPanel:Dock(FILL)
    browserPanel:DockMargin(36, 18, 36, 30)
    drawPanel(browserPanel, COLORS.panel, 10)

    local browser = browserPanel:Add('DHTML')
    browser:Dock(FILL)
    browser:DockMargin(8, 8, 8, 8)
    browser:OpenURL('https://monohost.ru')
end

showCharacterSlots = function()
    removePanel(mainFrame)
    removePanel(characterFrame)

    characterFrame = makeFullscreenFrame('Psalm — Персонажи')
    makeHeader(characterFrame, 'Персонажи', 'Выберите слот для нового персонажа.', showMainMenu)

    local slots = characterFrame:Add('DPanel')
    slots:SetWide(math.min(1100, ScrW() - 120))
    slots:SetTall(300)
    slots:Center()
    slots:SetPaintBackground(false)

    for index = 1, 3 do
        local slot = slots:Add('DButton')
        slot:Dock(LEFT)
        slot:DockMargin(index == 1 and 0 or 12, 0, 0, 0)
        slot:SetWide((slots:GetWide() - 24) / 3)
        slot:SetText('СОЗДАТЬ ПЕРСОНАЖА')
        slot:SetFont('DermaDefaultBold')
        slot:SetTextColor(COLORS.white)
        slot.DoClick = function()
            showFactionSelection(index)
        end
        drawButton(slot, COLORS.panelLight)
    end
end

showFactionSelection = function(slotIndex)
    removePanel(characterFrame)
    removePanel(creationFrame)
    selectedFaction = nil
    selectedModel = 1
    selectedJob = nil
    creationError = nil

    creationFrame = makeFullscreenFrame('Psalm — Выбор фракции')
    makeHeader(creationFrame, 'Выбор фракции', 'Выберите фракцию для персонажа.', function()
        showCharacterSlots()
    end)

    local list = creationFrame:Add('DScrollPanel')
    list:Dock(FILL)
    list:DockMargin(36, 18, 36, 30)
    list:GetVBar():SetWide(8)

    if #factions == 0 then
        local empty = makeLabel(list, 'Нет доступных фракций.', 'DermaLarge', COLORS.danger)
        empty:DockMargin(12, 20, 12, 0)
        return
    end

    for _, faction in ipairs(factions) do
        local card = list:Add('DButton')
        card:Dock(TOP)
        card:DockMargin(0, 0, 0, 12)
        card:SetTall(92)
        card:SetText('')
        card.DoClick = function()
            selectedFaction = faction
            showCharacterDetails(slotIndex)
        end
        card.Paint = function(self, width, height)
            local color = monochrome(faction.color)
            if self:IsHovered() then
                color = Color(math.min(color.r + 15, 255), math.min(color.g + 15, 255), math.min(color.b + 15, 255), color.a or 255)
            end
            Psalm.RX.Draw(9, 0, 0, width, height, color)
            Psalm.RX.Draw(9, 0, 0, 6, height, COLORS.accent)
        end

        local name = makeLabel(card, faction.name or faction.uniqueID, 'DermaLarge', COLORS.white)
        name:DockMargin(24, 16, 16, 0)
        local description = makeLabel(card, faction.description or 'Доступная фракция', 'DermaDefault', COLORS.muted)
        description:DockMargin(24, 5, 16, 0)
    end
end

local function factionJobs(faction)
    local result = {}
    for _, category in ipairs(faction.categories or {}) do
        for _, job in ipairs(category.jobs or {}) do
            result[#result + 1] = job
        end
    end
    return result
end

local function createModelButton(parent, model, index, onSelect)
    local button = parent:Add('DButton')
    button:SetText('')
    button:SetTall(230)
    button:SetWide(180)
    button:SetCursor('hand')
    button.DoClick = function()
        onSelect(index, button)
    end
    button.Paint = function(self, width, height)
        local background = self.selected and COLORS.accent or (self:IsHovered() and COLORS.panelHover or COLORS.panelLight)
        Psalm.RX.Draw(8, 0, 0, width, height, background)
        if self.selected then
            Psalm.RX.DrawOutlined(8, 0, 0, width, height, COLORS.white, 2)
        end
    end

    local modelPanel = button:Add('DModelPanel')
    modelPanel:SetMouseInputEnabled(false)
    modelPanel:Dock(FILL)
    modelPanel:DockMargin(8, 8, 8, 8)
    modelPanel:SetModel(model.model or model)
    modelPanel:SetFOV(48)
    modelPanel:SetCamPos(Vector(55, 55, 38))
    modelPanel:SetLookAt(Vector(0, 0, 35))
    modelPanel.LayoutEntity = function(self, entity)
        entity:SetAngles(Angle(0, 45, 0))
        self:RunAnimation()
    end

    return button
end

showCharacterDetails = function(slotIndex)
    if not IsValid(creationFrame) or not selectedFaction then return end

    creationError = nil
    creationFrame:Close()
    creationFrame = makeFullscreenFrame('Psalm — Создание персонажа')
    makeHeader(creationFrame, 'Создание персонажа', selectedFaction.name, function()
        showFactionSelection(slotIndex)
    end)

    local body = creationFrame:Add('DPanel')
    body:Dock(FILL)
    body:DockMargin(36, 18, 36, 30)
    body:SetPaintBackground(false)

    local form = body:Add('DPanel')
    form:Dock(LEFT)
    form:SetWide(math.min(520, ScrW() * 0.38))
    form:DockMargin(0, 0, 18, 0)
    drawPanel(form, COLORS.panel, 10)

    local preview = body:Add('DPanel')
    preview:Dock(FILL)
    drawPanel(preview, COLORS.panel, 10)

    local nameLabel = makeLabel(form, 'Имя персонажа', 'DermaDefaultBold', COLORS.white)
    nameLabel:DockMargin(22, 22, 22, 6)
    local nameEntry = form:Add('DTextEntry')
    nameEntry:Dock(TOP)
    nameEntry:DockMargin(22, 0, 22, 0)
    nameEntry:SetTall(38)
    nameEntry:SetPlaceholderText('Введите имя')

    local descriptionLabel = makeLabel(form, 'Описание', 'DermaDefaultBold', COLORS.white)
    descriptionLabel:DockMargin(22, 18, 22, 6)
    local descriptionEntry = form:Add('DTextEntry')
    descriptionEntry:Dock(TOP)
    descriptionEntry:DockMargin(22, 0, 22, 0)
    descriptionEntry:SetTall(105)
    descriptionEntry:SetMultiline(true)
    descriptionEntry:SetPlaceholderText('Краткое описание персонажа')

    local profession = nil
    for _, job in ipairs(factionJobs(selectedFaction)) do
        if job.default or job.isDefault then
            profession = job
            break
        end
    end

    creationError = makeLabel(form, '', 'DermaDefault', COLORS.danger)
    creationError:DockMargin(22, 16, 22, 0)

    local submit = form:Add('DButton')
    submit:Dock(BOTTOM)
    submit:DockMargin(22, 12, 22, 22)
    submit:SetTall(48)
    submit:SetText('Создать персонажа')
    submit:SetTextColor(COLORS.white)
    submit:SetFont('DermaDefaultBold')
    drawButton(submit, COLORS.accent)

    local modelGrid = preview:Add('DScrollPanel')
    modelGrid:Dock(FILL)
    modelGrid:DockMargin(22, 22, 22, 22)
    modelGrid:GetVBar():SetWide(8)

    local modelTitle = makeLabel(modelGrid, 'Выберите модель', 'DermaLarge', COLORS.white)
    modelTitle:DockMargin(0, 0, 0, 16)

    local modelList = modelGrid:Add('DIconLayout')
    modelList:Dock(TOP)
    modelList:SetSpaceX(12)
    modelList:SetSpaceY(12)

    local professionModels = {}
    if profession and Psalm.Jobs and isfunction(Psalm.Jobs.GetModels) then
        professionModels = Psalm.Jobs:GetModels(profession)
    end

    for index, model in ipairs(professionModels) do
        local button = createModelButton(modelList, model, index, function(selectedIndex, selectedButton)
            selectedModel = selectedIndex
            for _, child in ipairs(modelList:GetChildren()) do
                child.selected = child == selectedButton
            end
        end)
        if index == 1 then
            button.selected = true
            selectedModel = 1
        end
    end

    submit.DoClick = function()
        if not profession then
            creationError:SetText('У этой фракции нет профессии с default = true.')
            return
        end
        if string.Trim(nameEntry:GetValue() or '') == '' then
            creationError:SetText('Введите имя персонажа.')
            return
        end
        if not professionModels[selectedModel] then
            creationError:SetText('Выберите модель персонажа.')
            return
        end

        net.Start('Psalm.Character.Create')
            net.WriteString(selectedFaction.uniqueID)
            net.WriteString(profession.uniqueID)
            net.WriteUInt(selectedModel, 8)
            net.WriteString(string.Trim(nameEntry:GetValue()))
            net.WriteString(string.Trim(descriptionEntry:GetValue()))
        net.SendToServer()
    end
end

net.Receive('Psalm.Character.Open', function()
    local data = net.ReadTable() or {}
    factions = data.factions or {}
    selectedFaction = nil
    selectedJob = nil
    selectedModel = 1
    showMainMenu()
end)

net.Receive('Psalm.Character.Result', function()
    local success = net.ReadBool()
    local message = net.ReadString()

    if success then
        removePanel(mainFrame)
        removePanel(characterFrame)
        removePanel(creationFrame)
        removePanel(siteFrame)
        mainFrame = nil
        characterFrame = nil
        creationFrame = nil
        siteFrame = nil
    elseif IsValid(creationError) then
        creationError:SetText(message)
    else
        chat.AddText(COLORS.danger, message)
    end
end)
