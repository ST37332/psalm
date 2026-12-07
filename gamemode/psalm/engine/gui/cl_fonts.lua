---@class Psalm.fonts
--- Thin wrapper around `surface.CreateFont` that registers the gamemode's named fonts with a consistent baseline (height-scaled size, antialiasing on). Every framework UI font is declared here so style names stay in one place.
---@field stored table<string, Psalm.fonts.spec> Every declared font, keyed by name, holding its unscaled spec.
---@field generation number Increments whenever a font is registered or rebuilt. Code that caches text measurements across frames compares it, because a font rebuilt for a new resolution measures differently under the same name.
Psalm.fonts = Psalm.fonts or {}
Psalm.fonts.stored = Psalm.fonts.stored or {}
Psalm.fonts.generation = Psalm.fonts.generation or 0

---@class Psalm.fonts.spec
--- The unscaled declaration of one font, kept so it can be rebuilt at a new resolution.
---@field font string Source font face name.
---@field size number Base height before `ScreenScaleH`.
---@field additional? table Extra `surface.CreateFont` fields merged over the defaults.
---@field bLive boolean True once the font has been registered with the engine.

--- Registers one stored spec against the current resolution. Scaling happens here rather than at declaration, because `surface.CreateFont` bakes the pixel height in and the resolution can change afterwards.
---@realm client
---@param name string Font identifier.
---@param spec Psalm.fonts.spec The spec to register.
local function RegisterFont(name, spec)
    local data = {
        font = spec.font,
        size = ScreenScaleH(spec.size),
        antialias = true,
    }

    if ( spec.additional ) then
        for key, value in pairs(spec.additional) do
            data[key] = value
        end
    end

    surface.CreateFont(name, data)

    spec.bLive = true
    Psalm.fonts.generation = Psalm.fonts.generation + 1
end

--- Declares a font and registers it immediately. `size` is run through `ScreenScaleH` so fonts stay resolution-independent, and antialiasing is on by default. The spec is kept so the font can be rebuilt when the resolution changes.
---@realm client
---@param name string Unique font identifier used at draw time (e.g. "psalm.chat.text").
---@param font string Source font face name (e.g. "DIN Pro Bold").
---@param size number Base height, scaled via `ScreenScaleH` before creation.
---@param additional? table Extra `surface.CreateFont` fields (e.g. `italic`, `weight`, `blursize`) merged over the defaults.
function Psalm.fonts:Create(name, font, size, additional)
    local spec = { font = font, size = size, additional = additional, bLive = false }
    self.stored[name] = spec

    RegisterFont(name, spec)
end

--- Declares a font without registering it, for faces used only by a panel that is not on screen at load. The owning panel calls `Ensure` before it draws; a font drawn before then silently falls back to the engine default.
---@realm client
---@param name string Unique font identifier used at draw time.
---@param font string Source font face name.
---@param size number Base height, scaled via `ScreenScaleH` at registration.
---@param additional? table Extra `surface.CreateFont` fields merged over the defaults.
function Psalm.fonts:Register(name, font, size, additional)
    self.stored[name] = { font = font, size = size, additional = additional, bLive = false }
end

--- Registers a declared font if it is not registered yet. Cheap and idempotent, so a panel can call it unconditionally in its `Init`.
---@realm client
---@param name string Font identifier declared via `Create` or `Register`.
---@return boolean bReady True when the font is registered, false when no such font was declared.
function Psalm.fonts:Ensure(name)
    local spec = self.stored[name]
    if ( !spec ) then return false end
    if ( spec.bLive ) then return true end

    RegisterFont(name, spec)

    return true
end

--- Rebuilds every registered font against the current resolution. Without this, fonts keep the pixel size they were created with after a resolution change or a switch to windowed mode, until the game restarts.
---@realm client
function Psalm.fonts:Refresh()
    for name, spec in pairs(self.stored) do
        if ( spec.bLive ) then
            RegisterFont(name, spec)
        end
    end
end

-- Deferred by a frame because `ScreenScaleH` reads the cached `ScrH`, which another `OnScreenSizeChanged` handler (`src/external/cl_scrcache.lua`) refreshes in no guaranteed order.
hook.Add("OnScreenSizeChanged", "psalm.fonts.resize", function()
    timer.Simple(0, function()
        Psalm.fonts:Refresh()
    end)
end)

