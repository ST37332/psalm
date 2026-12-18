---@diagnostic disable: undefined-global, lowercase-global

--- Per-player synchronized variables.
-- Server holds the authoritative copy; changes are pushed to the owning
-- client with reliable net messages.
--
--   self:SetSyncVar( "weaponRaised", true )   -- server
--   self:GetSyncVar( "weaponRaised", false )  -- shared
--
---@module Psalm.SyncVars

Psalm = Psalm or {}
Psalm.SyncVars = Psalm.SyncVars or {}

local SyncVars = Psalm.SyncVars
local Print    = Psalm.Print

if not Print then
	MsgN( "[Psalm.SyncVars] Psalm.Print not found - logging disabled" )
	Print = {
		Info    = function() end,
		Debug   = function() end,
		Trace   = function() end,
		Warning = function() end,
		Error   = function() end,
		Success = function() end,
		Is      = function() return false end,
	}
end

SyncVars.version = "1.0.0"
SyncVars.enabled = true

local NET_SET       = "Psalm.SyncVar.Set"
local NET_SET_ALL   = "Psalm.SyncVar.SetAll"
local NET_CLEAR     = "Psalm.SyncVar.Clear"
local NET_CLEAR_ALL = "Psalm.SyncVar.ClearAll"
local NET_REQUEST   = "Psalm.SyncVar.Request"

--=======================================================================================
-- Utils
--=======================================================================================

----@internal
local function caller( skip )
	local info = debug.getinfo( ( skip or 1 ) + 1, "Sl" )
	if not info then return "?" end
	return string.format( "%s:%d", info.short_src or "?", info.currentline or 0 )
end

----@internal
local function describePlayer( ply )
	if not IsValid( ply ) then return "<invalid>" end
	if ply:IsBot() then return string.format( "%s (Bot#%d)", ply:Nick(), ply:EntIndex() ) end
	return string.format( "%s (%s)", ply:Nick(), ply:SteamID() )
end

----@internal Returns the per-player storage table, optionally creating it.
local function store( ply, create )
	if not IsValid( ply ) then return nil end
	local t = ply:GetTable()
	if not t then return nil end
	if not t.Psalm then
		if not create then return nil end
		t.Psalm = {}
	end
	if not t.Psalm.syncVars and create then
		t.Psalm.syncVars = {}
	end
	return t.Psalm.syncVars
end

----@internal Trace-level formatted log, cheap when trace is filtered out.
local function logTrace( fmt, ... )
	if SyncVars.enabled and Print:Is("debug") then
		Print:Debug( string.format( fmt, ... ) )
	end
end

local PLAYER = FindMetaTable( "Player" )

--=======================================================================================
-- Shared API
--=======================================================================================

--- Returns the value of `name`, or `default` when unset.
---@realm shared
---@string name
---@param[opt] default
function PLAYER:GetSyncVar( name, default )
	local s = store( self, false )
	local value = s and s[name]
	if value == nil then value = default end

	if SyncVars.enabled and Print:Is("debug") then
		logTrace( "[SyncVar] GET %s[%s] -> %s (default=%s) @ %s",
			describePlayer( self ), tostring( name ), tostring( value ),
			tostring( default ), caller( 2 ) )
	end

	return value
end

----@realm shared
---@string name
---@return boolean
function PLAYER:HasSyncVar( name )
	local s = store( self, false )
	return s ~= nil and s[name] ~= nil
end

--- Returns a shallow copy of every sync var on this player.
---@realm shared
---@return table
function PLAYER:GetSyncVars()
	local s = store( self, false )
	local out = {}
	if s then for k, v in pairs( s ) do out[k] = v end end
	return out
end

--- Toggles the module at runtime.
---@realm shared
---@bool b
function SyncVars.SetEnabled( b )
	SyncVars.enabled = not not b
	Print:Info( "[SyncVar] enabled = " .. tostring( SyncVars.enabled ) )
end

----@realm shared
---@return boolean
function SyncVars.IsEnabled() return SyncVars.enabled end

--- Pretty-print a player's sync vars to the console.
---@realm shared
---@param Player ply
function SyncVars.Dump( ply )
	local s = store( ply, false ) or {}
	Print:Header( "SyncVar Dump: " .. describePlayer( ply ) )
	for k, v in pairs( s ) do
		Print:Info( string.format( "  %-24s = %s", k, tostring( v ) ) )
	end
end

--=======================================================================================
-- Server
--=======================================================================================

