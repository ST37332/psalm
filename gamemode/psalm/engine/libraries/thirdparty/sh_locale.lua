-- local cvarLanguage = CreateConVar( "ps_language", "en", { FCVAR_REPLICATED, FCVAR_ARCHIVE, FCVAR_SERVER_CAN_EXECUTE }, "Sets the language of the server (en/fr/ru)" )

Psalm.Langs = Psalm.Langs or {}

local LANG = Psalm.Langs

Psalm.CurrentLangsTable = {} -- TODO: actually fill this

local CURRENT_LANGUAGE = "en"

local starttime = SysTime()

local time = (SysTime()-starttime)*1000
Psalm.Print:OK( string.format("Loading language : %s, %.2fms", CURRENT_LANGUAGE, time) )

function Psalm.RegisterLang( sLanguage, sLangID, sText )
	LANG[ sLanguage ] = LANG[ sLanguage ] or {}
	LANG[ sLanguage ][ sLangID ] = sText
end

function Psalm.RegisterLangs( sLanguage, _tLangs )
	for sLangID, sText in pairs( _tLangs ) do
		Psalm.RegisterLang( sLanguage, sLangID, sText )
	end
end

function Psalm.GetLang( sIdentifier, ... )
	if not sIdentifier then return end

	local sLang = ( LANG[ CURRENT_LANGUAGE ] or {} )[ sIdentifier ] or sIdentifier

	local sStr = ( ... and string.format( sLang, ... ) or sLang )
	return sStr
end

function Psalm.LocaleBuilder( sLanguage, bSetFEnv )
	local tData = {}
	local tDataReverse = {}

	local tLang = LANG[ sLanguage ] or {}
	LANG[ sLanguage ] = tLang

	local tMeta
	tMeta = {
		__index = function( self, sSubCategory )
			local sID = string.format( "%s%s.", tDataReverse[ self ] or "", sSubCategory )
			if tData[ sID ] then return tData[ sID ] end

			local tNewCategory = setmetatable( {}, tMeta )
			tDataReverse[ tNewCategory ] = sID
			tData[ sID ] = tNewCategory

			return tNewCategory
		end,
		__newindex = function( self, sKey, sValue )
			local sID = string.format( "%s%s", tDataReverse[ self ] or "", sKey )
			tLang[ sID ] = sValue
		end
	}

	hook.Run( "Psalm.Locale.NewLocale", sLanguage, tLang )
	local tBuilder = setmetatable( {}, tMeta )

	if bSetFEnv then setfenv( 2, tBuilder ) end

	return tBuilder
end

LANG[ "en" ] = {}
local tFallbackMeta = { __index = LANG[ "en" ] }
hook.Add( "Psalm.Locale.NewLocale", "Psalm.Locale.SetupEnglishFallback", function( sLanguage, tLang )
	if sLanguage ~= "en" then
		setmetatable( tLang, tFallbackMeta )
	end
end )

setmetatable( Psalm.CurrentLangsTable, {
	__index = function( self, k )
		local sStr = Psalm.GetLang( k )
		self[k] = sStr
		return sStr
	end
} )

local function updateLangTable( sNewLocale )
	CURRENT_LANGUAGE = sNewLocale
	Psalm.Print:Success( "Changed gamemode language to \"" .. sNewLocale .. "\"" )

	table.Empty( Psalm.CurrentLangsTable )
end

Psalm.SetLanguage = updateLangTable

-- updateLangTable( CURRENT_LANGUAGE )

-- cvars.AddChangeCallback( "ps_language", function( cvar, sOldValue, sNewValue )
-- 	updateLangTable( "en" )
-- end )

-- hook.Add( "Psalm._Kernel.PostFullLoad", "Psalm.LangAssignment", function()
-- 	updateLangTable( "en" )
-- end )

-- hook.Add( "Psalm._Kernel.ModuleConfigLoaded", "Psalm.LangAssignment", function( sModuleDir )
-- 	if sModuleDir == "_locale" then
-- 		updateLangTable( "en" )
-- 	end
-- end )

-- Shorthand for Psalm.GetLang
L = Psalm.GetLang
