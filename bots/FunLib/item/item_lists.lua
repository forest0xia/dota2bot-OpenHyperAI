local ItemLists = {}

local tSpecifiedItemIndex = {

	["item_tpscroll"] = true,
	["item_travel_boots"] = true,
	["item_travel_boots_2"] = true,
	["item_blink"] = true,
	["item_black_king_bar"] = true,
	["item_manta"] = true,
	["item_force_staff"] = true,

}

local sNeedDebugItemList =
{
	"item_mango_tree",
--	"item_iron_talon",
	"item_arcane_ring",
	"item_royal_jelly",
	"item_trusty_shovel",
	"item_clumsy_net",
	"item_essence_ring",
	"item_repair_kit",
	"item_greater_faerie_fire",
--	"item_spider_legs",
	"item_flicker",
	"item_ninja_gear",
	"item_illusionsts_cape",
	"item_havoc_hammer",
	"item_minotaur_horn",
	"item_force_boots",
	"item_woodland_striders",
	"item_fallen_sky",
	"item_ex_machina",

	"item_abyssal_blade",
	"item_ancient_janggo",
--	"item_arcane_boots",
	"item_armlet",
--	"item_bfury",
	"item_black_king_bar",
	"item_blade_mail",
	"item_blink",
	"item_bloodstone",
	"item_bloodthorn",
	"item_bottle",
--	"item_clarity",
	"item_crimson_guard",
	"item_cyclone",
	"item_dagon",
	"item_dagon_2",
	"item_dagon_3",
	"item_dagon_4",
	"item_dagon_5",
	"item_diffusal_blade",
	"item_enchanted_mango",
	"item_ethereal_blade",
--	"item_faerie_fire",
	"item_flask",
	"item_force_staff",
	"item_ghost",
	"item_glimmer_cape",
	"item_guardian_greaves",
--	"item_hand_of_midas",
	"item_heavens_halberd",
	"item_helm_of_the_dominator",
--	"item_hood_of_defiance",
	"item_hurricane_pike",
	"item_invis_sword",
	"item_lotus_orb",
--	"item_magic_stick",
--	"item_magic_wand",
	"item_manta",
--	"item_mask_of_madness",
--	"item_medallion_of_courage", -- removed from game
	"item_mekansm",
	"item_meteor_hammer",
	"item_mjollnir",
	"item_moon_shard",
	"item_necronomicon",
	"item_necronomicon_2",
	"item_necronomicon_3",
	"item_nullifier",
	"item_orchid",
--	"item_phase_boots",
	"item_pipe",
--	"item_power_treads",
--	"item_quelling_blade",
	"item_refresher",
	"item_refresher_shard",
--	"item_ring_of_basilius",
	"item_rod_of_atos",
	"item_satanic",
--	"item_shadow_amulet",
	"item_sheepstick",
	"item_shivas_guard",
	"item_silver_edge",
	"item_solar_crest",
	"item_sphere",
	"item_spirit_vessel",
--	"item_tango",
--	"item_tango_single",
	"item_tome_of_knowledge",
	"item_tpscroll",
--	"item_travel_boots",
--	"item_travel_boots_2",
	"item_urn_of_shadows",
	"item_veil_of_discord",
}

local tDebugItemList = {}
for _, sItemName in pairs( sNeedDebugItemList )
do
	tDebugItemList[sItemName] = true
end