-- General interface faces.
Psalm.fonts:Create("psalm.text", "DIN Pro Regular", 8)
Psalm.fonts:Create("psalm.main.button", "DIN Pro Bold", 6, { italic = true })
Psalm.fonts:Create("psalm.ui.action", "DIN Pro Medium", 6)
Psalm.fonts:Create("psalm.ui.header", "DIN Pro Bold", 7)
Psalm.fonts:Create("psalm.ui.body", "DIN Pro Medium", 7)
Psalm.fonts:Create("psalm.ui.caption", "DIN Pro Medium", 5)

-- The menu kit's type scale (`src/ui/kit/`). Every kit page draws from these faces only, which keeps the Help, Admin and Tutorials tabs reading as one screen.
Psalm.fonts:Create("psalm.kit.display", "DIN Pro Bold", 15)
Psalm.fonts:Create("psalm.kit.title", "DIN Pro Bold", 10)
Psalm.fonts:Create("psalm.kit.section", "DIN Pro Bold", 7)
Psalm.fonts:Create("psalm.kit.nav", "DIN Pro Medium", 7)
Psalm.fonts:Create("psalm.kit.button", "DIN Pro Medium", 6)
Psalm.fonts:Create("psalm.kit.body", "DIN Pro Regular", 8)
Psalm.fonts:Create("psalm.kit.strong", "DIN Pro Medium", 8)
Psalm.fonts:Create("psalm.kit.small", "DIN Pro Regular", 7)
Psalm.fonts:Create("psalm.kit.meta", "DIN Pro Medium", 6)
Psalm.fonts:Create("psalm.kit.quote", "DIN Pro Light", 11, { italic = true })
Psalm.fonts:Create("psalm.kit.ghost", "DIN Pro Bold", 18)
Psalm.fonts:Create("psalm.kit.numeral", "DIN Pro Light", 24)

-- Character creation.
Psalm.fonts:Create("psalm.create.title", "DIN Pro Bold", 48)
Psalm.fonts:Create("psalm.create.header", "DIN Pro Bold", 14)
Psalm.fonts:Create("psalm.create.body", "DIN Pro Medium", 8)
Psalm.fonts:Create("psalm.create.entry", "DIN Pro Medium", 16)
Psalm.fonts:Create("psalm.create.icon", "DIN Pro Black", 24)
Psalm.fonts:Create("psalm.create.name", "DIN Pro Medium", 22, { italic = true })
Psalm.fonts:Create("psalm.create.subtext", "DIN Pro Medium", 8)
Psalm.fonts:Create("psalm.create.step", "DIN Pro Bold", 7)
Psalm.fonts:Create("psalm.create.step.ghost", "DIN Pro Bold", 16)
Psalm.fonts:Create("psalm.create.reason", "DIN Pro Medium", 6)

-- Character selection.
Psalm.fonts:Create("psalm.select.title", "DIN Pro Bold", 20)
Psalm.fonts:Create("psalm.select.ghost", "DIN Pro Bold", 26)
Psalm.fonts:Create("psalm.select.name", "DIN Pro Bold", 9)
Psalm.fonts:Create("psalm.select.subtext", "DIN Pro Regular", 6)
Psalm.fonts:Create("psalm.select.preview.name", "DIN Pro Bold", 20, { italic = true })
Psalm.fonts:Create("psalm.select.preview.meta", "DIN Pro Medium", 7)
Psalm.fonts:Create("psalm.select.confirm.title", "DIN Pro Bold", 12)
Psalm.fonts:Create("psalm.select.confirm.body", "DIN Pro Regular", 8)

-- Scoreboard.
Psalm.fonts:Create("psalm.scoreboard.nav", "DIN Pro Regular", 8)
Psalm.fonts:Create("psalm.scoreboard.name", "DIN Pro Regular", 8)
Psalm.fonts:Create("psalm.scoreboard.role", "DIN Pro Bold", 8, { blursize = 1 })
Psalm.fonts:Create("psalm.scoreboard.ping", "DIN Pro Light", 8)
Psalm.fonts:Create("psalm.scoreboard.version", "DIN Pro Regular", 6)

