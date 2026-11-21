-- ============================================================================
-- mode_side_shop_generic.lua (Slot 6: BOT_MODE_SIDE_SHOP)
-- NOTE: Verified in Dota 2 Patch 7.42 telemetry (0 / 8,888 ticks across 4 matches)
-- that Dota 2 no longer invokes Slot 6 (`mode_side_shop_generic.lua`) since Side
-- Shops were removed. All Tormentor logic now lives in `FunLib/aba_tormentor.lua`
-- and is driven every tick from `mode_outpost_generic.lua` (Slot 26).
-- ============================================================================

function GetDesire()
	return BOT_MODE_DESIRE_NONE
end

function Think()
end