ItemLists['sBasicItems'] = {
	'item_aegis',
	'item_boots_of_elves',
	'item_belt_of_strength',
	'item_blade_of_alacrity',
	'item_blades_of_attack',
	'item_blight_stone',
	'item_blink',
	'item_boots',
	'item_bottle',
	'item_branches',
	'item_broadsword',
	'item_chainmail',
	'item_cheese',
	'item_circlet',
	'item_clarity',
	'item_claymore',
	'item_cloak',
	'item_crown',
	'item_demon_edge',
	'item_diadem',
	'item_dust',
	'item_eagle',
	'item_enchanted_mango',
	'item_energy_booster',
	'item_faerie_fire',
	'item_flask',
	'item_gauntlets',
	'item_gem',
	'item_ghost',
	'item_gloves',
	'item_helm_of_iron_will',
	'item_holy_locket',
	'item_hyperstone',
	'item_infused_raindrop',
--	'item_javelin', -- removed from game in 7.42
	'item_lifesteal',
	'item_magic_stick',
	'item_mantle',
	'item_mithril_hammer',
	'item_mystic_staff',
	'item_ogre_axe',
	'item_orb_of_frost',
	'item_orb_of_venom',
	'item_platemail',
	'item_point_booster',
	'item_quarterstaff',
	'item_quelling_blade',
	'item_reaver',
	'item_refresher_shard',
	'item_ring_of_health',
	'item_ring_of_protection',
	'item_ring_of_regen',
	'item_ring_of_tarrasque',
	'item_robe',
	'item_relic',
	'item_sobi_mask',
	'item_shadow_amulet',
	'item_slippers',
	'item_smoke_of_deceit',
	'item_staff_of_wizardry',
	'item_stout_shield',
	'item_talisman_of_evasion',
	'item_tango',
	'item_tango_single',
	'item_tiara_of_selemene',
	'item_tome_of_knowledge',
	'item_tpscroll',
	'item_ultimate_orb',
	'item_vitality_booster',
	'item_void_stone',
	'item_wind_lace',
	'item_ward_observer',
	'item_ward_sentry',
	'item_blitz_knuckles', --闪电指套
	'item_voodoo_mask', --巫毒面具
	'item_fluffy_hat', --毛毛帽
	'item_blood_grenade',
	'item_wizard_hat',
	'item_chasm_stone',
	'item_splintmail',
	'item_shawl',
}

ItemLists['sSeniorItems'] = {

	'item_arcane_boots',
	'item_bloodslinger',
	'item_buckler',
	'item_basher',
	'item_dagon',
	'item_dagon_2',
	'item_dagon_3',
	'item_dagon_4',
	'item_dragon_lance',
	'item_force_staff',
	'item_headdress',
--	'item_hood_of_defiance', -- removed from game
	'item_invis_sword',
	'item_kaya',
	'item_lesser_crit',
	'item_maelstrom',
--	'item_medallion_of_courage', -- removed from game
	'item_mekansm',
--	'item_necronomicon', -- removed from game
--	'item_necronomicon_2', -- removed from game
	'item_essence_distiller',
	'item_specialists_array',
	'item_oblivion_staff',
	'item_orb_of_corrosion',
	'item_pavise',
	'item_pers',
	'item_phylactery',
	'item_ring_of_basilius',
	'item_sange',
	'item_soul_booster',
	'item_travel_boots',
	'item_urn_of_shadows',
	'item_vanguard',
	'item_yasha',
	
	'item_rod_of_atos',
	'item_blink',
	'item_cyclone',
	'item_helm_of_the_dominator',

}

ItemLists['sTopItems'] = {

	'item_clarity',
	'item_tango',
	'item_flask',
	'item_faerie_fire',
	'item_enchanted_mango',
	'item_infused_raindrop',
	'item_blood_grenade',

	'item_abyssal_blade',
	'item_aether_lens',
	'item_armlet',
	'item_assault',
	'item_ancient_janggo',
	'item_aeon_disk',
	'item_bfury',
	'item_black_king_bar',
	'item_blade_mail',
	'item_bloodstone',
	'item_bloodthorn',
	'item_bottle',
	'item_bracer',
	'item_butterfly',
	'item_crimson_guard',
	'item_dagon_5',
	'item_desolator',
	'item_diffusal_blade',
	'item_echo_sabre',
	'item_ethereal_blade',
	'item_gem',
	'item_glimmer_cape',
	'item_guardian_greaves',
	'item_greater_crit',
	'item_hand_of_midas',
	'item_heart',
	'item_heavens_halberd',
	'item_hurricane_pike',
	'item_holy_locket',
	'item_kaya_and_sange',
	'item_lotus_orb',
	'item_manta',
	'item_mask_of_madness',
	'item_mjollnir',
	'item_monkey_king_bar',
	'item_moon_shard',
	'item_meteor_hammer',
--	'item_necronomicon_3', -- removed from game
	'item_null_talisman',
	'item_nullifier',
	'item_orb_of_frost',
	'item_phase_boots',
	'item_pipe',
	'item_power_treads',
	'item_radiance',
	'item_rapier',
	'item_refresher',
	'item_sange_and_yasha',
	'item_satanic',
	'item_sheepstick',
	'item_sphere',
	'item_shivas_guard',
	'item_silver_edge',
	'item_solar_crest',
	'item_soul_ring',
	'item_skadi',
	'item_spirit_vessel',
	'item_tpscroll',
	'item_tranquil_boots',
	'item_travel_boots_2',
	'item_veil_of_discord',
	'item_vladmir',
	'item_wraith_band',
	'item_yasha_and_kaya',
	
--	'item_revenants_brooch', -- moved to Tier 3 neutral in 7.42
	'item_boots_of_bearing',
--	'item_wraith_pact', -- removed from game

	'item_arcane_blink',
	'item_overwhelming_blink',
	'item_swift_blink',
	'item_devastator',
	'item_disperser',
	'item_falcon_blade',
	'item_gungir',
	'item_harpoon',
	'item_mage_slayer',
	'item_octarine_core',
	'item_orchid',
	'item_wind_waker',
	'item_witch_blade',

	'item_essence_distiller',
	'item_specialists_array',
	'item_hydras_breath',
	'item_consecrated_wraps',
	'item_crellas_crozier',

	-- 7.42 new shop items
	'item_berserkers_sabatons',
	'item_caduceus',
	'item_ristuls_devotion',
	'item_skypiercer',
	'item_starforge',
}

