local PLAYER = FindMetaTable('Player')

-- ---------------------------------------------------------------------------
-- Animation: weapon raise and forced sequence state are server-authoritative and replicated through psalm.sync.
-- ---------------------------------------------------------------------------

--- Returns whether `weapon` (or the active weapon when omitted) is forced to stay raised: either listed in `PSALM_CONFIG_RAISE_ALWAYS` by class or flagged with `SWEP.AlwaysRaised`. Forced weapons draw raised and can't be lowered.
---@realm shared
---@param weapon? Weapon Weapon to test; defaults to the player's active weapon.
---@return boolean bForced
function PLAYER:IsWeaponRaiseForced(weapon)
    weapon = weapon or self:GetActiveWeapon()
    if ( !IsValid(weapon) ) then return false end
    if ( weapon.AlwaysRaised ) then return true end

    return PSALM_CONFIG_RAISE_ALWAYS[weapon:GetClass()] == true
end

--- Returns whether the player's weapon is currently raised. Weapons forced raised (see `IsWeaponRaiseForced`) always read true; otherwise the stored syncvar decides, defaulting to false until `SetWeaponRaised` has been called.
---@realm shared
---@return boolean
function PLAYER:IsWeaponRaised()
    if ( self:IsWeaponRaiseForced() ) then return true end

    return self:GetSyncVar("weaponRaised", false) == true
end

--- Sets the player's weapon-raised state. Server only: broadcasts via the syncvar system so all clients animate the player consistently. Fires `OnWeaponRaisedChanged(client, bRaised)`.
---@realm server
---@param bRaised boolean
function PLAYER:SetWeaponRaised(bRaised)
    if ( CLIENT ) then return end

    bRaised = ( bRaised == true )
    if ( self:IsWeaponRaised() == bRaised ) then return end

    self:SetSyncVar("weaponRaised", bRaised)
    hook.Run("OnWeaponRaisedChanged", self, bRaised)
end

--- Toggles raise state. Server only.
---@realm server
function PLAYER:ToggleWeaponRaised()
    if ( CLIENT ) then return end

    self:SetWeaponRaised(!self:IsWeaponRaised())
end

--- Throttled, liveness-gated request to flip the weapon-raised state. Server only. Routed through by the hold-reload keybind, the `psalm_toggleraised` concommand, and the `/toggleraise` chat command so a key spammer (or the hold keybind ticking every frame) can't desync the syncvar. No-ops while dead, without a loaded character, holding a forced-raised weapon, while the schema reports the player as restrained, or inside the per-player cooldown window.
---@realm server
---@return boolean toggled True when the raise state was flipped, false when gated by liveness, a forced-raised weapon, a restraint, or cooldown.
function PLAYER:RequestRaiseToggle()
    if ( CLIENT ) then return false end
    if ( !self:Alive() or !self:GetCharacter() ) then return false end
    if ( self:IsWeaponRaiseForced() ) then return false end
    if ( hook.Run("IsPlayerRestrained", self) == true ) then return false end

    local clientTable = self:GetTable()
    clientTable.Psalm = clientTable.Psalm or {}

    local now = CurTime()
    if ( now < ( clientTable.Psalm.nextRaiseToggle or 0 ) ) then return false end

    clientTable.Psalm.nextRaiseToggle = now + PSALM_CONFIG_RAISE_TOGGLE_COOLDOWN
    self:ToggleWeaponRaised()

    return true
end

--- Convenience accessor for the canonical hold type (post-translator).
---@realm shared
---@return string
function PLAYER:GetHoldType()
    return Psalm.animation:GetHoldType(self)
end

