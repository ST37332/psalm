-- Standalone regression checks. Run with Lua 5.1; no GMod installation required.
-- Pass the absolute repository path as the first argument.
local root = assert(arg[1], "expected absolute repository path"):gsub("\\", "/")

-- Translate only GLua operators, leaving strings and comments untouched.
local function translate(source)
    local out, i = {}, 1
    while i <= #source do
        local ch, pair = source:sub(i, i), source:sub(i, i + 1)
        local start = pair == "--" and i + 2 or i
        local equals = source:sub(start):match("^%[(=*)%[")
        if equals then
            local closing = "]" .. equals .. "]"
            local last = assert(source:find(closing, start + #equals + 2, true)) + #closing - 1
            out[#out + 1], i = source:sub(i, last), last + 1
        elseif pair == "--" then
            local last = source:find("\n", i, true) or #source
            out[#out + 1], i = source:sub(i, last), last + 1
        elseif ch == '"' or ch == "'" then
            local last = i + 1
            while last <= #source do
                local current = source:sub(last, last)
                if current == "\\" then
                    last = last + 2
                elseif current == ch then
                    break
                else
                    last = last + 1
                end
            end
            out[#out + 1], i = source:sub(i, last), last + 1
        elseif pair == "!=" or pair == "&&" or pair == "||" then
            out[#out + 1] = ({["!="] = "~=", ["&&"] = " and ", ["||"] = " or "})[pair]
            i = i + 2
        elseif ch == "!" then
            out[#out + 1], i = " not ", i + 1
        else
            out[#out + 1], i = ch, i + 1
        end
    end
    return table.concat(out)
end

local function loadSource(path, env)
    local file = assert(io.open(root .. "/" .. path, "rb"))
    local source = file:read("*a")
    file:close()
    local chunk = assert(loadstring(translate(source), "@" .. path))
    setfenv(chunk, env)
    chunk()
end

local function noop() end
local function environment(server)
    local env = setmetatable({SERVER = server, CLIENT = not server}, {__index = _G})
    env.IsValid = function(value) return type(value) == "table" and value.valid == true end
    env.math.Clamp = function(value, min, max) return math.max(min, math.min(max, value)) end
    env.isfunction = function(value) return type(value) == "function" end
    env.istable = function(value) return type(value) == "table" end
    env.isstring = function(value) return type(value) == "string" end
    env.isnumber = function(value) return type(value) == "number" end
    env.util = {AddNetworkString = noop}
    env.AddCSLuaFile = noop
    env.hook = {Add = noop, Run = noop}
    env.concommand = {Add = noop}
    env.MsgN = noop
    env.timer = {Simple = noop}
    env.net = setmetatable({Receive = noop}, {__index = function() return noop end})
    env.Psalm = {Print = setmetatable({Is = function() return false end,
        GetDeveloperMode = function() return false end}, {__index = function() return noop end})}
    return env
end

local passed = 0
local function test(name, fn)
    fn()
    passed = passed + 1
    print("PASS " .. name)
end

local function queueEnvironment(server)
    local env = environment(server)
    local timers, errors = {}, {}
    env.timer.Simple = function(_, fn) timers[#timers + 1] = fn end
    env.Psalm.Print.Error = function(_, message) errors[#errors + 1] = message end
    loadSource("gamemode/framework/core/sh_net.lua", env)
    local function drain()
        local index = 1
        while index <= #timers do
            assert(index < 100000, "queue did not terminate")
            timers[index]()
            index = index + 1
        end
        for i = #timers, 1, -1 do timers[i] = nil end
    end
    return env, drain, timers, errors
end

test("network FIFO backlog, cleared slots and index reset", function()
    local env, drain = queueEnvironment(true)
    local queue, release, seen = env.Psalm.Net, nil, 0
    queue:Enqueue(function(done) release = done end)
    for i = 1, 20000 do
        local expected = i
        queue:Enqueue(function(done)
            seen = seen + 1
            assert(seen == expected, "FIFO order changed")
            done()
        end)
    end
    assert(seen == 0 and queue.queueActive)
    release()
    drain()
    assert(seen == 20000 and not queue.queueActive)
    assert(next(queue.queue) == nil and queue.queueHead == 1 and queue.queueTail == 0)
end)

test("queue errors, double release, reentrant enqueue and hot reload", function()
    local env, drain, timers, errors = queueEnvironment(true)
    local queue, release, seen = env.Psalm.Net, nil, {}
    queue:Enqueue(false)
    queue:Enqueue(function(done) release = done end)
    queue:Enqueue(function() error("expected failure") end)
    queue:Enqueue(function(done)
        seen[#seen + 1] = 1
        queue:Enqueue(function(nextDone) seen[#seen + 1] = 2; nextDone() end)
        done(); done()
    end)
    loadSource("gamemode/framework/core/sh_net.lua", env)
    release(); release()
    assert(#timers == 1)
    drain()
    assert(#errors == 1 and seen[1] == 1 and seen[2] == 2)
    assert(not queue.queueActive and next(queue.queue) == nil)
end)

test("legacy dense queue migrates without losing pending jobs", function()
    local env = environment(true)
    local seen = 0
    env.Psalm.Net = {queue = {function(done) seen = seen + 1; done() end}}
    loadSource("gamemode/framework/core/sh_net.lua", env)
    env.Psalm.Net:ProcessQueue()
    assert(seen == 1 and next(env.Psalm.Net.queue) == nil)
end)

test("network chunk boundaries and stale recipient checks", function()
    local env = queueEnvironment(true)
    local names, parts, headers, sends, encoded = {}, {}, {}, 0, "hello"
    env.sfs = {encode = function() return encoded end}
    env.net.WriteString = function(value) names[#names + 1] = value end
    env.net.WriteData = function(value, length) assert(length == #value); parts[#parts + 1] = value end
    env.net.WriteUInt = function(value) headers[#headers + 1] = value end
    local send = function() sends = sends + 1 end
    env.Psalm.Net:QueueMessage("example", {}, send)
    assert(sends == 1 and names[1] == "example" and parts[1] == encoded)
    encoded = string.rep("x", 120001)
    env.Psalm.Net:QueueMessage("large", {}, send)
    assert(sends == 4 and #parts[2] == 60000 and #parts[3] == 60000 and #parts[4] == 1)
    assert(headers[2] == 1 and headers[3] == 3 and headers[5] == 2 and headers[8] == 3)
    env.Psalm.Net:QueueMessage("stale", {}, send, nil, nil, function() return false end)
    assert(sends == 4)
end)

test("sender preserves nil argument positions and arity", function()
    local env = queueEnvironment(false)
    local packed
    env.sfs = {encode = function(arguments) packed = arguments; return "payload" end}
    env.Psalm.Net:Start("example", "slot", nil, 2, nil)
    assert(packed.n == 4 and packed[1] == "slot" and packed[2] == nil and packed[3] == 2)
end)

test("client outbound diagnostics respect the logger filter", function()
    local env = queueEnvironment(false)
    local messages = {}
    env.sfs = {encode = function() return "payload" end}
    env.Psalm.Print.Is = function() return true end
    env.Psalm.Print.Debug = function(_, message) messages[#messages + 1] = message end
    env.Psalm.Net:Start("visible")
    assert(#messages == 1 and messages[1]:find("visible", 1, true))
    env.Psalm.Print.Is = function() return false end
    env.Psalm.Net:Start("filtered")
    assert(#messages == 1)
end)

local function syncEnvironment(server)
    local env, meta, receivers = environment(server), {}, {}
    env.FindMetaTable = function() return meta end
    env.net.Receive = function(name, callback) receivers[name] = callback end
    env.table = setmetatable({Count = function(tbl)
        local count = 0
        for _ in pairs(tbl) do count = count + 1 end
        return count
    end}, {__index = table})
    loadSource("gamemode/framework/modules/sync/sh_sync.lua", env)
    local storage = {}
    local ply = setmetatable({valid = true, GetTable = function() return storage end}, {__index = meta})
    env.LocalPlayer = function() return ply end
    return env, ply, storage, receivers
end

test("SyncVar read does not allocate storage or build filtered diagnostics", function()
    local env, ply, storage = syncEnvironment(true)
    env.debug = {getinfo = function() error("filtered call inspected the stack") end}
    ply.Nick = function() error("filtered call described the player") end
    assert(ply:GetSyncVar("missing", 123) == 123)
    assert(not ply:HasSyncVar("missing") and next(storage) == nil)
    assert(ply:SetSyncVar("flag", false))
    assert(ply:GetSyncVar("flag", true) == false)
    assert(ply:SetSyncVar("flag", false))
    assert(ply:SetSyncVar("count", 0) and ply:GetSyncVar("count", 1) == 0)
    assert(ply:SetSyncVar("empty", "") and ply:GetSyncVar("empty", "fallback") == "")
    local copy = ply:GetSyncVars()
    copy.flag = true
    assert(ply:GetSyncVar("flag", true) == false)
    assert(ply:ClearSyncVar("flag") and ply:GetSyncVar("flag", true) == true)
    ply:ClearAllSyncVars()
    assert(next(ply:GetSyncVars()) == nil)
end)

test("client SyncVar set, full snapshot and clear preserve hooks", function()
    local env, ply, _, receivers = syncEnvironment(false)
    local changed = 0
    env.hook.Run = function() changed = changed + 1 end
    env.net.ReadString = function() return "flag" end
    env.net.ReadType = function() return false end
    receivers["Psalm.SyncVar.Set"]()
    assert(ply:GetSyncVar("flag", true) == false)
    env.net.ReadTable = function() return {count = 7} end
    receivers["Psalm.SyncVar.SetAll"]()
    assert(ply:GetSyncVar("count") == 7 and not ply:HasSyncVar("flag"))
    receivers["Psalm.SyncVar.Clear"]()
    receivers["Psalm.SyncVar.ClearAll"]()
    assert(next(ply:GetSyncVars()) == nil and changed == 4)
end)

local function inventoryEnvironment()
    local env = environment(true)
    loadSource("gamemode/framework/libraries/sh_inv.lua", env)
    return env
end

test("free-slot search matches original row-major placement", function()
    local env = inventoryEnvironment()
    local inv = env.Psalm.Inv
    env.Psalm.Items.small = {gridW = 1, gridH = 1}
    env.Psalm.Items.large = {gridW = 2, gridH = 3}
    local function original(items, w, h, gw, gh)
        for y = 1, gh do
            for x = 1, gw do
                if inv.IsAreaFree(items, x, y, w, h, nil, gw, gh) then return x, y end
            end
        end
    end
    math.randomseed(42)
    for trial = 1, 500 do
        local items = {}
        for i = 1, trial % 20 do
            items[i] = {id = i % 2 == 0 and "large" or "small", x = math.random(1, 5), y = math.random(1, 4)}
        end
        for w = 1, 6 do
            for h = 1, 5 do
                local x, y = original(items, w, h, 5, 4)
                local actualX, actualY = inv.FindFreeSlot(items, w, h, 5, 4)
                assert(x == actualX and y == actualY, "placement changed")
            end
        end
    end
end)

test("tree cascade converges for forward and reverse dependencies and OR prerequisites", function()
    local env = environment(true)
    env.Color = noop
    env.math.Clamp = function(value, min, max) return math.max(min, math.min(max, value)) end
    loadSource("gamemode/framework/modules/tree/sh_tree.lua", env)
    loadSource("gamemode/framework/modules/tree/sv_tree.lua", env)
    local tree = env.Psalm.Tree
    local function original(ply, id)
        ply.PsTreeUnlocked[id] = nil
        local queue = {id}
        while #queue > 0 do
            table.remove(queue, 1)
            for _, nodeID in ipairs(tree.NodeOrder) do
                if ply.PsTreeUnlocked[nodeID] and not tree.HasPrereqs(ply, nodeID) then
                    ply.PsTreeUnlocked[nodeID] = nil
                    queue[#queue + 1] = nodeID
                end
            end
        end
    end
    math.randomseed(97)
    for trial = 1, 200 do
        tree.Nodes, tree.NodeOrder = {}, {}
        local actual, expected = {valid = true, PsTreeUnlocked = {}}, {valid = true, PsTreeUnlocked = {}}
        for i = 1, 30 do
            local node = {prerequisites = {}, prerequisites_any = {}}
            if i > 1 then
                node.prerequisites = {math.random(1, i - 1)}
                if trial % 2 == 0 then node.prerequisites_any = {math.random(1, i - 1), i} end
            end
            tree.Nodes[i] = node
            tree.NodeOrder[i] = trial % 3 == 0 and 31 - i or i
            actual.PsTreeUnlocked[i], expected.PsTreeUnlocked[i] = true, true
        end
        local id = math.random(1, 10)
        original(expected, id)
        assert(tree.Lock(actual, id))
        for i = 1, 30 do assert(actual.PsTreeUnlocked[i] == expected.PsTreeUnlocked[i]) end
    end
    tree.Nodes, tree.NodeOrder = {}, {}
    local ply = {valid = true, PsTreeUnlocked = {}}
    for i = 1, 100 do
        tree.Nodes[i] = {prerequisites = i > 1 and {i - 1} or {}, prerequisites_any = {}}
        tree.NodeOrder[i], ply.PsTreeUnlocked[i] = i, true
    end
    local calls, hasPrereqs = 0, tree.HasPrereqs
    tree.HasPrereqs = function(...)
        calls = calls + 1
        return hasPrereqs(...)
    end
    assert(tree.Lock(ply, 1) and next(ply.PsTreeUnlocked) == nil)
    assert(calls == 99, "cascade repeated checks for an already removed subtree")
end)

test("container broadcast serializes once for exactly the nearby live players", function()
    local env = inventoryEnvironment()
    local writes, sends, recipients = 0, 0, nil
    env.net.WriteTable = function() writes = writes + 1 end
    env.net.Send = function(target) sends = sends + 1; recipients = target end
    local function player(distance, valid)
        return {valid = valid, GetPos = function() return {DistToSqr = function() return distance end} end}
    end
    local near, far, gone, edge = player(1, true), player(999999, true), player(1, false), player(450 ^ 2, true)
    local nearby = player(25, true)
    env.player = {Iterator = function() return ipairs({near, far, gone, edge, nearby}) end}
    local weightReads = 0
    local ent = {valid = true, GetPos = noop, GetCurrentWeight = function() weightReads = weightReads + 1; return 10 end}
    env.Psalm.Inv.BroadcastContainerSync(ent)
    assert(writes == 1 and sends == 1 and weightReads == 1)
    assert(#recipients == 2 and recipients[1] == near and recipients[2] == nearby)
    env.player.Iterator = function() return ipairs({far, gone, edge}) end
    env.Psalm.Inv.BroadcastContainerSync(ent)
    env.Psalm.Inv.BroadcastContainerSync({valid = false})
    assert(writes == 1 and sends == 1 and weightReads == 1)
end)

print(string.format("All %d core regression checks passed.", passed))