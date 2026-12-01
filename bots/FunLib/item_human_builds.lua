-- Item builds taken from strong human games: they win over the Stratz meta
-- build (FunLib/item_meta_data.lua, generated - don't edit that one by
-- hand). [hero][pos] = buy list in order.
return {
	-- OpenDota 9098399818: Terrorblade pos 1, 761 GPM, 13.4 last hits/min,
	-- hard lane. Farm items first (Falcon 4:22, Treads 8:28, Yasha 14:08,
	-- Shard 15:11, Maelstrom 19:44, Mjollnir 22:32, Manta 25:26, Skadi 29:50),
	-- BKB only at 34:50, Satanic 38:47.
	npc_dota_hero_terrorblade = {
		[1] = { 'item_quelling_blade', 'item_tango', 'item_branches', 'item_magic_wand', 'item_falcon_blade',
			'item_power_treads', 'item_yasha', 'item_aghanims_shard', 'item_maelstrom', 'item_mjollnir',
			'item_manta', 'item_skadi', 'item_black_king_bar', 'item_satanic', 'item_butterfly' },
		-- OpenDota 9098557365: Terrorblade offlane, 641 last hits, 200 neutrals,
		-- 13k tower damage. Treads 7:34, Shard 15:00, Dragon Lance 21:28, S&Y
		-- 24:38, Hurricane Pike 28:13, MKB 36:02, BKB 40:13, Satanic 46:51.
		-- 9098641220 (718 GPM) and 9098678691 (816 GPM, 20k tower damage):
		-- Dragon Lance 13:41-21:28, Shard, S&Y, Pike, Skadi 28:45-33:25.
		-- The user's own Terrorblade games (406 on OpenDota, November replays
		-- 9099329871, 9098399818, 9109051899, 9109617304, 9109183530,
		-- 9110488609): Bracer, Stick, Treads, Yasha, Shard by ~15 min (Demon
		-- Zeal is the farm item), Manta (S&Y against area illusion clear -
		-- item_strategy tb_counters), Vladmir's, Skadi, BKB after the damage,
		-- Satanic, Aghanim. Branches against PL, Drow, Axe, PA/Riki in
		-- item_strategy (tb_counters). Not Silver Edge, Butterfly, Hydra's
		-- Breath or Heart.
		[3] = { 'item_quelling_blade', 'item_tango', 'item_branches', 'item_bracer', 'item_magic_wand', 'item_power_treads',
			'item_yasha', 'item_aghanims_shard', 'item_manta', 'item_vladmir', 'item_skadi',
			'item_black_king_bar', 'item_satanic', 'item_ultimate_scepter' },
	},
	-- OpenDota 9098678691: Zeus mid, 20-4-14, 573 GPM, 83% kill participation.
	-- Bottle, Null, Arcane 8:33, Phylactery 14:09, Kaya 20:30, Shard 23:31,
	-- Aghanim 30:49, Y&K 33:11, Caduceus 35:37.
	npc_dota_hero_zuus = {
		[2] = { 'item_tango', 'item_branches', 'item_faerie_fire', 'item_bottle', 'item_magic_wand', 'item_null_talisman',
			'item_arcane_boots', 'item_phylactery', 'item_kaya', 'item_aghanims_shard', 'item_ultimate_scepter',
			'item_yasha_and_kaya', 'item_caduceus', 'item_ultimate_scepter_2' },
	},
	-- OpenDota 9098557365: Spectre pos 1, 602 GPM, 282 neutrals (38 ancients),
	-- 19-4. Battle Fury, not Radiance: Treads 6:45, BFury 17:02, Manta 25:31,
	-- Skadi 36:23, Abyssal 46:09, Shard 47:13, Aghanim 57:28.
	npc_dota_hero_spectre = {
		[1] = { 'item_quelling_blade', 'item_tango', 'item_branches', 'item_wraith_band', 'item_power_treads',
			'item_magic_wand', 'item_bfury', 'item_manta', 'item_skadi', 'item_abyssal_blade',
			'item_aghanims_shard', 'item_ultimate_scepter_2' },
	},
}
