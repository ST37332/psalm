---@class Psalm.chatbox
--- Client-side chatbox singleton: draggable/resizable message log, text entry, and `chat.AddText` integration.
---@field history table Recallable list of previously sent message lines.
---@field log table The messages shown in the box, oldest first, kept outside the panel so a Lua refresh that rebuilds the box can put them back.
Psalm.chatbox = Psalm.chatbox or {}
Psalm.chatbox.history = Psalm.chatbox.history or {}
Psalm.chatbox.log = Psalm.chatbox.log or {}

local CHAT_DATA_PATH = "psalm/chatbox.json"
local MAX_LENGTH = 512
local MAX_HISTORY = 50
local MAX_LOG = 150
local MESSAGE_HOLD = 15
local MESSAGE_FADE = 20
local FADE_SPEED = 8
local SIZING_BORDER = 24
local DRAG_BORDER = 24
local CHAT_BORDER = 32
local MIN_WIDTH = 256
local MIN_HEIGHT = 128
local PAINT_BLACK = Color(0, 0, 0, 255)
local PAINT_WHITE = Color(255, 255, 255, 255)
local PAINT_GRAY_DARKER = Color(50, 50, 50, 255)

local function SaveLayout(panel)
    local x, y = panel:GetPos()
    local w, h = panel:GetSize()

    Psalm.Json:Write(CHAT_DATA_PATH, { x = x, y = y, w = w, h = h })
end

local function EscapeMarkup(text)
    return ( text:gsub("<", "&lt;"):gsub(">", "&gt;") )
end

-- ---------------------------------------------------------------------------
-- Markup wrapper panel: parses a Psalm.markup string and paints the result.
-- ---------------------------------------------------------------------------
local PANEL = {}

function PANEL:Init()
    self:SetPaintBackground(false)
end

function PANEL:SetMarkup(text)
    local object = Psalm.markup:Parse(text, self:GetWide())

    self.markupObject = object
    self:SetTall(object:GetHeight())
end

function PANEL:Paint(width, height)
    if ( !self.markupObject ) then return end

    self.markupObject:draw(0, 0)
end

vgui.Register("Psalm.chatbox.markup", PANEL, "DPanel")

-- ---------------------------------------------------------------------------
-- History scroll: hosts the rendered message panels.
-- ---------------------------------------------------------------------------
PANEL = {}

function PANEL:Init()
    self:GetVBar():SetWide(0)
    self:SetInverted(true)
end

--- Convert a `chat.AddText` argument list into a Psalm.markup string and spawn a message panel. Supports raw strings, colours, players, materials, and `{font=, text=, buttonCallback=, buttonPaintOverride=}` rich tables.
---@realm client
---@param parts table The arg list captured by `chat.AddText`.
---@return Panel The newly-added message panel.
function PANEL:AddText(parts)
    local markup = "<font=psalm.chat.text>"
    local rawText = ""
    local buttonCallback, buttonPaintOverride

    for i = 1, #parts do
        local value = parts[i]
        local kind = type(value)

        if ( kind == "IMaterial" ) then
            local textureName = value:GetName()
            if ( textureName ) then
                markup = markup .. "<img=" .. textureName .. "," .. value:Width() .. "x" .. value:Height() .. "> "
            end
        elseif ( kind == "Player" ) then
            local color = team.GetColor(value:Team())
            local displayName = value:Nick()
            if ( isfunction(value.GetDisplayName) ) then
                displayName = value:GetDisplayName(Psalm._P)
            elseif ( isfunction(value.GetCharacter) ) then
                local character = value:GetCharacter()
                if ( istable(character) and isfunction(character.GetName) ) then
                    displayName = character:GetName()
                end
            end
            local safeName = EscapeMarkup(displayName)

            markup = markup .. "<color=" .. color.r .. "," .. color.g .. "," .. color.b .. ">" .. safeName
            rawText = rawText .. safeName
        elseif ( kind == "table" and value.font and value.text ) then
            markup = markup .. "<font=" .. value.font .. ">" .. value.text .. "</font>"
            rawText = rawText .. tostring(value.text)

            if ( value.buttonCallback ) then
                buttonCallback = value.buttonCallback
                buttonPaintOverride = value.buttonPaintOverride
            end
        elseif ( kind == "table" and value.r and value.g and value.b ) then
            markup = markup .. "<color=" .. value.r .. "," .. value.g .. "," .. value.b .. ">"
        else
            local stringValue = tostring(value)

            if ( stringValue:find("<font=", 1, true) or stringValue:find("<color=", 1, true) ) then
                markup = markup .. stringValue
                rawText = rawText .. ( stringValue:gsub("<[^>]+>", ""):gsub("&lt;", "<"):gsub("&gt;", ">") )
            else
                local safeText = EscapeMarkup(stringValue)

                safeText = safeText:gsub("%b**", function(span)
                    local inner = span:sub(2, -2)

                    if ( inner:find("%S") ) then
                        return "<font=psalm.chat.text.italic>" .. inner .. "</font>"
                    end

                    return span
                end)

                markup = markup .. safeText
                rawText = rawText .. safeText
            end
        end
    end

    markup = markup .. "</font>"

    local entry = {
        markup = markup,
        rawText = rawText,
        startTime = CurTime() + MESSAGE_HOLD,
        buttonCallback = buttonCallback,
        buttonPaintOverride = buttonPaintOverride,
    }

    Psalm.chatbox:Record(entry)

    return self:AddEntry(entry)
