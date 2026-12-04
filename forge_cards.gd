extends RefCounted

const SET_NAME := "The Sleepless Forges"
const SANCTUM_DECK := "Golem Sanctum"
const PRISM_DECK := "Prismwork Assembly"
const WORKSHOP_DECK := "Atamarr’s Workshop"
const ARRAY := "forge_singularity_array"
const RELAY := "forge_inner_sea_relay"
const SALVAGE := "forge_aetherium_salvage"
const MAUL := "forge_sanctum_maul"
const REFIT := "forge_kaytin_refit"
const INFUSED_GEAR := "aetherium_infused_gear"
const ATAMARR_AEGIS := "atamarrs_aetherium_aegis"
const LARGE_CORE := "large_aetherium_power_core"
const CONSTRUCTION := "gear_knight_construction"

const CARDS := {
	REFIT: ["Kaytin’s Refit", "red", "sorcery", 2, 0],
	CONSTRUCTION: ["Gear Knight Construction", "blue", "sorcery", 2, 0],
	INFUSED_GEAR: ["Aetherium-infused Gear", "colorless", "artifact", 1, 1, 0, ""],
	ATAMARR_AEGIS: ["Atamarr’s Aetherium Aegis", "colorless", "artifact", 3, 0, 2, ""],
	LARGE_CORE: ["Large Aetherium Power Core", "colorless", "artifact", 3, 0, 1, ""],
	ARRAY: ["New Singularity Array", "colorless", "artifact", 6, 0, 0, ""],
	RELAY: ["Inner Sea Aetherium Relay", "blue", "town", "Landmark"],
	SALVAGE: ["Recover the Aetherium", "blue", "sorcery", 5, 2],
	"forge_iron_rivets": ["Iron Rivet Kit", "colorless", "artifact", 1, 0, 1, ""],
	"forge_kierien_spear": ["Kierien Patrol Spear", "colorless", "artifact", 2, 1, 0, "Reach"],
	"forge_pyreal_ram": ["Pyreal Forge Ram", "colorless", "artifact", 3, 2, 0, "Trample"],
	MAUL: ["Sanctum Maul", "colorless", "artifact", 5, 2, 1, "First Strike"],
	"forge_obsidian_cage": ["Obsidian Core Housing", "colorless", "artifact", 2, 0, 2, ""],
	"forge_deepforge_treads": ["Deepforge Treads", "colorless", "artifact", 2, 0, 0, "Haste"],
	"forge_copper_vambrace": ["Copper Cog Vambrace", "colorless", "artifact", 2, 0, 1, "Watchful"],
	"forge_sentinel_lens": ["Kierien Lift Harness", "colorless", "artifact", 3, 1, 0, "Flying"],
	"forge_singularity_etcher": ["Singularity Etching Blade", "colorless", "artifact", 3, 0, 0, "Deathtouch"],
	"forge_platinum_signet": ["Platinum Seal", "colorless", "artifact", 4, 1, 2, ""],
	"forge_gear_tooth": ["Iron Blade Spur", "colorless", "artifact", 2, 1, 0, "First Strike"],
	"forge_elysari_chisel": ["Yalaini Stone Chisel", "colorless", "artifact", 1, 1, 0, ""],
	"forge_imprinting_mote": ["Imprinting Mote", "colorless", "artifact", 2, 0, 0, ""],
	"forge_aetherium_reservoir": ["Aetherium Reservoir", "colorless", "artifact", 3, 0, 0, ""],
	"forge_menhir_calibrator": ["Menhir Calibrator", "colorless", "artifact", 2, 0, 0, ""],
	"forge_scrap_crucible": ["Pyreal Scrap Crucible", "colorless", "artifact", 3, 0, 0, ""],
	"forge_sanctum_runner": ["Sanctum Runner", "colorless", "unit", 3, 2, 2, "Haste"],
	"forge_pyreal_guard": ["Pyreal Foundry Guardian", "colorless", "unit", 4, 2, 5, "Watchful"],
	"forge_golem_frame": ["Sanctum Colossus", "colorless", "unit", 6, 5, 5, "Trample"],
	"forge_knight_courier": ["Aetherium Courier", "colorless", "unit", 3, 2, 3, ""],
	"forge_mote_keeper": ["Imprinting Mote Keeper", "colorless", "unit", 4, 2, 4, ""],
	"forge_burial_golem": ["Burial Ground Reclaimer", "colorless", "unit", 3, 2, 3, ""],
	"forge_copper_observer": ["Copper Cog Lookout", "colorless", "unit", 2, 1, 3, "Reach"],
	"forge_aetherium_warden": ["Aetherium Gate Warden", "colorless", "unit", 4, 3, 5, ""],
	"sparring_golem": ["Sparring Golem", "colorless", "unit", 0, 0, 1, ""],
	"wood_golem": ["Wood Golem", "colorless", "unit", 0, 1, 1, ""],
	"small_obsidian_golem": ["Small Obsidian Golem", "colorless", "unit", 0, 0, 1, ""],
	"copper_cog_craftsmaster": ["Copper Cog Craftsmaster", "colorless", "unit", 2, 1, 2, ""],
	"invading_copper_cog_squire": ["Invading Copper Cog Squire", "colorless", "unit", 1, 1, 2, ""],
	"invading_iron_blade_phalanx": ["Invading Iron Blade Phalanx", "colorless", "unit", 2, 1, 2, "Reach"],
	"forge_aun_oath": ["Oath of Timaru", "green", "enchantment", 3, 0],
	"forge_lugian_bastion": ["Linvak Stone Discipline", "green", "enchantment", 2, 0],
	"forge_mire_canopy": ["Green Mire Canopy", "green", "enchantment", 2, 0],
	"forge_gear_foundation": ["Kierien Watch Rotation", "blue", "enchantment", 3, 0],
	"forge_virindi_lattice": ["Quiddity Relay Lattice", "blue", "enchantment", 3, 0],
	"forge_shadow_muster": ["Tou-Tou Muster", "red", "enchantment", 3, 0],
	"forge_tusker_drums": ["Drums of Aphus Lassel", "red", "enchantment", 3, 0],
	"forge_dericost_vigil": ["Dericost's Long Vigil", "violet", "enchantment", 3, 0],
	"forge_hollow_directive": ["Aerbax's Hollow Directive", "violet", "enchantment", 2, 0],
	"forge_falatacot_covenant": ["Falatacot Blood Covenant", "violet", "enchantment", 3, 0],
	"forge_stasis_lattice": ["Kierien Stasis Lattice", "blue", "sorcery", 1, 0],
	"forge_unseat_core": ["Unseat the Core", "blue", "sorcery", 2, 0],
	"forge_fracture": ["Fracture the Housing", "red", "sorcery", 3, 1],
	"forge_unmake": ["Return to the Earth", "green", "sorcery", 3, 2],
	"forge_unravel": ["Unravel the Inscription", "violet", "sorcery", 3, 0],
	"forge_node_echo": ["Echo of the Obsidian Node", "violet", "sorcery", 2, 0],
	"forge_temper_line": ["Temper the Front Line", "green", "sorcery", 3, 2],
	"forge_shadow_courier": ["Tou-Tou Shadow Courier", "red", "unit", 2, 2, 1, "Haste"],
	"forge_shadow_bulwark": ["Tou-Tou Shadow Bulwark", "red", "unit", 3, 3, 3, "First Strike"],
	"forge_timaru_channeler": ["Timaru Menhir Keeper", "green", "unit", 2, 1, 2, ""],
	"forge_mire_venom": ["Mire Grievver Stalker", "green", "unit", 2, 1, 2, "Venom 1"],
	"forge_hollow_iron": ["Black Iron Hollow Minion", "violet", "unit", 3, 2, 4, "Trample"],
	"forge_dericost_watcher": ["Dericost Skywatcher", "violet", "unit", 2, 1, 3, "Reach"],
}

