-- Bootstrap plan
--
-- Keep this file limited to subsystem directories and lifecycle stages. Files
-- inside a directory are discovered by Loader:Tree automatically.

local function checkErrors(label, errors)
    local names, messages = {}, {}
    for name in pairs(errors or {}) do
        names[#names + 1] = name
    end

    table.sort(names)
    for _, name in ipairs(names) do
        messages[#messages + 1] = name .. ': ' .. tostring(errors[name])
    end

    if #messages > 0 then
        error(label .. ' initialization failed:\n' .. table.concat(messages, '\n'), 0)
    end
end

return {
    {
        name = 'framework foundations',
        directories = {
            'framework/core',
            'framework/vendor/serialization',
            'framework/vendor/text',
            'framework/runtime'
        }
    },
    {
        name = 'framework libraries',
        directories = {
            'framework/vendor/database',
            'framework/libraries',
            'framework/meta'
        }
    },
    {
        name = 'schema configuration',
        recursive = false,
        directories = {
            'schema/config'
        }
    },
    {
        name = 'client rendering',
        directories = {
            'framework/vendor/render',
            'framework/vendor/fonts',
            'framework/ui/fonts',
            'framework/ui/controls',
            'framework/ui/menus',
            'framework/hooks'
        },
        realm = 'client'
    },
    {
        name = 'framework modules',
        run = function()
            Psalm.Modules:LoadAll()
            checkErrors('Psalm modules', Psalm.Modules.errors)
        end
    },
    {
        name = 'schema addons',
        run = function()
            Psalm.Addons:LoadAll()
            checkErrors('Psalm addons', Psalm.Addons.errors)
        end
    }
}
