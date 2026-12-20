--- Baseline chat classes: `ic`, `ooc`, `looc`, `me`, `it`, `yell`, `whisper`, `event`, `roll`. Schemas extend the registry by calling ` Psalm.chat:Add` from their own files.
---@realm shared

-- Color literals: chat classes register during the `systems/` boot pass, before `interface/sh_colors.lua` runs, so the `PSALM_COLOR_*` constants aren't available yet.
local CHAT_COLOR_DEFAULT = Color( 250, 240, 200)
local CHAT_COLOR_GRAY    = Color(200, 200, 200)
local CHAT_COLOR_ACTION  = Color(255, 255, 175)
local CHAT_COLOR_QUOTE   = Color(150, 215, 255)
local CHAT_COLOR_YELL    = Color(255, 100, 100)
local CHAT_COLOR_EVENT   = Color(200, 100, 50)
local CHAT_COLOR_ROLL    = Color(150, 75, 75)
local CHAT_COLOR_ADMIN_TAG  = Color(60, 220, 90)
local CHAT_COLOR_ADMIN_TEXT = Color(170, 240, 180)

--- Escapes markup brackets in a name so a Steam or character name cannot open its own `<color>` or `<font>` tag.
local function EscapeName(name)
    return ( string.gsub(string.gsub(tostring(name), "<", "&lt;"), ">", "&gt;") )
end

-- Resolves the speaker's display name preferring an active character, falling back to Steam nick.
local function GetSpeakerName(speaker, context)
    if ( !IsValid(speaker) ) then return "[SERVER]" end

    local displayName = nil
    if ( isfunction(speaker.GetDisplayName) ) then
        displayName = speaker:GetDisplayName(nil, context)
    end

    if ( !isstring(displayName) or displayName == "" ) then
        local character = isfunction(speaker.GetCharacter) and speaker:GetCharacter() or nil
        if ( istable(character) and isfunction(character.GetName) ) then
            displayName = character:GetName()
        end
    end
    if ( displayName and displayName != "" ) then
        return EscapeName(displayName)
    end

    return EscapeName(speaker:Nick())
end

-- Wraps `body` in `<color=r,g,b><font=name>...</font></color>` markup so the chatbox renders the line with the class's font + color without needing structured arg tables.
local function WrapMarkup(color, font, body)
    return string.format("<color=%d,%d,%d><font=%s>%s</font></color>",
        color.r, color.g, color.b, font, body)
end

local function ToMarkupColor(color)
    return string.format("<color=%d,%d,%d>", color.r, color.g, color.b)
end

-- ---------------------------------------------------------------------------
-- IC
-- ---------------------------------------------------------------------------
Psalm.chat:Add("ic", {
    displayName  = "In-Character",
    description  = "Speak in-character to nearby players.",
    hearDistance = 400,
    color        = CHAT_COLOR_DEFAULT,
    font         = "Psalm.chat.text",
    spamPoints   = 0.5,
    bUseQuotes   = true,
    OnRun = function(this, speaker, text, data)
        local formatted = Psalm.chat:Format(text)
        local teamColor = team.GetColor(speaker:Team())
        local name      = GetSpeakerName(speaker)

        chat.PlaySound()

        return ToMarkupColor(teamColor) .. name .. ToMarkupColor(this.color) .. " says, \"" .. formatted .. "\""
    end,
})

-- ---------------------------------------------------------------------------
-- OOC
-- ---------------------------------------------------------------------------
Psalm.chat:Add("ooc", {
    displayName  = "OOC",
    description  = "Speak out-of-character globally.",
    prefixes     = { "//", "/ooc" },
    noSpaceAfter = true,
    color        = PSALM_COLOR_GRAY,
    font         = "Psalm.chat.text",
    spamPoints   = 1.0,
    bGlobal      = true,
    bDeadCanSpeak = true,
    bNoGrammarCheck = true,
    bOutOfCharacter = true,
    CanSay = function(this, speaker, text, data)
        if ( !IsValid(speaker) ) then return true end
        if ( SERVER and !Psalm.chat:CheckOOCAllowed(speaker) ) then return false end

        return true
    end,
    OnRun = function(this, speaker, text, data)
        local name = IsValid(speaker) and EscapeName(speaker:SteamName()) or "[SERVER]"
        return ToMarkupColor(PSALM_COLOR_BLOOD) .. "(OOC) " .. ToMarkupColor(PSALM_COLOR_GRAY) .. name .. ": " .. text
    end,
})