local tTopItemList = {}
for _, sItem in pairs( ItemLists['sTopItems'] )
do
	tTopItemList[sItem] = true
end

ItemLists['tEarlyItem'] = {
	 'item_clarity',
	 'item_faerie_fire',
	 'item_tango',
	 'item_flask',
	 'item_infused_raindrop',
	 -- 'item_magic_stick',
	 -- 'item_orb_of_frost',
	 'item_bracer',
	 'item_wraith_band',
	 'item_null_talisman',
	 'item_bottle',
	 'item_soul_ring',
	 -- 'item_magic_wand',
	 -- 'item_ancient_janggo',
	 'item_refresher_shard',
	 'item_cheese',
	 'item_blood_grenade',
	 'item_branches',
	 'item_gauntlets',
	 'item_slippers',
	 'item_circlet',
	 'item_mantle',
}

ItemLists['tEarlyConsumableItem'] = {
	 'item_clarity',
	 'item_faerie_fire',
	 'item_tango',
	 'item_enchanted_mango',
	 'item_flask',
	 'item_infused_raindrop',
	 'item_magic_stick',
	 'item_quelling_blade', -- for bf.
	 'item_branches',
	 -- 'item_magic_wand',
	 'item_blood_grenade',
	 'item_gauntlets',
	 'item_slippers',
	 'item_circlet',
	 'item_mantle',
	 'item_magic_wand',
	 'item_recipe_magic_wand',
	 'item_magic_stick',
	 'item_smoke_of_deceit'
	--  'item_dust',
	--  'item_ward_sentry',
	--  'item_ward_observer',
}

ItemLists['tEarlyBoots'] = {
	'item_boots',
	'item_phase_boots',
	'item_power_treads',
	'item_tranquil_boots',
	'item_arcane_boots'
}

ItemLists['sCanNotSwitchItems'] = {
		'item_aegis',
		'item_rapier',
		'item_roshans_banner',
		'item_refresher_shard',
		'item_cheese',
		'item_bloodstone',
		'item_gem',
		'item_moon_shard',
		'item_black_king_bar', -- prevent keep swapping with critical items in other settings
		-- 'item_ward_sentry', -- prevent keep swapping with critical items in other settings
		'item_famango',            -- Healing Lotus: ally-castable, higher value than wand
		'item_great_famango',      -- Great Healing Lotus
		'item_greater_famango',    -- Greater Healing Lotus: very valuable for supports
}

ItemLists['sSellList'] = {
	"item_black_king_bar",
	"item_quelling_blade",

	"item_ultimate_scepter",
	"item_magic_wand",

	"item_cyclone",
	"item_magic_wand",

	"item_shivas_guard",
	'item_magic_wand',

	"item_lotus_orb",
	"item_quelling_blade",

	"item_assault",
	"item_magic_wand",

	"item_assault",
	"item_quelling_blade",

	"item_assault",
	"item_orb_of_corrosion",

	"item_travel_boots",
	"item_magic_wand",

	"item_travel_boots",
	"item_phase_boots",

	"item_travel_boots_2",
	"item_phase_boots",

	"item_travel_boots",
	"item_arcane_boots",

	"item_assault",
	"item_ancient_janggo",

	"item_vladmir",
	"item_magic_wand",

	"item_solar_crest",
	"item_pavise",

	"item_boots_of_bearing",
	"item_ancient_janggo",

	"item_spirit_vessel",
	"item_urn_of_shadows",

	"item_magic_wand",
	"item_recipe_magic_wand",
}

local tCanNotSwitchItemList = {}
for _, sItem in pairs( ItemLists['sCanNotSwitchItems'] )
do
	tCanNotSwitchItemList[sItem] = true
end


