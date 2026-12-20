local menu
local factions = {}

local function clearMenu()
    if IsValid(menu) then menu:Remove() end
    menu = nil
end

local function addLabel(parent, text)
    local label = parent:Add('DLabel')
    label:Dock(TOP)
    label:DockMargin(12, 8, 12, 0)
    label:SetText(text)
    label:SetTextColor(Color(220, 220, 225))
    label:SizeToContents()
    return label
end

local function createMenu()
    clearMenu()

    menu = vgui.Create('DFrame')
    menu:SetSize(760, 560)
    menu:Center()
    menu:SetTitle('Psalm — Создание персонажа')
    menu:MakePopup()
    menu:ShowCloseButton(false)

    local title = menu:Add('DLabel')
    title:Dock(TOP)
    title:DockMargin(12, 12, 12, 0)
    title:SetText('Выберите фракцию')
    title:SetFont('DermaLarge')
    title:SetTextColor(Color(255, 255, 255))

    local factionList = menu:Add('DScrollPanel')
    factionList:Dock(FILL)
    factionList:DockMargin(12, 12, 12, 12)

    for _, faction in ipairs(factions) do
        local button = factionList:Add('DButton')
        button:Dock(TOP)
        button:DockMargin(0, 0, 0, 8)
        button:SetTall(58)
        button:SetText(faction.name)
        button:SetFont('DermaLarge')
        button:SetTextColor(Color(255, 255, 255))
        button.Paint = function(self, width, height)
            draw.RoundedBox(4, 0, 0, width, height, faction.color or Color(50, 50, 60))
        end
        button.DoClick = function()
            createDetails(faction)
        end
    end
end

function createDetails(faction)
    menu:Clear()

    local title = menu:Add('DLabel')
    title:Dock(TOP)
    title:DockMargin(12, 12, 12, 0)
    title:SetText(faction.name .. ' — персонаж')
    title:SetFont('DermaLarge')
    title:SetTextColor(Color(255, 255, 255))

    addLabel(menu, 'Имя персонажа')
    local name = menu:Add('DTextEntry')
    name:Dock(TOP)
    name:DockMargin(12, 4, 12, 0)
    name:SetTall(32)
    name:SetPlaceholderText('Введите имя')

    addLabel(menu, 'Описание персонажа')
    local description = menu:Add('DTextEntry')
    description:Dock(TOP)
    description:DockMargin(12, 4, 12, 0)
    description:SetTall(70)
    description:SetMultiline(true)
    description:SetPlaceholderText('Краткое описание')

    addLabel(menu, 'Профессия и модель')
    local jobs = menu:Add('DComboBox')
    jobs:Dock(TOP)
    jobs:DockMargin(12, 4, 12, 0)
    jobs:SetTall(32)

    local selectedJob
    local selectedModel = 1
    for _, category in ipairs(faction.categories or {}) do
        for _, job in ipairs(category.jobs or {}) do
            jobs:AddChoice(category.name .. ' — ' .. job.name, job)
            if not selectedJob and job.default then selectedJob = job end
        end
    end

    jobs.OnSelect = function(_, _, _, data)
        selectedJob = data
        selectedModel = 1
    end

    local models = menu:Add('DComboBox')
    models:Dock(TOP)
    models:DockMargin(12, 4, 12, 0)
    models:SetTall(32)
    models:SetValue('Модель профессии')

    local function refreshModels(job)
        models:Clear()
        selectedModel = 1
        for index, model in ipairs(job and job.models or {}) do
            models:AddChoice(model.model or 'Неизвестная модель', index)
        end
        if job and job.models and job.models[1] then
            models:SetValue(job.models[1].model)
        end
    end

    models.OnSelect = function(_, _, _, data)
        selectedModel = tonumber(data) or 1
    end

    jobs:SetValue(selectedJob and selectedJob.name or 'Выберите профессию')
    refreshModels(selectedJob)

    local submit = menu:Add('DButton')
    submit:Dock(BOTTOM)
    submit:DockMargin(12, 8, 12, 12)
    submit:SetTall(40)
    submit:SetText('Создать персонажа')
    submit.DoClick = function()
        if not selectedJob then return end

        net.Start('Psalm.Character.Create')
            net.WriteString(faction.uniqueID)
            net.WriteString(selectedJob.uniqueID)
            net.WriteUInt(selectedModel, 8)
            net.WriteString(name:GetValue())
            net.WriteString(description:GetValue())
        net.SendToServer()
    end
end

net.Receive('Psalm.Character.Open', function()
    local data = net.ReadTable() or {}
    factions = data.factions or {}
    createMenu()
end)

net.Receive('Psalm.Character.Result', function()
    if net.ReadBool() then clearMenu() end
end)