end

--- Spawns the message panel for one recorded entry. Shared by new messages and by the replay that refills a rebuilt box, which is why the fade times come from the entry rather than from now: a restored line picks its fade up where it left off instead of lighting up again.
---@realm client
---@param entry table A recorded message, as built by `AddText`.
---@return Panel The newly-added message panel.
function PANEL:AddEntry(entry)
    local buttonCallback, buttonPaintOverride = entry.buttonCallback, entry.buttonPaintOverride

    local panel = self:Add("Psalm.chatbox.markup")
    panel:SetWide(self:GetWide() - 6)
    panel:SetMarkup(entry.markup)
    panel.startTime = entry.startTime
    panel.endTime = panel.startTime + MESSAGE_FADE
    panel.rawText = entry.rawText

    panel.Think = function(this)
        local chatbox = self:GetParent()
        local activeAlpha = chatbox.currentAlpha * 255
        local fadeAlpha = (1 - math.TimeFraction(this.startTime, this.endTime, CurTime())) * 255

        if ( activeAlpha > 0 ) then
            this:SetAlpha(math.max(activeAlpha, fadeAlpha))
        else
            this:SetAlpha(fadeAlpha)
        end
    end

    panel.OnMouseReleased = function(this, key)
        if ( key != MOUSE_RIGHT ) then return end

        local menu = DermaMenu()
        menu:AddOption("Copy", function()
            SetClipboardText(this.rawText)
        end):SetImage("icon16/paste_plain.png")

        menu:Open()
    end

    if ( buttonCallback ) then
        local btn = panel:Add("DButton")
        btn:Dock(FILL)
        btn:SetText("")
        btn.DoClick = buttonCallback
        btn.Paint = buttonPaintOverride or function() end
    end

    return panel
end

vgui.Register("Psalm.chatbox.history", PANEL, "psalm.scroller.vertical")

-- ---------------------------------------------------------------------------
-- Text-entry: typed message field with player-name tab completion.
-- ---------------------------------------------------------------------------
PANEL = {}

function PANEL:Init()
    self.playerIndex = 1
    self.preTabText = ""
    self.historyPos = nil
    self.historyDraft = ""

    self:DockMargin(4, 4, 4, 4 + 30 + 4)
    self:SetFont("psalm.chat.text")
    self:SetAllowNonAsciiCharacters(true)

    hook.Run("StartChat")
end

function PANEL:OnEnter()
    local parent = self:GetParent()
    local text = self:GetText()

    if ( text:find("%S") ) then
        Psalm.chatbox:PushHistory(text)
        Psalm.Net:Start("chat.send", text)
    end

    self.historyPos = nil
    self.historyDraft = ""

    parent:SetActive(false)
end

