const SpellList: { [key: string]: number } = {
    abaddon_death_coil: 0.8,
    abaddon_aphotic_shield: 0.8,

    abyssal_underlord_firestorm: 0.5,
    abyssal_underlord_pit_of_malice: 0.5,
    abyssal_underlord_dark_portal: 0.9,

    alchemist_acid_spray: 0.6,
    alchemist_unstable_concoction: 0.8,
    alchemist_berserk_potion: 0.8,
    alchemist_chemical_rage: 0.9,

    ancient_apparition_cold_feet: 0.7,
    ancient_apparition_ice_vortex: 0.6,
    ancient_apparition_chilling_touch: 1,
    ancient_apparition_ice_blast: 0.3,

    antimage_blink: 0.5,
    antimage_counterspell: 0.8,
    antimage_counterspell_ally: 0.9,
    antimage_mana_overload: 1,
    antimage_mana_void: 0.5,

    arc_warden_flux: 0.6,
    arc_warden_magnetic_field: 0.9,
    arc_warden_spark_wraith: 0.9,
    arc_warden_tempest_double: 1,

    axe_berserkers_call: 1,
    axe_battle_hunger: 0.8,
    axe_culling_blade: 0.2,

    bane_enfeeble: 0.5,
    bane_brain_sap: 0.5,
    bane_nightmare: 0.2,
    bane_fiends_grip: 0,

    batrider_sticky_napalm: 1,
    batrider_flamebreak: 0.9,
    batrider_firefly: 0.9,
    batrider_flaming_lasso: 0.1,

    beastmaster_wild_axes: 0.4,
    beastmaster_summon_razorback: 1, // 7.42: renamed from call_of_the_wild_razorback
    beastmaster_summon_raptor: 1, // 7.42: renamed from call_of_the_wild_raptor
    beastmaster_summon_thunderhide: 1,
    beastmaster_primal_roar: 0,

    bloodseeker_bloodrage: 1,
    bloodseeker_blood_bath: 0.9,
    bloodseeker_blood_mist: 1,
    bloodseeker_rupture: 0.3,

    bounty_hunter_shuriken_toss: 0.7,
    bounty_hunter_wind_walk: 0.5,
    bounty_hunter_wind_walk_ally: 0.6,
    bounty_hunter_track: 1,

    brewmaster_thunder_clap: 0.7,
    brewmaster_cinder_brew: 0.7,
    brewmaster_drunken_brawler: 1,
    brewmaster_primal_companion: 1,
    brewmaster_primal_split: 1,

    bristleback_viscous_nasal_goo: 0.6,
    bristleback_quill_spray: 1,
    bristleback_bristleback: 0.9,
    bristleback_hairball: 0.5,

    broodmother_insatiable_hunger: 0.8,
    broodmother_spin_web: 1,
    broodmother_silken_bola: 0.5,
    broodmother_sticky_snare: 1,
    broodmother_spawn_spiderlings: 1,

    centaur_hoof_stomp: 0.7,
    centaur_double_edge: 1,
    centaur_work_horse: 0.2,
    centaur_mount: 1,
    centaur_stampede: 0.1,

    chaos_knight_chaos_bolt: 0.4,
    chaos_knight_reality_rift: 0.8,
    chaos_knight_armageddon: 0.7,
    chaos_knight_phantasm: 1,

    chen_penitence: 0.1,
    chen_holy_persuasion: 1,
    chen_divine_favor: 0.1,
    chen_zealot: 1,
    chen_hand_of_god: 0.2,

    clinkz_strafe: 0.8,
    clinkz_tar_bomb: 0.9,
    clinkz_death_pact: 0.9,
    clinkz_burning_barrage: 0.9,
    clinkz_burning_army: 0.9,
    clinkz_wind_walk: 0.7,

    rattletrap_battery_assault: 0.9,
    rattletrap_power_cogs: 0.9,
    rattletrap_rocket_flare: 0.8,
    rattletrap_jetpack: 0.4,
    rattletrap_overclocking: 0.8,
    rattletrap_hookshot: 0.4,

    crystal_maiden_crystal_nova: 0.6,
    crystal_maiden_frostbite: 0.5,
    crystal_maiden_crystal_clone: 1,
    crystal_maiden_freezing_field: 0.1,

    jakiro_liquid_ice: 1,
    jakiro_macropyre: 0.3,
    undying_bite: 0.5,
    weaver_time_lapse_ally: 0.6,

    dark_seer_wall_of_replica: 0.2,
    disruptor_static_storm: 0.1,
    doom_bringer_doom: 0.1,
    earthshaker_echo_slam: 0.1,
    enigma_black_hole: 0,
    faceless_void_chronosphere: 0.1,
    invoker_tornado: 0.3,
    lina_laguna_blade: 0.2,
    lion_finger_of_death: 0.2,
    magnataur_reverse_polarity: 0,
    mars_arena_of_blood: 0.2,
    necrolyte_reapers_scythe: 0.1,
    phoenix_supernova: 0.1,
    puck_dream_coil: 0.1,
    sandking_epicenter: 0.2,
    tidehunter_ravage: 0,
    treant_overgrowth: 0.1,
    warlock_rain_of_chaos: 0.1,
    winter_wyvern_winters_curse: 0.1,

    bex_cosmic_horrors: 0.5,
    bex_eldritch_grasp: 0.4,
    bex_shriek: 0.4,
    bex_howling_mass: 0.1,
    bex_engorge: 0.2,
    bex_tendril: 0.3,

    rubick_empty1: 1,
    rubick_empty2: 1,
};

export function GetSpellReplaceWeight(ability: string): number {
    return SpellList[ability] ?? 1;
}