const ASSEMBLY := ["forge_sanctum_runner", "forge_pyreal_guard", "forge_golem_frame", "invading_iron_blade_phalanx", MAUL, SALVAGE]
const ARTIFACT_SUMMONS := [
	"forge_sanctum_runner", "forge_pyreal_guard", "forge_golem_frame", "forge_knight_courier",
	"forge_mote_keeper", "forge_burial_golem", "forge_copper_observer", "forge_aetherium_warden",
	"sparring_golem", "invading_copper_cog_squire", "invading_iron_blade_phalanx",
	"wood_golem", "small_obsidian_golem", "copper_cog_craftsmaster",
]
const PRISMWORK := ["forge_knight_courier", "forge_aetherium_reservoir", "forge_menhir_calibrator"]
const RELICS := [ARRAY, "forge_imprinting_mote", "forge_aetherium_reservoir", "forge_menhir_calibrator", "forge_scrap_crucible"]
const FIT_COSTS := {"forge_iron_rivets": 0, ATAMARR_AEGIS: 2, LARGE_CORE: 2}
const CORE_EQUIPMENT_TYPES := 3
const FAMILY := {
	"forge_sanctum_runner": "Golem", "forge_pyreal_guard": "Golem",
	"forge_golem_frame": "Golem", "forge_mote_keeper": "Golem", "forge_burial_golem": "Golem",
	"forge_knight_courier": "Gear Knight", "forge_copper_observer": "Gear Knight", "forge_aetherium_warden": "Gear Knight",
	"sparring_golem": "Golem", "invading_copper_cog_squire": "Gear Knight", "invading_iron_blade_phalanx": "Gear Knight",
	"wood_golem": "Golem", "small_obsidian_golem": "Golem", "copper_cog_craftsmaster": "Gear Knight",
	"forge_shadow_courier": "Shadow", "forge_shadow_bulwark": "Shadow",
	"forge_timaru_channeler": "Tumerok", "forge_mire_venom": "Grievver",
	"forge_hollow_iron": "Hollow Minion", "forge_dericost_watcher": "Undead",
}
const ENCHANTMENTS := {
	"forge_aun_oath": ["Tumerok", 1, "Trample"],
	"forge_lugian_bastion": ["Lugian", 0, "Watchful"],
	"forge_mire_canopy": ["Mosswart", 1, "Reach"],
	"forge_gear_foundation": ["Gear Knight", 1, "Watchful"],
	"forge_virindi_lattice": ["Virindi", 0, "Reach"],
	"forge_shadow_muster": ["Shadow", 1, "Haste"],
	"forge_tusker_drums": ["Tusker", 1, "Trample"],
	"forge_dericost_vigil": ["Undead", 1, "Reach"],
	"forge_hollow_directive": ["Hollow Minion", 1, ""],
	"forge_falatacot_covenant": ["Falatacot", 1, "Lifelink"],
}
const SPECIAL_TEXT := {
	REFIT: "Retire a friendly equipped Construct with a printed cost of 2 or less. Put a Sanctum Colossus from your deck into its lane, or draw two cards if none remain. Equipment stays in your artifact row.",
	CONSTRUCTION: "Return the most recent Equipment from your graveyard to your hand. If there’s none, draw a card.",
	INFUSED_GEAR: "The first time this is fitted to a Construct, draw a card.",
	ATAMARR_AEGIS: "When fitted to a summon that already bears another piece of Equipment, give that summon Ward 2.",
	LARGE_CORE: "An equipped Construct gains Twin Blow while it bears at least %d differently named Equipment, including this core." % CORE_EQUIPMENT_TYPES,
	ARRAY: "Both sides’ locations, summons and enchantments are also artifacts while this is in play. Either player can pay a card’s required color with any mana.",
	RELAY: "Tap for 1 blue mana. This location also counts as an artifact.",
	SALVAGE: "Assembly — Draw two cards. Costs 1 less for each artifact you control. Requires at least 1 blue mana.",
	MAUL: "Assembly — Costs 1 less for each artifact you control. The bearer gains +1 attack for each other piece of Equipment fitted to it.",
	"small_obsidian_golem": "On summon, gain Ward 1 if you control another artifact.",
	"copper_cog_craftsmaster": "Tap this ready summon to add 1 green mana instead of attacking.",
	"forge_platinum_signet": "When fitted, give the bearer Ward 2.",
	"forge_imprinting_mote": "When played, Reclaim the most recent friendly artifact in your graveyard that costs 2 mana or less, other than Imprinting Mote.",
	"forge_aetherium_reservoir": "Prismwork — When played, give each friendly Construct Ward equal to the number of different mana colors used to pay for this.",
	"forge_menhir_calibrator": "Prismwork — When played, restore 1 player health and clear 1 poison counter for each different mana color used to pay for this.",
	"forge_scrap_crucible": "At the start of your turn, if you have fitted Equipment, restore 1 health to each friendly Construct.",
	"forge_sanctum_runner": "Assembly — Costs 1 less for each artifact you control.",
	"forge_pyreal_guard": "Assembly — Costs 1 less for each artifact you control.",
	"forge_golem_frame": "Assembly — Costs 1 less for each artifact you control.",
	"invading_iron_blade_phalanx": "Assembly — Costs 1 less for each artifact you control.",
	"forge_knight_courier": "Prismwork — When summoned, gain Ward equal to the number of different mana colors used to pay for this.",
	"forge_mote_keeper": "When summoned, Reclaim the most recent friendly artifact in your graveyard that costs 2 mana or less, other than Imprinting Mote.",
	"forge_burial_golem": "When this falls, Reclaim the most recent friendly artifact in your graveyard that costs 2 mana or less, other than Imprinting Mote.",
	"forge_aetherium_warden": "When summoned, give each equipped friendly Construct Ward 2.",
	"forge_stasis_lattice": "Bind an opposing summon that costs 2 mana or less or has Equipment fitted.",
	"forge_unseat_core": "Return an opposing artifact to its owner’s hand. Detach it first if it is fitted.",
	"forge_fracture": "Destroy an opposing artifact. Deal 1 damage to the opposing player.",
	"forge_unmake": "Destroy an opposing artifact. Restore 2 health to your player.",
	"forge_unravel": "Destroy an opposing artifact or remove an opposing persistent enchantment.",
	"forge_node_echo": "Reclaim the most recent friendly artifact in your graveyard that costs 2 mana or less, other than Imprinting Mote.",
	"forge_temper_line": "Friendly Constructs get +2 attack and Trample until end of turn.",
	"forge_shadow_courier": "When this attacks while equipped, your other Shadows get +1 attack this turn.",
	"forge_timaru_channeler": "Tap this ready summon to add 1 green mana instead of attacking.",
}

