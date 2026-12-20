---@class Psalm.chat
---@field classes table<string, table> Registered chat-class definitions keyed by uniqueID.
---@field prefixes table<string, table> Lower-cased prefix lookup pointing at `{ uniqueID, noSpaceAfter }`.
---@field oocTrack table<string, table> Per-SteamID64 OOC rate-limit tracking (`{ last, times }`).
--- Chat registry + text pipeline + spam gate. Schemas and addons register chat classes through `Psalm.chat:Add`; the server dispatches via `Psalm.chat:Send`, and clients render through `Psalm.chatbox:AddText` from the `chat.message` net hook.
Psalm.chat          = Psalm.chat or {}
Psalm.Chat          = Psalm.chat
Psalm.chat.classes  = Psalm.chat.classes or {}
Psalm.chat.prefixes = Psalm.chat.prefixes or {}
Psalm.chat.oocTrack = Psalm.chat.oocTrack or {}
Psalm.chat.defaultClass = Psalm.chat.defaultClass or "ic"

local LAST_SYMBOLS = {
    ["."] = true,
    ["!"] = true,
    ["?"] = true,
    [","] = true,
    [";"] = true,
    [":"] = true,
}

local SHORTCUTS = {
    ["hi"]        = "hello",
    ["hey"]       = "hello",
    ["yo"]        = "hello",
    ["sup"]       = "hello",
    ["u"]         = "you",
    ["ur"]        = "your",
    ["pls"]       = "please",
    ["plz"]       = "please",
    ["thx"]       = "thanks",
    ["ty"]        = "thanks",
    ["brb"]       = "be right back",
    ["btw"]       = "by the way",
    ["idk"]       = "I don't know",
    ["np"]        = "no problem",
    ["ik"]        = "I know",
    ["dont"]      = "don't",
    ["cant"]      = "can't",
    ["wont"]      = "won't",
    ["didnt"]     = "didn't",
    ["doesnt"]    = "doesn't",
    ["wasnt"]     = "wasn't",
    ["werent"]    = "weren't",
    ["shouldnt"]  = "shouldn't",
    ["couldnt"]   = "couldn't",
    ["wouldnt"]   = "wouldn't",
    ["im"]        = "I'm",
    ["ive"]       = "I've",
    ["id"]        = "I'd",
    ["alot"]      = "a lot",
    ["whats"]     = "what's",
    ["wanna"]     = "want to",
    ["gonna"]     = "going to",
    ["gotta"]     = "got to",
    ["aint"]      = "ain't",
    ["lemme"]     = "let me",
    ["gimme"]     = "give me",
    ["howre"]     = "how are",
    ["heres"]     = "here is",
    ["theres"]    = "there is",
    ["whereve"]   = "where have",
    ["whatre"]    = "what are",
    ["whatcha"]   = "what are you",
}