-- F1 tab menu.
Psalm.fonts:Create("psalm.tab.name", "DIN Pro Bold", 16)
Psalm.fonts:Create("psalm.tab.title", "DIN Pro Bold", 16)
Psalm.fonts:Create("psalm.tab.faction", "DIN Pro Medium", 10)
Psalm.fonts:Create("psalm.tab.close", "DIN Pro Medium", 8)
Psalm.fonts:Create("psalm.tab.heading", "DIN Pro Bold", 13)
Psalm.fonts:Create("psalm.tab.dial", "DIN Pro Light", 9)

-- Inventory.
Psalm.fonts:Create("psalm.inventory.label", "DIN Pro Medium", 4.75)
Psalm.fonts:Create("psalm.inventory.count", "DIN Pro Regular", 6)

-- HUD, voice and nameplates.
Psalm.fonts:Create("psalm.hud.use", "DIN Pro Light", 11, { weight = 100 })
Psalm.fonts:Create("psalm.hud.interaction", "DIN Pro Medium", 9, { italic = true })
Psalm.fonts:Create("psalm.hud.interaction.timer", "DIN Pro Medium", 8)
Psalm.fonts:Create("psalm.voice.label", "DIN Pro Regular", 8)
Psalm.fonts:Create("psalm.nameplate.name", "DIN Pro Bold", 14)
Psalm.fonts:Create("psalm.nameplate.faction", "DIN Pro Regular", 8)

-- Chat box.
Psalm.fonts:Create("psalm.chat.text", "DIN Pro Regular", 9)
Psalm.fonts:Create("psalm.chat.text.bold", "DIN Pro Bold", 9)
Psalm.fonts:Create("psalm.chat.text.italic", "DIN Pro Regular", 9, { italic = true })
Psalm.fonts:Create("psalm.chat.text.bold.italic", "DIN Pro Bold", 9, { italic = true })
Psalm.fonts:Create("psalm.chat.small", "DIN Pro Regular", 8)
Psalm.fonts:Create("psalm.chat.small.bold", "DIN Pro Bold", 8)
Psalm.fonts:Create("psalm.chat.small.italic", "DIN Pro Regular", 8, { italic = true })
Psalm.fonts:Create("psalm.chat.small.bold.italic", "DIN Pro Bold", 8, { italic = true })
Psalm.fonts:Create("psalm.chat.command.desc", "DIN Pro Regular", 7)
Psalm.fonts:Create("psalm.chat.command.meta", "DIN Pro Medium", 6)

-- Director tools.
Psalm.fonts:Create("psalm.director.title", "DIN Pro Bold", 7)
Psalm.fonts:Create("psalm.director.body", "DIN Pro Regular", 5)
Psalm.fonts:Create("psalm.director.subtitle", "DIN Pro Medium", 6, { italic = true })
Psalm.fonts:Create("psalm.director.timeline", "DIN Pro Regular", 5)

-- Quiz panel.
Psalm.fonts:Create("psalm.quiz.headline", "DIN Pro Black", 24)
Psalm.fonts:Create("psalm.quiz.question", "DIN Pro Medium", 14)
Psalm.fonts:Create("psalm.quiz.choice", "DIN Pro Regular", 10)
Psalm.fonts:Create("psalm.quiz.body", "DIN Pro Regular", 9)
Psalm.fonts:Create("psalm.quiz.caption", "DIN Pro Bold", 6)
Psalm.fonts:Create("psalm.quiz.key", "DIN Pro Bold", 7)
Psalm.fonts:Create("psalm.quiz.timer", "DIN Pro Medium", 10)
Psalm.fonts:Create("psalm.quiz.stat", "DIN Pro Light", 30, { weight = 300 })
Psalm.fonts:Create("psalm.quiz.score", "DIN Pro Light", 40, { weight = 300 })
Psalm.fonts:Create("psalm.quiz.ghost", "DIN Pro Light", 110, { weight = 300 })
Psalm.fonts:Create("psalm.quiz.glyph", "DIN Pro Medium", 12)

-- World markers.
Psalm.fonts:Create("psalm.marker.title", "DIN Pro Black", 5)
Psalm.fonts:Create("psalm.marker.subtitle", "DIN Pro Regular", 4)

-- Tooltips.
Psalm.fonts:Create("psalm.tooltip.title", "DIN Pro Bold", 14)
Psalm.fonts:Create("psalm.tooltip.body", "DIN Pro Regular", 8)
Psalm.fonts:Create("psalm.tooltip.detail", "DIN Pro Bold", 8)
