--- Engine hook delegates for the player animation system. Each `hook.Add` forwards to a named method on `Psalm.animation` so the body lives with the subsystem it belongs to. See `src/services/animation/sh_animation.lua` for the registry + API.

local normalizeAngle = math.NormalizeAngle
local atan2 = math.atan2 or math.atan
local deg = math.deg
local asin = math.asin

--- Sequence ids already looked up, by model path and then by sequence name. `Entity:LookupSequence` compares the name against every sequence the model has, which is thousands on a citizen and slowest of all for a name the model lacks, and the animation hooks ask for every player on every frame. Kept in this file, beside the hooks that lean on it, so a live update can never hand a client one without the other.
---@type table<string, table<string, number>>
Psalm.animation.sequences = Psalm.animation.sequences or {}

--- Returns the id of a named sequence on an entity's current model, or -1 when the model has none by that name, remembering the answer for the model. A miss is only remembered once the model has sequences to search, so a model that is still loading is asked again.
---@realm shared
---@param entity Entity Entity whose model to search.
---@param name string Sequence name.
---@return number sequence Sequence id, or -1.
function Psalm.animation:LookupSequence(entity, name)
    local model = entity:GetModel()
    if ( !isstring(model) or model == "" ) then return entity:LookupSequence(name) end
    model = string.lower(model)

    local known = self.sequences[model]

    if ( !known ) then
        known = {}
        self.sequences[model] = known
    end

    local sequence = known[name]
    if ( sequence != nil ) then return sequence end

    sequence = entity:LookupSequence(name)

    if ( sequence != -1 or entity:GetSequenceCount() > 0 ) then
        known[name] = sequence
    end

    return sequence
end

-- Names the frame the animation hooks are running in: the tick on the server, the rendered frame on the client. It only keeps a pose answer from outliving the frame it was worked out in. It is never what makes an answer reusable, because one frame can hold several animation updates of the same player: the server animates a player once for every command it runs, and it often runs two or three of them in one tick.
local currentFrame = SERVER and engine.TickCount or FrameNumber

-- The two hooks that ask for a player's pose, so an answer can be told apart by who left it.
local POSE_ASKER_ACTIVITY = 1
local POSE_ASKER_UPDATE = 2

--- Asks `GetPlayerPose` for one of the two hooks that need it. `CalcMainActivity` and `UpdateAnimation` both run inside every animation update and nothing a listener reads moves between the two, so whichever asks first leaves its answer for the other, which takes it instead of asking again. An answer is taken at most once, only by the other hook and only within the same frame, so every animation update works out its own.
---@param client Player Player being animated.
---@param clientTable table The player's entity table.
---@param asker number `POSE_ASKER_ACTIVITY` or `POSE_ASKER_UPDATE`.
---@return number|nil sequence
---@return number|nil cycle
---@return number|nil yaw
local function resolvePose(client, clientTable, asker)
    local frame = currentFrame()
    local waiting = clientTable.PsalmPoseAsker

    if ( waiting != nil and waiting != asker and clientTable.PsalmPoseFrame == frame ) then
        clientTable.PsalmPoseAsker = nil

        return clientTable.PsalmPoseSequence, clientTable.PsalmPoseCycle, clientTable.PsalmPoseYaw
    end

    local sequence, cycle, yaw = hook.Run("GetPlayerPose", client)

    clientTable.PsalmPoseAsker = asker
    clientTable.PsalmPoseFrame = frame
    clientTable.PsalmPoseSequence = sequence
    clientTable.PsalmPoseCycle = cycle
    clientTable.PsalmPoseYaw = yaw

    return sequence, cycle, yaw
end

-- ---------------------------------------------------------------------------
-- Helpers used inside CalcMainActivity. Each returns true to short-circuit the rest of the dispatch chain.
-- ---------------------------------------------------------------------------

local function handleNoClipping(client, clientTable)
    if ( client:GetMoveType() != MOVETYPE_NOCLIP or client:InVehicle() ) then
        if ( clientTable.PsalmWasNoclip ) then
            clientTable.PsalmWasNoclip = nil
            client:AnimResetGestureSlot(GESTURE_SLOT_CUSTOM)
        end

        return false
    end

    if ( !clientTable.PsalmWasNoclip ) then
        client:AnimRestartGesture(GESTURE_SLOT_CUSTOM, ACT_GMOD_NOCLIP_LAYER, false)
        clientTable.PsalmWasNoclip = true
    end

    return true
