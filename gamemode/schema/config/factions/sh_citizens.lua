-- Civilian faction and the jobs used by the public test server.
FACTION_CITIZENS = Psalm.Jobs:RegisterFaction("Граждане", {
    color = Color(170, 170, 170),
    whitelist = false,
})

CATEGORY_CIVILIANS = Psalm.Jobs:RegisterCategory("Гражданские", {
    faction = FACTION_CITIZENS,
    color = Color(180, 180, 180),
    sortOrder = 1,
})

TEAM_CITIZEN = Psalm.Jobs:Register("Гражданин", {
    category = CATEGORY_CIVILIANS,
    salary = 10,
    default = true,
    model = {"models/humans/group01/male_07.mdl", "models/humans/group01/female_02.mdl"},
})

TEAM_MEDIC = Psalm.Jobs:Register("Гражданский медик", {
    category = CATEGORY_CIVILIANS,
    salary = 18,
    model = {"models/humans/group01/male_04.mdl", "models/humans/group01/female_06.mdl"},
})

TEAM_MECHANIC = Psalm.Jobs:Register("Механик", {
    category = CATEGORY_CIVILIANS,
    salary = 16,
    model = {"models/humans/group02/male_05.mdl", "models/humans/group02/female_03.mdl"},
})
