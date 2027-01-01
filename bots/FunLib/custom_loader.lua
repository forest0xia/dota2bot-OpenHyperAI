local Customize = nil
function LoadCustomize()
	if Customize then return Customize end
	local sDir, tSet = "game/Customize/general", nil
	local status, _ = xpcall(function() tSet = require( sDir ) end, function( err )
		-- No game/Customize copy is the normal case; only report real errors (e.g. a syntax error).
		if not string.find(tostring(err), "module '"..sDir.."' not found", 1, true) then print( '[WARN] When loading customized file: '..tostring(err) ) end
	end )
	if status and tSet then
		Customize = tSet
	else
		if GetScriptDirectory() == 'bots' then Customize = require('bots.Customize.general')
		else Customize = require( GetScriptDirectory()..'/Customize/general' ) end
	end
	return Customize
end
return LoadCustomize()