# The construction spell depicts the same parts as the Aetherium-infused Gear.
const VISUALS := {
	CONSTRUCTION: INFUSED_GEAR,
	ARRAY: "quiddity_orb", RELAY: "mayoi", SALVAGE: "aetherium_power_core",
	"forge_iron_rivets": "aetherium_power_core", "forge_kierien_spear": "blessed_spear_of_the_mosswart_gods",
	"forge_pyreal_ram": "tusked_axe",
	"forge_obsidian_cage": "heart_of_shadow", "forge_deepforge_treads": "o_yoroi_sandals",
	"forge_copper_vambrace": "o_yoroi_gauntlets", "forge_sentinel_lens": "quiddity_orb",
	"forge_singularity_etcher": "dericost_blade", "forge_platinum_signet": "ben_ten_crystal",
	"forge_gear_tooth": "singularity_staff", "forge_elysari_chisel": "oswald_dagger",
	"forge_imprinting_mote": "aetherium_power_core", "forge_aetherium_reservoir": "aetherium_power_core",
	"forge_menhir_calibrator": "focusing_stone", "forge_scrap_crucible": "heart_of_shadow",
	"forge_sanctum_runner": "sandstone_golem", "forge_pyreal_guard": "magma_golem",
	"forge_golem_frame": "obsidian_golem", "forge_knight_courier": "iron_blade_trooper",
	"forge_mote_keeper": "platinum_golem", "forge_burial_golem": "glacial_golem",
	"forge_copper_observer": "copper_cog_guardian", "forge_aetherium_warden": "kierien_watcher",
	"forge_aun_oath": "aun_pendant", "forge_lugian_bastion": "armor_other",
	"forge_mire_canopy": "mosswart_war_paint", "forge_gear_foundation": "aetherium_power_core",
	"forge_virindi_lattice": "edicts_quiddity", "forge_shadow_muster": "hastening",
	"forge_tusker_drums": "strength_earth", "forge_dericost_vigil": "dericost_tome",
	"forge_hollow_directive": "edicts_quiddity", "forge_falatacot_covenant": "falatacot_crest",
	"forge_stasis_lattice": "belly_of_lead", "forge_unseat_core": "nullify_item_magic",
	"forge_fracture": "flame", "forge_unmake": "strength_earth",
	"forge_unravel": "nullify_creature_magic", "forge_node_echo": "focusing_stone",
	"forge_temper_line": "might_of_the_lugians", "forge_shadow_courier": "shadow_sprite",
	"forge_shadow_bulwark": "shadow_captain", "forge_timaru_channeler": "aun_shaman",
	"forge_mire_venom": "virulent_grievver", "forge_hollow_iron": "hollow_minion",
	"forge_dericost_watcher": "spectral_archer",
}
