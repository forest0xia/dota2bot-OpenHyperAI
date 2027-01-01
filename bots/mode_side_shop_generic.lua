-- Side shops are gone, and since the 2025-11-10 game update this mode doesn't appear to
-- be evaluated anymore. The Tormentor logic that used to live here is now in
-- mode_assemble_with_humans_generic.lua (see J.IsDoingTormentor).
function GetDesire()
	return BOT_MODE_DESIRE_NONE
end
