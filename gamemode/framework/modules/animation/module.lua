return {
    name     = "Animation's",
    author   = "Riggs",
    version  = "1.0.0",
    priority = 0,
    deps = { 'player', 'option' },
    files = {
        'sh_animation.lua',
        'classes/sh_player.lua', 'classes/sh_citizen_male.lua', 'classes/sh_citizen_female.lua',
        'classes/sh_fast_zombie.lua', 'classes/sh_metrocop.lua', 'classes/sh_overwatch.lua',
        'classes/sh_vortigaunt.lua', 'classes/sh_zombie.lua',
        'sh_hook.lua', 'sh_keybind.lua', 'sh_net.lua', 'sv_hook.lua',
        'cl_viewmodel.lua', 'cl_hooks.lua'
    },
}