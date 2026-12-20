-- Character objects are independent from the Player metatable.

Psalm.Character = Psalm.Character or {}
Psalm.Character.Meta = Psalm.Character.Meta or {}

local Character = Psalm.Character
local CHAR = Character.Meta
CHAR.__index = CHAR

function Character.New(player, data)
    data = data or {}

    local character = setmetatable({
        id = data.id,
        name = data.name or 'Unnamed Character',
        player = player,
        faction = data.faction,
        category = data.category,
        job = data.job,
        data = data.data or {}
    }, CHAR)

    return character
end

function CHAR:GetPlayer()
    return self.player
end

function CHAR:GetName()
    return self.name
end

function CHAR:SetName(name)
    if type(name) ~= 'string' or name == '' then return false end
    self.name = name
    return true
end

function CHAR:GetID()
    return self.id
end

function CHAR:GetFaction()
    return self.faction
end

function CHAR:GetCategory()
    return self.category
end

function CHAR:GetJob()
    return self.job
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
    hook.Add('PlayerInitialSpawn', 'Psalm.Character.CreateDefault', function(player)
        if not IsValid(player) or player:GetCharacter() then return end

        local job = Psalm.Jobs and Psalm.Jobs:GetJob(player:Team())
        if not job and Psalm.Jobs then
            job = (Psalm.Jobs.DefaultJob and Psalm.Jobs:GetJob(Psalm.Jobs.DefaultJob))
                or Psalm.Jobs:GetJob(1)

            if job then
                player:SetTeam(job.index)
            end
        end

        local character = Character.New(player, {
            name = player:Nick(),
            job = job
        })

        if job then
            character:SetProfession(job)
        end

        player:SetCharacter(character)
    end)
end