end

--- Returns the seated sequence the player's animation class names for a vehicle, looked up by the vehicle's model, then its class, then `chair`, and places the player at the entry's offset from the seat when it has one. -1 when the class names none or the model lacks the sequence, so the stock driving sequences are tried next. The class tables are written for NPC models, which have none of the player model's `sit_*` and `drive_*` sequences.
---@param client Player
---@param clientTable table
---@param vehicle Vehicle
---@return number sequence
local function lookupClassVehicleSequence(client, clientTable, vehicle)
    local bucket = clientTable.Psalm
    local class = bucket and bucket.animClass or Psalm.animation:GetModelClass(client:GetModel())
    local definition = Psalm.animation.stored[class]
    local seats = definition and definition.vehicle
    if ( !istable(seats) ) then return -1 end

    local entry = seats[vehicle:GetModel()] or seats[vehicle:GetClass()] or seats.chair
    if ( isstring(entry) ) then return Psalm.animation:LookupSequence(client, entry) end
    if ( !istable(entry) or !isstring(entry[1]) ) then return -1 end

    local sequence = Psalm.animation:LookupSequence(client, entry[1])
    if ( sequence != -1 and isvector(entry[2]) ) then
        client:SetLocalPos(entry[2])
    end

    return sequence
end

local function handlePlayerDriving(client, clientTable)
    if ( !clientTable ) then clientTable = client:GetTable() end

    if ( !client:InVehicle() or !IsValid(client:GetParent()) ) then return false end

    local pVehicle = client:GetVehicle()

    if ( !pVehicle.HandleAnimation and pVehicle.GetVehicleClass ) then
        local listEntr = list.GetEntry("Vehicles", pVehicle:GetVehicleClass())
        if ( listEntr and listEntr.Members and listEntr.Members.HandleAnimation ) then
            pVehicle.HandleAnimation = listEntr.Members.HandleAnimation
        else
            pVehicle.HandleAnimation = true
        end
    end

    if ( isfunction(pVehicle.HandleAnimation) ) then
        local seq = pVehicle:HandleAnimation(client)
        if ( seq != nil ) then
            clientTable.CalcSeqOverride = seq
        end
    end

    if ( clientTable.CalcSeqOverride == -1 ) then
        clientTable.CalcSeqOverride = lookupClassVehicleSequence(client, clientTable, pVehicle)
    end

    local animation = Psalm.animation

    if ( clientTable.CalcSeqOverride == -1 ) then
        local class = pVehicle:GetClass()
        if ( class == "prop_vehicle_jeep" ) then
            clientTable.CalcSeqOverride = animation:LookupSequence(client, "drive_jeep")
        elseif ( class == "prop_vehicle_airboat" ) then
            clientTable.CalcSeqOverride = animation:LookupSequence(client, "drive_airboat")
        elseif ( class == "prop_vehicle_prisoner_pod" and pVehicle:GetModel() == "models/vehicles/prisoner_pod_inner.mdl" ) then
            clientTable.CalcSeqOverride = animation:LookupSequence(client, "drive_pd")
        else
            clientTable.CalcSeqOverride = animation:LookupSequence(client, "sit_rollercoaster")
        end
    end

    local use_anims = ( clientTable.CalcSeqOverride == animation:LookupSequence(client, "sit_rollercoaster") or clientTable.CalcSeqOverride == animation:LookupSequence(client, "sit") )
    if ( use_anims and client:GetAllowWeaponsInVehicle() and IsValid( client:GetActiveWeapon() ) ) then
        local holdtype = client:GetActiveWeapon():GetHoldType()
        if ( holdtype == "smg" ) then holdtype = "smg1" end

        local seqid = animation:LookupSequence(client, "sit_" .. holdtype)
        if ( seqid != -1 ) then
            clientTable.CalcSeqOverride = seqid
        end
    end

    return true
end

local function handleVaulting(client, velocity, clientTable)
    if ( velocity:LengthSqr() < 1000000 ) then return false end
    if ( client:IsOnGround() ) then return false end

    clientTable.CalcIdeal = ACT_MP_SWIM

    return true
