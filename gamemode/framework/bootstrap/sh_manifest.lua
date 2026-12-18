-- Ordered by actual source dependencies, never filesystem enumeration.
local function checkErrors(label, errors)
    local names, messages = {}, {}
    for name in pairs(errors) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do messages[#messages + 1] = name .. ': ' .. tostring(errors[name]) end
    if #messages > 0 then error(label .. ' initialization failed:\n' .. table.concat(messages, '\n'), 0) end
end
return {
    { name = 'foundations', files = {
        'framework/core/sh_class.lua', 'framework/core/sh_color.lua',
        'framework/core/sh_print.lua', 'framework/core/sh_validation.lua',
        'framework/core/sh_json.lua',
        'framework/vendor/serialization/sh_pon.lua', 'framework/vendor/serialization/sh_sfs.lua',
        'framework/vendor/text/sh_utf8.lua', 'framework/core/sh_net.lua',
        'framework/runtime/sh_modules.lua', 'framework/runtime/sh_addons.lua'
    } },
    { name = 'libraries', files = {
        'framework/vendor/database/sv_mysql.lua',
        'framework/libraries/sh_utils.lua', 'framework/libraries/sh_vector_util.lua',
        'framework/libraries/sh_locale.lua', 'framework/libraries/sh_privileges.lua',
        'framework/libraries/sh_job.lua', 'framework/libraries/sv_database.lua',
        'framework/libraries/sh_inv.lua', 'framework/meta/sh_player.lua'
    } },
    { name = 'schema defaults', files = {
        'schema/config/sh_config.lua', 'schema/config/sh_jobs.lua', 'schema/config/sv_db.lua'
    } },
    { name = 'client rendering', files = {
        'framework/vendor/render/cl_scrcache.lua', 'framework/vendor/render/cl_rndx.lua',
        'framework/vendor/render/cl_imgui.lua', 'framework/vendor/render/cl_markup.lua',
        'framework/vendor/render/cl_outline.lua', 'framework/vendor/fonts/cl_fonts.lua',
        'framework/ui/fonts/cl_fonts.lua', 'framework/ui/controls/cl_panel.lua',
        'framework/ui/controls/cl_button_base.lua', 'framework/ui/controls/cl_button.lua',
        'framework/ui/controls/cl_button_general.lua', 'framework/ui/controls/cl_button_fade.lua',
        'framework/ui/controls/cl_header.lua', 'framework/ui/controls/cl_frame.lua',
        'framework/ui/controls/cl_image.lua', 'framework/ui/controls/cl_combo_box.lua',
        'framework/ui/controls/cl_scroller.lua', 'framework/ui/controls/cl_sections_panel.lua',
        'framework/ui/controls/cl_character_model.lua'
    } },
    { name = 'modules', run = function()
        Psalm.Modules:LoadAll()
        checkErrors('Psalm modules', Psalm.Modules.errors)
    end },
    { name = 'integration', files = {
        'framework/ui/menus/cl_ajobs.lua', 'framework/hooks/cl_hooks.lua'
    } },
    { name = 'schema addons', run = function()
        Psalm.Addons:LoadAll()
        checkErrors('Psalm addons', Psalm.Addons.errors)
    end }
}