local sConsumableList = {

	'item_clarity',
	'item_tango',
	'item_flask',
	'item_faerie_fire',
	'item_enchanted_mango',
	'item_infused_raindrop',
	'item_blood_grenade',

	'item_mango_tree',
	'item_royal_jelly',
	'item_greater_faerie_fire',
	"item_repair_kit",

	'item_cheese',
	'item_refresher_shard',
	'item_aegis',

}
local tConsumableItemList = {}
for _, sItem in pairs( sConsumableList )
do
	tConsumableItemList[sItem] = true
end

local sNotSellItemList = {
	'item_abyssal_blade',
	'item_assault',
	'item_black_king_bar',
	'item_bloodstone',
	'item_bloodthorn',
	'item_butterfly',
	'item_bfury',
	'item_cheese',
	'item_crimson_guard',
	'item_pipe',
	'item_dust',
	'item_gem',
	'item_greater_crit',
	'item_guardian_greaves',
	'item_heart',
	'item_heavens_halberd',
	'item_hyperstone',
	'item_manta',
	'item_hurricane_pike',
	'item_mjollnir',
	'item_nullifier',
	'item_octarine_core',
	'item_radiance',
	'item_rapier',
	'item_refresher',
	'item_refresher_shard',
	'item_satanic',
	'item_sheepstick',
	'item_shivas_guard',
	'item_silver_edge',
	'item_skadi',
	'item_sphere',
	'item_ultimate_scepter',
	'item_travel_boots',
	'item_travel_boots_2',
	'item_ward_observer',
}
local tNotSellItemList = {}
for _, sItem in pairs( sNotSellItemList )
do
	tNotSellItemList[sItem] = true
end



local tSmallItemList = {

	['item_tpscroll'] = 1,
	['item_flask'] = 1,
	['item_enchanted_mango'] = 1,

}

local tNeutralItemLevelList = {
	-- Tier 1
	["item_chipped_vest"] = 1,
	["item_ash_legion_shield"] = 1,
	["item_possessed_mask"] = 1,
	["item_dormant_curio"] = 1,
	["item_red_ledger"] = 1,
	["item_weighted_dice"] = 1,
	["item_polliwog_charm"] = 1,
	["item_seeds_of_serenity"] = 1,
	["item_foragers_kit"] = 1,
	["item_kobold_cup"] = 1,
	["item_stonefeather_satchel"] = 1,
	["item_pogo_stick"] = 1,
	-- Tier 2
	["item_psychic_headband"] = 2,
	["item_safety_bubble"] = 2,
	["item_metamorphic_mandible"] = 2,
	["item_jidi_pollen_bag"] = 2,
	["item_brick"] = 2,
	["item_crippling_crossbow"] = 2,
	["item_imp_claw"] = 2,
	["item_gunpowder_gauntlets"] = 2,
	["item_defiant_shell"] = 2,
	["item_partisans_brand"] = 2,
	["item_spellslinger"] = 2,
	["item_mana_draught"] = 2,
	-- Tier 3
	["item_prophets_pendulum"] = 3,
	["item_dandelion_amulet"] = 3,
	["item_idol_of_screeauk"] = 3,
	["item_balmhook"] = 3,
	["item_rattlecage"] = 3,
	["item_stormcrafter"] = 3,
	["item_enchanters_bauble"] = 3,
	["item_ceremonial_robe"] = 3,
	["item_harmonizer"] = 3,
	["item_vile_phial"] = 3,
	["item_serrated_shiv"] = 3,
	["item_revenants_brooch"] = 3,
	-- Tier 4
	["item_fallen_sky"] = 4,
	["item_flicker"] = 4,
	["item_minotaur_horn"] = 4,
	["item_mind_breaker"] = 4,
	["item_divine_regalia"] = 4,
	["item_heavy_blade"] = 4,
	["item_helm_of_the_hivemind"] = 4,
	["item_dezun_bloodrite"] = 4,
	["item_conjurers_catalyst"] = 4,
	["item_giants_ring"] = 4,
	["item_demonicon"] = 4,
	["item_riftshadow_prism"] = 4,
}

ItemLists.tSpecifiedItemIndex = tSpecifiedItemIndex
ItemLists.tDebugItemList = tDebugItemList
ItemLists.tTopItemList = tTopItemList
ItemLists.tCanNotSwitchItemList = tCanNotSwitchItemList
ItemLists.tConsumableItemList = tConsumableItemList
ItemLists.tNotSellItemList = tNotSellItemList
ItemLists.tSmallItemList = tSmallItemList
ItemLists.tNeutralItemLevelList = tNeutralItemLevelList

return ItemLists
