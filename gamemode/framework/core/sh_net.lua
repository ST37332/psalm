---@class Psalm.Net
--- Multiplexed networking layer. All framework + addon net traffic flows through a single `Psalm.Net.msg` net string. Outbound traffic queues so we never start a new `net.Start` while another one is mid-flight; inbound traffic is decoded once and dispatched to handlers registered via `:Hook(name, callback, bNoDelay)`. Server-side, the dispatcher applies a per-player per-name cooldown unless the receiver opted out.
---@field stored table<string, table> Registered inbound handlers keyed by message name, each `{callback, bNoDelay}`.
---@field cooldown table<string, table<string, number>> Per-steam64, per-name cooldown deadlines.
---@field queue table Pending outbound jobs awaiting their `net.Start` turn.
---@field queueHead number Index of the next pending job; queue is not a dense array.
---@field queueTail number Index of the last pending job; pending count is queueTail - queueHead + 1.
---@field queueActive boolean True while a queued job currently owns the outbound lock.
Psalm.Net = Psalm.Net or {}
Psalm.Net.stored      = Psalm.Net.stored      or {}
Psalm.Net.cooldown    = Psalm.Net.cooldown    or {}
Psalm.Net.queue       = Psalm.Net.queue       or {}
Psalm.Net.queueActive = Psalm.Net.queueActive or false
Psalm.Net.queueHead   = Psalm.Net.queueHead   or 1
Psalm.Net.queueTail   = Psalm.Net.queueTail   or #Psalm.Net.queue

local CHUNK_MESSAGE = "__psalm.net.chunk"
local MAX_DATA_LENGTH = 60000
local MAX_PAYLOAD_LENGTH = 1024 * 1024
local MAX_CHUNKS = 256
local chunkSequence = 0
local pendingChunks = {}
local pendingChunkCounts = {}
local budgets = {}
local unknownWarnedAt = {}

-- ---------------------------------------------------------------------------
-- Outbound queue
-- ---------------------------------------------------------------------------

local function processPendingQueue()
    if ( !Psalm or !Psalm.Net ) then return end

    Psalm.Net:ProcessQueue()
end

--- Enqueues a job that owns one `net.Start` cycle. The job receives a `done()` callback it must call when it's finished writing the payload: that releases the queue for the next message.
---@realm shared
---@param job fun(done: function) The job to run; must call its `done` callback when finished.
function Psalm.Net:Enqueue(job)
    if ( !isfunction(job) ) then return end

    self.queueTail = self.queueTail + 1
    self.queue[self.queueTail] = job

    if ( self.queueActive ) then return end

    self:ProcessQueue()
end

--- Drains the next queued job, releasing the lock when it calls done().
---@realm shared
function Psalm.Net:ProcessQueue()
    if ( self.queueActive ) then return end

    local head = self.queueHead
    local job = self.queue[head]
    if ( !isfunction(job) ) then return end

    self.queueActive = true
    self.queue[head] = nil
    if ( head == self.queueTail ) then
        self.queueHead = 1
        self.queueTail = 0
    else
        self.queueHead = head + 1
    end

    local bReleased = false
    local function done()
        if ( bReleased ) then return end

        bReleased = true

        self.queueActive = false

        if ( self.queueHead > self.queueTail ) then return end

        timer.Simple(0, processPendingQueue)
    end

    local bOk, err = pcall(job, done)
    if ( !bOk ) then
        Psalm.Print:Error("[NET] Queued send failed: " .. tostring(err))
        done()
    end
end

--- Packs a sender's varargs into the table the payload is built from, recording the argument count under `n` so the receiving side can hand the handler the exact arity it was called with. Without the count, an argument list holding a nil in the middle (`Start("inventory.unequip", slotKey, nil, x, y)`, where the middle argument is an optional index) encodes as a hole, and `#` on the decoded table stops at that hole and silently truncates every argument after it.
---@realm shared
---@param ... any Sender arguments, holes included.
---@return table arguments Packed arguments carrying an `n` count.
local function packArguments(...)
    local arguments = {...}
    arguments.n = select("#", ...)

    return arguments
