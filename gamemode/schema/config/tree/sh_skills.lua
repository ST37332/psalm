local function hasPoints(ply, n) return (ply.PsPoints or 0) >= n end
local function spend(ply, n)     ply.PsPoints = (ply.PsPoints or 0) - n end

Psalm.Tree.RegisterTree({
    id    = "skills",
    name  = "Навыки",
    color = Color(80, 200, 80),
    order = 1,
})

Psalm.Tree.RegisterBranch({
    tree  = "skills",
    id    = "medicine",
    name  = "Медицина",
    color = Color(255, 0, 0),
    order = 1,
})

Psalm.Tree.RegisterNode({
    branch      = "medicine",
    id          = "medicine_root",
    name        = "Первая помощь",
    default     = true,
    description = "базовый навык для оказания первичной помощи при травмах и неотложных состояниях.",
    effects     = { "Открывает ветку навыков" },
})

Psalm.Tree.RegisterNode({
    branch        = "skills",  -- трей, авто-бранч "skills_default"
    id            = "medicine_diag",
    name          = "Диагностика",
    prerequisites = { "medicine_root" },
    description   = "умение распознавать болезни и травмы по симптомам.",
    cost          = 1,
    effects       = { "Улучшает вероятность правильно вылечить травму или болезнь." },
})