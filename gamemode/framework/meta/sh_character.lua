-- Character objects are independent from the Player metatable.

Psalm.Character = Psalm.Character or {}
Psalm.Character.Meta = Psalm.Character.Meta or {}

local Character = Psalm.Character
local CHAR = Character.Meta
CHAR.__index = CHAR

function Character.New(player, data)
    data = data or {}

    return setmetatable({
        id = data.id,
        name = data.name or 'Unnamed Character',
        description = data.description or '',
        player = player,
        faction = data.faction,
        category = data.category,
        job = data.job,
        model = data.model,
        data = data.data or {}
    }, CHAR)
end

function CHAR:GetPlayer() return self.player end
function CHAR:GetName() return self.name end
function CHAR:GetDescription() return self.description end
function CHAR:GetID() return self.id end
function CHAR:GetFaction() return self.faction end
function CHAR:GetCategory() return self.category end
function CHAR:GetJob() return self.job end
function CHAR:GetModel() return self.model end

function CHAR:SetName(name)
    if type(name) ~= 'string' or name == '' then return false end
    self.name = name
    return true
end

function CHAR:SetDescription(description)
    self.description = tostring(description or '')
end

function CHAR:SetJob(job)
    self.job = job
end

function CHAR:SetProfession(job)
    self.job = job
    self.category = job and job.category or nil
    self.faction = job and job.faction or nil
    return job
end

function CHAR:IsValid()
    return IsValid(self.player)
end

if SERVER then
    util.AddNetworkString('Psalm.Character.Open')
    util.AddNetworkString('Psalm.Character.Create')
    util.AddNetworkString('Psalm.Character.Result')

    local function serialiseFaction(faction)
        local result = {
            name = faction.name,
            uniqueID = faction.uniqueID,
            color = faction.color,
            description = faction.description,
            categories = {}
        }

        for _, categoryID in ipairs(faction.categories or {}) do
            local category = Psalm.Jobs.categories[categoryID]
            if category then
                local categoryData = {
                    name = category.name,
                    uniqueID = category.uniqueID,
                    jobs = {}
                }

                for _, jobID in ipairs(category.jobs or {}) do
                    local job = Psalm.Jobs.teams[jobID]
                    if job then
                        categoryData.jobs[#categoryData.jobs + 1] = {
                            name = job.name,
                            uniqueID = job.uniqueID,
                            index = job.index,
                            default = job.default == true or job.isDefault == true,
                            isDefault = job.isDefault == true,
                            models = job.resolvedModels or {{ model = job.model }}
                        }
                    end
                end

                result.categories[#result.categories + 1] = categoryData
            end
        end

        return result
    end

    local function sendCreationResult(player, success, message)
        net.Start('Psalm.Character.Result')
            net.WriteBool(success)
            net.WriteString(message or '')
        net.Send(player)
    end

    local function sendCreationMenu(player, message)
        local factions = {}
        for _, faction in ipairs(Psalm.Jobs.factionIndices or {}) do
            if faction.whitelist == false then
                factions[#factions + 1] = serialiseFaction(faction)
            end
        end

        net.Start('Psalm.Character.Open')
            net.WriteTable({ factions = factions, message = message or '' })
        net.Send(player)
    end

    local function findFaction(identifier)
        return Psalm.Jobs and Psalm.Jobs:ResolveFaction(identifier) or nil
    end

    local function findJobForFaction(faction, identifier)
        local job = Psalm.Jobs and Psalm.Jobs:ResolveJob(identifier) or nil
        if not job or job.faction ~= faction.uniqueID then return nil end
        return job
    end

    hook.Add('PlayerInitialSpawn', 'Psalm.Character.PrepareCreation', function(player)
        if not IsValid(player) then return end

        player:SetNoDraw(true)
        player:SetTeam(0)
        player:SetNWBool('Psalm.CharacterReady', false)
        timer.Simple(0.2, function()
            if IsValid(player) and not player:GetCharacter() then
                sendCreationMenu(player)
            end
        end)
    end)

    net.Receive('Psalm.Character.Create', function(_, player)
        if not IsValid(player) or player:GetCharacter() then return end

        local factionID = net.ReadString()
        local jobID = net.ReadString()
        local modelIndex = net.ReadUInt(8)
        local name = string.Trim(net.ReadString())
        local description = string.Trim(net.ReadString())
        local faction = findFaction(factionID)
        local job = faction and findJobForFaction(faction, jobID) or nil
        local modelData = job and job.resolvedModels and job.resolvedModels[modelIndex] or nil

        if not faction or faction.whitelist ~= false or not job or not (job.default or job.isDefault) or not modelData then
            sendCreationResult(player, false, 'Выбранные данные недоступны.')
            return
        end

        if name == '' or #name > 64 or #description > 512 then
            sendCreationResult(player, false, 'Проверьте имя и описание персонажа.')
            return
        end

        local character = Character.New(player, {
            name = name,
            description = description,
            faction = faction.uniqueID,
            category = job.category,
            job = job,
            model = modelData.model
        })

        character:SetProfession(job)
        player:SetTeam(job.index)
        player:SetCharacter(character)
        player:SetModel(modelData.model)
        player:SetNoDraw(false)
        player:SetNWBool('Psalm.CharacterReady', true)
        player:Spawn()

        sendCreationResult(player, true)
    end)
end