--- Steps the text entry through `Psalm.chatbox.history`. `delta` of -1 recalls older messages, +1 newer; stepping past the newest restores the in-progress draft that was being typed before recall began.
---@realm client
---@param delta number Direction to move through history (-1 older, +1 newer).
function PANEL:RecallHistory(delta)
    local history = Psalm.chatbox.history
    if ( !istable(history) or #history == 0 ) then return end

    if ( self.historyPos == nil ) then
        self.historyPos = #history + 1
        self.historyDraft = self:GetText()
    end

    self.historyPos = math.Clamp(self.historyPos + delta, 1, #history + 1)

    local text = ( self.historyPos > #history ) and self.historyDraft or history[self.historyPos]
    text = text or ""

    self:SetText(text)
    self:SetCaretPos(#text)
end

function PANEL:Paint(width, height)
    Psalm.RX.DrawOutlined(4, 0, 0, width, height, PSALM_COLOR_BLACK_80, 2)
    Psalm.RX.Draw(4, 0, 0, width, height, PSALM_COLOR_BLACK_40)

    self:DrawTextEntryText(PSALM_COLOR_WHITE_80, PSALM_COLOR_WHITE_30, PSALM_COLOR_WHITE)
end

function PANEL:AllowInput(newText)
    if ( string.len(self:GetText() .. newText) > MAX_LENGTH ) then
        surface.PlaySound("common/talk.wav")
        return true
    end
end

function PANEL:GetAutoFill(needle)
    local matches = {}

    for _, client in player.Iterator() do
        local name = client:Nick()

        if ( string.StartsWith(string.lower(name), needle) ) then
            matches[#matches + 1] = name
        end
    end

    return matches
end

function PANEL:HandleTabComplete()
    local text = self:GetText()
    local words = string.find(text, " ") and string.Explode(" ", text) or { text }
    local needle = words[#words]

    if ( self.preTabText != "" ) then
        needle = self.preTabText
        words[#words] = needle
        text = table.concat(words, " ")
    end

    if ( string.len(needle) == 0 ) then return end

    local matches = self:GetAutoFill(string.lower(needle))
    local matchCount = #matches
    if ( matchCount == 0 ) then return end

    local filledName = matches[self.playerIndex]
    local newText = string.sub(text, 1, -(string.len(needle) + 1)) .. filledName

    self:SetText(newText)
    self:SetCaretPos(string.len(newText))

    if ( matchCount > 1 ) then
        self.preTabText = needle
        self.playerIndex = self.playerIndex + 1 > matchCount and 1 or self.playerIndex + 1
    end
end

local function IsCtrlDown()
    return input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
end

--- Walks backward from `caret` over any whitespace then over the word behind it, returning the index just before that word (i.e. the position `Ctrl+Backspace`/`Ctrl+Left` should land on).
---@realm client
---@param text string The entry's current text.
---@param caret number The current caret position.
---@return number The previous word boundary.
local function FindPreviousWordBoundary(text, caret)
    local pos = caret

    while ( pos > 0 and text:sub(pos, pos):find("%s") ) do
        pos = pos - 1
    end

    while ( pos > 0 and !text:sub(pos, pos):find("%s") ) do
        pos = pos - 1
    end

    return pos
end

--- Walks forward from `caret` over any whitespace then over the word ahead of it, returning the index at the end of that word (i.e. the position `Ctrl+Delete`/`Ctrl+Right` should land on).
---@realm client
---@param text string The entry's current text.
---@param caret number The current caret position.
---@return number The next word boundary.
local function FindNextWordBoundary(text, caret)
    local length = string.len(text)
    local pos = caret

    while ( pos < length and text:sub(pos + 1, pos + 1):find("%s") ) do
        pos = pos + 1
    end

    while ( pos < length and !text:sub(pos + 1, pos + 1):find("%s") ) do
        pos = pos + 1
    end

    return pos
end

function PANEL:OnKeyCodeTyped(keyCode)
    self:OnKeyCode(keyCode)

    if ( IsCtrlDown() and keyCode == KEY_BACKSPACE ) then
        local text = self:GetText()
        local caret = self:GetCaretPos()
        local wordStart = FindPreviousWordBoundary(text, caret)

        self:SetText(text:sub(1, wordStart) .. text:sub(caret + 1))
        self:SetCaretPos(wordStart)

        return true
    end

    if ( IsCtrlDown() and keyCode == KEY_DELETE ) then
        local text = self:GetText()
        local caret = self:GetCaretPos()
        local wordEnd = FindNextWordBoundary(text, caret)

        self:SetText(text:sub(1, caret) .. text:sub(wordEnd + 1))
        self:SetCaretPos(caret)

        return true
    end

    if ( IsCtrlDown() and keyCode == KEY_LEFT ) then
        self:SetCaretPos(FindPreviousWordBoundary(self:GetText(), self:GetCaretPos()))
        return true
    end

    if ( IsCtrlDown() and keyCode == KEY_RIGHT ) then
        self:SetCaretPos(FindNextWordBoundary(self:GetText(), self:GetCaretPos()))
        return true
    end

    if ( isfunction(Psalm.chatbox.IsPreviewActive) and Psalm.chatbox:IsPreviewActive() ) then
        if ( keyCode == KEY_TAB ) then
            Psalm.chatbox:AcceptPreview()
            return true
        end

        if ( keyCode == KEY_UP ) then
            Psalm.chatbox:MovePreviewSelection(-1)
            return true
        end

        if ( keyCode == KEY_DOWN ) then
            Psalm.chatbox:MovePreviewSelection(1)
            return true
        end
    end

    if ( keyCode == KEY_ENTER and !self:IsMultiline() and self:GetEnterAllowed() ) then
        if ( IsValid(self.Menu) ) then
            self.Menu:Remove()
        end

        self:FocusNext()
        self:OnEnter()
    end

    if ( keyCode == KEY_UP ) then
        self:RecallHistory(-1)
        return true
    end

    if ( keyCode == KEY_DOWN ) then
        self:RecallHistory(1)
        return true
    end

    if ( keyCode == KEY_TAB ) then
        self:HandleTabComplete()
        return true
    end

    self.playerIndex = 1
    self.preTabText = ""
end

function PANEL:Think()
    local text = self:GetText()

    if ( string.len(text) > MAX_LENGTH ) then
        local trimmed = string.sub(text, 0, MAX_LENGTH)

        self:SetText(trimmed)
        self:SetCaretPos(string.len(trimmed))
    end
end

function PANEL:OnTextChanged()
    local text = self:GetText()
    local channel = "ic"
    if ( Psalm.chat and isfunction(Psalm.chat.Parse) ) then
        channel = Psalm.chat:Parse(text)
    end

    local class = Psalm.chat and Psalm.chat:GetClass(channel)
    if ( IsValid(self.channelLabel) ) then
        self.channelLabel:SetText("CHANNEL  " .. string.upper((class and class.displayName) or channel))
        self.channelLabel:SetTextColor((class and class.color) or PSALM_COLOR_WHITE_50)
    end

    hook.Run("ChatTextChanged", text)

    if ( isfunction(Psalm.chatbox.UpdatePreview) ) then
        Psalm.chatbox:UpdatePreview(text)
    end
end

vgui.Register("Psalm.chatbox.entry", PANEL, "DTextEntry")

-- ---------------------------------------------------------------------------
-- Main chatbox panel: draggable/resizable container, fade alpha, message log.
-- ---------------------------------------------------------------------------
PANEL = {}

AccessorFunc(PANEL, "bActive", "Active", FORCE_BOOL)

function PANEL:Init()
    self:Align()

    self.header = self:Add("DLabel")
    self.header:Dock(TOP)
    self.header:DockMargin(10, 8, 10, 0)
    self.header:SetTall(16)
    self.header:SetFont("psalm.chat.command.meta")
    self.header:SetTextColor(PSALM_COLOR_WHITE_30)
    self.header:SetText("PSALM  //  CHAT")
    self.header:SetContentAlignment(4)

    self.channelLabel = self:Add("DButton")
    self.channelLabel:Dock(TOP)
    self.channelLabel:DockMargin(8, 2, 8, 0)
    self.channelLabel:SetTall(22)
    self.channelLabel:SetFont("psalm.chat.text.bold")
    self.channelLabel:SetTextColor(PSALM_COLOR_WHITE_50)
    self.channelLabel:SetText("CHANNEL  IC")
    self.channelLabel:SetContentAlignment(4)
    self.channelLabel.Paint = function(button, width, height)
        if ( button:IsHovered() ) then
            surface.SetDrawColor(255, 255, 255, 12)
            surface.DrawRect(0, 0, width, height)
        end
    end
    self.channelLabel.DoClick = function()
        if ( IsValid(self.entry) ) then self:OpenChannelMenu() end
    end

    self.scroll = self:Add("Psalm.chatbox.history")
    self.scroll:Dock(FILL)
    self.scroll:DockMargin(8, 8, 8, 44)

    self.footer = self:Add("DLabel")
    self.footer:Dock(BOTTOM)
    self.footer:DockMargin(10, 0, 10, 7)
    self.footer:SetTall(14)
    self.footer:SetFont("psalm.chat.command.meta")
    self.footer:SetTextColor(PSALM_COLOR_WHITE_30)
    self.footer:SetText("ENTER  SEND     TAB  COMPLETE     ↑↓  HISTORY     CLICK CHANNEL  SWITCH")
    self.footer:SetContentAlignment(4)

    self.bActive = false
    self.lastY = 0
    self.currentAlpha = 0
    self.targetAlpha = 0

    chat.GetChatBoxPos = function()
        return self:GetPos()
    end

    chat.GetChatBoxSize = function()
        return self:GetSize()
    end
end

function PANEL:GetDefaultSize()
    return ScreenScale(284), ScreenScale(150)
end

function PANEL:GetDefaultPosition(height)
    return CHAT_BORDER, ScrH() - (height or self:GetTall()) - 240
end

function PANEL:SetupPosition(info)
    local x, y, w, h

    if ( !istable(info) or !info.x or !info.y or !info.w or !info.h ) then
        w, h = self:GetDefaultSize()
        x, y = self:GetDefaultPosition(h)
    else
        w = math.Clamp(info.w, ScrW() * 0.25, ScrW() - CHAT_BORDER * 2)
        h = math.Clamp(info.h, ScrH() * 0.15, ScrH() - CHAT_BORDER * 2)
        x = math.Clamp(info.x, 0, ScrW() - w)
        y = math.Clamp(info.y, 0, ScrH() - h)
    end

    self:SetSize(w, h)
    self:SetPos(x, y)
end

function PANEL:Align()
    Psalm.ui.chatbox = self
    self:SetupPosition(Psalm.Json:Read(CHAT_DATA_PATH))
end

function PANEL:SizingInBounds()
    local screenX, screenY = self:LocalToScreen(0, 0)
    local mouseX, mouseY = gui.MousePos()

    return mouseX > screenX + self:GetWide() - SIZING_BORDER and mouseY > screenY + self:GetTall() - SIZING_BORDER
end

function PANEL:DraggingInBounds()
    local _, screenY = self:LocalToScreen(0, 0)
    local mouseY = gui.MouseY()

    return mouseY > screenY and mouseY < screenY + DRAG_BORDER
end

function PANEL:OnMousePressed(key)
    if ( key != MOUSE_LEFT ) then return end

    if ( self:SizingInBounds() ) then
        self.bSizing = true
        self:MouseCapture(true)
        return
    end

    if ( self:DraggingInBounds() ) then
        local mouseX, mouseY = self:ScreenToLocal(gui.MousePos())
        self.dragOffset = { mouseX, mouseY }
        self:MouseCapture(true)
    end
end

function PANEL:OnMouseReleased(key)
    self:MouseCapture(false)
    self:SetCursor("arrow")

    if ( !self.bSizing and !self.dragOffset ) then return end

    SaveLayout(self)
    self.bSizing = nil
    self.dragOffset = nil

    self:InvalidateChildren(true)

    local x, y = self:GetPos()
    local w, h = self:GetSize()
    hook.Run("ChatboxPositionChanged", x, y, w, h)
end

function PANEL:Paint(width, height)
    if ( self.currentAlpha <= 0 ) then return end

    if ( math.Round(self.currentAlpha, 1) > 0.5 ) then
        Psalm.RX().Rect(0, 0, width, height)
            :Rad(4)
            :Blur(self.currentAlpha)
            :Draw()
    end

    PAINT_BLACK.a = 200 * self.currentAlpha
    Psalm.RX.Draw(4, 0, 0, width, height, PAINT_BLACK)

    PAINT_WHITE.a = 100 * self.currentAlpha
    Psalm.RX.DrawMaterial(4, -(width / 3), -(height / 3), width * 3, height * 3, PAINT_WHITE, Material("marauth/ui/vignette_cinematic.png"))

    Psalm.RX.DrawOutlined(4, 0, 0, width, height, PAINT_BLACK, 2)

    PAINT_GRAY_DARKER.a = 50 * self.currentAlpha
    Psalm.RX.Draw(4, 0, 0, width, height, PAINT_GRAY_DARKER)

    surface.SetDrawColor(255, 255, 255, 18 * self.currentAlpha)
    surface.DrawRect(8, 34, width - 16, 1)
    surface.DrawRect(8, height - 31, width - 16, 1)
end

function PANEL:OpenChannelMenu()
    if ( !IsValid(self.entry) or !Psalm.chat or !isfunction(Psalm.chat.GetClasses) ) then return end

    local menu = DermaMenu()
    local currentID = Psalm.chat:Parse(self.entry:GetText())
    for _, class in ipairs(Psalm.chat:GetClasses()) do
        local prefix = Psalm.chat:GetPrefix(class.uniqueID)
        if ( !prefix ) then continue end

        local option = menu:AddOption((class.displayName or class.uniqueID) .. "  [" .. prefix .. "]", function()
            local _, remainder = Psalm.chat:Parse(self.entry:GetText())
            local text = class.uniqueID == "ic" and remainder or prefix .. " " .. remainder
            self.entry:SetText(text)
            self.entry:SetCaretPos(#text)
            self.entry:OnTextChanged()
        end)
        option:SetTextColor(class.color or PSALM_COLOR_WHITE)
        if ( class.uniqueID == currentID ) then option:SetIcon("icon16/accept.png") end
    end

    menu:Open()
end

function PANEL:CycleChannel()
    if ( !IsValid(self.entry) or !Psalm.chat or !isfunction(Psalm.chat.GetClasses) ) then return end

    local currentID = Psalm.chat:Parse(self.entry:GetText())
    local channels = {}
    for _, class in ipairs(Psalm.chat:GetClasses()) do
        local prefix = Psalm.chat:GetPrefix(class.uniqueID)
        if ( prefix and class.uniqueID != "ic" ) then
            channels[#channels + 1] = { id = class.uniqueID, prefix = prefix, class = class }
        end
    end

    table.sort(channels, function(a, b) return a.id < b.id end)
    if ( #channels == 0 ) then return end

    local index = 0
    for i = 1, #channels do
        if ( channels[i].id == currentID ) then index = i break end
    end

    local nextChannel = channels[(index % #channels) + 1]
    local _, remainder = Psalm.chat:Parse(self.entry:GetText())
    local text = nextChannel.prefix .. " " .. remainder
    self.entry:SetText(text)
    self.entry:SetCaretPos(#text)
    self.entry:OnTextChanged()
end

function PANEL:CreateEntry()
    surface.SetFont("psalm.chat.text")
    local _, textHeight = surface.GetTextSize("W@")

    self.entry = self:Add("Psalm.chatbox.entry")
    self.entry:SetTall(textHeight + 8)
    self.entry:SetWide(self:GetWide() - 8)
    self.entry:SetPos(4, self:GetTall() - self.entry:GetTall() - 4)
    self.entry:MakePopup()
end

function PANEL:RepositionEntry()
    if ( !IsValid(self.entry) ) then return end

    surface.SetFont("psalm.chat.text")
    local _, textHeight = surface.GetTextSize("W@")
    self.entry:SetSize(self:GetWide() - 8, textHeight + 8)
    self.entry:SetPos(4, self:GetTall() - self.entry:GetTall() - 4)
end

function PANEL:SetActive(state)
    self.bActive = tobool(state)

    if ( state ) then
        self:Align()

        if ( !IsValid(self.entry) ) then
            self:CreateEntry()
        else
            self.entry:SetKeyboardInputEnabled(true)
            self.entry:SetMouseInputEnabled(true)
            self.entry:RequestFocus()

            gui.EnableScreenClicker(true)
        end

        self.targetAlpha = 1
        return
    end

    if ( IsValid(self.channelLabel) ) then
        self.channelLabel:SetText("CHANNEL  IC")
        self.channelLabel:SetTextColor(PSALM_COLOR_WHITE_50)
    end

    if ( IsValid(self.entry) ) then
        self.entry:KillFocus()
        self.entry:SetKeyboardInputEnabled(false)
        self.entry:SetMouseInputEnabled(false)
        self.entry:SetText("")
    end

    gui.EnableScreenClicker(false)
    hook.Run("FinishChat")

    if ( isfunction(Psalm.chatbox.HidePreview) ) then
        Psalm.chatbox:HidePreview()
    end

    self.targetAlpha = 0
    self.scroll.ScrollTarget = 0
end

function PANEL:AddText(...)
    local panel = self.scroll:AddText({ ... })
    panel:SetPos(0, self.lastY)

    self.lastY = self.lastY + panel:GetTall()

    local bar = self.scroll:GetVBar()


    return panel:IsVisible()
end

--- Refills a freshly built box from `Psalm.chatbox.log`. The layout is forced first because the message list is docked and has no width until then, and every message wraps to that width.
---@realm client
function PANEL:RestoreLog()
    self:InvalidateLayout(true)

    local log = Psalm.chatbox.log

    for index = 1, #log do
        local panel = self.scroll:AddEntry(log[index])
        panel:SetPos(0, self.lastY)

        self.lastY = self.lastY + panel:GetTall()
    end
end

function PANEL:HandleSizing(mouseX, mouseY)
    local x, y = self:GetPos()
    local w = math.Clamp(mouseX - x, MIN_WIDTH, ScrW() - CHAT_BORDER * 2)
    local h = math.Clamp(mouseY - y, MIN_HEIGHT, ScrH() - CHAT_BORDER * 2)

    self:SetSize(w, h)
    self:SetCursor("sizenwse")
    self:RepositionEntry()
end

function PANEL:HandleDragging(mouseX, mouseY)
    local x = math.Clamp(mouseX - self.dragOffset[1], 0, ScrW() - self:GetWide())
    local y = math.Clamp(mouseY - self.dragOffset[2], 0, ScrH() - self:GetTall())

    self:SetPos(x, y)
    self:RepositionEntry()
end

function PANEL:Think()
    self.currentAlpha = Lerp(FrameTime() * FADE_SPEED, self.currentAlpha, self.targetAlpha)

    if ( self.targetAlpha == 0 and self.currentAlpha < 0.001 ) then
        self.currentAlpha = 0
    end

    if ( IsValid(self.entry) ) then
        self.entry:SetAlpha(self.currentAlpha * 255)

        if ( self.targetAlpha == 0 and self.currentAlpha < 0.01 ) then
            self.entry:Remove()
            self.entry = nil
        end
    end

    if ( gui.IsGameUIVisible() and self.bActive ) then
        if ( self.bSizing or self.dragOffset ) then
            self:OnMouseReleased(MOUSE_LEFT)
        end

        self:SetActive(false)
        return
    end

    if ( !self.bActive ) then return end

    local mouseX = math.Clamp(gui.MouseX(), 0, ScrW())
    local mouseY = math.Clamp(gui.MouseY(), 0, ScrH())

    if ( self.bSizing ) then
        self:HandleSizing(mouseX, mouseY)
    elseif ( self.dragOffset ) then
        self:HandleDragging(mouseX, mouseY)
    elseif ( self:SizingInBounds() ) then
        self:SetCursor("sizenwse")
    elseif ( self:DraggingInBounds() ) then
        self:SetCursor("sizeall")
    else
        self:SetCursor("arrow")
    end
end

vgui.Register("Psalm.chatbox", PANEL, "DPanel")

-- ---------------------------------------------------------------------------
-- Singleton + hook delegates.
-- ---------------------------------------------------------------------------

--- (Re)create the chatbox singleton. Called at file load and safe to call again on hot-reload: destroys the previous instance first, then puts the messages it was showing back into the new one.
---@realm client
function Psalm.chatbox:Create()
    if ( IsValid(Psalm.ui.chatbox) ) then
        Psalm.ui.chatbox:Remove()
    end

    if ( IsValid(Psalm.ui.chatboxPreview) ) then
        Psalm.ui.chatboxPreview:Remove()
        Psalm.ui.chatboxPreview = nil
    end

    Psalm.ui.chatbox = vgui.Create("Psalm.chatbox")
    Psalm.ui.chatbox:RestoreLog()

    hook.Run("OnChatboxCreated")
end

--- Remembers a displayed message so it survives the box being rebuilt. Bounded to `MAX_LOG` entries, oldest dropped first.
---@realm client
---@param entry table The message entry built by the message list's `AddText`.
function Psalm.chatbox:Record(entry)
    local log = self.log

    log[#log + 1] = entry

    while ( #log > MAX_LOG ) do
        table.remove(log, 1)
    end
end

--- Records a sent line in the recall history that the text entry walks with the arrow keys. Consecutive duplicates are ignored and the buffer is bounded to `MAX_HISTORY` entries (oldest dropped first).
---@realm client
---@param text string The raw line that was just sent.
function Psalm.chatbox:PushHistory(text)
    if ( !isstring(text) or !text:find("%S") ) then return end

    local history = self.history
    if ( history[#history] == text ) then return end

    history[#history + 1] = text
    self.lastLine = text

    while ( #history > MAX_HISTORY ) do
        table.remove(history, 1)
    end
end

--- Clears the local player's displayed messages and sent-message recall history.
---@realm client
function Psalm.chatbox:ClearHistory()
    self.history = {}
    self.log = {}
    self.lastLine = nil

    local panel = Psalm.ui.chatbox
    if ( !IsValid(panel) ) then return end

    if ( IsValid(panel.scroll) ) then
        panel.scroll:Clear()
        panel.scroll.ScrollTarget = 0
        panel.scroll.ScrollLerp = 0
        panel.scroll:InvalidateLayout(true)
    end

    if ( IsValid(panel.entry) ) then
        panel.entry.historyPos = nil
        panel.entry.historyDraft = ""
    end
end

--- Append a `chat.AddText`-compatible argument list to the chatbox.
---@realm client
---@param ... any The `chat.AddText`-compatible arguments (strings, colours, players, materials, rich tables).
function Psalm.chatbox:AddText(...)
    if ( !IsValid(Psalm.ui.chatbox) ) then return end

    Psalm.ui.chatbox:AddText(...)
end

--- `ChatText` hook delegate: pipe console-fired chat (joins, etc.) into the box.
---@realm client
---@param index number The player index supplied by the engine.
---@param name string The originating player name.
---@param text string The chat text.
---@param messageType string The engine message type; only `"none"` is handled.
function Psalm.chatbox:HandleChatText(index, name, text, messageType)
    if ( messageType != "none" ) then return end
    if ( !IsValid(Psalm.ui.chatbox) ) then return end

    Psalm.ui.chatbox:AddText(text)
    chat.PlaySound()
end

--- `PlayerBindPress` hook delegate: open the box on `messagemode` / `messagemode2`.
---@realm client
---@param client Player The local player.
---@param bind string The bind name being pressed.
---@param pressed boolean Whether the bind was pressed (vs released).
---@return boolean|nil True to suppress the default bind when the chatbox is opened.
function Psalm.chatbox:HandleBindPress(client, bind, pressed)
    if ( !pressed ) then return end
    if ( !IsValid(Psalm.ui.chatbox) ) then return end

    bind = string.lower(bind)
    if ( !string.find(bind, "messagemode") ) then return end
    if ( hook.Run("ShouldOpenChat") == false ) then return true end

    Psalm.ui.chatbox:SetActive(true)

    return true
end

Psalm.chatbox:Create()

concommand.Add("psalm_chat_clear", function()
    Psalm.chatbox:ClearHistory()
end, nil, "Clear your local chat messages and sent-message history.")

chat.AddText = function(...)
    Psalm.chatbox:AddText(...)
end

hook.Add("ChatText", "Psalm.chatbox", function(index, name, text, messageType)
    Psalm.chatbox:HandleChatText(index, name, text, messageType)
end)

hook.Add("PlayerBindPress", "Psalm.chatbox", function(client, bind, pressed)
    return Psalm.chatbox:HandleBindPress(client, bind, pressed)
end)
