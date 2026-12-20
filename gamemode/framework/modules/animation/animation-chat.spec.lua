-- Run with Lua 5.1 and an optional absolute repository path. Only tested snippets execute;
-- GLua operators are translated without modifying strings or comments.
local root = (arg[1] and arg[1]:gsub("\\", "/") .. "/" or "") .. "gamemode/framework/modules/"
local function read(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a")
    file:close()
    return text
end

local function between(text, first, last)
    local start = assert(text:find(first, 1, true), first)
    local finish = assert(text:find(last, start + #first, true), last)
    return text:sub(start, finish - 1)
end

local function translate(source, syntaxOnly)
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
                if current == "\\" then last = last + 2
                elseif current == ch then break
                else last = last + 1 end
            end
            out[#out + 1], i = source:sub(i, last), last + 1
        elseif pair == "!=" or pair == "&&" or pair == "||" then
            out[#out + 1] = ({["!="] = "~=", ["&&"] = " and ", ["||"] = " or "})[pair]
            i = i + 2
        elseif ch == "!" then
            out[#out + 1], i = " not ", i + 1
        elseif ch:match("[%a_]") then
            local word = assert(source:sub(i):match("^[%w_]+"))
            -- Only for parsing entire files, never for executing regression code.
            -- All continues in these files are terminal statements inside loops.
            out[#out + 1], i = syntaxOnly and word == "continue" and "break" or word, i + #word
        else
            out[#out + 1], i = ch, i + 1
        end
    end
    return table.concat(out)
end

local function loadGLua(text, environment)
    local chunk = assert(loadstring(translate(text)))
    setfenv(chunk, setmetatable(environment, { __index = _G }))
    return chunk()
end

local function equal(actual, expected, label)
    assert(actual == expected, (label or "mismatch") .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

for _, path in ipairs({ "animation/sh_animation.lua", "animation/sh_hook.lua", "chat/sh_chat.lua", "chat/cl_ui_typing.lua" }) do
    assert(loadstring(translate(read(root .. path), true), "@" .. path))
end
print("PASS full-file Lua 5.1 syntax: GLua operators translated, continue -> break for parsing only")

local animation = {}
local env = {
    Psalm = { animation = animation },
    IsValid = function(value) return value ~= nil and value.valid ~= false end,
    istable = function(value) return type(value) == "table" end,
    isnumber = function(value) return type(value) == "number" end,
    isstring = function(value) return type(value) == "string" end,
    isfunction = function(value) return type(value) == "function" end,
    ACT_INVALID = -1,
}
local hooks = read(root .. "animation/sh_hook.lua")
loadGLua(between(hooks, "Psalm.animation.sequences =", "-- Names the frame"), env)
local definitions = read(root .. "animation/sh_animation.lua")
loadGLua(between(definitions, "function Psalm.animation:PlayGesture", "--- Resolves the per-player active"), env)

local lookupCalls, activityCalls, gestures = 0, 0, {}
local entity = { model = "model-a", count = 10, sequences = { shoot = 7 } }
function entity:GetModel() return self.model end
function entity:GetSequenceCount() return self.count end
function entity:LookupSequence(name)
    lookupCalls = lookupCalls + 1
    return self.sequences[name] or -1
end
function entity:GetSequenceActivity(sequence)
    activityCalls = activityCalls + 1
    return self.invalidActivity and -1 or 30
end
function entity:SelectWeightedSequence(activity)
    return activity
end
function entity:AddVCDSequenceToGestureSlot(slot, sequence, cycle, autoKill)
    gestures[#gestures + 1] = { slot, sequence, cycle, autoKill }
end
for i = 1, 100 do animation:PlayGesture(entity, 2, "shoot", false) end
equal(lookupCalls, 1, "100 repeated gestures share sequence lookup")
equal(activityCalls, 0, "named gestures do not require activity lookups")
equal(#gestures, 100)
equal(gestures[100][2], 7)
equal(gestures[100][4], false)
animation:PlayGesture(entity, 2, "missing")
animation:PlayGesture(entity, 2, "missing")
equal(lookupCalls, 2, "loaded-model misses cached")
equal(#gestures, 100)
entity.model, entity.count = "loading", 0
animation:PlayGesture(entity, 2, "late")
animation:PlayGesture(entity, 2, "late")
equal(lookupCalls, 4, "loading-model misses retried")
entity.sequences.late, entity.count = 9, 10
animation:PlayGesture(entity, 2, "late")
equal(gestures[#gestures][2], 9)
equal(gestures[#gestures][4], true, "default autokill")
entity.model, entity.sequences.shoot = "model-b", 12
animation:PlayGesture(entity, 2, "shoot")
equal(gestures[#gestures][2], 12, "model change invalidates lookup")
entity.invalidActivity = true
local before = #gestures
animation:PlayGesture(entity, 2, "shoot")
animation:PlayGesture(entity, 2, -1)
animation:PlayGesture(nil, 2, "shoot")
equal(#gestures, before + 1, "valid sequence gestures do not require activity metadata")
animation:PlayGesture(entity, 2, 42)
equal(gestures[#gestures][2], 42, "numeric activity resolved to a sequence")
print("PASS gesture sequence cache: 100 repeated lookups -> 1")

local function vector(x, y, z)
    local value = { x = x, y = y, z = z }
    function value:DistToSqr(other)
        return (self.x - other.x)^2 + (self.y - other.y)^2 + (self.z - other.z)^2
    end
    return value
end
local typing = read(root .. "chat/cl_ui_typing.lua")
local headAnchor = loadGLua(
    "local HEAD_BONE = 'ValveBiped.Bip01_Head1'\n" ..
    "local HEAD_CLEARANCE, HEAD_BONE_TRUST_DISTANCE_SQR, HEAD_BONE_STALE_DISTANCE_SQR = 12, 400, 16384\n" ..
    between(typing, "local function GetHeadAnchor", "--- Advances a speaker's line-of-sight") ..
    "return GetHeadAnchor", { Vector = vector })
local speaker = { model = "a", bone = 0, headZ = 50 }
local boneCalls, matrixCalls = 0, 0
function speaker:GetModel() return self.model end
function speaker:LookupBone(name)
    equal(name, "ValveBiped.Bip01_Head1")
    boneCalls = boneCalls + 1
    return self.bone
end
function speaker:GetBoneMatrix(bone)
    equal(bone, self.bone)
    matrixCalls = matrixCalls + 1
    return { GetTranslation = function() return vector(0, 0, self.headZ) end }
end
local state, eyes = {}, vector(0, 0, 0)
for i = 1, 100 do equal(headAnchor(speaker, eyes, state).z, 62) end
equal(boneCalls, 1, "bone zero cached")
equal(matrixCalls, 100, "matrix stays live")
speaker.headZ = 60
equal(headAnchor(speaker, eyes, state).z, 72, "animated matrix not cached")
speaker.headZ = 5
equal(headAnchor(speaker, eyes, state).z, 12, "ordinary standing uses eyes")
speaker.headZ = 200
equal(headAnchor(speaker, eyes, state).z, 12, "stale matrix uses eyes")
speaker.model, speaker.bone = "b", nil
headAnchor(speaker, eyes, state)
headAnchor(speaker, eyes, state)
equal(boneCalls, 3, "model change clears bone and retries misses")
speaker.bone, speaker.headZ = 2, 50
headAnchor(speaker, eyes, state)
headAnchor(speaker, eyes, state)
equal(boneCalls, 4, "late bone cached after loading")
print("PASS overhead head anchor: 100 repeated bone lookups -> 1; matrices remain live")

-- Frozen reference algorithm from the original parser, including unmatched-marker
-- consumption and recursive style inheritance. It intentionally retains byte loops.
local function referenceMarkdown(text, baseFont, styles)
    if type(text) ~= "string" or text == "" then return text end
    baseFont, styles = baseFont or "Psalm.chat.text", styles or {}
    local result, i = "", 1
    while i <= #text do
        local matched = false
        for length = 3, 1, -1 do
            local marker = string.rep("*", length)
            if not matched and text:sub(i, i + length - 1) == marker then
                local finish = text:find(marker, i + length, true)
                if finish then
                    local nextStyles = {}
                    for key, value in pairs(styles) do nextStyles[key] = value end
                    if length >= 2 then nextStyles.bold = true end
                    if length ~= 2 then nextStyles.italic = true end
                    result = result .. referenceMarkdown(text:sub(i + length, finish - 1), baseFont, nextStyles)
                    i = finish + length
                else
                    result, i = result .. marker, i + length
                end
                matched = true
            end
        end
        if not matched then
            local plain = ""
            while i <= #text and text:sub(i, i) ~= "*" do
                plain, i = plain .. text:sub(i, i), i + 1
            end
            if plain ~= "" then
                if next(styles) then
                    local names = {}
                    if styles.bold then names[#names + 1] = "bold" end
                    if styles.italic then names[#names + 1] = "italic" end
                    table.sort(names)
                    result = result .. "<font=" .. baseFont .. "." .. table.concat(names, ".") .. ">" .. plain .. "</font>"
                else
                    result = result .. plain
                end
            end
        end
    end
    return result
end
local chat = {}
local copyTable = {}
for key, value in pairs(table) do copyTable[key] = value end
copyTable.Copy = function(value)
    local result = {}
    for key, item in pairs(value) do result[key] = item end
    return result
end
loadGLua(between(read(root .. "chat/sh_chat.lua"), "local function BuildFontName", "-- Insert a trailing period"), {
    Psalm = { chat = chat }, table = copyTable, isstring = env.isstring,
})
local samples = { "", "plain text", "*one*", "**two**", "***three***", "a*b", "****", "***a**b*c***", "Привет *мир*", "x\0y", string.rep("word ", 1000) }
math.randomseed(91827)
for i = 1, 3000 do
    local pieces = {}
    for j = 1, math.random(0, 100) do
        pieces[j] = ({ "a", "*", " ", "_", "~", "é", "!" })[math.random(7)]
    end
    samples[#samples + 1] = table.concat(pieces)
end
for _, text in ipairs(samples) do
    equal(chat:ParseMarkdown(text), referenceMarkdown(text), "markdown differential")
    equal(chat:ParseMarkdown(text, "custom", { bold = true }), referenceMarkdown(text, "custom", { bold = true }), "inherited styles")
end
equal(chat:ParseMarkdown(nil), nil)
equal(chat:ParseMarkdown(false), false)
print("PASS markdown: " .. #samples * 2 .. " differential cases")

-- Instrument only the parser's string API, not the frozen reference or the VM.
local subCalls, findCalls = 0, 0
local measuredString = {}
for key, value in pairs(string) do measuredString[key] = value end
measuredString.sub = function(...) subCalls = subCalls + 1; return string.sub(...) end
measuredString.find = function(...) findCalls = findCalls + 1; return string.find(...) end
local parserEnvironment = getfenv(chat.ParseMarkdown)
parserEnvironment.string = measuredString
local longPlain = string.rep("a", 10000)
equal(chat:ParseMarkdown(longPlain), longPlain)
equal(subCalls, 4, "plain span substring calls independent of length")
equal(findCalls, 1, "one plain-span search")
print("PASS markdown work count: 10,000 plain bytes use 4 substrings + 1 search")
print("All animation/chat regression checks passed")