-- Civil Protection faction for the HL2RP test scenario.
FACTION_COMBINE = Psalm.Jobs:RegisterFaction("Гражданская Оборона", {
    color = Color(45, 115, 145),
    whitelist = true,
    isGovernment = true,
})

CATEGORY_CP = Psalm.Jobs:RegisterCategory("Гражданская Оборона", {
    faction = FACTION_COMBINE,
    color = Color(65, 135, 165),
    sortOrder = 1,
})

TEAM_CP_RECRUIT = Psalm.Jobs:Register("Новобранец ГО", {
    category = CATEGORY_CP,
    salary = 25,
    default = true,
    model = "models/police.mdl",
})

TEAM_CP_OFFICER = Psalm.Jobs:Register("Офицер ГО", {
    category = CATEGORY_CP,
    salary = 35,
    model = "models/police.mdl",
})
