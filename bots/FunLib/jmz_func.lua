local J = {}

local bDebugMode = ( 1 == 10 )

local RadiantFountain = Vector( -6619, -6336, 384 )
local DireFountain = Vector( 6710, 6160, 384 )
local RadiantTormentorLoc = Vector(7744, -6208, 64)
local DireTormentorLoc = Vector(-7680, 6336, 128)

local constants = {
	bDebugMode = bDebugMode,
	RadiantFountain = RadiantFountain,
	DireFountain = DireFountain,
	RadiantTormentorLoc = RadiantTormentorLoc,
	DireTormentorLoc = DireTormentorLoc,
}

J.Site = require( GetScriptDirectory()..'/FunLib/aba_site' )
J.Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
J.Buff = require( GetScriptDirectory()..'/FunLib/aba_buff' )
J.Role = require( GetScriptDirectory()..'/FunLib/aba_role' )
J.Skill = require( GetScriptDirectory()..'/FunLib/aba_skill' )
J.Chat = require( GetScriptDirectory()..'/FunLib/aba_chat' )
J.Utils = require( GetScriptDirectory()..'/FunLib/utils' )
J.Customize = require(GetScriptDirectory()..'/FunLib/custom_loader')

local modules = {
	require( GetScriptDirectory()..'/FunLib/jmz/hero_init' ),
	require( GetScriptDirectory()..'/FunLib/jmz/cast_checks' ),
	require( GetScriptDirectory()..'/FunLib/jmz/modifiers' ),
	require( GetScriptDirectory()..'/FunLib/jmz/units' ),
	require( GetScriptDirectory()..'/FunLib/jmz/combat_math' ),
	require( GetScriptDirectory()..'/FunLib/jmz/geometry' ),
	require( GetScriptDirectory()..'/FunLib/jmz/modes_items' ),
}

for _, mod in ipairs( modules ) do
	mod.attach( J, constants )
end

return J
