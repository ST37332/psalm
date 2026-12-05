local function hasPoints(ply, n) return (ply.PsPoints or 0) >= n end
local function spend(ply, n)     ply.PsPoints = (ply.PsPoints or 0) - n end

Psalm.Tree.RegisterTree({
    id    = "skills",
    name  = "Навыки",
    color = Color(80, 200, 120),
    order = 1,
})

Psalm.Tree.RegisterNode({
    tree        = "skills",
    id          = "skills_root",
    name        = "Базовые навыки",
    description = "Начало ветки развития бойца.",
    pos         = { x = 0, y = 0 },
    cost        = 0,
    effects     = { "Открывает ветку навыков" },
})

Psalm.Tree.RegisterNode({
    tree               = "skills",
    id                 = "skills_melee",
    name               = "Ближний бой",
    description        = "Упор на холодное оружие.",
    pos                = { x = -220, y = 180 },
    cost               = 1,
    prerequisites      = { "skills_root" },
    mutually_exclusive = { "skills_ranged" },
    effects            = { "+20% урона в ближнем бою" },
    canUnlock          = function(ply) return hasPoints(ply, 1) end,
    onUnlock           = function(ply) spend(ply, 1) end,
})

Psalm.Tree.RegisterNode({
    tree               = "skills",
    id                 = "skills_ranged",
    name               = "Стрельба",
    description        = "Упор на огнестрел.",
    pos                = { x = 220, y = 180 },
    cost               = 1,
    prerequisites      = { "skills_root" },
    mutually_exclusive = { "skills_melee" },
    effects            = { "+20% точности" },
    canUnlock          = function(ply) return hasPoints(ply, 1) end,
    onUnlock           = function(ply) spend(ply, 1) end,
})




Psalm.Tree.RegisterTree({
    id    = "magic",
    name  = "Магия",
    color = Color(150, 80, 255),
    order = 2,
})

Psalm.Tree.RegisterNode({
    tree        = "magic",
    id          = "magic_root",
    name        = "Пробуждение маны",
    description = "Открывает доступ к магии.",
    pos         = { x = 0, y = 0 },
    cost        = 0,
    effects     = { "Открывает магические школы" },
})

Psalm.Tree.RegisterNode({
    tree               = "magic",
    id                 = "magic_fire",
    name               = "Огонь",
    description        = "Школа огня.",
    pos                = { x = -220, y = 180 },
    cost               = 2,
    prerequisites      = { "magic_root" },
    mutually_exclusive = { "magic_ice" },
    effects            = { "Открывает: Огненный шар", "+10% урона огнём" },
    canUnlock          = function(ply) return hasPoints(ply, 2) end,
    onUnlock           = function(ply) spend(ply, 2) end,
})

Psalm.Tree.RegisterNode({
    tree               = "magic",
    id                 = "magic_ice",
    name               = "Лёд",
    description        = "Школа льда.",
    pos                = { x = 220, y = 180 },
    cost               = 2,
    prerequisites      = { "magic_root" },
    mutually_exclusive = { "magic_fire" },
    effects            = { "Открывает: Ледяная стрела", "+10% замедления" },
    canUnlock          = function(ply) return hasPoints(ply, 2) end,
    onUnlock           = function(ply) spend(ply, 2) end,
})

Psalm.Tree.RegisterNode({
    tree          = "magic",
    id            = "magic_archmage",
    name          = "Архимаг",
    description   = "Высшая ступень. Требует и боевой подготовки, и магии.",
    pos           = { x = 0, y = 360 },
    cost          = 5,
    prerequisites = { "magic_root", "skills_ranged" },
    effects       = {
        "+25% силы заклинаний",
        { text = "Открывает: метеор", color = Color(255, 120, 60) },
    },
    canUnlock     = function(ply) return hasPoints(ply, 5) end,
    onUnlock      = function(ply) spend(ply, 5) end,
})

timer.Simple(0.5, function()
    local errs = Psalm.Tree.Validate()
    for _, e in ipairs(errs) do ErrorNoHalt("[Psalm.Tree] " .. e .. "\n") end
end)