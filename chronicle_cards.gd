extends RefCounted

const HEALTH_DRAUGHT := "health_draught"
const DISPEL_POTION := "strong_dispel_potion"
const CHORIZITE := "ground_chorizite"

const CARDS := {
  HEALTH_DRAUGHT: ["Health Draught", "green", "sorcery", 2, 2],
  DISPEL_POTION: ["Strong Dispel Potion", "colorless", "sorcery", 2, 0],
  CHORIZITE: ["Ground Chorizite", "colorless", "artifact", 2, 0, 0, ""],
  "plate_armoredillo": ["Plate Armoredillo", "green", "unit", 5, 3, 8, ""],
  "hoary_mattekar": ["Hoary Mattekar", "green", "unit", 6, 5, 9, "Trample"],
  "dire_champion_monouga": ["Dire Champion Monouga", "green", "unit", 8, 7, 11, "Trample"],
  "adjas_gift": ["Adja’s Gift", "green", "heal", 2, 4],
  "adjas_intervention": ["Adja’s Intervention", "green", "sorcery", 3, 6],
  "piercing_protection_other": ["Piercing Protection Other", "green", "sorcery", 2, 3],
  "burun_ruuk_adherent": ["Burun Ruuk Adherent", "violet", "unit", 1, 0, 3, ""],
  "burun_ruuk_shaman": ["Burun Ruuk Shaman", "violet", "unit", 2, 1, 2, ""],
  "hoshino_fortress": [
    "Hoshino’s Fortress",
    "violet",
    "town",
    "Landmark"
  ],
  "aerbax_citadel": [
    "Aerbax’s Citadel",
    "blue",
    "town",
    "Landmark"
  ],
  "dereth_graveyard": [
    "Graveyard",
    "violet",
    "town",
    "Landmark"
  ],
  "city_neftet": [
    "City of Neftet",
    "red",
    "town",
    "Landmark"
  ],
  "angry_desert_phyntos_swarm": [
    "Angry Desert Phyntos Swarm",
    "red",
    "unit",
    2,
    2,
    1,
    "Haste"
  ],
  "agitated_desert_phyntos_swarm": [
    "Agitated Desert Phyntos Swarm",
    "red",
    "unit",
    3,
    1,
    3,
    "Haste"
  ],
  "mu_miyah_channeller": [
    "Mu-miyah Channeller",
    "red",
    "unit",
    2,
    1,
    3,
    "Haste"
  ],
  "rytheran_legend": [
    "Lord Rytheran",
    "violet",
    "unit",
    4,
    3,
    4,
    ""
  ],
  "aerfalle_legend": [
    "Lady Aerfalle",
    "violet",
    "unit",
    5,
    3,
    5,
    ""
  ],
  "kresovus_legend": [
    "Lord Kresovus",
    "green",
    "unit",
    5,
    4,
    6,
    ""
  ],
  "oolutanga_legend": [
    "Oolutanga, the Tusker King",
    "red",
    "unit",
    6,
    5,
    6,
    "Trample"
  ],
  "mhoire_legend": [
    "Lord Cynreft Mhoire",
    "violet",
    "unit",
    5,
    4,
    5,
    "First Strike"
  ],
  "aerbax_legend": [
    "Aerbax",
    "blue",
    "unit",
    5,
    3,
    6,
    ""
  ],
  "geraine_legend": [
    "Geraine IV",
    "violet",
    "unit",
    6,
    4,
    6,
    ""
  ],
  "brem_legend": [
    "Lord Brem",
    "blue",
    "unit",
    4,
    3,
    5,
    "First Strike"
  ],
  "hoshino_legend": [
    "Hoshino Kei",
    "violet",
    "unit",
    5,
    4,
    5,
    "First Strike"
  ],
  "spectral_archer": [
    "Spectral Archer",
    "violet",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "spectral_blade_adept": [
    "Spectral Blade Adept",
    "violet",
    "unit",
    1,
    1,
    2,
    "First Strike"
  ],
  "spectral_blade_master": [
    "Spectral Blade Master",
    "violet",
    "unit",
    3,
    3,
    4,
    "First Strike"
  ],
  "spectral_bloodmage": [
    "Spectral Bloodmage",
    "violet",
    "unit",
    2,
    1,
    3,
    ""
  ],
  "spectral_bushi": [
    "Spectral Bushi",
    "violet",
    "unit",
    2,
    2,
    2,
    "First Strike"
  ],
  "spectral_claw_adept": [
    "Spectral Claw Adept",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "spectral_claw_master": [
    "Spectral Claw Master",
    "violet",
    "unit",
    3,
    3,
    4,
    "First Strike"
  ],
  "spectral_minion": [
    "Spectral Minion",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "spectral_nanjou_shou_jen": [
    "Spectral Nanjou Shou-jen",
    "violet",
    "unit",
    3,
    3,
    4,
    "First Strike"
  ],
  "spectral_samurai": [
    "Spectral Samurai",
    "violet",
    "unit",
    4,
    4,
    5,
    "First Strike"
  ],
  "samurai_gatekeeper": [
    "Samurai Gatekeeper",
    "violet",
    "unit",
    3,
    3,
    4,
    "First Strike"
  ],
  "claw_master_gatekeeper": [
    "Claw Master Gatekeeper",
    "violet",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "bushi_gatekeeper": [
    "Bushi Gatekeeper",
    "violet",
    "unit",
    4,
    4,
    5,
    "First Strike"
  ],
  "spectral_voidmage": [
    "Spectral Voidmage",
    "violet",
    "unit",
    4,
    3,
    5,
    ""
  ],
  "ronin_hirachi": [
    "Ronin Hirachi",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "spectral_samurai_daimyo": [
    "Spectral Samurai Daimyo",
    "violet",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "spirit_of_bistelle": [
    "Spirit of Bist’elle",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "spectral_handmaiden": [
    "Spectral Handmaiden",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "spectral_nanjou_mihari": [
    "Spectral Nanjou Mihari",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "spectral_nanjou_kaibinn": [
    "Spectral Nanjou Kaibinn",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "spectral_nanjou_keibi": [
    "Spectral Nanjou Keibi",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "spectral_nanjou_zaikan": [
    "Spectral Nanjou Zaikan",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "spectral_sapphire_blade": [
    "Spectral Sapphire Blade",
    "violet",
    "unit",
    4,
    4,
    5,
    "First Strike"
  ],
  "spectral_sapphire_claw": [
    "Spectral Sapphire Claw",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "spectral_sapphire_assassin": [
    "Spectral Sapphire Assassin",
    "violet",
    "unit",
    3,
    3,
    3,
    "Haste"
  ],
  "spectral_emerald_blade": [
    "Spectral Emerald Blade",
    "violet",
    "unit",
    3,
    3,
    4,
    "First Strike"
  ],
  "spectral_emerald_claw": [
    "Spectral Emerald Claw",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "spectral_emerald_assassin": [
    "Spectral Emerald Assassin",
    "violet",
    "unit",
    3,
    3,
    3,
    "Haste"
  ],
  "spectral_ruby_nanjou_shou_jen": [
    "Spectral Ruby Nanjou Shou-jen",
    "violet",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "spectral_ruby_assassin": [
    "Spectral Ruby Assassin",
    "violet",
    "unit",
    3,
    3,
    3,
    "Haste"
  ],
  "spectral_nanjou_master": [
    "Spectral Nanjou Master",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "clay_golem_samurai": [
    "Clay Golem Samurai",
    "blue",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "bronze_golem_samurai": [
    "Bronze Golem Samurai",
    "blue",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "iron_golem_samurai": [
    "Iron Golem Samurai",
    "blue",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "lieutenant_karul": [
    "Lieutenant Karul",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "lady_tairla_mhoire": [
    "Lady Tairla Mhoire",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "mhoire_soldier": [
    "Mhoire Soldier",
    "violet",
    "unit",
    3,
    2,
    5,
    ""
  ],
  "mhoire_lieutenant": [
    "Mhoire Lieutenant",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "shade_of_lord_rytheran": [
    "Shade of Lord Rytheran",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "aerfalles_weakened_apprentice": [
    "Aerfalle’s Weakened Apprentice",
    "violet",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "bloodstone": [
    "Bloodstone",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "gurog_henchman": [
    "Gurog Henchman",
    "red",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "gurog_soldier": [
    "Gurog Soldier",
    "red",
    "unit",
    3,
    2,
    5,
    ""
  ],
  "aerbaxs_apprentice": [
    "Aerbax’s Apprentice",
    "blue",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "filinuvekta_hieromancer": [
    "Filinuvekta Hieromancer",
    "violet",
    "unit",
    2,
    1,
    3,
    ""
  ],
  "lesser_mu_miyah": [
    "Lesser Mu-miyah",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "adolescent_olthoi": [
    "Adolescent Olthoi",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "banderling_raider_guardian": [
    "Banderling Raider Guardian",
    "red",
    "unit",
    2,
    1,
    4,
    "Haste"
  ],
  "emote_test_drudge": [
    "Emote Test Drudge",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "mosswart_feeder": [
    "Mosswart Feeder",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "amploth_lugian": [
    "Amploth Lugian",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "tumerok_worker": [
    "Tumerok Worker",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "mite_digger": [
    "Mite Digger",
    "green",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "female_tusker": [
    "Female Tusker",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "red_phyntos_wasp": [
    "Red Phyntos Wasp",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "mud_golem": [
    "Mud Golem",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "gromnie": [
    "Gromnie",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "reedshark_pup": [
    "Reedshark Pup",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "spiny_armoredillo_pup": [
    "Spiny Armoredillo Pup",
    "red",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "beaten_virindi": [
    "Beaten Virindi",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "shadow_sprite": [
    "Shadow Sprite",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "snowy_mattekar": [
    "Snowy Mattekar",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "se_sclavus": [
    "Se Sclavus",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "outcast_monouga": [
    "Outcast Monouga",
    "green",
    "unit",
    4,
    5,
    5,
    "Trample"
  ],
  "jibrit_zefir": [
    "Jibrit Zefir",
    "red",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "skeleton": [
    "Skeleton",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "gnawer_shrethlet": [
    "Gnawer Shrethlet",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "sallow_moarsman": [
    "Sallow Moarsman",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "grievver_spawn": [
    "Grievver Spawn",
    "green",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "pet_ursuin_cub": [
    "Pet Ursuin Cub",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "hollow_minion": [
    "Hollow Minion",
    "blue",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "mad_star_marionette": [
    "Mad Star Marionette",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "carenzi_sentry": [
    "Carenzi Sentry",
    "green",
    "unit",
    2,
    1,
    4,
    ""
  ],
  "guruk_hatchling": [
    "Guruk Hatchling",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "crazed_fiun": [
    "Crazed Fiun",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "especially_famished_eater": [
    "Especially Famished Eater",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "barbaric_ruschk": [
    "Barbaric Ruschk",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "thieving_thrungus": [
    "Thieving Thrungus",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "viamontian_torturer": [
    "Viamontian Torturer",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "remoran_sand_stalker": [
    "Remoran Sand Stalker",
    "blue",
    "unit",
    3,
    3,
    3,
    "Haste"
  ],
  "small_fledgling_mukkir": [
    "Small Fledgling Mukkir",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "bronze_gauntlet_guardian": [
    "Bronze Gauntlet Guardian",
    "red",
    "unit",
    2,
    1,
    4,
    ""
  ],
  "anekshay": [
    "A’nekshay",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "virindi_adjudicator": [
    "Virindi Adjudicator",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "filinuvekta_exarch": [
    "Filinuvekta Exarch",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "greater_mu_miyah": [
    "Greater Mu-miyah",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "olthoi_gardener": [
    "Olthoi Gardener",
    "green",
    "unit",
    3,
    1,
    2,
    ""
  ],
  "young_banderling": [
    "Young Banderling",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "drudge_prowler": [
    "Drudge Prowler",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "mosswart_baby": [
    "Mosswart Baby",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "lithos_lugian": [
    "Lithos Lugian",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "tumerok_fighter": [
    "Tumerok Fighter",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "mite_scamp": [
    "Mite Scamp",
    "green",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "male_tusker": [
    "Male Tusker",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "red_phyntos_drone": [
    "Red Phyntos Drone",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "elaniwood_golem": [
    "Elaniwood Golem",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "rust_gromnie": [
    "Rust Gromnie",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "reedshark_stripling": [
    "Reedshark Stripling",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "brown_armoredillo_pup": [
    "Brown Armoredillo Pup",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "tamed_virindi": [
    "Tamed Virindi",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "cragstone_spire_shadow": [
    "Cragstone Spire Shadow",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "white_mattekar": [
    "White Mattekar",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "essa_sclavus": [
    "Essa Sclavus",
    "red",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "rough_monouga": [
    "Rough Monouga",
    "green",
    "unit",
    4,
    5,
    5,
    "Trample"
  ],
  "kilif_zefir": [
    "Kilif Zefir",
    "red",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "seared_skeleton": [
    "Seared Skeleton",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "carrion_shrethlet": [
    "Carrion Shrethlet",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "blighted_pallid_moarsman": [
    "Blighted Pallid Moarsman",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "tunnelling_grievver": [
    "Tunnelling Grievver",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "scavenger_ursuin_cub": [
    "Scavenger Ursuin Cub",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "hollow_minion_invader": [
    "Hollow Minion Invader",
    "blue",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "marionette": [
    "Marionette",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "carenzi_burrower": [
    "Carenzi Burrower",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "burun_ruuk_ruffian": [
    "Burun Ruuk Ruffian",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "maddened_fiun": [
    "Maddened Fiun",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "famished_eater": [
    "Famished Eater",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "ruschk_fledgemaster": [
    "Ruschk Fledgemaster",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "baby_thrungus": [
    "Baby Thrungus",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "viamontian_footman": [
    "Viamontian Footman",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "bloodmouth_remoran": [
    "Bloodmouth Remoran",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "mukkir": [
    "Mukkir",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "bronze_gauntlet_trooper": [
    "Bronze Gauntlet Trooper",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "anekshay_temple_guardian": [
    "A’nekshay Temple Guardian",
    "red",
    "unit",
    3,
    2,
    5,
    ""
  ],
  "virindi_artificer": [
    "Virindi Artificer",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "filinuvekta_emissary": [
    "Filinuvekta Emissary",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "horrible_mu_miyah": [
    "Horrible Mu-miyah",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "olthoi_needler": [
    "Olthoi Needler",
    "green",
    "unit",
    2,
    1,
    2,
    ""
  ],
  "banderling_raver": [
    "Banderling Raver",
    "red",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "drudge_slinker": [
    "Drudge Slinker",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "braggart_mosswart": [
    "Braggart Mosswart",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "gigas_lugian": [
    "Gigas Lugian",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "tumerok_scout": [
    "Tumerok Scout",
    "red",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "mite_scion": [
    "Mite Scion",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "albino_tusker": [
    "Albino Tusker",
    "red",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "mire_phyntos_wasp": [
    "Mire Phyntos Wasp",
    "green",
    "unit",
    3,
    2,
    3,
    ""
  ],
  "basalt_golem": [
    "Basalt Golem",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "azure_gromnie": [
    "Azure Gromnie",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "adult_reedshark": [
    "Adult Reedshark",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "spikey_armoredillo_pup": [
    "Spikey Armoredillo Pup",
    "red",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "virindi_leather_crafter": [
    "Virindi Leather Crafter",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "shadow": [
    "Shadow",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "caged_dread_mattekar": [
    "Caged Dread Mattekar",
    "green",
    "unit",
    4,
    5,
    5,
    "Trample"
  ],
  "ulu_sclavus": [
    "Ulu Sclavus",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "crude_monouga": [
    "Crude Monouga",
    "green",
    "unit",
    4,
    5,
    5,
    "Trample"
  ],
  "zofrit_zefir": [
    "Zofrit Zefir",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "skeleton_warrior": [
    "Skeleton Warrior",
    "violet",
    "unit",
    3,
    3,
    4,
    "First Strike"
  ],
  "blood_shrethlet": [
    "Blood Shrethlet",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "ashen_moarsman": [
    "Ashen Moarsman",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "scrawed_grievver": [
    "Scrawed Grievver",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "field_ursuin": [
    "Field Ursuin",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "bow_minion": [
    "Bow Minion",
    "blue",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "dark_marionette": [
    "Dark Marionette",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "rabid_carenzi": [
    "Rabid Carenzi",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "burun_ruuk_lout": [
    "Burun Ruuk Lout",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "atavistic_fiun": [
    "Atavistic Fiun",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "eater": [
    "Eater",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "ruschk_fledgling": [
    "Ruschk Fledgling",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "pet_baby_thrungus": [
    "Pet Baby Thrungus",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "viamontian_mercenary": [
    "Viamontian Mercenary",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "fouled_remoran": [
    "Fouled Remoran",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "barbaric_mukkir": [
    "Barbaric Mukkir",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "copper_cog_lesser_lord": [
    "Copper Cog Lesser Lord",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "baktshay": [
    "Bak’tshay",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "aerbaxs_shadow": [
    "Aerbax’s Shadow",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "ranger_lord_grymar_mhoire": [
    "Ranger Lord Grymar Mhoire",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "high_mu_miyah": [
    "High Mu-miyah",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "olthoi_legionary": [
    "Olthoi Legionary",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "banderling_captain": [
    "Banderling Captain",
    "red",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "drudge_sneaker": [
    "Drudge Sneaker",
    "green",
    "unit",
    2,
    2,
    2,
    "Haste"
  ],
  "rumuba_the_mosswart": [
    "Rumuba the Mosswart",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "lugian_prisoner": [
    "Lugian Prisoner",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "tumerok_north_vanguard_leader": [
    "Tumerok North Vanguard Leader",
    "red",
    "unit",
    2,
    1,
    4,
    ""
  ],
  "mite_snippet": [
    "Mite Snippet",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "goldenback_tusker": [
    "Goldenback Tusker",
    "red",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "phyntos_larva": [
    "Phyntos Larva",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "gold_golem": [
    "Gold Golem",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "ivory_gromnie": [
    "Ivory Gromnie",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "alfrega_the_reedshark": [
    "Alfrega the Reedshark",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "stony_armoredillo_pup": [
    "Stony Armoredillo Pup",
    "red",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "singular_virindi_master": [
    "Singular Virindi Master",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "panumbris_shadow": [
    "Panumbris Shadow",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "dire_mattekar": [
    "Dire Mattekar",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "essa_sclavus_lord": [
    "Essa Sclavus Lord",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "wild_monouga": [
    "Wild Monouga",
    "green",
    "unit",
    4,
    5,
    5,
    "Trample"
  ],
  "sufut_zefir": [
    "Sufut Zefir",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "skeleton_lord": [
    "Skeleton Lord",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "blood_shreth": [
    "Blood Shreth",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "blighted_rank_moarsman": [
    "Blighted Rank Moarsman",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "virulent_grievver": [
    "Virulent Grievver",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "scavenger_ursuin": [
    "Scavenger Ursuin",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "blighted_sotiris_hollow_minion": [
    "Blighted Sotiris Hollow Minion",
    "blue",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "malignant_marionette": [
    "Malignant Marionette",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "carenzi_racer": [
    "Carenzi Racer",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "guruk_boor": [
    "Guruk Boor",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "demented_fiun": [
    "Demented Fiun",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "engorged_eater": [
    "Engorged Eater",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "ruschk_slayer": [
    "Ruschk Slayer",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "morel_thrungus": [
    "Morel Thrungus",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "viamontian_mage": [
    "Viamontian Mage",
    "red",
    "unit",
    2,
    1,
    3,
    ""
  ],
  "gold_remoran": [
    "Gold Remoran",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "barbaric_mukkir_nest_lord": [
    "Barbaric Mukkir Nest-lord",
    "violet",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "iron_blade_guardian": [
    "Iron Blade Guardian",
    "red",
    "unit",
    2,
    1,
    4,
    "First Strike"
  ],
  "baktshay_guard": [
    "Bak’tshay Guard",
    "red",
    "unit",
    3,
    2,
    5,
    ""
  ],
  "rytherans_apprentice": [
    "Rytheran’s Apprentice",
    "violet",
    "unit",
    3,
    1,
    2,
    ""
  ],
  "guardian_mu_miyah": [
    "Guardian Mu-miyah",
    "red",
    "unit",
    2,
    1,
    4,
    ""
  ],
  "adolescent_olthoi_brood_matron": [
    "Adolescent Olthoi Brood Matron",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "banderling_blade": [
    "Banderling Blade",
    "red",
    "unit",
    3,
    3,
    4,
    "First Strike"
  ],
  "drudge_robber_baron": [
    "Drudge Robber Baron",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "mosswart_fanatic": [
    "Mosswart Fanatic",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "montok_lugian": [
    "Montok Lugian",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "tumerok_standard_bearer": [
    "Tumerok Standard Bearer",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "mite_sentry": [
    "Mite Sentry",
    "green",
    "unit",
    2,
    1,
    4,
    ""
  ],
  "silver_tusker": [
    "Silver Tusker",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "gold_phyntos_wasp": [
    "Gold Phyntos Wasp",
    "green",
    "unit",
    5,
    4,
    4,
    "Trample"
  ],
  "jade_gromnie": [
    "Jade Gromnie",
    "blue",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "bronze_statue_of_a_reedshark": [
    "Bronze Statue of a Reedshark",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "brown_armoredillo": [
    "Brown Armoredillo",
    "red",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "tumideon_virindi_director": [
    "Tumideon Virindi Director",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "paroxysm_shadow": [
    "Paroxysm Shadow",
    "violet",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "dread_mattekar": [
    "Dread Mattekar",
    "green",
    "unit",
    4,
    5,
    5,
    "Trample"
  ],
  "faisi_sclavus_lord": [
    "Faisi Sclavus Lord",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "brutish_monouga": [
    "Brutish Monouga",
    "green",
    "unit",
    4,
    5,
    5,
    "Trample"
  ],
  "azael_zefir": [
    "Azael Zefir",
    "red",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "skeleton_bone_knight": [
    "Skeleton Bone Knight",
    "violet",
    "unit",
    2,
    2,
    3,
    "First Strike"
  ],
  "carrion_shreth": [
    "Carrion Shreth",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "fetid_moarsman": [
    "Fetid Moarsman",
    "blue",
    "unit",
    4,
    4,
    5,
    ""
  ],
  "spiked_grievver": [
    "Spiked Grievver",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "ursuin_rug_alive": [
    "Ursuin Rug Alive",
    "green",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "minion_leader": [
    "Minion Leader",
    "blue",
    "unit",
    1,
    1,
    2,
    ""
  ],
  "cursed_marionette": [
    "Cursed Marionette",
    "violet",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "feral_carenzi": [
    "Feral Carenzi",
    "green",
    "unit",
    3,
    3,
    4,
    ""
  ],
  "guruk_heavy": [
    "Guruk Heavy",
    "violet",
    "unit",
    3,
    2,
    5,
    ""
  ],
  "raving_fiun": [
    "Raving Fiun",
    "blue",
    "unit",
    2,
    2,
    3,
    ""
  ],
  "rabid_eater": [
    "Rabid Eater",
    "green",
    "unit",
    4,
    4,
    5,
    "Trample"
  ],
  "ruschk_fiend": [
    "Ruschk Fiend",
    "blue",
    "unit",
    2,
    2,
    2,
    "Haste"
  ],
  "book_of_eibhil": [
    "Book of Eibhil",
    "violet",
    "artifact",
    3,
    2,
    1,
    ""
  ],
  "eibhil_page": [
    "A Page of the Book of Eibhil",
    "violet",
    "artifact",
    1,
    0,
    2,
    ""
  ],
  "mirror_shard": [
    "Mirror Shard",
    "violet",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "enchanted_mnemosyne": [
    "Enchanted Mnemosyne",
    "violet",
    "artifact",
    3,
    1,
    3,
    ""
  ],
  "mouryou_katana": [
    "Purified Mouryou Katana",
    "blue",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "aerbax_mask_shard": [
    "Aerbax Mask Shard",
    "blue",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "house_mhoire_shield": [
    "House Mhoire Shield",
    "violet",
    "artifact",
    2,
    0,
    3,
    ""
  ],
  "mhoire_sword_virtue": [
    "Mhoire Sword of Virtue",
    "violet",
    "artifact",
    3,
    2,
    2,
    "First Strike"
  ],
  "staff_of_aerfalle": [
    "Staff of Aerfalle",
    "violet",
    "artifact",
    3,
    1,
    1,
    ""
  ],
  "star_of_tukal": [
    "Star of Tukal",
    "green",
    "artifact",
    3,
    2,
    1,
    "Trample"
  ],
  "reforged_ashbane": [
    "Reforged Ashbane",
    "red",
    "artifact",
    3,
    3,
    1,
    ""
  ],
  "first_lieutenants_insignia": [
    "First Lieutenant’s Insignia.",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "aerbaxs_message_shard": [
    "Aerbax’s Message Shard",
    "blue",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "acid_dericost_blade": [
    "Acid Dericost Blade",
    "violet",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "ancient_tablet_of_the_crystal_amulet_level_180": [
    "Ancient Tablet of the Crystal Amulet (Level 180+)",
    "red",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "arctic_mattekar_annihilator_plaque": [
    "Arctic Mattekar Annihilator Plaque",
    "green",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "legendary_robe_of_utter_darkness": [
    "Legendary Robe of Utter Darkness",
    "blue",
    "artifact",
    2,
    0,
    3,
    ""
  ],
  "broken_virindi_consul_mask": [
    "Broken Virindi Consul Mask",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "dericost_blade": [
    "Dericost Blade",
    "violet",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "ancient_tablet_of_the_crystal_idol_level_180": [
    "Ancient Tablet of the Crystal Idol (Level 180+)",
    "red",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "atlan_mace": [
    "Atlan Mace",
    "green",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "lugian_lieutenants_insignia": [
    "Lugian Lieutenant’s Insignia",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "broken_virindi_desecrator_mask": [
    "Broken Virindi Desecrator Mask",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "dericost_tome": [
    "Dericost Tome",
    "violet",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "ancient_tablet_of_the_crystal_staff_level_180": [
    "Ancient Tablet of the Crystal Staff (Level 180+)",
    "red",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "axe_of_the_quiddity": [
    "Axe of the Quiddity",
    "green",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "o_yoroi_coat": [
    "O-Yoroi Coat",
    "blue",
    "artifact",
    2,
    0,
    3,
    ""
  ],
  "broken_virindi_inquisitor_mask": [
    "Broken Virindi Inquisitor Mask",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "flaming_dericost_blade": [
    "Flaming Dericost Blade",
    "violet",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "ancient_tablet_of_the_crystal_sword_level_180": [
    "Ancient Tablet of the Crystal Sword (Level 180+)",
    "red",
    "artifact",
    3,
    2,
    1,
    "Trample"
  ],
  "blackfire_shivering_atlan_mace": [
    "Blackfire Shivering Atlan Mace",
    "green",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "o_yoroi_gauntlets": [
    "O-Yoroi Gauntlets",
    "blue",
    "artifact",
    2,
    0,
    3,
    ""
  ],
  "broken_virindi_mask": [
    "Broken Virindi Mask",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "frost_dericost_blade": [
    "Frost Dericost Blade",
    "violet",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "blackfire_smoldering_atlan_mace": [
    "Blackfire Smoldering Atlan Mace",
    "green",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "o_yoroi_helm": [
    "O-Yoroi Helm",
    "blue",
    "artifact",
    2,
    0,
    3,
    ""
  ],
  "broken_virindi_observer_mask": [
    "Broken Virindi Observer Mask",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "lady_tairla_mhoires_signet_ring": [
    "Lady Tairla Mhoire’s Signet Ring",
    "violet",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "blackfire_sparking_atlan_mace": [
    "Blackfire Sparking Atlan Mace",
    "green",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "o_yoroi_leggings": [
    "O-Yoroi Leggings",
    "blue",
    "artifact",
    2,
    0,
    3,
    ""
  ],
  "broken_virindi_profatrix_mask": [
    "Broken Virindi Profatrix Mask",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "lightning_dericost_blade": [
    "Lightning Dericost Blade",
    "violet",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "blackfire_stinging_atlan_mace": [
    "Blackfire Stinging Atlan Mace",
    "green",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "o_yoroi_sandals": [
    "O-Yoroi Sandals",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "east_gate_harmonic_crystal": [
    "East Gate Harmonic Crystal",
    "blue",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "lord_cynreft_mhoires_signet_ring": [
    "Lord Cynreft Mhoire’s Signet Ring",
    "violet",
    "artifact",
    2,
    1,
    2,
    ""
  ],
  "blessed_spear_of_the_mosswart_gods": [
    "Blessed Spear of the Mosswart Gods",
    "green",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "purified_mouryou_nanjou_tachi": [
    "Purified Mouryou Nanjou-tachi",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "half_digested_virindi_mask": [
    "Half-Digested Virindi Mask",
    "blue",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "mana_infused_acid_war_staff_of_aerfalle": [
    "Mana-infused Acid War Staff of Aerfalle",
    "violet",
    "artifact",
    2,
    2,
    0,
    ""
  ],
  "bow_of_the_fallen": [
    "Bow of the Fallen",
    "green",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "purified_mouryou_nekode": [
    "Purified Mouryou Nekode",
    "blue",
    "artifact",
    3,
    2,
    1,
    "First Strike"
  ],
  "acid_arc": [
    "Acid Arc",
    "green",
    "damage",
    3,
    4
  ],
  "force_arc": [
    "Force Arc",
    "blue",
    "damage",
    3,
    4
  ],
  "frost_arc": [
    "Frost Arc",
    "blue",
    "damage",
    3,
    5
  ],
  "lightning_arc": [
    "Lightning Arc",
    "blue",
    "damage",
    4,
    6
  ],
  "flame_arc": [
    "Flame Arc",
    "red",
    "damage",
    2,
    4
  ],
  "shock_arc": [
    "Shock Arc",
    "red",
    "damage",
    3,
    5
  ],
  "blade_arc": [
    "Blade Arc",
    "red",
    "damage",
    2,
    3
  ],
  "nether_arc": [
    "Nether Arc",
    "violet",
    "damage",
    3,
    5
  ],
  "nether_blast": [
    "Nether Blast",
    "violet",
    "damage",
    4,
    6
  ],
  "acid_ring": [
    "Acid Ring",
    "green",
    "sorcery",
    3,
    2
  ],
  "force_ring": [
    "Force Ring",
    "blue",
    "sorcery",
    4,
    2
  ],
  "lightning_ring": [
    "Lightning Ring",
    "blue",
    "sorcery",
    5,
    3
  ],
  "blade_wave": [
    "Blade Wave",
    "red",
    "sorcery",
    4,
    3
  ],
  "strength_self": [
    "Strength Self",
    "green",
    "sorcery",
    2,
    2
  ],
  "endurance_other": [
    "Endurance Other",
    "green",
    "sorcery",
    2,
    1
  ],
  "coordination_other": [
    "Coordination Other",
    "blue",
    "sorcery",
    2,
    2
  ],
  "quickness_other": [
    "Quickness Other",
    "red",
    "sorcery",
    2,
    0
  ],
  "feeblemind_other": [
    "Feeblemind Other",
    "blue",
    "sorcery",
    2,
    2
  ],
  "fester_other": [
    "Fester Other",
    "violet",
    "sorcery",
    3,
    0
  ],
  "blade_protection": [
    "Blade Protection Other",
    "green",
    "sorcery",
    1,
    1
  ],
  "fellowship_heal": [
    "Fellowship Heal",
    "green",
    "sorcery",
    3,
    3
  ],
  "mana_boost_other": [
    "Mana Boost Other",
    "blue",
    "sorcery",
    1,
    2
  ],
  "life_giver": [
    "Life Giver",
    "green",
    "heal",
    2,
    4
  ],
  "heal_self": [
    "Heal Self",
    "green",
    "sorcery",
    1,
    3
  ]
}

const FAMILIES := {
  "plate_armoredillo": "Armoredillo",
  "hoary_mattekar": "Mattekar",
  "dire_champion_monouga": "Monouga",
  "burun_ruuk_adherent": "Burun",
  "burun_ruuk_shaman": "Burun",
  "angry_desert_phyntos_swarm": "Phyntos Wasp",
  "agitated_desert_phyntos_swarm": "Phyntos Wasp",
  "mu_miyah_channeller": "Mu-miyah",
  "rytheran_legend": "Undead",
  "aerfalle_legend": "Undead",
  "kresovus_legend": "Lugian",
  "oolutanga_legend": "Tusker",
  "mhoire_legend": "Undead",
  "aerbax_legend": "Virindi",
  "geraine_legend": "Undead",
  "brem_legend": "Isparian",
  "hoshino_legend": "Spectral",
  "spectral_archer": "Spectral",
  "spectral_blade_adept": "Spectral",
  "spectral_blade_master": "Spectral",
  "spectral_bloodmage": "Spectral",
  "spectral_bushi": "Spectral",
  "spectral_claw_adept": "Spectral",
  "spectral_claw_master": "Spectral",
  "spectral_minion": "Spectral",
  "spectral_nanjou_shou_jen": "Spectral",
  "spectral_samurai": "Spectral",
  "samurai_gatekeeper": "Spectral",
  "claw_master_gatekeeper": "Spectral",
  "bushi_gatekeeper": "Spectral",
  "spectral_voidmage": "Spectral",
  "ronin_hirachi": "Spectral",
  "spectral_samurai_daimyo": "Spectral",
  "spirit_of_bistelle": "Spectral",
  "spectral_handmaiden": "Spectral",
  "spectral_nanjou_mihari": "Spectral",
  "spectral_nanjou_kaibinn": "Spectral",
  "spectral_nanjou_keibi": "Spectral",
  "spectral_nanjou_zaikan": "Spectral",
  "spectral_sapphire_blade": "Spectral",
  "spectral_sapphire_claw": "Spectral",
  "spectral_sapphire_assassin": "Spectral",
  "spectral_emerald_blade": "Spectral",
  "spectral_emerald_claw": "Spectral",
  "spectral_emerald_assassin": "Spectral",
  "spectral_ruby_nanjou_shou_jen": "Spectral",
  "spectral_ruby_assassin": "Spectral",
  "spectral_nanjou_master": "Spectral",
  "clay_golem_samurai": "Golem",
  "bronze_golem_samurai": "Golem",
  "iron_golem_samurai": "Golem",
  "lieutenant_karul": "Isparian",
  "lady_tairla_mhoire": "Undead",
  "mhoire_soldier": "Undead",
  "mhoire_lieutenant": "Undead",
  "shade_of_lord_rytheran": "Undead",
  "aerfalles_weakened_apprentice": "Undead",
  "bloodstone": "Bloodstone",
  "gurog_henchman": "Gurog",
  "gurog_soldier": "Gurog",
  "aerbaxs_apprentice": "Virindi",
  "filinuvekta_hieromancer": "Undead",
  "lesser_mu_miyah": "Mu-miyah",
  "adolescent_olthoi": "Olthoi",
  "banderling_raider_guardian": "Banderling",
  "emote_test_drudge": "Drudge",
  "mosswart_feeder": "Mosswart",
  "amploth_lugian": "Lugian",
  "tumerok_worker": "Tumerok",
  "mite_digger": "Mite",
  "female_tusker": "Tusker",
  "red_phyntos_wasp": "Phyntos Wasp",
  "mud_golem": "Golem",
  "gromnie": "Gromnie",
  "reedshark_pup": "Reedshark",
  "spiny_armoredillo_pup": "Armoredillo",
  "beaten_virindi": "Virindi",
  "shadow_sprite": "Shadow",
  "snowy_mattekar": "Mattekar",
  "se_sclavus": "Sclavus",
  "outcast_monouga": "Monouga",
  "jibrit_zefir": "Zefir",
  "skeleton": "Undead",
  "gnawer_shrethlet": "Shreth",
  "sallow_moarsman": "Moarsman",
  "grievver_spawn": "Grievver",
  "pet_ursuin_cub": "Ursuin",
  "hollow_minion": "Hollow Minion",
  "mad_star_marionette": "Marionette",
  "carenzi_sentry": "Carenzi",
  "guruk_hatchling": "Burun",
  "crazed_fiun": "Fiun",
  "especially_famished_eater": "Eater",
  "barbaric_ruschk": "Ruschk",
  "thieving_thrungus": "Thrungus",
  "viamontian_torturer": "Viamontian",
  "remoran_sand_stalker": "Remoran",
  "small_fledgling_mukkir": "Mukkir",
  "bronze_gauntlet_guardian": "Gearknight",
  "anekshay": "A’nekshay",
  "virindi_adjudicator": "Virindi",
  "filinuvekta_exarch": "Undead",
  "greater_mu_miyah": "Mu-miyah",
  "olthoi_gardener": "Olthoi",
  "young_banderling": "Banderling",
  "drudge_prowler": "Drudge",
  "mosswart_baby": "Mosswart",
  "lithos_lugian": "Lugian",
  "tumerok_fighter": "Tumerok",
  "mite_scamp": "Mite",
  "male_tusker": "Tusker",
  "red_phyntos_drone": "Phyntos Wasp",
  "elaniwood_golem": "Golem",
  "rust_gromnie": "Gromnie",
  "reedshark_stripling": "Reedshark",
  "brown_armoredillo_pup": "Armoredillo",
  "tamed_virindi": "Virindi",
  "cragstone_spire_shadow": "Shadow",
  "white_mattekar": "Mattekar",
  "essa_sclavus": "Sclavus",
  "rough_monouga": "Monouga",
  "kilif_zefir": "Zefir",
  "seared_skeleton": "Undead",
  "carrion_shrethlet": "Shreth",
  "blighted_pallid_moarsman": "Moarsman",
  "tunnelling_grievver": "Grievver",
  "scavenger_ursuin_cub": "Ursuin",
  "hollow_minion_invader": "Hollow Minion",
  "marionette": "Marionette",
  "carenzi_burrower": "Carenzi",
  "burun_ruuk_ruffian": "Burun",
  "maddened_fiun": "Fiun",
  "famished_eater": "Eater",
  "ruschk_fledgemaster": "Ruschk",
  "baby_thrungus": "Thrungus",
  "viamontian_footman": "Viamontian",
  "bloodmouth_remoran": "Remoran",
  "mukkir": "Mukkir",
  "bronze_gauntlet_trooper": "Gearknight",
  "anekshay_temple_guardian": "A’nekshay",
  "virindi_artificer": "Virindi",
  "filinuvekta_emissary": "Undead",
  "horrible_mu_miyah": "Mu-miyah",
  "olthoi_needler": "Olthoi",
  "banderling_raver": "Banderling",
  "drudge_slinker": "Drudge",
  "braggart_mosswart": "Mosswart",
  "gigas_lugian": "Lugian",
  "tumerok_scout": "Tumerok",
  "mite_scion": "Mite",
  "albino_tusker": "Tusker",
  "mire_phyntos_wasp": "Phyntos Wasp",
  "basalt_golem": "Golem",
  "azure_gromnie": "Gromnie",
  "adult_reedshark": "Reedshark",
  "spikey_armoredillo_pup": "Armoredillo",
  "virindi_leather_crafter": "Virindi",
  "shadow": "Shadow",
  "caged_dread_mattekar": "Mattekar",
  "ulu_sclavus": "Sclavus",
  "crude_monouga": "Monouga",
  "zofrit_zefir": "Zefir",
  "skeleton_warrior": "Undead",
  "blood_shrethlet": "Shreth",
  "ashen_moarsman": "Moarsman",
  "scrawed_grievver": "Grievver",
  "field_ursuin": "Ursuin",
  "bow_minion": "Hollow Minion",
  "dark_marionette": "Marionette",
  "rabid_carenzi": "Carenzi",
  "burun_ruuk_lout": "Burun",
  "atavistic_fiun": "Fiun",
  "eater": "Eater",
  "ruschk_fledgling": "Ruschk",
  "pet_baby_thrungus": "Thrungus",
  "viamontian_mercenary": "Viamontian",
  "fouled_remoran": "Remoran",
  "barbaric_mukkir": "Mukkir",
  "copper_cog_lesser_lord": "Gearknight",
  "baktshay": "A’nekshay",
  "aerbaxs_shadow": "Virindi",
  "ranger_lord_grymar_mhoire": "Undead",
  "high_mu_miyah": "Mu-miyah",
  "olthoi_legionary": "Olthoi",
  "banderling_captain": "Banderling",
  "drudge_sneaker": "Drudge",
  "rumuba_the_mosswart": "Mosswart",
  "lugian_prisoner": "Lugian",
  "tumerok_north_vanguard_leader": "Tumerok",
  "mite_snippet": "Mite",
  "goldenback_tusker": "Tusker",
  "phyntos_larva": "Phyntos Wasp",
  "gold_golem": "Golem",
  "ivory_gromnie": "Gromnie",
  "alfrega_the_reedshark": "Reedshark",
  "stony_armoredillo_pup": "Armoredillo",
  "singular_virindi_master": "Virindi",
  "panumbris_shadow": "Shadow",
  "dire_mattekar": "Mattekar",
  "essa_sclavus_lord": "Sclavus",
  "wild_monouga": "Monouga",
  "sufut_zefir": "Zefir",
  "skeleton_lord": "Undead",
  "blood_shreth": "Shreth",
  "blighted_rank_moarsman": "Moarsman",
  "virulent_grievver": "Grievver",
  "scavenger_ursuin": "Ursuin",
  "blighted_sotiris_hollow_minion": "Hollow Minion",
  "malignant_marionette": "Marionette",
  "carenzi_racer": "Carenzi",
  "guruk_boor": "Burun",
  "demented_fiun": "Fiun",
  "engorged_eater": "Eater",
  "ruschk_slayer": "Ruschk",
  "morel_thrungus": "Thrungus",
  "viamontian_mage": "Viamontian",
  "gold_remoran": "Remoran",
  "barbaric_mukkir_nest_lord": "Mukkir",
  "iron_blade_guardian": "Gearknight",
  "baktshay_guard": "A’nekshay",
  "rytherans_apprentice": "Undead",
  "guardian_mu_miyah": "Mu-miyah",
  "adolescent_olthoi_brood_matron": "Olthoi",
  "banderling_blade": "Banderling",
  "drudge_robber_baron": "Drudge",
  "mosswart_fanatic": "Mosswart",
  "montok_lugian": "Lugian",
  "tumerok_standard_bearer": "Tumerok",
  "mite_sentry": "Mite",
  "silver_tusker": "Tusker",
  "gold_phyntos_wasp": "Phyntos Wasp",
  "jade_gromnie": "Gromnie",
  "bronze_statue_of_a_reedshark": "Reedshark",
  "brown_armoredillo": "Armoredillo",
  "tumideon_virindi_director": "Virindi",
  "paroxysm_shadow": "Shadow",
  "dread_mattekar": "Mattekar",
  "faisi_sclavus_lord": "Sclavus",
  "brutish_monouga": "Monouga",
  "azael_zefir": "Zefir",
  "skeleton_bone_knight": "Undead",
  "carrion_shreth": "Shreth",
  "fetid_moarsman": "Moarsman",
  "spiked_grievver": "Grievver",
  "ursuin_rug_alive": "Ursuin",
  "minion_leader": "Hollow Minion",
  "cursed_marionette": "Marionette",
  "feral_carenzi": "Carenzi",
  "guruk_heavy": "Burun",
  "raving_fiun": "Fiun",
  "rabid_eater": "Eater",
  "ruschk_fiend": "Ruschk"
}

const ARCS := {
  HEALTH_DRAUGHT: "Alchemy",
  DISPEL_POTION: "Alchemy",
  CHORIZITE: "Alchemy",
  "plate_armoredillo": "Dereth Bestiary",
  "hoary_mattekar": "Dereth Bestiary",
  "dire_champion_monouga": "Dereth Bestiary",
  "adjas_gift": "Schools of Magic",
  "adjas_intervention": "Schools of Magic",
  "piercing_protection_other": "Schools of Magic",
  "burun_ruuk_adherent": "Blackmire and the Burun",
  "burun_ruuk_shaman": "Blackmire and the Burun",
  "hoshino_fortress": "Hoshino Must Die",
  "aerbax_citadel": "Aerbax and the Prodigals",
  "dereth_graveyard": "Dericost and the Book of Eibhil",
  "city_neftet": "Lost City of Neftet",
  "angry_desert_phyntos_swarm": "Lost City of Neftet",
  "agitated_desert_phyntos_swarm": "Lost City of Neftet",
  "mu_miyah_channeller": "Lost City of Neftet",
  "rytheran_legend": "Dericost and the Book of Eibhil",
  "aerfalle_legend": "Dericost and the Book of Eibhil",
  "kresovus_legend": "Linvak Tukal",
  "oolutanga_legend": "Aphus Lassel",
  "mhoire_legend": "Dericost and the Book of Eibhil",
  "aerbax_legend": "Aerbax and the Prodigals",
  "geraine_legend": "Dericost and the Book of Eibhil",
  "brem_legend": "Hoshino Must Die",
  "hoshino_legend": "Hoshino Must Die",
  "spectral_archer": "Hoshino Must Die",
  "spectral_blade_adept": "Hoshino Must Die",
  "spectral_blade_master": "Hoshino Must Die",
  "spectral_bloodmage": "Hoshino Must Die",
  "spectral_bushi": "Hoshino Must Die",
  "spectral_claw_adept": "Hoshino Must Die",
  "spectral_claw_master": "Hoshino Must Die",
  "spectral_minion": "Hoshino Must Die",
  "spectral_nanjou_shou_jen": "Hoshino Must Die",
  "spectral_samurai": "Hoshino Must Die",
  "samurai_gatekeeper": "Hoshino Must Die",
  "claw_master_gatekeeper": "Hoshino Must Die",
  "bushi_gatekeeper": "Hoshino Must Die",
  "spectral_voidmage": "Hoshino Must Die",
  "ronin_hirachi": "Hoshino Must Die",
  "spectral_samurai_daimyo": "Hoshino Must Die",
  "spirit_of_bistelle": "Hoshino Must Die",
  "spectral_handmaiden": "Hoshino Must Die",
  "spectral_nanjou_mihari": "Hoshino Must Die",
  "spectral_nanjou_kaibinn": "Hoshino Must Die",
  "spectral_nanjou_keibi": "Hoshino Must Die",
  "spectral_nanjou_zaikan": "Hoshino Must Die",
  "spectral_sapphire_blade": "Hoshino Must Die",
  "spectral_sapphire_claw": "Hoshino Must Die",
  "spectral_sapphire_assassin": "Hoshino Must Die",
  "spectral_emerald_blade": "Hoshino Must Die",
  "spectral_emerald_claw": "Hoshino Must Die",
  "spectral_emerald_assassin": "Hoshino Must Die",
  "spectral_ruby_nanjou_shou_jen": "Hoshino Must Die",
  "spectral_ruby_assassin": "Hoshino Must Die",
  "spectral_nanjou_master": "Hoshino Must Die",
  "clay_golem_samurai": "Hoshino Must Die",
  "bronze_golem_samurai": "Hoshino Must Die",
  "iron_golem_samurai": "Hoshino Must Die",
  "lieutenant_karul": "Hoshino Must Die",
  "lady_tairla_mhoire": "Dericost and the Book of Eibhil",
  "mhoire_soldier": "Dericost and the Book of Eibhil",
  "mhoire_lieutenant": "Dericost and the Book of Eibhil",
  "shade_of_lord_rytheran": "Dericost and the Book of Eibhil",
  "aerfalles_weakened_apprentice": "Dericost and the Book of Eibhil",
  "bloodstone": "Dericost and the Book of Eibhil",
  "gurog_henchman": "Dericost and the Book of Eibhil",
  "gurog_soldier": "Dericost and the Book of Eibhil",
  "aerbaxs_apprentice": "Aerbax and the Prodigals",
  "filinuvekta_hieromancer": "Dericost and the Book of Eibhil",
  "lesser_mu_miyah": "Lost City of Neftet",
  "adolescent_olthoi": "Dereth Bestiary",
  "banderling_raider_guardian": "Dereth Bestiary",
  "emote_test_drudge": "Dereth Bestiary",
  "mosswart_feeder": "Dereth Bestiary",
  "amploth_lugian": "Dereth Bestiary",
  "tumerok_worker": "Dereth Bestiary",
  "mite_digger": "Dereth Bestiary",
  "female_tusker": "Dereth Bestiary",
  "red_phyntos_wasp": "Dereth Bestiary",
  "mud_golem": "Dereth Bestiary",
  "gromnie": "Dereth Bestiary",
  "reedshark_pup": "Dereth Bestiary",
  "spiny_armoredillo_pup": "Dereth Bestiary",
  "beaten_virindi": "Aerbax and the Prodigals",
  "shadow_sprite": "Dereth Bestiary",
  "snowy_mattekar": "Dereth Bestiary",
  "se_sclavus": "Dereth Bestiary",
  "outcast_monouga": "Dereth Bestiary",
  "jibrit_zefir": "Dereth Bestiary",
  "skeleton": "Dericost and the Book of Eibhil",
  "gnawer_shrethlet": "Dereth Bestiary",
  "sallow_moarsman": "Dereth Bestiary",
  "grievver_spawn": "Dereth Bestiary",
  "pet_ursuin_cub": "Dereth Bestiary",
  "hollow_minion": "Aerbax and the Prodigals",
  "mad_star_marionette": "Dereth Bestiary",
  "carenzi_sentry": "Dereth Bestiary",
  "guruk_hatchling": "Dereth Bestiary",
  "crazed_fiun": "Dereth Bestiary",
  "especially_famished_eater": "Dereth Bestiary",
  "barbaric_ruschk": "Dereth Bestiary",
  "thieving_thrungus": "Dereth Bestiary",
  "viamontian_torturer": "Dereth Bestiary",
  "remoran_sand_stalker": "Dereth Bestiary",
  "small_fledgling_mukkir": "Dereth Bestiary",
  "bronze_gauntlet_guardian": "Dereth Bestiary",
  "anekshay": "Lost City of Neftet",
  "virindi_adjudicator": "Aerbax and the Prodigals",
  "filinuvekta_exarch": "Dericost and the Book of Eibhil",
  "greater_mu_miyah": "Lost City of Neftet",
  "olthoi_gardener": "Dereth Bestiary",
  "young_banderling": "Dereth Bestiary",
  "drudge_prowler": "Dereth Bestiary",
  "mosswart_baby": "Dereth Bestiary",
  "lithos_lugian": "Dereth Bestiary",
  "tumerok_fighter": "Dereth Bestiary",
  "mite_scamp": "Dereth Bestiary",
  "male_tusker": "Dereth Bestiary",
  "red_phyntos_drone": "Dereth Bestiary",
  "elaniwood_golem": "Dereth Bestiary",
  "rust_gromnie": "Dereth Bestiary",
  "reedshark_stripling": "Dereth Bestiary",
  "brown_armoredillo_pup": "Dereth Bestiary",
  "tamed_virindi": "Aerbax and the Prodigals",
  "cragstone_spire_shadow": "Dereth Bestiary",
  "white_mattekar": "Dereth Bestiary",
  "essa_sclavus": "Dereth Bestiary",
  "rough_monouga": "Dereth Bestiary",
  "kilif_zefir": "Dereth Bestiary",
  "seared_skeleton": "Dericost and the Book of Eibhil",
  "carrion_shrethlet": "Dereth Bestiary",
  "blighted_pallid_moarsman": "Dereth Bestiary",
  "tunnelling_grievver": "Dereth Bestiary",
  "scavenger_ursuin_cub": "Dereth Bestiary",
  "hollow_minion_invader": "Aerbax and the Prodigals",
  "marionette": "Dereth Bestiary",
  "carenzi_burrower": "Dereth Bestiary",
  "burun_ruuk_ruffian": "Dereth Bestiary",
  "maddened_fiun": "Dereth Bestiary",
  "famished_eater": "Dereth Bestiary",
  "ruschk_fledgemaster": "Dereth Bestiary",
  "baby_thrungus": "Dereth Bestiary",
  "viamontian_footman": "Dereth Bestiary",
  "bloodmouth_remoran": "Dereth Bestiary",
  "mukkir": "Dereth Bestiary",
  "bronze_gauntlet_trooper": "Dereth Bestiary",
  "anekshay_temple_guardian": "Lost City of Neftet",
  "virindi_artificer": "Aerbax and the Prodigals",
  "filinuvekta_emissary": "Dericost and the Book of Eibhil",
  "horrible_mu_miyah": "Lost City of Neftet",
  "olthoi_needler": "Dereth Bestiary",
  "banderling_raver": "Dereth Bestiary",
  "drudge_slinker": "Dereth Bestiary",
  "braggart_mosswart": "Dereth Bestiary",
  "gigas_lugian": "Dereth Bestiary",
  "tumerok_scout": "Dereth Bestiary",
  "mite_scion": "Dereth Bestiary",
  "albino_tusker": "Dereth Bestiary",
  "mire_phyntos_wasp": "Dereth Bestiary",
  "basalt_golem": "Dereth Bestiary",
  "azure_gromnie": "Dereth Bestiary",
  "adult_reedshark": "Dereth Bestiary",
  "spikey_armoredillo_pup": "Dereth Bestiary",
  "virindi_leather_crafter": "Aerbax and the Prodigals",
  "shadow": "Dereth Bestiary",
  "caged_dread_mattekar": "Dereth Bestiary",
  "ulu_sclavus": "Dereth Bestiary",
  "crude_monouga": "Dereth Bestiary",
  "zofrit_zefir": "Dereth Bestiary",
  "skeleton_warrior": "Dericost and the Book of Eibhil",
  "blood_shrethlet": "Dereth Bestiary",
  "ashen_moarsman": "Dereth Bestiary",
  "scrawed_grievver": "Dereth Bestiary",
  "field_ursuin": "Dereth Bestiary",
  "bow_minion": "Aerbax and the Prodigals",
  "dark_marionette": "Dereth Bestiary",
  "rabid_carenzi": "Dereth Bestiary",
  "burun_ruuk_lout": "Dereth Bestiary",
  "atavistic_fiun": "Dereth Bestiary",
  "eater": "Dereth Bestiary",
  "ruschk_fledgling": "Dereth Bestiary",
  "pet_baby_thrungus": "Dereth Bestiary",
  "viamontian_mercenary": "Dereth Bestiary",
  "fouled_remoran": "Dereth Bestiary",
  "barbaric_mukkir": "Dereth Bestiary",
  "copper_cog_lesser_lord": "Dereth Bestiary",
  "baktshay": "Lost City of Neftet",
  "aerbaxs_shadow": "Aerbax and the Prodigals",
  "ranger_lord_grymar_mhoire": "Dericost and the Book of Eibhil",
  "high_mu_miyah": "Lost City of Neftet",
  "olthoi_legionary": "Dereth Bestiary",
  "banderling_captain": "Dereth Bestiary",
  "drudge_sneaker": "Dereth Bestiary",
  "rumuba_the_mosswart": "Dereth Bestiary",
  "lugian_prisoner": "Dereth Bestiary",
  "tumerok_north_vanguard_leader": "Dereth Bestiary",
  "mite_snippet": "Dereth Bestiary",
  "goldenback_tusker": "Dereth Bestiary",
  "phyntos_larva": "Dereth Bestiary",
  "gold_golem": "Dereth Bestiary",
  "ivory_gromnie": "Dereth Bestiary",
  "alfrega_the_reedshark": "Dereth Bestiary",
  "stony_armoredillo_pup": "Dereth Bestiary",
  "singular_virindi_master": "Aerbax and the Prodigals",
  "panumbris_shadow": "Dereth Bestiary",
  "dire_mattekar": "Dereth Bestiary",
  "essa_sclavus_lord": "Dereth Bestiary",
  "wild_monouga": "Dereth Bestiary",
  "sufut_zefir": "Dereth Bestiary",
  "skeleton_lord": "Dericost and the Book of Eibhil",
  "blood_shreth": "Dereth Bestiary",
  "blighted_rank_moarsman": "Dereth Bestiary",
  "virulent_grievver": "Dereth Bestiary",
  "scavenger_ursuin": "Dereth Bestiary",
  "blighted_sotiris_hollow_minion": "Aerbax and the Prodigals",
  "malignant_marionette": "Dereth Bestiary",
  "carenzi_racer": "Dereth Bestiary",
  "guruk_boor": "Dereth Bestiary",
  "demented_fiun": "Dereth Bestiary",
  "engorged_eater": "Dereth Bestiary",
  "ruschk_slayer": "Dereth Bestiary",
  "morel_thrungus": "Dereth Bestiary",
  "viamontian_mage": "Dereth Bestiary",
  "gold_remoran": "Dereth Bestiary",
  "barbaric_mukkir_nest_lord": "Dereth Bestiary",
  "iron_blade_guardian": "Dereth Bestiary",
  "baktshay_guard": "Lost City of Neftet",
  "rytherans_apprentice": "Dericost and the Book of Eibhil",
  "guardian_mu_miyah": "Lost City of Neftet",
  "adolescent_olthoi_brood_matron": "Dereth Bestiary",
  "banderling_blade": "Dereth Bestiary",
  "drudge_robber_baron": "Dereth Bestiary",
  "mosswart_fanatic": "Dereth Bestiary",
  "montok_lugian": "Dereth Bestiary",
  "tumerok_standard_bearer": "Dereth Bestiary",
  "mite_sentry": "Dereth Bestiary",
  "silver_tusker": "Dereth Bestiary",
  "gold_phyntos_wasp": "Dereth Bestiary",
  "jade_gromnie": "Dereth Bestiary",
  "bronze_statue_of_a_reedshark": "Dereth Bestiary",
  "brown_armoredillo": "Dereth Bestiary",
  "tumideon_virindi_director": "Aerbax and the Prodigals",
  "paroxysm_shadow": "Dereth Bestiary",
  "dread_mattekar": "Dereth Bestiary",
  "faisi_sclavus_lord": "Dereth Bestiary",
  "brutish_monouga": "Dereth Bestiary",
  "azael_zefir": "Dereth Bestiary",
  "skeleton_bone_knight": "Dericost and the Book of Eibhil",
  "carrion_shreth": "Dereth Bestiary",
  "fetid_moarsman": "Dereth Bestiary",
  "spiked_grievver": "Dereth Bestiary",
  "ursuin_rug_alive": "Dereth Bestiary",
  "minion_leader": "Aerbax and the Prodigals",
  "cursed_marionette": "Dereth Bestiary",
  "feral_carenzi": "Dereth Bestiary",
  "guruk_heavy": "Dereth Bestiary",
  "raving_fiun": "Dereth Bestiary",
  "rabid_eater": "Dereth Bestiary",
  "ruschk_fiend": "Dereth Bestiary",
  "book_of_eibhil": "Dericost and the Book of Eibhil",
  "eibhil_page": "Dericost and the Book of Eibhil",
  "mirror_shard": "Hoshino Must Die",
  "enchanted_mnemosyne": "Hoshino Must Die",
  "mouryou_katana": "Hoshino Must Die",
  "aerbax_mask_shard": "Aerbax and the Prodigals",
  "house_mhoire_shield": "Dericost and the Book of Eibhil",
  "mhoire_sword_virtue": "Dericost and the Book of Eibhil",
  "staff_of_aerfalle": "Dericost and the Book of Eibhil",
  "star_of_tukal": "Linvak Tukal",
  "reforged_ashbane": "Dericost and the Book of Eibhil",
  "first_lieutenants_insignia": "Hoshino Must Die",
  "aerbaxs_message_shard": "Aerbax and the Prodigals",
  "acid_dericost_blade": "Dericost and the Book of Eibhil",
  "ancient_tablet_of_the_crystal_amulet_level_180": "Lost City of Neftet",
  "arctic_mattekar_annihilator_plaque": "Relics of Dereth",
  "legendary_robe_of_utter_darkness": "Hoshino Must Die",
  "broken_virindi_consul_mask": "Aerbax and the Prodigals",
  "dericost_blade": "Dericost and the Book of Eibhil",
  "ancient_tablet_of_the_crystal_idol_level_180": "Lost City of Neftet",
  "atlan_mace": "Relics of Dereth",
  "lugian_lieutenants_insignia": "Hoshino Must Die",
  "broken_virindi_desecrator_mask": "Aerbax and the Prodigals",
  "dericost_tome": "Dericost and the Book of Eibhil",
  "ancient_tablet_of_the_crystal_staff_level_180": "Lost City of Neftet",
  "axe_of_the_quiddity": "Relics of Dereth",
  "o_yoroi_coat": "Hoshino Must Die",
  "broken_virindi_inquisitor_mask": "Aerbax and the Prodigals",
  "flaming_dericost_blade": "Dericost and the Book of Eibhil",
  "ancient_tablet_of_the_crystal_sword_level_180": "Lost City of Neftet",
  "blackfire_shivering_atlan_mace": "Relics of Dereth",
  "o_yoroi_gauntlets": "Hoshino Must Die",
  "broken_virindi_mask": "Aerbax and the Prodigals",
  "frost_dericost_blade": "Dericost and the Book of Eibhil",
  "blackfire_smoldering_atlan_mace": "Relics of Dereth",
  "o_yoroi_helm": "Hoshino Must Die",
  "broken_virindi_observer_mask": "Aerbax and the Prodigals",
  "lady_tairla_mhoires_signet_ring": "Dericost and the Book of Eibhil",
  "blackfire_sparking_atlan_mace": "Relics of Dereth",
  "o_yoroi_leggings": "Hoshino Must Die",
  "broken_virindi_profatrix_mask": "Aerbax and the Prodigals",
  "lightning_dericost_blade": "Dericost and the Book of Eibhil",
  "blackfire_stinging_atlan_mace": "Relics of Dereth",
  "o_yoroi_sandals": "Hoshino Must Die",
  "east_gate_harmonic_crystal": "Aerbax and the Prodigals",
  "lord_cynreft_mhoires_signet_ring": "Dericost and the Book of Eibhil",
  "blessed_spear_of_the_mosswart_gods": "Relics of Dereth",
  "purified_mouryou_nanjou_tachi": "Hoshino Must Die",
  "half_digested_virindi_mask": "Aerbax and the Prodigals",
  "mana_infused_acid_war_staff_of_aerfalle": "Dericost and the Book of Eibhil",
  "bow_of_the_fallen": "Relics of Dereth",
  "purified_mouryou_nekode": "Hoshino Must Die",
  "acid_arc": "Schools of Magic",
  "force_arc": "Schools of Magic",
  "frost_arc": "Schools of Magic",
  "lightning_arc": "Schools of Magic",
  "flame_arc": "Schools of Magic",
  "shock_arc": "Schools of Magic",
  "blade_arc": "Schools of Magic",
  "nether_arc": "Schools of Magic",
  "nether_blast": "Schools of Magic",
  "acid_ring": "Schools of Magic",
  "force_ring": "Schools of Magic",
  "lightning_ring": "Schools of Magic",
  "blade_wave": "Schools of Magic",
  "strength_self": "Schools of Magic",
  "endurance_other": "Schools of Magic",
  "coordination_other": "Schools of Magic",
  "quickness_other": "Schools of Magic",
  "feeblemind_other": "Schools of Magic",
  "fester_other": "Schools of Magic",
  "blade_protection": "Schools of Magic",
  "fellowship_heal": "Schools of Magic",
  "mana_boost_other": "Schools of Magic",
  "life_giver": "Schools of Magic",
  "heal_self": "Schools of Magic"
}

const LEGENDS := {
  "rytheran_legend": [
    "The Restored Memory",
    "On summon, return your most recently fallen nonlegendary summon to your hand. If there is none, draw a card."
  ],
  "aerfalle_legend": [
    "Aerlinthe’s Lady",
    "On summon, curse the opposing summon in this lane for 2 damage at the start of each of your next two turns."
  ],
  "kresovus_legend": [
    "Alliance of Tukal",
    "On summon, your other Lugians gain +1 attack and +1 health."
  ],
  "oolutanga_legend": [
    "King of Aphus Lassel",
    "On summon, your other Tuskers gain +1 attack and +1 health."
  ],
  "mhoire_legend": [
    "Virtues of House Mhoire",
    "On summon, restore 2 health to your other summons."
  ],
  "aerbax_legend": [
    "The Prodigal Experiment",
    "On summon, your other summons each gain +1 attack and +1 health."
  ],
  "geraine_legend": [
    "His Eternal Splendor",
    "On summon, drain up to 3 health from the opposing summon in this lane and restore that much health to your player."
  ],
  "brem_legend": [
    "Hold the Royal Tent",
    "On summon, restore 2 health to your other summons."
  ],
  "hoshino_legend": [
    "Dispel the Living",
    "On summon, bind the opposing summon in this lane and destroy its equipment."
  ]
}

const SPECIAL_TEXT := {
  HEALTH_DRAUGHT: "Restore 2 health to your player and remove up to 2 of your poison counters.",
  DISPEL_POTION: "Prepare a Chorizite potion. Prevent the poison counters from the next Venom hit. The hit still deals damage. Only one potion can be prepared.",
  CHORIZITE: "When played, remove the opposing player’s prepared spell counter. If you removed one, draw a card.",
  "plate_armoredillo": "On summon, this gains Ward 2.",
  "adjas_intervention": "Restore 6 health to your player.",
  "piercing_protection_other": "Give a friendly summon Ward 3.",
  "burun_ruuk_shaman": "On summon, the opposing summon in this lane gets −1 attack until your next turn.",
  "spectral_bloodmage": "On summon, the opposing summon in this lane gets −1 attack until your next turn.",
  "spectral_voidmage": "On summon, the opposing summon in this lane gets −1 attack until your next turn.",
  "filinuvekta_hieromancer": "On summon, the opposing summon in this lane gets −1 attack until your next turn.",
  "viamontian_mage": "On summon, deal 1 damage to the opposing summon in this lane.",
  "book_of_eibhil": "When the bearer attacks, curse its surviving blocker for 2 damage on each of your next two turns. If it deals combat damage to a player, that player mills 2.",
  "dericost_tome": "The first time this attaches, mill 3 cards from your deck.",
  "rytherans_apprentice": "On summon, raise your latest nonlegendary Undead from the graveyard in an open position. It enters fresh and skips its summon ability.",
  "grave_rat": "Pack — Play up to four Grave Rats in one position. Each extra Rat adds +1 health. A pack's base attack equals the total number of friendly Grave Rats in play. Unlock one to use any number of copies in a deck.",
  "eibhil_page": "The first time this attaches, return your latest nonlegendary summon from the graveyard to your hand.",
  "enchanted_mnemosyne": "On equip, give the bearer a ward that absorbs up to 2 damage from its next hit.",
  "house_mhoire_shield": "On equip, give the bearer a ward that absorbs up to 2 damage from its next hit.",
  "staff_of_aerfalle": "When the bearer defeats a blocker and survives, restore 2 health to your player.",
  "star_of_tukal": "The bearer deals 2 extra combat damage to Shadow blockers.",
  "acid_ring": "Deal 2 damage to each opposing summon.",
  "force_ring": "Deal 2 damage to each opposing summon.",
  "lightning_ring": "Deal 3 damage to each opposing summon.",
  "blade_wave": "Deal 3 damage to each opposing summon.",
  "strength_self": "Give a friendly summon +2 attack this turn.",
  "endurance_other": "Give a friendly summon +1 maximum health and restore 1 of its health.",
  "coordination_other": "Give a friendly summon +2 attack this turn.",
  "quickness_other": "Ready a friendly summon that tapped this turn.",
  "feeblemind_other": "An opposing summon gets −2 attack until your next turn. Extra copies refresh the curse.",
  "fester_other": "An opposing summon takes 2 damage at the start of each of your next two turns.",
  "blade_protection": "Give a friendly summon +1 maximum health and restore 1 of its health.",
  "fellowship_heal": "Restore 3 health to each friendly summon.",
  "mana_boost_other": "Add 2 blue mana to your pool this turn.",
  "heal_self": "Restore 3 health to your player."
}

const SUMMON_EFFECTS := {
  "plate_armoredillo": ["ward_self", 2],
  "burun_ruuk_shaman": ["weaken", 1],
  "rytheran_legend": [
    "recover",
    1
  ],
  "aerfalle_legend": [
    "curse",
    0
  ],
  "kresovus_legend": [
    "lord_rally",
    1
  ],
  "oolutanga_legend": [
    "lord_rally",
    1
  ],
  "mhoire_legend": [
    "healing",
    2
  ],
  "aerbax_legend": [
    "augment",
    1
  ],
  "geraine_legend": [
    "ritual",
    3
  ],
  "brem_legend": [
    "healing",
    2
  ],
  "hoshino_legend": [
    "purge",
    0
  ],
  "spectral_bloodmage": [
    "weaken",
    1
  ],
  "spectral_voidmage": [
    "weaken",
    1
  ],
  "filinuvekta_hieromancer": [
    "weaken",
    1
  ],
  "viamontian_mage": [
    "shock",
    1
  ]
}

const SORCERY_EFFECTS := {
  HEALTH_DRAUGHT: ["cleanse", 2],
  DISPEL_POTION: ["poison_ward", 0],
  "adjas_intervention": ["heal_player", 6],
  "piercing_protection_other": ["ward", 3],
  "acid_ring": [
    "wave",
    2
  ],
  "force_ring": [
    "wave",
    2
  ],
  "lightning_ring": [
    "wave",
    3
  ],
  "blade_wave": [
    "wave",
    3
  ],
  "strength_self": [
    "strength",
    2
  ],
  "endurance_other": [
    "armor",
    1
  ],
  "coordination_other": [
    "strength",
    2
  ],
  "quickness_other": [
    "ready",
    0
  ],
  "feeblemind_other": [
    "weaken",
    2
  ],
  "fester_other": [
    "curse",
    0
  ],
  "blade_protection": [
    "armor",
    1
  ],
  "fellowship_heal": [
    "heal_all",
    3
  ],
  "mana_boost_other": [
    "mana",
    2
  ],
  "heal_self": [
    "heal_player",
    3
  ]
}