end

--- SFS-encodes the argument table into the wire payload.
---@realm shared
---@param arguments table The arguments to encode.
---@return string|boolean payload Encoded payload, or false on failure.
function Psalm.Net:BuildPayload(arguments)
    local encoded = sfs.encode(arguments)

    if ( !isstring(encoded) or #encoded < 1 ) then
        return false
    end

    return encoded
end

--- Queues a single net message.
---@realm shared
---@param name string Receiver hook name.
---@param arguments table Arguments to SFS-encode into the payload.
---@param sendFunc function The `net.Send*` call to issue inside the queue.
---@param debugMessage? string Optional message passed to `PrintDebug` after sendFunc.
---@param warningMessage? string Optional message passed to `PrintWarning` after sendFunc.
---@param canSend? fun(): boolean Optional recipient check run when the job takes its turn, before the stream is opened. Return false to drop the message. Senders whose recipients can go stale between queueing and sending use this so a departed player never reaches `net.Send`, which errors on one.
function Psalm.Net:QueueMessage(name, arguments, sendFunc, debugMessage, warningMessage, canSend)
    if ( !isfunction(sendFunc) ) then return end

    local encoded = self:BuildPayload(arguments)
    if ( !encoded ) then
        Psalm.Print:Error("[NET] Failed to encode payload for '" .. tostring(name) .. "', message dropped")
        return
    end

    if ( #encoded > MAX_PAYLOAD_LENGTH ) then
        Psalm.Print:Error("[NET] Payload for '" .. tostring(name) .. "' exceeds the payload limit, message dropped")
        return
    end

    local data = {encoded}
    if ( #encoded > MAX_DATA_LENGTH ) then
        data = {}

        for offset = 1, #encoded, MAX_DATA_LENGTH do
            data[#data + 1] = string.sub(encoded, offset, offset + MAX_DATA_LENGTH - 1)
        end

        if ( #data > MAX_CHUNKS ) then
            Psalm.Print:Error("[NET] Payload for '" .. tostring(name) .. "' exceeds the chunk limit, message dropped")
            return
        end
    end

    chunkSequence = (chunkSequence % 4294967295) + 1
    local sequence = chunkSequence
    local count = #data

    for index = 1, count do
        local part = data[index]

        self:Enqueue(function(done)
            if ( isfunction(canSend) and canSend() == false ) then
                done()
                return
            end

            net.Start("Psalm.Net.msg")

            if ( count == 1 ) then
                net.WriteString(name)
                net.WriteData(part, #part)
            else
                net.WriteString(CHUNK_MESSAGE)
                net.WriteString(name)
                net.WriteUInt(sequence, 32)
                net.WriteUInt(index, 16)
                net.WriteUInt(count, 16)
                net.WriteData(part, #part)
            end

            sendFunc()

            if ( index == count and isstring(debugMessage) and debugMessage != "" ) then
                Psalm.Print:Debug(debugMessage)
            end

            if ( index == count and isstring(warningMessage) and warningMessage != "" ) then
                Psalm.Print:Warning(warningMessage)
            end

            done()
        end)
    end
end

--- Registers an inbound handler.
---@realm shared
---@param name string Unique identifier matching the sender's `:Start(... name ...)`.
---@param callback function Receives `(player, ...)` on the server, `(...)` on the client.
---@param bNoDelay? boolean Pass true to skip the per-player cooldown gate on the server side; used only by traffic that fires on its own clock (e.g. `option.changed`).
function Psalm.Net:Hook(name, callback, bNoDelay)
    self.stored[name] = {callback, bNoDelay or false}
end

-- ---------------------------------------------------------------------------
-- Outbound senders
-- ---------------------------------------------------------------------------

if ( SERVER ) then
    util.AddNetworkString("Psalm.Net.msg")

    -- Descriptor builders for the outbound debug line. Hoisted to file scope rather than written inline so `debugLine` can defer them without allocating a closure per send.
    local function describeNick(target)
        return target:Nick()
    end

    local function describeCount(recipients)
        return #recipients .. " recipients"
    end

    local function describePVS(position)
        return "PVS at " .. tostring(position)
    end

    local function describePAS(position)
        return "PAS at " .. tostring(position)
    end

    local function describeOmit(target)
        if ( Psalm.Util:IsValidPlayer(target) ) then
            return "everyone except " .. target:Nick()
        end

        return "everyone except " .. #target .. " recipient(s)"
    end

    -- Builds the outbound debug line, or returns nil when developer mode is off so nothing is assembled at all. `PrintDebug` gates internally, but its argument is evaluated at the call site regardless, and `:Start` runs on every single outbound message - so the descriptor is passed as a function plus its subject and only invoked once the line is known to be wanted.
    local function debugLine(name, describe, subject)
        if ( !Psalm.Print:GetDeveloperMode() ) then return nil end

        local descriptor = isfunction(describe) and describe(subject) or tostring(describe)

        return "[NET] Sent '" .. tostring(name) .. "' to " .. descriptor
    end

    -- Filters a recipient table down to live players, preserving order. `IsValidPlayer` only proves the value is a player entity, and a disconnected one still answers true, so the `IsValid` pass is what keeps a gone recipient out of `net.Send`, which errors on one.
    local function collectPlayers(target)
        local recipients = {}
        for i = 1, #target do
            local v = target[i]
            if ( Psalm.Util:IsValidPlayer(v) and IsValid(v) ) then
                recipients[#recipients + 1] = v
            end
        end

        return recipients
    end

    -- Issues a broadcast and emits the warning that explains why.
    local function broadcastFallback(self, name, arguments, callerName)
        self:QueueMessage(name, arguments, net.Broadcast, nil,
            "Psalm.Net:" .. callerName .. " called with invalid target, broadcasting to all clients instead")
    end

    --- Sends to everyone whose Potentially Visible Set contains `position`.
    ---@realm server
    ---@param position Vector The world position whose PVS determines recipients.
    ---@param name string Receiver hook name.
    ---@param ... any Payload arguments to send.
    function Psalm.Net:StartPVS(position, name, ...)
        if ( !isvector(position) ) then return end

        self:QueueMessage(name, packArguments(...), function()
            net.SendPVS(position)
        end, debugLine(name, describePVS, position))
    end

    --- Sends to everyone whose Potentially Audible Set contains `position`.
    ---@realm server
    ---@param position Vector The world position whose PAS determines recipients.
    ---@param name string Receiver hook name.
    ---@param ... any Payload arguments to send.
    function Psalm.Net:StartPAS(position, name, ...)
        if ( !isvector(position) ) then return end

        self:QueueMessage(name, packArguments(...), function()
            net.SendPAS(position)
        end, debugLine(name, describePAS, position))
    end

    --- Sends a stream to one or more recipients. `target` may be `nil` (broadcast), a `Player`, a table of players, or garbage (broadcast + warning). The two valid cases dispatch through a common queue path; the garbage case routes through `broadcastFallback`.
    ---@realm server
    ---@param target Player|Player[]|nil Recipient(s); nil broadcasts to all clients.
    ---@param name string Receiver hook name.
    ---@param ... any Payload arguments to send.
    function Psalm.Net:Start(target, name, ...)
        local arguments = packArguments(...)

        if ( target == nil ) then
            self:QueueMessage(name, arguments, net.Broadcast, debugLine(name, "all clients"))
            return
        end

        if ( Psalm.Util:IsValidPlayer(target) ) then
            self:QueueMessage(name, arguments, function()
                net.Send(target)
            end, debugLine(name, describeNick, target), nil, function()
                return IsValid(target)
            end)

            return
        end

        if ( istable(target) ) then
            local recipients = collectPlayers(target)
            if ( recipients[1] != nil ) then
                local live = recipients

                self:QueueMessage(name, arguments, function()
                    net.Send(live)
                end, debugLine(name, describeCount, recipients), nil, function()
                    live = collectPlayers(recipients)
                    return live[1] != nil
                end)
            end

            return
        end

        broadcastFallback(self, name, arguments, "Start")
    end

    --- Sends a stream to everyone EXCEPT the given target(s).
    ---@realm server
    ---@param target Player|Player[]|nil Recipient(s) to omit; nil broadcasts to all clients.
    ---@param name string Receiver hook name.
    ---@param ... any Payload arguments to send.
    function Psalm.Net:StartOmit(target, name, ...)
        local arguments = packArguments(...)

        if ( target == nil ) then
            self:QueueMessage(name, arguments, net.Broadcast, debugLine(name, "all clients"))
            return
        end

        if ( Psalm.Util:IsValidPlayer(target) or istable(target) ) then
            local omit = nil

            self:QueueMessage(name, arguments, function()
                if ( omit == nil ) then
                    net.Broadcast()
                    return
                end

                net.SendOmit(omit)
            end, debugLine(name, describeOmit, target), nil, function()
                if ( Psalm.Util:IsValidPlayer(target) ) then
                    omit = IsValid(target) and target or nil
                else
                    local live = collectPlayers(target)
                    omit = live[1] != nil and live or nil
                end

                return true
            end)

            return
        end

        broadcastFallback(self, name, arguments, "StartOmit")
    end
else
    --- Sends a stream from the client to the server.
    ---@realm client
    ---@param name string Receiver hook name.
    ---@param ... any Payload arguments to send.
    function Psalm.Net:Start(name, ...)
        local debugMessage
        if ( Psalm.Print:Is("debug") ) then
            debugMessage = "[NET] Sent '" .. tostring(name) .. "' to server"
        end

        self:QueueMessage(name, packArguments(...), net.SendToServer, debugMessage)
    end
end

-- ---------------------------------------------------------------------------
-- Inbound dispatch
-- ---------------------------------------------------------------------------

-- Returns the cooldown deadline for (steam64, name), creating zeroed entries on first access. Server-side only.
local function getCooldown(steam64, name)
    local perPlayer = Psalm.Net.cooldown[steam64]
    if ( !istable(perPlayer) ) then
        perPlayer = {}
        Psalm.Net.cooldown[steam64] = perPlayer
    end

    return perPlayer[name] or 0, perPlayer
end

--- Forgets every cooldown deadline held for one account. Called from `GM:PlayerDisconnected`: the table is keyed by SteamID64 and nothing else ever removed an entry, so a long-running server accumulated one sub-table per account that had ever sent a message and never gave the memory back.
---@realm server
---@param steam64 string The departing account's SteamID64.
function Psalm.Net:ClearCooldowns(steam64)
    if ( !isstring(steam64) ) then return end

    self.cooldown[steam64] = nil
    budgets[steam64] = nil
    pendingChunkCounts[steam64] = nil
    unknownWarnedAt[steam64] = nil
end

--- Charges one inbound message against a client's per-second budget (`PSALM_CONFIG_NET_BUDGET`). Returns true when the client is over budget and the message must be dropped. Fires `OnNetFloodDetected(client, count, name)` once per second while a client stays over, so an anti-cheat or logging addon can flag, kick or record them; the framework itself only drops.
---@realm server
---@param client Player The sender.
---@param name string The message name being charged.
---@return boolean bOverBudget
function Psalm.Net:ChargeBudget(client, name)
    local limit = tonumber(PSALM_CONFIG_NET_BUDGET) or 0
    if ( limit <= 0 ) then return false end

    local steam64 = client:SteamID64() or tostring(client:EntIndex())
    local now = CurTime()
    local budget = budgets[steam64]

    if ( !budget or now >= budget.resetAt ) then
        budget = { count = 0, resetAt = now + 1, bReported = false }
        budgets[steam64] = budget
    end

    budget.count = budget.count + 1
    if ( budget.count <= limit ) then return false end

    if ( !budget.bReported ) then
        budget.bReported = true

        Psalm.Print:Warning("[NET] " .. tostring(client) .. " sent more than " .. limit .. " messages in a second (last '" .. tostring(name) .. "'); dropping until the next second.")
        hook.Run("OnNetFloodDetected", client, budget.count, name)
    end

    return true
end

-- Logs an unknown message name at most once a minute per sender, so a client sending junk names cannot fill the console.
local function warnUnknown(client, name)
    if ( CLIENT ) then
        Psalm.Print:Error("[NET] No handler for '" .. tostring(name) .. "'")
        return
    end

    local steam64 = client:SteamID64() or tostring(client:EntIndex())
    if ( ( unknownWarnedAt[steam64] or 0 ) > CurTime() ) then return end

    unknownWarnedAt[steam64] = CurTime() + 60
    Psalm.Print:Warning("[NET] " .. tostring(client) .. " sent unknown message '" .. string.sub(tostring(name), 1, 64) .. "'")
end

-- Releases one pending chunked upload slot held by a sender.
local function releaseChunkSlot(steam64)
    if ( !steam64 ) then return end

    local count = ( pendingChunkCounts[steam64] or 1 ) - 1
    pendingChunkCounts[steam64] = count > 0 and count or nil
end

-- Returns true if the client is still cooling down on `name`. When it returns false, the cooldown has been re-armed for the next call.
local function applyCooldown(client, name)
    local cooldown = PSALM_CONFIG_NET_COOLDOWN
    if ( !isnumber(cooldown) or cooldown <= 0 ) then return false end

    local steam64 = client:SteamID64()
    local deadline, perPlayer = getCooldown(steam64, name)

    if ( deadline > CurTime() ) then
        Psalm.Print:Warning("[NET] '" .. name .. "' is on cooldown for " .. string.format("%.2f", deadline - CurTime()) .. " seconds, ignoring request from " .. tostring(client))
        return true
    end

    perPlayer[name] = CurTime() + cooldown

    return false
end

-- Ceiling on how many arguments one message may carry. `packArguments` writes the sender's arity into `n`, but on the receiving side `n` is just another attacker-controlled field, and it is handed straight to `unpack` - so an `n` of a few million turns one 20-byte packet into an allocation storm or a "too many results to unpack" error raised outside any pcall. No caller in the framework sends anywhere near this many, so anything past it is a crafted payload rather than a message that got large honestly.
local MAX_ARGUMENTS = 128

-- Resolves how many arguments a decoded payload actually carries, or nil when the declared count is not something a sender could have produced. Falls back to the array length when `n` is absent, since a payload encoded by anything but `packArguments` has no count to read.
local function decodedArity(decoded)
    local declared = decoded.n

    if ( declared == nil ) then
        local count = #decoded
        return count <= MAX_ARGUMENTS and count or nil
    end

    declared = tonumber(declared)
    if ( !isnumber(declared) ) then return nil end
    if ( declared != math.floor(declared) ) then return nil end
    if ( declared < 0 or declared > MAX_ARGUMENTS ) then return nil end

    return declared
end

local function getChunkKey(client, sequence)
    if ( SERVER and IsValid(client) ) then
        return client:SteamID64() .. ":" .. sequence
    end

    return tostring(sequence)
end

local function dispatch(name, raw, client)
    local stored = Psalm.Net.stored[name]
    if ( !istable(stored) or !isfunction(stored[1]) ) then
        warnUnknown(client, name)
        return
    end

    if ( SERVER and Psalm.Net:ChargeBudget(client, name) ) then return end

    local ok, decoded = pcall(sfs.decode, raw)
    if ( !ok or !istable(decoded) ) then
        Psalm.Print:Error("[NET] Decode failed for '" .. name .. "'")
        return
    end

    local callback = stored[1]
    local bNoDelay = stored[2]

    local count = decodedArity(decoded)
    if ( !count ) then
        Psalm.Print:Error("[NET] Refusing '" .. name .. "': implausible argument count")
        return
    end

    if ( SERVER ) then
        if ( !bNoDelay and applyCooldown(client, name) ) then return end

        callback(client, unpack(decoded, 1, count))
    else
        callback(unpack(decoded, 1, count))
    end

    if ( Psalm.Print:GetDeveloperMode() ) then
        Psalm.Print:Debug("[NET] Received '" .. name .. "' from " .. (SERVER and client:Nick() or "server"))
    end
end

net.Receive("Psalm.Net.msg", function(len, client)
    local name = net.ReadString()

    if ( name == CHUNK_MESSAGE ) then
        local originalName = net.ReadString()
        local sequence = net.ReadUInt(32)
        local index = net.ReadUInt(16)
        local count = net.ReadUInt(16)

        if ( !isstring(originalName) or originalName == "" or count < 2 or count > MAX_CHUNKS or index < 1 or index > count ) then
            return
        end

        local bytesLeft = net.BytesLeft and net.BytesLeft() or math.floor((len / 8) - (#name + #originalName + 13))
        if ( !isnumber(bytesLeft) or bytesLeft <= 0 or bytesLeft > MAX_DATA_LENGTH ) then return end

        local stored = Psalm.Net.stored[originalName]
        if ( !istable(stored) or !isfunction(stored[1]) ) then
            warnUnknown(client, originalName)
            return
        end

        local steam64 = SERVER and IsValid(client) and ( client:SteamID64() or tostring(client:EntIndex()) ) or nil
        local key = getChunkKey(client, sequence)
        local message = pendingChunks[key]
        if ( !istable(message) or message.name != originalName or message.count != count ) then
            if ( istable(message) ) then
                releaseChunkSlot(message.owner)
            elseif ( steam64 ) then
                local limit = tonumber(PSALM_CONFIG_NET_MAX_PENDING_CHUNKS) or 4
                if ( ( pendingChunkCounts[steam64] or 0 ) >= limit ) then return end
            end

            if ( steam64 ) then
                pendingChunkCounts[steam64] = ( pendingChunkCounts[steam64] or 0 ) + 1
            end

            message = {
                name = originalName,
                count = count,
                parts = {},
                received = 0,
                bytes = 0,
                owner = steam64,
            }
            pendingChunks[key] = message

            timer.Simple(30, function()
                if ( pendingChunks[key] == message ) then
                    pendingChunks[key] = nil
                    releaseChunkSlot(message.owner)
                end
            end)
        end

        if ( message.bytes + bytesLeft > MAX_PAYLOAD_LENGTH ) then
            pendingChunks[key] = nil
            releaseChunkSlot(message.owner)
            return
        end

        if ( message.parts[index] == nil ) then
            message.parts[index] = net.ReadData(bytesLeft)
            message.received = message.received + 1
            message.bytes = message.bytes + bytesLeft
        else
            net.ReadData(bytesLeft)
        end

        if ( message.received == count ) then
            pendingChunks[key] = nil
            releaseChunkSlot(message.owner)
            dispatch(message.name, table.concat(message.parts), client)
        end

        return
    end

    local bytesLeft = net.BytesLeft and net.BytesLeft() or math.floor((len / 8) - (#name + 1))
    if ( !isnumber(bytesLeft) or bytesLeft <= 0 ) then return end

    dispatch(name, net.ReadData(bytesLeft), client)
end)