--- Forces a replicated model sequence, cancelling the previous sequence first and optionally freezing movement until it ends.
---@realm server
---@param sequence string Sequence name on the player's current model.
---@param callback? function Invoked when the sequence ends or is cancelled.
---@param duration? number Seconds before auto-leave. Defaults to the sequence duration, with a 5s fallback for zero-length sequences.
---@param bNoFreeze? boolean When true the player keeps their current movetype.
---@return number duration Resolved duration in seconds, or 0 when rejected or superseded by a cancellation callback.
function PLAYER:ForceSequence(sequence, callback, duration, bNoFreeze)
    if ( CLIENT ) then return 0 end
    if ( !self:Alive() ) then return 0 end
    if ( self:GetMoveType() != MOVETYPE_WALK or !self:OnGround() ) then return 0 end
    if ( self:IsRagdolled() ) then return 0 end
    if ( !isstring(sequence) or sequence == "" ) then return 0 end

    local seqId = self:LookupSequence(sequence)
    if ( seqId == -1 ) then
        Psalm.Print:Debug("ForceSequence: sequence '" .. sequence .. "' missing on " .. tostring(self:GetModel()))
        return 0
    end

    if ( !isnumber(duration) or duration != duration or duration == math.huge or duration <= 0 ) then
        local seqDuration = self:SequenceDuration(seqId)
        duration = ( seqDuration > 0 ) and seqDuration or 5
    end

    local clientTable = self:GetTable()
    clientTable.Psalm = clientTable.Psalm or {}
    local model = self:GetModel()
    self:LeaveSequence()
    if ( !IsValid(self) or !self:Alive() or clientTable.Psalm.forcedSequence ) then return 0 end
    if ( self:GetModel() != model ) then return 0 end

    local prevMoveType = self:GetMoveType()

    clientTable.Psalm.forcedSequence = {
        name = sequence,
        id = seqId,
        model = self:GetModel(),
        startedAt = CurTime(),
        callback = callback,
        endsAt = CurTime() + duration,
        previousMoveType = prevMoveType,
        bFroze = !bNoFreeze,
    }

    self:SetLocalVelocity(vector_origin)
    self:ResetSequence(seqId)
    self:SetCycle(0)
    self:SetPlaybackRate(1)

    if ( !bNoFreeze ) then
        self:SetMoveType(MOVETYPE_NONE)
    end

    local state = clientTable.Psalm.forcedSequence
    self:SetSyncVar("forcedSequence", {
        id = state.id,
        model = state.model,
        startedAt = state.startedAt,
        endsAt = state.endsAt,
    })

    self:CreateTimer("forcedSequence", duration, 1, function(client)
        client:LeaveSequence()
    end)

    hook.Run("PlayerEnterSequence", self, sequence, duration, !bNoFreeze)

    return duration
end

--- Cancels any active forced sequence, restores the previous movetype, and runs the original callback. Safe to call when no sequence is active. Server only.
---@realm server
function PLAYER:LeaveSequence()
    if ( CLIENT ) then return end

    local clientTable = self:GetTable()
    local bucket = clientTable.Psalm
    local state = bucket and bucket.forcedSequence
    if ( !state ) then return end

    bucket.forcedSequence = nil
    self:RemoveTimer("forcedSequence")
    self:SetSyncVar("forcedSequence", nil)
    self:AnimRestartMainSequence()

    if ( state.bFroze and state.previousMoveType != nil and self:GetMoveType() == MOVETYPE_NONE ) then
        self:SetMoveType(state.previousMoveType)
    end

    hook.Run("PlayerLeaveSequence", self)

    if ( isfunction(state.callback) ) then
        local ok, err = pcall(state.callback, self)
        if ( !ok ) then
            Psalm.Print:Error("LeaveSequence callback errored: " .. tostring(err))
        end
    end
end

--- Returns the active forced sequence ID (or nil) for the animation hooks. Auto-leaves the sequence if it has expired.
---@realm shared
---@return number|nil
function PLAYER:ResolveForcedSequence()
    local clientTable = self:GetTable()
    local bucket = clientTable.Psalm
    local state = SERVER and bucket and bucket.forcedSequence or CLIENT and self:GetSyncVar("forcedSequence")
    if ( !state ) then return nil end

    if ( CurTime() >= state.endsAt or self:GetModel() != state.model or !self:Alive() ) then
        if ( SERVER ) then
            self:LeaveSequence()
        end

        return nil
    end

    if ( CLIENT and clientTable.PsalmForcedSequence != state ) then
        clientTable.PsalmForcedSequence = state
        self:ResetSequence(state.id)
        local duration = self:SequenceDuration(state.id)
        self:SetCycle(duration > 0 and math.Clamp(( CurTime() - state.startedAt ) / duration, 0, 1) or 0)
    end

    return state.id
end