-- Rebuild the prefix lookup whenever the registry changes. Lower-cased keys point at the class uniqueID; `noSpaceAfter` is tracked alongside so :Parse knows whether to strip a leading space.
local function RebuildPrefixIndex()
    Psalm.chat.prefixes = {}

    local ordered = {}
    for uniqueID, def in pairs(Psalm.chat.classes) do
        local prefixes = def.prefixes or def.prefix
        ordered[#ordered + 1] = { uniqueID = uniqueID, def = def, prefixes = prefixes }
    end

    table.sort(ordered, function(a, b)
        local aLength = 0
        local bLength = 0
        if ( isstring(a.prefixes) ) then aLength = #a.prefixes elseif ( istable(a.prefixes) ) then for _, prefix in ipairs(a.prefixes) do aLength = math.max(aLength, isstring(prefix) and #prefix or 0) end end
        if ( isstring(b.prefixes) ) then bLength = #b.prefixes elseif ( istable(b.prefixes) ) then for _, prefix in ipairs(b.prefixes) do bLength = math.max(bLength, isstring(prefix) and #prefix or 0) end end
        if ( aLength != bLength ) then return aLength > bLength end
        return a.uniqueID < b.uniqueID
    end)

    for _, item in ipairs(ordered) do
        local uniqueID, def = item.uniqueID, item.def
        local prefixes = item.prefixes
        if ( isstring(prefixes) ) then prefixes = { prefixes } end
        if ( !istable(prefixes) ) then continue end

        for i = 1, #prefixes do
            local prefix = prefixes[i]
            if ( !isstring(prefix) or prefix == "" ) then continue end

            Psalm.chat.prefixes[string.lower(prefix)] = {
                uniqueID     = uniqueID,
                noSpaceAfter = def.noSpaceAfter == true,
            }
        end
    end
end

--- Registers a chat class. `def.prefix` may be a string or list of strings (`/me`, `/y`, ...); omit it for the fallback class used when no prefix matches (typically `ic`). When `def.prefix` is present and we're on the client, an auto-command is registered per prefix so the chatbox autocomplete and `/help` can surface it.
---@realm shared
---@param uniqueID string Class identifier (`"ic"`, `"ooc"`, `"me"`, ...).
---@param def table Definition table. See file header for supported fields.
function Psalm.chat:Add(uniqueID, def)
    if ( !isstring(uniqueID) or uniqueID == "" ) then
        Psalm.Print:Error("Psalm.chat:Add - Invalid chat class identifier")
        return
    end

    if ( !istable(def) ) then
        Psalm.Print:Error("Psalm.chat:Add - Invalid definition for \"" .. uniqueID .. "\"")
        return
    end

    def.uniqueID    = uniqueID
    def.displayName = def.displayName or uniqueID
    def.description = def.description or ("Sends a " .. uniqueID .. " message.")
    def.color       = def.color or Color(255, 255, 255)
    def.font        = def.font or "Psalm.chat.text"
    def.spamPoints  = isnumber(def.spamPoints) and def.spamPoints or 1.0

    if ( isstring(def.prefix) and !istable(def.prefixes) ) then
        def.prefixes = { def.prefix }
    elseif ( istable(def.prefix) and !istable(def.prefixes) ) then
        def.prefixes = def.prefix
    end

    if ( !isfunction(def.CanHear) ) then
        def.bRangedHearing = true

        def.CanHear = function(this, speaker, listener, data)
            if ( this.bGlobal ) then return true end
            if ( !isnumber(this.hearDistance) ) then return true end

            local distSqr = speaker:EyePos():DistToSqr(listener:EyePos())

            return distSqr <= (this.hearDistance * this.hearDistance)
        end
    end

    if ( !isfunction(def.CanSay) ) then
        def.CanSay = function(this, speaker, text, data)
            if ( !IsValid(speaker) ) then return true end
            if ( !this.bDeadCanSpeak and !speaker:Alive() ) then return false end

            return true
        end
    end

    self.classes[uniqueID] = def
    RebuildPrefixIndex()

    if ( istable(def.prefixes) and Psalm.command and isfunction(Psalm.command.Add) ) then
        for i = 1, #def.prefixes do
            local prefix = def.prefixes[i]
            if ( !isstring(prefix) or string.sub(prefix, 1, 1) != "/" ) then continue end

            Psalm.command:Add(string.sub(prefix, 2), {
                description = def.description,
                category    = def.category or "Chat",
                bAdminOnly  = def.bAdminOnly == true,
                arguments   = {
                    { name = "message", type = PSALM_TYPE.text, optional = false },
                },
                chatClass   = uniqueID,
                OnRun       = nil,
            })
        end
    end

    hook.Run("OnChatClassRegistered", uniqueID, def)
end

--- Whether a chat class carries what characters say and do in the story. Out of character and staff channels do not, unless the class sets `bInCharacter` itself, which always wins.
---@realm shared
---@param uniqueID string Chat class identifier.
---@return boolean bInCharacter
function Psalm.chat:IsInCharacter(uniqueID)
    local class = self.classes[uniqueID]
    if ( !istable(class) ) then return false end
    if ( class.bInCharacter != nil ) then return class.bInCharacter == true end

    return !class.bOutOfCharacter and !class.bAdminOnly
end

--- Returns the registered definition for `uniqueID` or `nil`.
---@realm shared
---@param uniqueID string Chat class identifier.
---@return table|nil def Registered chat-class definition, or `nil` when unknown.
function Psalm.chat:GetClass(uniqueID)
    return self.classes[uniqueID]
end

--- Returns registered chat classes in stable display order.
---@realm shared
---@return table classes
function Psalm.chat:GetClasses()
    local classes = {}
    for uniqueID, def in pairs(self.classes) do
        classes[#classes + 1] = def
    end

    table.sort(classes, function(a, b)
        local aName = string.lower(a.displayName or a.uniqueID or "")
        local bName = string.lower(b.displayName or b.uniqueID or "")
        if ( aName == bName ) then return a.uniqueID < b.uniqueID end
        return aName < bName
    end)

    return classes
end

--- Returns the first display prefix of a chat class, if it has one.
---@realm shared
---@param uniqueID string Chat class identifier.
---@return string|nil prefix
function Psalm.chat:GetPrefix(uniqueID)
    local class = self.classes[uniqueID]
    if ( !istable(class) or !istable(class.prefixes) ) then return nil end

    return class.prefixes[1]
end

--- Resolves a raw input line to its chat class. Walks the prefix index; the first prefix that matches at the start of `text` wins. Returns the matched class uniqueID plus the remainder (with a single leading space stripped when the class is not `noSpaceAfter`).
---@realm shared
---@param text string Raw input line.
---@return string uniqueID Resolved chat class.
---@return string remainder Text after the prefix is stripped.
function Psalm.chat:Parse(text)
    if ( !isstring(text) or text == "" ) then return self.defaultClass, "" end

    local lower = string.lower(text)
    for prefix, entry in pairs(self.prefixes) do
        local bMatch = false

        if ( entry.noSpaceAfter ) then
            bMatch = string.sub(lower, 1, #prefix) == prefix

            if ( bMatch and string.find(prefix, "%w$") and string.find(string.sub(lower, #prefix + 1, #prefix + 1), "^%w") ) then
                bMatch = false
            end
        else
            bMatch = string.sub(lower, 1, #prefix + 1) == prefix .. " "
        end

        if ( bMatch ) then
            local remainder = string.sub(text, #prefix + 1)
            if ( !entry.noSpaceAfter ) then
                remainder = string.sub(remainder, 2)
            elseif ( string.sub(remainder, 1, 1) == " " ) then
                remainder = string.sub(remainder, 2)
            end

            return entry.uniqueID, remainder
        end
    end

    return self.defaultClass, text
end

--- Expands chat shortcuts using whole-word frontiers so partial matches inside other words are left alone.
---@realm shared
---@param text string Source text.
---@return string text Text with shortcuts expanded.
function Psalm.chat:ApplyShortcuts(text)
    for k, v in pairs(SHORTCUTS) do
        text = string.gsub(text, "%f[%w]" .. k .. "%f[%W]", v)
    end

    return text
end

--- Collapses runs of whitespace, fixes leading-space-before-punctuation, and dedupes long runs of `?` / `!` / `.`.
---@realm shared
---@param text string Source text.
---@return string text Normalized text.
function Psalm.chat:NormalizeSpacing(text)
    text = string.gsub(text, "%s+", " ")
    text = string.gsub(text, "%s+([,%.%!%?%:%;])", "%1")
    text = string.gsub(text, "([,%:%;])%s*", "%1 ")
    text = string.gsub(text, "%?%?%?+", "?")
    text = string.gsub(text, "!!!+", "!")
    text = string.gsub(text, "%.%.%.%.+", "...")

    return string.Trim(text)
end

--- Uppercases the first letter of every sentence, skipping markdown markers (`*`, `_`, `~`) that may sit before the word.
---@realm shared
---@param text string Source text.
---@return string text Text with sentence starts capitalized.
function Psalm.chat:CapitalizeSentences(text)
    text = string.gsub(text, "^([%s%*_~]*)([%l])", function(prefix, ch)
        return prefix .. string.upper(ch)
    end)

    text = string.gsub(text, "([%.%!%?]%s+)([%*_~]*)([%l])", function(punct, markers, ch)
        return punct .. markers .. string.upper(ch)
    end)

    return text
end

--- Restores the standalone pronoun `I` and its common contractions.
---@realm shared
---@param text string Source text.
---@return string text Text with the `I` pronoun restored.
function Psalm.chat:FixPronounI(text)
    text = string.gsub(text, "%f[%a]i%f[%A]", "I")
    text = string.gsub(text, "%f[%a]i('?)m%f[%A]", "I%1m")
    text = string.gsub(text, "%f[%a]i('?)ve%f[%A]", "I%1ve")
    text = string.gsub(text, "%f[%a]i('?)d%f[%A]", "I%1d")
    text = string.gsub(text, "%f[%a]i('?)ll%f[%A]", "I%1ll")

    return text
end

--- Lowercases the first letter of the text so an action reads as a continuation of the speaker's name (`Clark Tejada says ...`). Skips markdown markers before the word, and leaves the pronoun `I` (and its contractions) and all-caps words such as acronyms alone.
---@realm shared
---@param text string Source text.
---@return string text Text with the first letter lowercased.
function Psalm.chat:LowercaseFirst(text)
    if ( !isstring(text) or text == "" ) then return text end

    return ( string.gsub(text, "^([%s%*_~]*)(%u)([%w']*)", function(prefix, first, rest)
        if ( first == "I" and ( rest == "" or string.sub(rest, 1, 1) == "'" ) ) then return end
        if ( string.find(rest, "^%u") ) then return end

        return prefix .. string.lower(first) .. rest
    end) )
end

--- Wraps every `"quoted"` span (quotes included) in a `<color>` tag so spoken words stand out from the surrounding text, which resumes its own colour afterwards. Unpaired quotes are left alone.
---@realm shared
---@param text string Markup text, as returned by `Psalm.chat:Format`.
---@param color table Colour for the quoted spans.
---@return string text Text with quoted spans recoloured.
function Psalm.chat:ColorQuotes(text, color)
    if ( !isstring(text) or text == "" ) then return text end

    local open = string.format("<color=%d,%d,%d>", color.r, color.g, color.b)

    return ( string.gsub(text, "\"[^\"]*\"", function(span)
        return open .. span .. "</color>"
    end) )
end

--- Reports the original casing of `text` as `"upper"`, `"lower"`, or `"mixed"`. Used to preserve all-caps input through the pipeline.
---@realm shared
---@param text string Source text.
---@return string casing One of `"upper"`, `"lower"`, or `"mixed"`.
function Psalm.chat:DetectCapitalization(text)
    if ( string.upper(text) == text ) then return "upper" end
    if ( string.lower(text) == text ) then return "lower" end

    return "mixed"
end

-- Builds a markdown font name like "Psalm.chat.text.bold.italic" given the active style flags. Returns the base font when no styles are set.
local function BuildFontName(baseFont, styles)
    if ( !next(styles) ) then return baseFont end

    local names = {}
    if ( styles.bold ) then names[#names + 1] = "bold" end
    if ( styles.italic ) then names[#names + 1] = "italic" end
    table.sort(names)

    return baseFont .. "." .. table.concat(names, ".")
end

--- Discord-style markdown to `<font=...>` tag conversion. Supports `*italic*`, `**bold**`, `***bold+italic***`. Unmatched markers are passed through as literal text.
---@realm shared
---@param text string Source string.
---@param baseFont? string Font tag to wrap styled spans with. Defaults to `"Psalm.chat.text"`.
---@param styles? table Active style flags (recursion only: callers should omit this).
---@return string text Text with markdown converted to `<font=...>` tags.
function Psalm.chat:ParseMarkdown(text, baseFont, styles)
    if ( !isstring(text) or text == "" ) then return text end

    baseFont = baseFont or "Psalm.chat.text"
    styles   = styles or {}

    local result = {}
    local i = 1

    while ( i <= #text ) do
        local matched = false

        if ( string.sub(text, i, i + 2) == "***" ) then
            local endPos = string.find(text, "***", i + 3, true)
            if ( endPos ) then
                local nextStyles = table.Copy(styles)
                nextStyles.bold, nextStyles.italic = true, true
                result[#result + 1] = self:ParseMarkdown(string.sub(text, i + 3, endPos - 1), baseFont, nextStyles)
                i = endPos + 3
                matched = true
            else
                result[#result + 1] = "***"
                i = i + 3
                matched = true
            end
        end

        if ( !matched and string.sub(text, i, i + 1) == "**" ) then
            local endPos = string.find(text, "**", i + 2, true)
            if ( endPos ) then
                local nextStyles = table.Copy(styles)
                nextStyles.bold = true
                result[#result + 1] = self:ParseMarkdown(string.sub(text, i + 2, endPos - 1), baseFont, nextStyles)
                i = endPos + 2
                matched = true
            else
                result[#result + 1] = "**"
                i = i + 2
                matched = true
            end
        end

        if ( !matched and string.sub(text, i, i) == "*" ) then
            local endPos = string.find(text, "*", i + 1, true)
            if ( endPos ) then
                local nextStyles = table.Copy(styles)
                nextStyles.italic = true
                result[#result + 1] = self:ParseMarkdown(string.sub(text, i + 1, endPos - 1), baseFont, nextStyles)
                i = endPos + 1
                matched = true
            else
                result[#result + 1] = "*"
                i = i + 1
                matched = true
            end
        end

        if ( !matched ) then
            -- Skip a whole literal span rather than copying its growing prefix per byte.
            local nextMarker = string.find(text, "*", i, true) or ( #text + 1 )
            local plain = string.sub(text, i, nextMarker - 1)
            i = nextMarker

            if ( plain != "" ) then
                if ( next(styles) ) then
                    result[#result + 1] = "<font=" .. BuildFontName(baseFont, styles) .. ">" .. plain .. "</font>"
                else
                    result[#result + 1] = plain
                end
            end
        end
    end

    return table.concat(result)
end

-- Insert a trailing period (or `!` if emphasized) before any closing markdown markers so the punctuation gets styled along with the span.
local function InsertPeriodBeforeTrailingMarkers(text, bEmphasized)
    if ( !isstring(text) or text == "" ) then return text end

    local i = #text
    while ( i > 0 ) do
        local ch = string.sub(text, i, i)
        if ( ch != "*" and ch != "_" and ch != "~" ) then break end

        i = i - 1
    end

    local terminal = bEmphasized and "!" or "."
    if ( i == 0 ) then return text .. terminal end

    local lastChar = string.sub(text, i, i)
    if ( LAST_SYMBOLS[lastChar] ) then return text end

    return string.sub(text, 1, i) .. terminal .. string.sub(text, i + 1)
end

--- Ensures the message reads like English. Capitalizes the leading character (unless `bNoFirstCapital`) and appends a terminal `.` or `!` (when `bEmphasized`) if no terminal punctuation is already present.
---@realm shared
---@param text string Source text.
---@param bNoFirstCapital? boolean Skip the leading capitalization step (for `/me` / `/it` action verbs). Defaults to `false`.
---@param bEmphasized? boolean Use `!` instead of `.` for the appended terminal. Defaults to `false`.
---@return string text Grammar-checked text.
function Psalm.chat:CheckGrammar(text, bNoFirstCapital, bEmphasized)
    if ( !isstring(text) or text == "" ) then return text end

    text = InsertPeriodBeforeTrailingMarkers(text, bEmphasized)

    if ( !bNoFirstCapital ) then
        text = string.gsub(text, "^([%s%*_~]*)([%l])", function(prefix, ch)
            return prefix .. string.upper(ch)
        end)
    end

    return text
end

--- Runs the full chat-text pipeline. `opts.bNoGrammarCheck` skips capitalization + punctuation; `opts.markdown == false` skips the markdown-to-font-tag pass.
---@realm shared
---@param message string Source message.
---@param opts? table Pipeline flags (`baseFont`, `bNoFirstCapital`, `bEmphasized`, `bNoGrammarCheck`, `markdown`).
---@return string message Rendered message.
function Psalm.chat:Format(message, opts)
    if ( !isstring(message) or message == "" ) then return "" end

    opts = opts or {}
    message = string.Trim(message)

    local baseFont       = opts.baseFont or "Psalm.chat.text"
    local enableMarkdown = opts.markdown != false
    local capStyle       = self:DetectCapitalization(message)

    message = self:ApplyShortcuts(message)
    message = self:FixPronounI(message)
    message = self:NormalizeSpacing(message)
    message = self:CapitalizeSentences(message)

    if ( !opts.bNoGrammarCheck ) then
        message = self:CheckGrammar(message, opts.bNoFirstCapital == true, opts.bEmphasized == true)
    end

    if ( opts.bNoFirstCapital ) then
        message = self:LowercaseFirst(message)
    end

    if ( enableMarkdown ) then
        message = self:ParseMarkdown(message, baseFont)
    end

    if ( capStyle == "upper" ) then
        message = string.upper(message)
    end

    return message
end

--- Whether a listener out of a class's earshot still overhears a speaker from a second place they hear from, such as a device they are looking through elsewhere on the map. A `GetPlayerHearingOrigin(listener)` listener names that place, and the speaker is measured from it by the class's own distance. Only classes heard by plain distance are overheard this way, so one that picks its own audience keeps it. The server decides who is sent a line; a client asks the same question about its own player when it has to agree with that, and needs a listener of its own on the hook to do so.
---@realm shared
---@param class table Resolved chat class definition.
---@param speaker Player|nil Sender of the message.
---@param listener Player Player who is out of the class's earshot.
---@return boolean bOverheard
function Psalm.chat:CanOverhear(class, speaker, listener)
    if ( !class.bRangedHearing or class.bGlobal or !isnumber(class.hearDistance) ) then return false end
    if ( !IsValid(speaker) ) then return false end

    local origin = hook.Run("GetPlayerHearingOrigin", listener)
    if ( !isvector(origin) ) then return false end

    return speaker:EyePos():DistToSqr(origin) <= class.hearDistance * class.hearDistance
end

if ( SERVER ) then
    --- Prints a dispatched chat message to the server console, tinted with the chat class colour. System messages (no speaker) are logged as `Server`; players are logged as `<character name> (<steam name>) [<SteamID64>]`.
    ---@realm server
    ---@param speaker Player|nil Sender of the message, or `nil` for server-authored messages.
    ---@param class table Resolved chat class definition.
    ---@param uniqueID string Chat class identifier.
    ---@param text string Raw text as the speaker typed it.
    function Psalm.chat:LogMessage(speaker, class, uniqueID, text)
        local label = "Server"

        if ( IsValid(speaker) and speaker:IsPlayer() ) then
            local character = speaker:GetCharacter()
            local name = character and character:GetName() or speaker:SteamName()

            label = name .. " (" .. speaker:SteamName() .. ") [" .. speaker:SteamID64() .. "]"
        end

        Psalm.Print:Info(class.color, "[CHAT] [" .. string.upper(uniqueID) .. "] " .. label .. ": " .. text)
    end

    --- Dispatches a chat message. With no `receivers`, walks `player.Iterator()` and includes everyone the class can hear (plus the speaker, when valid) and everyone who overhears it from somewhere else (see `CanOverhear`). Runs the `CanPlayerSendMessage` and `PlayerMessageSend` hooks, where a string returned by `PlayerMessageSend` replaces the text and is sanitised and capped like any inbound line, and applies spam-points.
    ---@realm server
    ---@param speaker Player|nil Sender; `nil` for server-authored system messages (skips CanSay and spam gate).
    ---@param uniqueID string Chat class identifier.
    ---@param text string Raw text from the speaker.
    ---@param data? table Payload table sent alongside the message.
    ---@param receivers? table Explicit recipient list; computed from `CanHear` when absent.
    function Psalm.chat:Send(speaker, uniqueID, text, data, receivers)
        local class = self.classes[uniqueID]
        if ( !istable(class) ) then
            Psalm.Print:Error("Psalm.chat:Send - Unknown chat class \"" .. tostring(uniqueID) .. "\"")
            return
        end

        if ( !isstring(text) ) then text = "" end
        data = data or {}

        local bValidSpeaker = IsValid(speaker)
        if ( bValidSpeaker ) then
            local canSay, canSayReason = class:CanSay(speaker, text, data)
            if ( canSay == false ) then
                return false, canSayReason or "You cannot use this chat channel."
            end
            if ( hook.Run("CanPlayerSendMessage", speaker, uniqueID, text, data) == false ) then
                return false, "You cannot send this message."
            end

            if ( class.spamPoints > 0 and !self:SpamCheck(speaker, class.spamPoints) ) then return false, "Message blocked by the spam filter." end
        end

        if ( isfunction(class.BeforeSend) ) then
            class:BeforeSend(speaker, text, data)
        end

        if ( !istable(receivers) ) then
            receivers = {}
            if ( bValidSpeaker ) then receivers[1] = speaker end

            for _, listener in player.Iterator() do
                if ( !Psalm.Util:IsValidPlayer(listener) ) then continue end
                if ( listener == speaker ) then continue end

                if ( class.bGlobal or ( bValidSpeaker and class:CanHear(speaker, listener, data) ) or self:CanOverhear(class, speaker, listener) ) then
                    if ( hook.Run("CanPlayerReceiveMessage", listener, speaker, uniqueID, text, data) == false ) then
                        continue
                    end

                    receivers[#receivers + 1] = listener
                end
            end
        end

        if ( receivers[1] == nil ) then return false, "No players can hear this message." end

        local rawText = text
        local hookResult = hook.Run("PlayerMessageSend", speaker, uniqueID, rawText, text, receivers, data)
        if ( isstring(hookResult) ) then text = self:SanitizeMessage(hookResult) end

        Psalm.Net:Start(receivers, "chat.message", speaker, uniqueID, text, data)

        if ( isfunction(class.PostSay) ) then
            class:PostSay(speaker, text, data)
        end

        self:LogMessage(speaker, class, uniqueID, text)

        hook.Run("PostPlayerSay", speaker, uniqueID, text, data)
        return true
    end

    --- Normalises one inbound line into something safe to relay: stripped of the control characters that would otherwise reach every listener's markup renderer, trimmed, and truncated to `PSALM_CONFIG_CHAT_MESSAGE_MAX`. Nothing capped the length before, so a client could hand the server a 60 KB line and have it fanned out to the whole server once per listener - the cheapest bandwidth amplifier in the framework. Truncation is deliberate rather than a refusal: a legitimate overlong paste should still say something.
    ---@realm server
    ---@param text string The raw line as it arrived.
    ---@return string message The line as it will be relayed; empty when there is nothing left to say.
    function Psalm.chat:SanitizeMessage(text)
        if ( !isstring(text) ) then return "" end

        text = string.gsub(text, "[%z\1-\31\127]", " ")
        text = string.Trim(text)

        local maximum = tonumber(PSALM_CONFIG_CHAT_MESSAGE_MAX) or 512
        if ( #text > maximum ) then
            text = string.sub(text, 1, maximum)
        end

        return text
    end

    --- Handles one raw input line from any server-side source. Returns a result table so engine and net callers share one routing path.
    ---@realm server
    ---@param client Player Speaker whose chatbox text is being handled.
    ---@param text string Raw text the client typed.
    ---@return table|nil result `{handled, command, class, text}` or nil for invalid input.
    function Psalm.chat:ProcessInput(client, text)
        if ( !Psalm.Util:IsValidPlayer(client) ) then return end
        if ( !isstring(text) ) then return end

        text = self:SanitizeMessage(text)
        if ( text == "" ) then return end

        local clientTable = client:GetTable()
        local bucket = clientTable.Psalm or {}
        if ( bucket.spamMuted and CurTime() < (bucket.spamMutedUntil or 0) ) then
            client:ChatPrint("You are muted for " .. math.ceil((bucket.spamMutedUntil or CurTime()) - CurTime()) .. " more seconds.")
            return { handled = true, muted = true }
        end

        local uniqueID, remainder = self:Parse(text)

        if ( uniqueID == self.defaultClass and Psalm.command ) then
            local firstChar = string.sub(remainder, 1, 1)
            for i = 1, #Psalm.command.prefixes do
                if ( firstChar == Psalm.command.prefixes[i] ) then
                    local name, rawArgs = Psalm.command:Parse(remainder)
                    if ( !name ) then
                        client:ChatPrint("Unknown command: " .. remainder)
                        return { handled = true, command = true, error = "Unknown command" }
                    end

                    local ok, result = Psalm.command:Run(client, name, rawArgs)
                    if ( isstring(result) and result != "" ) then
                        Psalm.command:PrintResult(client, result)
                    end

                    return { handled = true, command = true, name = name, ok = ok, result = result }
                end
            end
        end

        local override, data = hook.Run("GetPlayerChatClass", client, uniqueID, remainder)
        if ( isstring(override) and self.classes[override] ) then uniqueID = override end

        local sent, reason = self:Send(client, uniqueID, remainder, istable(data) and data or nil)
        if ( sent == false and isstring(reason) and reason != "" ) then
            client:ChatPrint(reason)
        end

        return { handled = true, class = uniqueID, text = remainder, ok = sent ~= false, error = reason }
    end

    function Psalm.chat:HandleSay(client, text)
        return self:ProcessInput(client, text)
    end

    -- ---------------------------------------------------------------------------
    -- Spam-points
    -- ---------------------------------------------------------------------------

    --- Returns the speaker's current spam-points bucket.
    ---@realm server
    ---@param client Player Player whose spam-points to read.
    ---@return number points Current accumulated spam-points.
    function Psalm.chat:GetSpamPoints(client)
        local clientTable = client:GetTable()
        if ( !clientTable.Psalm ) then return 0 end

        return clientTable.Psalm.spamPoints or 0
    end

    --- Adds `points` to the player's bucket. Returns `false` once the mute threshold is crossed so callers can short-circuit the send.
    ---@realm server
    ---@param client Player Player accumulating spam-points.
    ---@param points number Points to add for this message.
    ---@return boolean bAllowed `false` once the player is muted, `true` otherwise.
    function Psalm.chat:SpamCheck(client, points)
        if ( !Psalm.Util:IsValidPlayer(client) ) then return true end
        if ( client:HasPrivilege(PSALM_PRIV_CHAT_BYPASS_SPAM) ) then return true end

        local clientTable = client:GetTable()
        clientTable.Psalm = clientTable.Psalm or {}

        local bucket = clientTable.Psalm
        if ( bucket.spamMuted ) then
            if ( CurTime() >= (bucket.spamMutedUntil or 0) ) then
                bucket.spamMuted = false
                bucket.spamPoints = 0
            else
                return false
            end
        end

        bucket.spamPoints = (bucket.spamPoints or 0) + points

        local warnThreshold = PSALM_CONFIG_CHAT_SPAM_WARN
        local muteThreshold = PSALM_CONFIG_CHAT_SPAM_MUTE
        local muteDuration  = PSALM_CONFIG_CHAT_SPAM_MUTE_DURATION

        if ( bucket.spamPoints >= muteThreshold ) then
            bucket.spamMuted      = true
            bucket.spamMutedUntil = CurTime() + muteDuration
            client:ChatPrint("You have been muted for spamming for " .. muteDuration .. " seconds.")
            Psalm.Print:Warning("[CHAT] " .. tostring(client) .. " muted for spamming")
            return false
        end

        if ( bucket.spamPoints >= warnThreshold ) then
            client:ChatPrint("You are sending messages too quickly.")
        end

        return true
    end

    local lastDecay = 0
    hook.Add("Think", "Psalm.chat.spamDecay", function()
        local decay = PSALM_CONFIG_CHAT_SPAM_DECAY
        if ( !isnumber(decay) or decay <= 0 ) then return end
        if ( CurTime() - lastDecay < decay ) then return end

        lastDecay = CurTime()

        for _, client in player.Iterator() do
            if ( !Psalm.Util:IsValidPlayer(client) ) then continue end

            local clientTable = client:GetTable()
            local bucket = clientTable.Psalm
            if ( !istable(bucket) ) then continue end

            if ( bucket.spamPoints and bucket.spamPoints > 0 ) then
                bucket.spamPoints = math.max(0, bucket.spamPoints - 1)
            end

            if ( bucket.spamMuted and CurTime() >= (bucket.spamMutedUntil or 0) ) then
                bucket.spamMuted = false
                bucket.spamPoints = 0
            end
        end
    end)

    -- Drop OOC entries older than 10 minutes once a minute to bound the SteamID64 -> { last, times } table.
    local lastOocSweep = 0
    hook.Add("Think", "Psalm.chat.oocSweep", function()
        if ( CurTime() - lastOocSweep < 60 ) then return end

        lastOocSweep = CurTime()

        local cutoff = CurTime() - 600
        for steam64, entry in pairs(Psalm.chat.oocTrack) do
            if ( !istable(entry) ) then
                Psalm.chat.oocTrack[steam64] = nil
                continue
            end

            if ( (entry.last or 0) < cutoff ) then
                Psalm.chat.oocTrack[steam64] = nil
            end
        end
    end)
end