-- ---------------------------------------------------------------------------
-- LOOC
-- ---------------------------------------------------------------------------
 Psalm.chat:Add("looc", {
    displayName  = "Local OOC",
    description  = "Speak out-of-character to nearby players.",
    prefixes     = { ".//", "[[", "/looc" },
    noSpaceAfter = true,
    hearDistance = 600,
    color        = PSALM_COLOR_GRAY,
    font         = "Psalm.chat.text",
    spamPoints   = 1.0,
    bDeadCanSpeak = true,
    bNoGrammarCheck = true,
    bOutOfCharacter = true,
    OnRun = function(this, speaker, text, data)
        local name = IsValid(speaker) and EscapeName(speaker:SteamName()) or "[SERVER]"
        return ToMarkupColor(PSALM_COLOR_BLOOD) .. "(LOOC) " .. ToMarkupColor(PSALM_COLOR_GRAY) .. name .. ": " .. text
    end,
})

-- ---------------------------------------------------------------------------
-- /me
-- ---------------------------------------------------------------------------
 Psalm.chat:Add("me", {
    displayName  = "Action",
    description  = "Describe an action your character performs.",
    prefixes     = { "/me" },
    hearDistance = 600,
    color        = CHAT_COLOR_ACTION,
    font         = " Psalm.chat.text.italic",
    spamPoints   = 0.25,
    OnRun = function(this, speaker, text, data)
        local formatted =  Psalm.chat:ColorQuotes( Psalm.chat:Format(text, { bNoFirstCapital = true }), CHAT_COLOR_QUOTE)
        local name      = GetSpeakerName(speaker, "action")

        return WrapMarkup(this.color, this.font, "** " .. name .. " " .. formatted)
    end,
})

-- ---------------------------------------------------------------------------
-- /it
-- ---------------------------------------------------------------------------
 Psalm.chat:Add("it", {
    displayName  = "Scene",
    description  = "Describe a scene or object without your character's name.",
    prefixes     = { "/it" },
    hearDistance = 600,
    color        = CHAT_COLOR_ACTION,
    font         = " Psalm.chat.text.italic",
    spamPoints   = 0.25,
    OnRun = function(this, speaker, text, data)
        local formatted =  Psalm.chat:ColorQuotes( Psalm.chat:Format(text, { bNoFirstCapital = true }), CHAT_COLOR_QUOTE)
        return WrapMarkup(this.color, this.font, "** " .. formatted)
    end,
})

-- ---------------------------------------------------------------------------
-- /y(ell)
-- ---------------------------------------------------------------------------
 Psalm.chat:Add("yell", {
    displayName  = "Yell",
    description  = "Yell loudly to be heard at a longer range.",
    prefixes     = { "/y", "/yell", "/shout" },
    hearDistance = 700,
    color        = CHAT_COLOR_YELL,
    font         = "Psalm.chat.text",
    spamPoints   = 1.0,
    bUseQuotes   = true,
    OnRun = function(this, speaker, text, data)
        local formatted = string.gsub(string.gsub(string.upper( Psalm.chat:Format(text, { bEmphasized = true })), "&LT;", "&lt;"), "&GT;", "&gt;")
        local name      = GetSpeakerName(speaker)

        return WrapMarkup(this.color, this.font, name .. " yells, \"" .. formatted .. "\"")
    end,
})

-- ---------------------------------------------------------------------------
-- /w(hisper)
-- ---------------------------------------------------------------------------
 Psalm.chat:Add("whisper", {
    displayName  = "Whisper",
    description  = "Whisper quietly to only the closest players.",
    prefixes     = { "/w", "/whisper" },
    hearDistance = 200,
    color        = CHAT_COLOR_GRAY,
    font         = " Psalm.chat.text.italic",
    spamPoints   = 1.0,
    bUseQuotes   = true,
    OnRun = function(this, speaker, text, data)
        local formatted =  Psalm.chat:Format(text)
        local name      = GetSpeakerName(speaker)

        return WrapMarkup(this.color, this.font, name .. " whispers, \"" .. formatted .. "\"")
    end,
})

-- ---------------------------------------------------------------------------
-- /event (admin global announcement)
-- ---------------------------------------------------------------------------
 Psalm.chat:Add("event", {
    displayName  = "Event",
    description  = "Announce a globally-visible event (admin only).",
    prefixes     = { "/event" },
    color        = CHAT_COLOR_EVENT,
    font         = " Psalm.chat.text.italic",
    spamPoints   = 0,
    bGlobal      = true,
    bAdminOnly   = true,
    bInCharacter = true,
    bDeadCanSpeak = true,
    CanSay = function(this, speaker, text, data)
        if ( !IsValid(speaker) ) then return true end

        return speaker:HasPrivilege(PSALM_PRIV_CHAT_EVENT)
    end,
    OnRun = function(this, speaker, text, data)
        return WrapMarkup(this.color, this.font, "** " ..  Psalm.chat:Format(text))
    end,
})

