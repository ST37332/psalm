--- Baseline commands registered against `Psalm.command`. Schemas extend via additional `:Add` calls.
---@realm shared

-- ---------------------------------------------------------------------------
-- /help
-- ---------------------------------------------------------------------------
Psalm.command:Add("help", {
    displayName   = "Help",
    description   = "List every command, or show usage for a specific one.",
    category      = "General",
    bAllowConsole = true,
    arguments     = {
        { name = "command", type = PSALM_TYPE.string, optional = true },
    },
    OnRun = function(def, caller, commandName)
        if ( isstring(commandName) and commandName != "" ) then
            local target = Psalm.command:Find(commandName, true)
            if ( !istable(target) ) then return "Unknown command: " .. commandName end

            local usage = Psalm.command:Help(target.name)
            local lines = { usage }
            if ( target.description and target.description != "" ) then
                lines[#lines + 1] = "  " .. target.description
            end

            if ( IsValid(caller) ) then
                for i = 1, #lines do caller:ChatPrint(lines[i]) end
            end

            return table.concat(lines, "\n")
        end

        local categories = {}
        for canonical, command in pairs(Psalm.command.registry) do
            if ( command.name != canonical ) then continue end
            if ( !Psalm.command:CanCallerSee(caller, command) ) then continue end

            local bucket = command.category or "General"
            categories[bucket] = categories[bucket] or {}
            categories[bucket][#categories[bucket] + 1] = "/" .. command.name
        end

        local lines = {}
        for category, names in SortedPairs(categories) do
            table.sort(names)
            lines[#lines + 1] = "[" .. category .. "] " .. table.concat(names, ", ")
        end

        if ( IsValid(caller) ) then
            for i = 1, #lines do caller:ChatPrint(lines[i]) end
        end

        return table.concat(lines, "\n")
    end,
})

-- ---------------------------------------------------------------------------
-- /pm
-- ---------------------------------------------------------------------------
Psalm.command:Add("pm", {
    displayName = "Private Message",
    description = "Send a private message to another player.",
    aliases     = { "tell", "msg" },
    category    = "Communication",
    arguments   = {
        { name = "target",  type = PSALM_TYPE.player },
        { name = "message", type = PSALM_TYPE.text   },
    },
    OnRun = function(def, caller, target, message)
        if ( !IsValid(target) ) then return "Target player not found." end
        if ( !isstring(message) or message == "" ) then return "Message cannot be empty." end

        local senderName = IsValid(caller) and caller:Nick() or "[SERVER]"
        local formatted  = Psalm.chat:Format(message)

        target:ChatPrint("[PM from " .. senderName .. "] " .. formatted)

        if ( IsValid(caller) and caller != target ) then
            caller:ChatPrint("[PM to " .. target:Nick() .. "] " .. formatted)
            caller.psalmLastPmTarget = target
        end

        target.psalmLastPmTarget = caller

        Psalm.Print:Debug("[CHAT] PM " .. senderName .. " -> " .. target:Nick())
    end,
})

-- ---------------------------------------------------------------------------
-- /reply
-- ---------------------------------------------------------------------------
Psalm.command:Add("reply", {
    displayName = "Reply",
    description = "Reply to the last player who sent you a private message.",
    category    = "Communication",
    arguments   = {
        { name = "message", type = PSALM_TYPE.text },
    },
    OnRun = function(def, caller, message)
        if ( !IsValid(caller) ) then return "Console cannot reply." end

        local target = caller.psalmLastPmTarget
        if ( !IsValid(target) ) then return "No-one to reply to." end

        local formatted = Psalm.chat:Format(message)
        target:ChatPrint("[PM from " .. caller:Nick() .. "] " .. formatted)
        caller:ChatPrint("[PM to " .. target:Nick() .. "] " .. formatted)
        target.psalmLastPmTarget = caller
    end,
})

-- ---------------------------------------------------------------------------
-- /toggleooc (admin)
-- ---------------------------------------------------------------------------
--- Opens or closes global OOC chat. Fires `OnOOCToggled(enabled, caller)` after the switch and its announcement; `caller` is nil for the console.
---@realm server
Psalm.command:Add("toggleooc", {
    displayName   = "Toggle OOC",
    description   = "Open or close global OOC chat for everyone until the next map change (admin only).",
    category      = "Admin",
    bAdminOnly    = true,
    bAllowConsole = true,
    arguments     = {
        { name = "enabled", type = PSALM_TYPE.bool, optional = true },
    },
    OnRun = function(def, caller, enabled)
        if ( enabled == nil ) then
            enabled = PSALM_CONFIG_CHAT_OOC_ENABLED == false
        end

        PSALM_CONFIG_CHAT_OOC_ENABLED = enabled

        local who = IsValid(caller) and caller:Nick() or "[CONSOLE]"
        PrintMessage(HUD_PRINTTALK, "OOC chat has been " .. ( enabled and "enabled" or "disabled" ) .. " by " .. who .. ".")

        hook.Run("OnOOCToggled", enabled, IsValid(caller) and caller or nil)

        return enabled and "OOC chat is enabled." or "OOC chat is disabled."
    end,
})

-- ---------------------------------------------------------------------------
-- /setvoicemode
-- ---------------------------------------------------------------------------
//Psalm.command:Add("setvoicemode", {
//    displayName = "Set Voice Mode",
//    description = "Set your voice chat range: 1 = whisper, 2 = speak, 3 = yell.",
//    category    = "Communication",
//    arguments   = {
//        { name = "mode", type = PSALM_TYPE.number, min = 1, max = 3, decimals = 0 },
//    },
//    OnRun = function(def, caller, mode)
//        if ( !IsValid(caller) ) then return "Console cannot set a voice mode." end
//
//        mode = Psalm.voice:ValidateMode(mode)
//        if ( mode == nil ) then return "Unknown voice mode." end
//
//        Psalm.voice:SetMode(caller, mode)
//        caller:ChatPrint("Voice mode: " .. Psalm.voice:GetModeData(mode).name)
//    end,
//})


-- ---------------------------------------------------------------------------
-- /toggleraise
-- ---------------------------------------------------------------------------
Psalm.command:Add("toggleraise", {
    displayName = "Toggle Raise",
    description = "Raise or lower your weapon. Holding the reload key (R) does the same.",
    category    = "General",
    OnRun = function(def, caller)
        if ( !IsValid(caller) ) then return "Console cannot toggle a weapon raise." end
        if ( !caller:Alive() ) then return "You cannot toggle your weapon raise while dead." end
        if ( caller:IsWeaponRaiseForced() ) then return "This weapon cannot be lowered." end
        if ( !caller:RequestRaiseToggle() ) then return end
    end,
})