if SERVER then
	for _, name in ipairs( { NET_SET, NET_SET_ALL, NET_CLEAR, NET_CLEAR_ALL, NET_REQUEST } ) do
		util.AddNetworkString( name )
	end

	----@internal Sends a single var to the owning client.
	function PLAYER:SendSyncVar( name, value )
		if not IsValid( self ) then return end
		net.Start( NET_SET )
			net.WriteString( name )
			net.WriteType( value )
		net.Send( self )
	end

	--- Authoritative write.
	-- Passing `nil` behaves like `:ClearSyncVar(name)`.
	---@realm server
	---@string name
	---@param value Any net-serializable value.
	---@return boolean
	function PLAYER:SetSyncVar( name, value )
		if not SyncVars.enabled then
			Print:Warning( string.format( "[SyncVar] SET ignored (disabled) %s[%s] @ %s",
				describePlayer( self ), tostring( name ), caller( 2 ) ) )
			return false
		end

		if not isstring( name ) or name == "" then
			Print:Error( "[SyncVar] SET invalid name: " .. tostring( name ) .. " @ " .. caller( 2 ) )
			return false
		end

		if not IsValid( self ) then
			Print:Error( "[SyncVar] SET invalid target player @ " .. caller( 2 ) )
			return false
		end

		if value == nil then
			return self:ClearSyncVar( name )
		end

		local s = store( self, true )
		if not s then return false end

		local old = s[name]
		if old == value then
			if Print:Is("debug") then
				logTrace( "[SyncVar] SET %s[%s] = %s (unchanged) @ %s",
					describePlayer( self ), name, tostring( value ), caller( 2 ) )
			end
			return true
		end

		s[name] = value

		if Print:Is("info") then
			Print:Info( string.format( "[SyncVar] SET %s[%s] = %s (was %s) @ %s",
				describePlayer( self ), name, tostring( value ), tostring( old ), caller( 2 ) ) )
		end

		self:SendSyncVar( name, value )
		hook.Run( "SyncVarChanged", self, name, value, old, false )
		return true
	end

	--- Removes one var from both realms.
	---@realm server
	---@string name
	---@return boolean Did anything change?
	function PLAYER:ClearSyncVar( name )
		local s = store( self, false )
		if not s or s[name] == nil then return false end

		local old = s[name]
		s[name] = nil

		if Print:Is("info") then
			Print:Info( string.format( "[SyncVar] CLEAR %s[%s] (was %s) @ %s",
				describePlayer( self ), name, tostring( old ), caller( 2 ) ) )
		end

		net.Start( NET_CLEAR )
			net.WriteString( name )
		net.Send( self )

		hook.Run( "SyncVarChanged", self, name, nil, old, true )
		return true
	end

	--- Wipes every sync var.
	---@realm server
	function PLAYER:ClearAllSyncVars()
		local s = store( self, false )
		if not s then return end

		local t = self:GetTable()
		t.Psalm.syncVars = {}

		if Print:Is("info") then
			Print:Info( string.format( "[SyncVar] CLEAR ALL %s (%d vars) @ %s",
				describePlayer( self ), table.Count( s ), caller( 2 ) ) )
		end

		net.Start( NET_CLEAR_ALL )
		net.Send( self )

		hook.Run( "SyncVarCleared", self )
	end

	--- Pushes the full state to this player's client.
	---@realm server
	function PLAYER:SyncAllSyncVars()
		if not IsValid( self ) then return end

		local s = store( self, false ) or {}

		net.Start( NET_SET_ALL )
			net.WriteTable( s )
		net.Send( self )

		if Print:Is("info") then
			Print:Info( string.format( "[SyncVar] SYNC ALL -> %s (%d vars)",
				describePlayer( self ), table.Count( s ) ) )
		end
	end

	-- Client asks for a full snapshot once it finishes loading.
	net.Receive( NET_REQUEST, function( _, ply )
		if not IsValid( ply ) then return end
		if Print:Is("debug") then
			Print:Debug( "[SyncVar] Request from " .. describePlayer( ply ) )
		end
		ply:SyncAllSyncVars()
	end )

	-- Safety net: resend on initial spawn in case the request was missed.
	hook.Add( "PlayerInitialSpawn", "Psalm.SyncVars.AutoSync", function( ply )
		timer.Simple( 1.5, function()
			if not IsValid( ply ) then return end
			ply:SyncAllSyncVars()
		end )
	end )
end

--=======================================================================================
-- Client
--=======================================================================================

if CLIENT then
	----@internal
	local function localStore()
		local ply = LocalPlayer()
		if not IsValid( ply ) then return nil, nil end
		return ply, store( ply, true )
	end

	net.Receive( NET_SET, function()
		local name  = net.ReadString()
		local value = net.ReadType()

		local ply, s = localStore()
		if not s then return end

		local old = s[name]
		s[name] = value

		if Print:Is("debug") then
			Print:Debug( string.format( "[SyncVar] CLIENT SET %s[%s] = %s (was %s)",
				describePlayer( ply ), name, tostring( value ), tostring( old ) ) )
		end

		hook.Run( "SyncVarChanged", ply, name, value, old, false )
	end )

	net.Receive( NET_SET_ALL, function()
		local tbl = net.ReadTable() or {}
		local ply = LocalPlayer()
		if not IsValid( ply ) then return end

		local t = ply:GetTable()
		t.Psalm = t.Psalm or {}
		t.Psalm.syncVars = tbl

		if Print:Is("info") then
			Print:Info( string.format( "[SyncVar] CLIENT SYNC ALL: %d vars", table.Count( tbl ) ) )
		end
		hook.Run( "SyncVarsReady", ply )
	end )

	net.Receive( NET_CLEAR, function()
		local name = net.ReadString()

		local ply, s = localStore()
		if not s then return end

		local old = s[name]
		s[name] = nil

		if Print:Is("debug") then
			Print:Debug( string.format( "[SyncVar] CLIENT CLEAR %s[%s] (was %s)",
				describePlayer( ply ), name, tostring( old ) ) )
		end

		hook.Run( "SyncVarChanged", ply, name, nil, old, true )
	end )

	net.Receive( NET_CLEAR_ALL, function()
		local ply = LocalPlayer()
		if not IsValid( ply ) then return end

		local t = ply:GetTable()
		t.Psalm = t.Psalm or {}
		t.Psalm.syncVars = {}

		Print:Debug( "[SyncVar] CLIENT CLEAR ALL" )
		hook.Run( "SyncVarCleared", ply )
	end )

	-- Request the initial snapshot once the map/entities are ready.
	hook.Add( "InitPostEntity", "Psalm.SyncVars.Request", function()
		timer.Simple( 0.5, function()
			if not IsValid( LocalPlayer() ) then return end
			net.Start( NET_REQUEST )
			net.SendToServer()
			Print:Info( "[SyncVar] CLIENT requested initial sync" )
		end )
	end )
end

Print:Success( "[Psalm.SyncVars] Loaded v" .. SyncVars.version .. " (" .. ( SERVER and "server" or "client" ) .. ")" )