end

-- Plays a per-class land gesture on the air -> ground transition. Opt-in: only fires when the active animation table sets `land`. Falling back to `ACT_LAND` is unsafe on Citizen models because the engine binds that activity to the multi-second `jump_holding_land` recovery sequence, which layered on the main pose looks like the jump never ended. Uses `bucket.wasOnGround` (updated at the tail of `CalcMainActivity`) as the previous-tick sentinel.
local function handleLanding(client, clientTable)
    if ( client:GetMoveType() == MOVETYPE_NOCLIP ) then return end

    local bucket = clientTable.Psalm
    if ( bucket.wasOnGround == nil ) then return end
    if ( !client:IsOnGround() or bucket.wasOnGround ) then return end

    local animTable = Psalm.animation:GetActiveTable(client)
    if ( !animTable or animTable.land == nil ) then return end
    if ( animTable.land == "jump_holding_land" ) then return end

    Psalm.animation:PlayGesture(client, GESTURE_SLOT_JUMP, animTable.land)
end

-- Seconds after a jump starts before simply standing on the ground ends it. The jump normally ends on the frame the player is seen coming back down, but that frame can be missed: a jump under a low ceiling lands within the command that started it, another player's hop can fall between two updates, and noclip skips this handler while the ground state is still recorded. Without this the jump pose would then hold until the next jump. The wait keeps a jump from being ended while the player is still leaving the ground.
local JUMP_GROUNDED_GRACE = 0.2

--- Picks the jump activity while a player is in the air from a jump or a standing fall, and ends it on touchdown, in deep water, or once the player has been standing on the ground past `JUMP_GROUNDED_GRACE`.
---@param client Player Player being animated.
---@param velocity Vector Player velocity this frame.
---@param clientTable table The player's entity table.
---@return boolean bHandled True when the jump activity was chosen.
local function handleJumping(client, velocity, clientTable)
    local bucket = clientTable.Psalm
    if ( client:GetMoveType() == MOVETYPE_NOCLIP ) then
        bucket.jumping = false
        bucket.groundTime = nil
        bucket.firstJumpFrame = nil
        return false
    end

    if ( !bucket.jumping and !client:OnGround() and client:WaterLevel() <= 0 ) then
        bucket.jumping = true
        bucket.firstJumpFrame = true
        bucket.jumpStart = CurTime()
        bucket.groundTime = nil
    end

    if ( bucket.jumping ) then
        if ( bucket.firstJumpFrame ) then
            bucket.firstJumpFrame = false
            client:AnimRestartMainSequence()
        end

        local bOnGround = client:IsOnGround()
        local bTouchdown = bOnGround and bucket.wasOnGround == false
        local bGrounded = bOnGround and ( CurTime() - ( bucket.jumpStart or 0 ) ) > JUMP_GROUNDED_GRACE

        if ( client:WaterLevel() >= 2 or bTouchdown or bGrounded ) then
            bucket.jumping = false
            bucket.groundTime = nil
            client:AnimRestartMainSequence()
        end

        if ( bucket.jumping ) then
            clientTable.CalcIdeal = ACT_MP_JUMP
            return true
        end
    end

    return false
end

local function handleSwimming(client, clientTable)
    if ( client:WaterLevel() < 2 or client:IsOnGround() ) then
        clientTable.PsalmSwimming = false
        return false
    end

    clientTable.CalcIdeal = ACT_MP_SWIM
    clientTable.PsalmSwimming = true

    return true
end

local function handleDucking(client, velocity, clientTable)
    if ( !client:IsFlagSet(FL_ANIMDUCKING) ) then return false end

    if ( velocity:Length2DSqr() > 0.25 ) then
        clientTable.CalcIdeal = ACT_MP_CROUCHWALK
    else
        clientTable.CalcIdeal = ACT_MP_CROUCH_IDLE
    end

    return true
end

-- ---------------------------------------------------------------------------
-- Idle activity translation. When the active weapon doesn't translate the engine activity (e.g. unarmed), fall back to the HL2MP idle slot variants so the engine can still produce a sensible base pose.
-- ---------------------------------------------------------------------------

