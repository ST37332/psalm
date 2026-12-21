Psalm.Tree.RegisterPoints({
    id      = 'skill_point',
    name    = L('points.skill'),
    color   = Color(160, 60, 0)
})

Psalm.Tree.RegisterTree({
    id            = "skills",
    name          = "Навыки",
    color         = Color(80, 200, 80),
    points        = "skill_point",
    startingPoints = 1,
    order         = 1,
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
    OnReceipt     = function(ply)
        -- Эффект ноды применяется к игроку здесь.
        ply:SetNWBool("Psalm.MedicineDiagnosis", true)
    end,
    effects       = { "Улучшает вероятность правильно вылечить травму или болезнь." },
})