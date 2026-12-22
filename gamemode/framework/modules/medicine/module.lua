return {
    name     = "Medicine",
    author   = "Psalm",
    version  = "1.0.0",
    priority = 0,
    deps     = { "tree", "player" },
    files    = {
        "sh_medicine.lua",
        {path = "sv_medicine.lua", realm = "server"},
    },
}