-- NPC models do not use the HL2MP activity-number offsets that player
-- models expect. Class tables handle ordinary movement; these are safe engine
-- activities for states that NPC definitions commonly leave unmapped.
local IDLE_TRANSLATE = {
    [ACT_MP_JUMP] = ACT_JUMP,
    [ACT_MP_SWIM] = ACT_SWIM,
    [ACT_GLIDE] = ACT_GLIDE,
}

-- ---------------------------------------------------------------------------
-- Psalm.animation:CalcMainActivity
-- ---------------------------------------------------------------------------

--- `CalcMainActivity` delegate. Writes the player's move/aim pose parameters and dispatches through the noclip/vault/jump/swim/duck/glide handler chain to pick the ideal main activity.
---@realm shared
---@param client Player Player being animated.
---@param velocity Vector Player velocity this frame.
---@return number activity Ideal `ACT_*` main activity (or -1 when a forced sequence is used).
---@return number sequence Sequence override index, or -1 for none.
function Psalm.animation:CalcMainActivity(client, velocity)
    local clientTable = client:GetTable()
    local poseSequence = resolvePose(client, clientTable, POSE_ASKER_ACTIVITY)
    if ( isnumber(poseSequence) ) then
        return -1, poseSequence
    end

    local forced = client:ResolveForcedSequence()
    if ( forced ) then
        if ( client:GetSequence() != forced ) then
            client:SetCycle(0)
        end

        return -1, forced
    end

    if ( !clientTable.Psalm ) then return end

    clientTable.CalcIdeal = ACT_MP_STAND_IDLE

    local eyeAngles = client:EyeAngles()
    local renderAng = client:GetRenderAngles()

    local velocityYaw = deg(atan2(velocity.y, velocity.x))
    client:SetPoseParameter("move_yaw", normalizeAngle(velocityYaw - eyeAngles.y))

    local aimYaw = normalizeAngle(renderAng.y - eyeAngles.y)
    local aimPitch = normalizeAngle(renderAng.p - eyeAngles.p)
    client:SetPoseParameter("aim_yaw", aimYaw)
    client:SetPoseParameter("aim_pitch", aimPitch)

    local aimVector = client:GetAimVector()
    local aimVectorYaw = deg(atan2(aimVector.y, aimVector.x))
    local aimVectorPitch = deg(asin(-aimVector.z))
    client:SetPoseParameter("head_yaw", normalizeAngle(renderAng.y - aimVectorYaw))
    client:SetPoseParameter("head_pitch", normalizeAngle(renderAng.p - aimVectorPitch))

    handleLanding(client, clientTable)

    if ( !( handleNoClipping(client, clientTable) or
            handlePlayerDriving(client, clientTable) or
            handleVaulting(client, velocity, clientTable) or
            handleJumping(client, velocity, clientTable) or
            handleSwimming(client, clientTable) or
            handleDucking(client, velocity, clientTable) ) ) then

        local len2d = velocity:Length2DSqr()

        local runThreshold = ( client:GetWalkSpeed() + client:GetRunSpeed() ) * 0.5

        if ( !client:IsOnGround() and math.abs(velocity[3]) > 50 and len2d <= 256 ) then
            clientTable.CalcIdeal = ACT_GLIDE
        elseif ( len2d > runThreshold * runThreshold ) then
            clientTable.CalcIdeal = ACT_MP_RUN
        elseif ( len2d > 0.25 ) then
            clientTable.CalcIdeal = ACT_MP_WALK
        else
            clientTable.CalcIdeal = ACT_MP_STAND_IDLE
        end
    end

    local bucket = clientTable.Psalm

    bucket.translatedActivity = nil
    bucket.bMainTranslation = true
    hook.Run("TranslateActivity", client, clientTable.CalcIdeal)
    bucket.bMainTranslation = nil

    local seqOverride = clientTable.CalcSeqOverride
    clientTable.CalcSeqOverride = -1

    bucket.wasOnGround = client:IsOnGround()

    return clientTable.CalcIdeal, seqOverride or -1
end

-- ---------------------------------------------------------------------------
-- Psalm.animation:TranslateActivity
-- ---------------------------------------------------------------------------

--- The context table handed to every `OverrideActivity` listener. It is refilled for each call rather than built anew, because the hook runs several times per player per tick; a listener must read it during the call and never keep it.
---@type table
local overrideContext = {}