-- ---------------------------------------------------------------------------
-- ADMIN CHAT
-- ---------------------------------------------------------------------------
 Psalm.chat:Add("ac", {
    displayName  = "Admin Chat",
    description  = "Speak to other admins.",
    prefixes     = { "/ac", "/adminchat" },
    noSpaceAfter = true,
    color        = CHAT_COLOR_ADMIN_TEXT,
    font         = "Psalm.chat.text",
    spamPoints   = 0.0,
    bGlobal      = false,
    bDeadCanSpeak = true,
    bNoGrammarCheck = true,
    bAdminOnly = true,
    CanSay = function(this, speaker, text, data)
        if ( !IsValid(speaker) ) then return true end

        return speaker:HasPrivilege(PSALM_PRIV_CHAT_ADMIN)
    end,
    CanHear = function(this, speaker, listener)
        if ( !IsValid(listener) ) then return false end

        return listener:HasPrivilege(PSALM_PRIV_CHAT_ADMIN)
    end,
    OnRun = function(this, speaker, text, data)
        local name = IsValid(speaker) and EscapeName(speaker:SteamName()) or "[SERVER]"
        return ToMarkupColor(CHAT_COLOR_ADMIN_TAG) .. "(AC) " .. ToMarkupColor(CHAT_COLOR_ADMIN_TEXT) .. name .. ": " .. text
    end,
})

-- ---------------------------------------------------------------------------
-- /roll (dice)
-- ---------------------------------------------------------------------------
 Psalm.chat:Add("roll", {
    displayName  = "Roll",
    description  = "Roll a dice visible to nearby players.",
    prefixes     = { "/roll" },
    hearDistance = 400,
    color        = CHAT_COLOR_ROLL,
    font         = "Psalm.chat.text",
    spamPoints   = 0,
    bNoGrammarCheck = true,
    bDeadCanSpeak = true,
    bInCharacter = false,
    BeforeSend = function(this, speaker, text, data)
        local sides = tonumber(text)
        if ( !sides or sides < 2 ) then sides = 100 end
        data.sides  = math.Clamp(math.floor(sides), 2, 1000000)
        data.result = math.random(1, data.sides)
    end,
    OnRun = function(this, speaker, text, data)
        local sides  = (data and tonumber(data.sides))  or 100
        local result = (data and tonumber(data.result)) or 0
        local name   = GetSpeakerName(speaker)

        return WrapMarkup(this.color, this.font, "** " .. name .. " rolls " .. result .. " on a " .. sides .. "-sided die.")
    end,
})

if ( SERVER ) then
    --- Gate for `/ooc` and `/looc`. Implements the global OOC delay and the 10-minute rate-limit window. Returns true when the speaker is allowed to send.
    ---@realm server
    ---@param speaker Player Player attempting to send an OOC message.
    ---@return boolean bAllowed `true` when the speaker may send OOC right now.
    function  Psalm.chat:CheckOOCAllowed(speaker)
        if ( !Psalm.Util:IsValidPlayer(speaker) ) then return false end

        if ( PSALM_CONFIG_CHAT_OOC_ENABLED == false ) then
            speaker:ChatPrint("OOC chat is disabled on this server.")

            return false
        end

        if ( speaker:HasPrivilege(PSALM_PRIV_CHAT_BYPASS_OOC) ) then return true end

        local steam64 = speaker:SteamID64()
        local entry   =  Psalm.chat.oocTrack[steam64]
        if ( !istable(entry) ) then
            entry = { last = 0, times = {} }
             Psalm.chat.oocTrack[steam64] = entry
        end

        local delay = PSALM_CONFIG_CHAT_OOC_DELAY
        if ( CurTime() - entry.last < delay ) then
            speaker:ChatPrint("Wait " .. math.ceil(delay - (CurTime() - entry.last)) .. " more seconds before using OOC again.")
            return false
        end

        local cutoff   = CurTime() - 600
        local fresh    = {}
        for i = 1, #entry.times do
            if ( entry.times[i] >= cutoff ) then
                fresh[#fresh + 1] = entry.times[i]
            end
        end

        entry.times = fresh

        local rateLimit = PSALM_CONFIG_CHAT_OOC_RATE_LIMIT
        if ( #entry.times >= rateLimit ) then
            speaker:ChatPrint("You have exceeded the OOC rate limit. Try again later.")
            return false
        end

        entry.last = CurTime()
        entry.times[#entry.times + 1] = CurTime()

        return true
    end
end
