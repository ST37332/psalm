return {
    name     = "Chat",
    author   = "Riggs",
    version  = "1.0.0",
    priority = 1,
    deps = { 'option', 'player' },
    files = {
        'sh_chat.lua', 'sh_command.lua', 'sh_classes.lua', 'sh_commands.lua',
        'sv_connection.lua', 'sv_hook.lua', 'sv_net.lua',
        'cl_ui_box.lua', 'cl_ui_command_preview.lua', 'cl_ui_typing.lua',
        'cl_connection.lua', 'cl_hook.lua', 'cl_net.lua'
    },
}