--- `TranslateActivity` delegate. Maps an engine `ACT_*` to the active class table's entry (resolving lowered/raised and string sequences), applying weapon translation, idle fallbacks, and the `OverrideActivity` hook.
---
--- `CalcMainActivity` asks for its ideal activity first, so it can read back the sequence override, and when that leaves no override the engine asks for the same activity straight afterwards. That second ask is handed the first one's answer, along with the sequence override it left, so it ends exactly as if it had been worked out again. The answer waits for exactly one ask: any other question about the player drops it, and `CalcMainActivity` always works its own out afresh, because it has to leave the sequence override behind every time it runs and it can run several times in one tick.
---@realm shared
---@param client Player Player being animated.
---@param act number Engine `ACT_*` activity to translate.
---@return number|nil activity Translated numeric activity, or nil when the character is not ready.
function Psalm.animation:TranslateActivity(client, act)
    local clientTable = client:GetTable()
    local bucket = clientTable.Psalm
    if ( !bucket or !bucket.animations ) then return end

    local bMain = bucket.bMainTranslation == true
    local waiting = bucket.translatedActivity

    bucket.translatedActivity = nil

    if ( !bMain and waiting == act ) then
        local waitingSequence = bucket.translatedSequence
        if ( waitingSequence != nil ) then
            clientTable.CalcSeqOverride = waitingSequence
        end

        return bucket.translatedResult
    end

    local lastActivity = clientTable.LastActivity or -1
    local newAct = client:TranslateWeaponActivity(act)

    if ( act == newAct ) then
        local mapped = IDLE_TRANSLATE[act]
        if ( mapped ) then newAct = mapped end
    end

    if ( client:InVehicle() ) then
        return newAct
    end

    local animTable = bucket.animations
    if ( animTable ) then
        local entry = animTable[act]
        if ( entry ) then
            if ( istable(entry) ) then
                newAct = self:ResolveActivity(client, act, entry)
            else
                newAct = entry
            end
        elseif ( act == ACT_MP_JUMP ) then
            newAct = ACT_JUMP
        elseif ( bucket.jumping ) then
            newAct = ACT_GLIDE
        end
    end

    overrideContext.modelClass = bucket.animClass
    overrideContext.holdType = bucket.holdType
    overrideContext.animTable = animTable

    local override = hook.Run("OverrideActivity", client, act, newAct, overrideContext)

    if ( override != nil ) then newAct = override end

    local sequenceOverride
    local translatedActivity = newAct

    if ( isstring(newAct) ) then
        sequenceOverride = self:LookupSequence(client, newAct)
        translatedActivity = client:TranslateWeaponActivity(act)
    elseif ( istable(newAct) ) then
        if ( !clientTable.SeqOverrideTable or lastActivity != act ) then
            local candidate = newAct[math.random(#newAct)]
            if ( isnumber(candidate) and isfunction(client.SelectWeightedSequence) ) then
                clientTable.SeqOverrideTable = client:SelectWeightedSequence(candidate)
            elseif ( isnumber(candidate) ) then
                clientTable.SeqOverrideTable = -1
            else
                clientTable.SeqOverrideTable = self:LookupSequence(client, candidate)
            end
        end

        sequenceOverride = clientTable.SeqOverrideTable
        translatedActivity = client:TranslateWeaponActivity(act)
    end

    if ( sequenceOverride != nil and sequenceOverride >= 0 ) then
        clientTable.CalcSeqOverride = sequenceOverride
    else
        sequenceOverride = nil
    end

    newAct = translatedActivity

    if ( lastActivity != act ) then
        clientTable.LastActivity = act
    end

    if ( bMain ) then
        bucket.translatedActivity = act
        bucket.translatedResult = newAct
        bucket.translatedSequence = sequenceOverride
    end

    return newAct
end

-- ---------------------------------------------------------------------------
-- Psalm.animation:UpdateAnimation
-- ---------------------------------------------------------------------------

local HELD_POSE_PARAMETERS = { "move_x", "move_y", "move_yaw", "aim_yaw", "aim_pitch", "body_yaw", "spine_yaw", "head_yaw", "head_pitch" }

--- Holds a player on an externally driven sequence for one animation frame. The cycle is written every frame instead of advanced by playback rate, so every realm and every observer computes the same frame from the same clock, and the body yaw is pinned so looking around never turns a seated or lying body.
---@realm shared
---@param client Player Player being animated.
---@param cycle? number Cycle to hold, 0 to 1. Defaults to 0.
---@param yaw? number World yaw to pin the body to, or nil to leave render angles to the engine.
function Psalm.animation:ApplyHeldPose(client, cycle, yaw)
    client:SetPlaybackRate(0)
    client:SetCycle(isnumber(cycle) and cycle or 0)

    if ( isnumber(yaw) ) then
        client:SetRenderAngles(Angle(0, yaw, 0))
    end

    for i = 1, #HELD_POSE_PARAMETERS do
        client:SetPoseParameter(HELD_POSE_PARAMETERS[i], 0)
    end
end

--- `UpdateAnimation` delegate. Drives playback rate (via velocity / sequence ground speed) and writes vehicle pose params client-side.
---@realm shared
---@param client Player Player being animated.
---@param velocity Vector Player velocity this frame.
---@param maxSeqGroundSpeed number Max ground speed of the current sequence.
function Psalm.animation:UpdateAnimation(client, velocity, maxSeqGroundSpeed)
    local poseSequence, poseCycle, poseYaw = resolvePose(client, client:GetTable(), POSE_ASKER_UPDATE)
    if ( isnumber(poseSequence) ) then
        self:ApplyHeldPose(client, poseCycle, poseYaw)
        return true
    end

    if ( client:ResolveForcedSequence() ) then
        client:SetPlaybackRate(1)
        return true
    end

    local len = velocity:Length()
    local movement = 1.0
    if ( len > 0.2 and isnumber(maxSeqGroundSpeed) and maxSeqGroundSpeed > 0 ) then
        movement = ( len / maxSeqGroundSpeed )
    end

    local rate = math.min(movement, 2)
    if ( client:WaterLevel() >= 2 ) then
        rate = math.max(rate, 0.5)
    elseif ( !client:IsOnGround() and len >= 1000 ) then
        rate = 0.1
    end

    client:SetPlaybackRate(rate)

    if ( client:InVehicle() ) then
        local vehicle = client:GetVehicle()
        if ( IsValid(vehicle) ) then
            local vel = vehicle:GetVelocity()
            local fwd = vehicle:GetUp()
            local dp = fwd:Dot(vector_up)
            client:SetPoseParameter("vertical_velocity", ( dp < 0 and dp or 0 ) + fwd:Dot(vel) * 0.005)

            local steer = vehicle:GetPoseParameter("vehicle_steer")
            steer = steer * 2 - 1
            if ( vehicle:GetClass() == "prop_vehicle_prisoner_pod" ) then
                steer = 0
                local aimVec = client:GetAimVector()
                local aimYaw = deg(atan2(aimVec.y, aimVec.x))
                client:SetPoseParameter("aim_yaw", normalizeAngle(aimYaw - vehicle:GetAngles().y - 90))
            end

            client:SetPoseParameter("vehicle_steer", steer)
        end
    end
end

-- ---------------------------------------------------------------------------
-- Psalm.animation:DoAnimationEvent
-- ---------------------------------------------------------------------------

--- `DoAnimationEvent` delegate. Maps engine `PLAYERANIMEVENT_*` into gestures from the active table's scalar `shoot`/`reload` keys; falls through to the engine for the rest.
---@realm shared
---@param client Player Player the event fired for.
---@param event number `PLAYERANIMEVENT_*` constant.
---@param data number Event-specific data passed by the engine.
---@return number|nil result `ACT_*` result for the engine, or nil to ignore the event.
function Psalm.animation:DoAnimationEvent(client, event, data)
    local clientTable = client:GetTable()
    if ( !clientTable.Psalm or !clientTable.Psalm.animations ) then return end

    local animTable = self:GetActiveTable(client)

    if ( event == PLAYERANIMEVENT_ATTACK_PRIMARY ) then
        if ( !animTable ) then return end

        local desired = animTable.shoot or ACT_MP_ATTACK_STAND_PRIMARYFIRE
        if ( client:IsFlagSet(FL_ANIMDUCKING) ) then
            desired = animTable.shoot_crouch or animTable.shoot or ACT_MP_ATTACK_CROUCH_PRIMARYFIRE
        end

        if ( istable(desired) ) then
            desired = desired[math.random(#desired)]
        end

        local translated = hook.Run("TranslateEvent", client, event, data, desired)
        if ( translated ) then desired = translated end

        self:PlayGesture(client, GESTURE_SLOT_ATTACK_AND_RELOAD, desired)
        return ACT_INVALID

    elseif ( event == PLAYERANIMEVENT_ATTACK_SECONDARY ) then
        return ACT_INVALID

    elseif ( event == PLAYERANIMEVENT_RELOAD ) then
        if ( !animTable ) then return end

        local desired = animTable.reload or ACT_MP_RELOAD_STAND
        if ( client:IsFlagSet(FL_ANIMDUCKING) ) then
            desired = animTable.reload_crouch or animTable.reload or ACT_MP_RELOAD_CROUCH
        end

        if ( istable(desired) ) then
            desired = desired[math.random(#desired)]
        end

        local translated = hook.Run("TranslateEvent", client, event, data, desired)
        if ( translated ) then desired = translated end

        self:PlayGesture(client, GESTURE_SLOT_ATTACK_AND_RELOAD, desired)
        return ACT_INVALID

    elseif ( event == PLAYERANIMEVENT_JUMP ) then
        clientTable.Psalm.jumping = true
        clientTable.Psalm.firstJumpFrame = true
        clientTable.Psalm.jumpStart = CurTime()
        client:AnimRestartMainSequence()
        return ACT_INVALID

    elseif ( event == PLAYERANIMEVENT_CANCEL_RELOAD ) then
        client:AnimResetGestureSlot(GESTURE_SLOT_ATTACK_AND_RELOAD)
        return ACT_INVALID
    end
end

-- ---------------------------------------------------------------------------
-- Psalm.animation:OnEntityTakeDamage
-- ---------------------------------------------------------------------------

--- `EntityTakeDamage` delegate. Plays a flinch gesture from the active class's `flinch` table for the player's last hitgroup.
---@realm shared
---@param ent Entity Entity that took damage (only players are handled).
function Psalm.animation:OnEntityTakeDamage(ent)
    if ( !Psalm.Util:IsValidPlayer(ent) ) then return end

    local clientTable = ent:GetTable()
    if ( !clientTable.Psalm or !clientTable.Psalm.animations ) then return end

    local class = clientTable.Psalm.animClass or self:GetModelClass(ent:GetModel())
    local gesture = self:GetFlinchGesture(class, ent:LastHitGroup())
    if ( !gesture ) then return end

    self:PlayGesture(ent, GESTURE_SLOT_FLINCH, gesture)
end

-- ---------------------------------------------------------------------------
-- Engine-event forwarders.
-- ---------------------------------------------------------------------------

hook.Add("CalcMainActivity", "Psalm.animation.CalcMainActivity", function(client, velocity)
    return Psalm.animation:CalcMainActivity(client, velocity)
end)

hook.Add("UpdateAnimation", "Psalm.animation.UpdateAnimation", function(client, velocity, maxSeqGroundSpeed)
    return Psalm.animation:UpdateAnimation(client, velocity, maxSeqGroundSpeed)
end)

hook.Add("TranslateActivity", "Psalm.animation.TranslateActivity", function(client, act)
    return Psalm.animation:TranslateActivity(client, act)
end)

hook.Add("DoAnimationEvent", "Psalm.animation.DoAnimationEvent", function(client, event, data)
    return Psalm.animation:DoAnimationEvent(client, event, data)
end)

hook.Add("EntityTakeDamage", "Psalm.animation.EntityTakeDamage", function(ent)
    Psalm.animation:OnEntityTakeDamage(ent)
end)

-- ---------------------------------------------------------------------------
-- Weapon-raise enforcement.
-- ---------------------------------------------------------------------------

-- Block primary/secondary fire (Mouse1/Mouse2) while the weapon is lowered, and feed the presses to the double-tap raise. Both live in `Psalm.animation:BlockLoweredFire` (src/services/animation/sh_keybind.lua) because the tap tracker has to read the keys before this same pass strips them.
hook.Add("StartCommand", "Psalm.animation.raiseFirePrevent", function(client, cmd)
    Psalm.animation:BlockLoweredFire(client, cmd)
end)
