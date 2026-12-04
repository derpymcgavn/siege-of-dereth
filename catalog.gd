extends RefCounted

const Chronicle := preload("res://chronicle_cards.gd")
const Forge := preload("res://forge_cards.gd")
const Drudge := preload("res://drudge_cards.gd")
const Grave := preload("res://graveyard_cards.gd")
const Tactics := preload("res://duel_tactics.gd")
const DECK_SIZE := 60
const STANDARD_COPY_LIMIT := 4
const HAND_SIZE := 5
const COLORS := ["green", "blue", "red", "violet"]
const DUAL_LANDS := {"tou_tou": ["violet", "blue"], "dark_isle": ["violet", "blue"]}
const CARD_COLORS := COLORS + ["colorless"]
const COLOR_INK := {"green": "#accb8e", "blue": "#a3cde9", "red": "#efa08a", "violet": "#d4b7fa", "colorless": "#e3d7b5"}
const MECHANIC_NAMES := {
	"haste": "Rush", "first strike": "Opening Blow", "trample": "Breakthrough",
	"flying": "Airborne", "reach": "Skyguard", "deathtouch": "Fatal Touch", "lifelink": "Life Siphon",
	"double strike": "Twin Blow", "vigilance": "Watchful", "affinity": "Assembly",
	"milled": "Buried", "mills": "Buries", "mill": "Bury",
	"equip": "Fit", "equips": "Fits", "equipped": "Fitted", "ward": "Barrier",
}
# Match the real card and place names before looking for keywords within rules prose.
static var _mechanic_pattern := RegEx.create_from_string(
	"(?i)\\b(flying machine plans|crystal ward|" + "|".join(MECHANIC_NAMES.keys()) + ")\\b")
const LANES := ["West", "Center", "East"]
const OLTHOI_DECK := "The Olthoi Brood"
const OLTHOI_QUEEN_DECK := "The Queen’s Royal Brood"
const OLTHOI_QUEEN_CARD := "young_olthoi_queen"
const GRAVE_RAT_DECK := "Rats of the Graveyard"
const FOUNDRY_DECK := "Obsidian Foundry"
const ARSENAL_DECK := "Aetherium Arsenal"
const KNATH_DECK := "K’nath Leyline Surge"
const CONDUIT := "leyline_conduit"
const GREEN_CHANNELERS := ["mosswart_shaman", "forge_timaru_channeler", "copper_cog_craftsmaster"]
const CHICKEN := "chicken_token"
const COLONEL := "colonel_whitefeather"
const FEED_SACK := "poggets_feed_sack"
const FLOCK_DECK := "The Colonel’s Flock"
const FLOCK_LIMIT := 6
const FROST_HAVEN := "frost_haven"
const FROST_DECK := "Frost Haven Snowmen"
const FROST_MAYOR := "mayor_of_frost_haven"
const LOST_LIGHT_DECK := "Sword of Lost Light"
const LOST_LIGHT_GUARDIAN := "guardian_lost_light"
const LOST_LIGHT_SWORD := "sword_lost_light"
const ICE_TACHI := "ice_tachi"
const MUCKER := "mosswart_mucker"
const BRAGARA := "bragara_chosen"
const ICE_TACHI_DECK := "Mosswarts of Green Mire"
const REED_MASKS_DECK := "The Reed Masks"
const REED_MASKS := ["reed_mirestep", "reed_blade", "reed_siltwatch", "reed_fenhook"]
const MOSSWART_CARDS := {
	MUCKER: ["Mosswart Mucker", "green", "unit", 3, 2, 3, ""],
	"mosswart_mire_witch": ["Mosswart Mire-Witch", "blue", "unit", 3, 2, 3, ""],
	"mosswart_swamp_lord": ["Mosswart Swamp Lord", "green", "unit", 5, 4, 5, "Trample"],
	"mudlurk_mosswart": ["Mudlurk Mosswart", "green", "unit", 2, 2, 2, "Haste"],
	BRAGARA: ["Bragara, the Chosen One", "violet", "unit", 4, 3, 4, "Watchful"],
	"reed_mirestep": ["Mirestep, Backwater Runner", "blue", "unit", 2, 2, 1, "Haste"],
	"reed_blade": ["Reedblade, Camp Duelist", "green", "unit", 3, 2, 3, "First Strike"],
	"reed_siltwatch": ["Siltwatch, Bog Lookout", "green", "unit", 2, 1, 3, "Reach"],
	"reed_fenhook": ["Fenhook, Quiddity Diver", "violet", "unit", 3, 2, 3, "Deathtouch"],
	ICE_TACHI: ["Ice Tachi", "blue", "artifact", 3, 2, 0, "First Strike"],
	"green_mire_directions": ["Green Mire Camp Directions", "green", "sorcery", 1, 0],
	"mosswart_war_paint": ["Mosswart War Paint", "green", "artifact", 2, 1, 1, ""],
}
const FIRE_INFUSIONS := ["blue_fire_infusion", "red_fire_infusion", "white_fire_infusion"]
const LOST_LIGHT_CARDS := {
	LOST_LIGHT_GUARDIAN: ["Guardian of the Lost Light", "blue", "unit", 4, 3, 4, "First Strike"],
	"halls_lich": ["Lich", "violet", "unit", 2, 2, 2, "Deathtouch"],
	"halls_lich_lord": ["Lich Lord", "violet", "unit", 4, 3, 4, "Lifelink"],
	"halls_granite_golem": ["Granite Golem", "blue", "unit", 3, 2, 5, ""],
	"superior_shield": ["Superior Shield", "blue", "artifact", 2, 0, 2, ""],
	"silvery_mysterious_key": ["A Silvery, Mysterious Key", "blue", "sorcery", 2, 0],
	"blue_fire_infusion": ["Blue Fire Infusion", "blue", "sorcery", 2, 0],
	"red_fire_infusion": ["Red Fire Infusion", "red", "sorcery", 2, 0],
	"white_fire_infusion": ["White Fire Infusion", "colorless", "sorcery", 2, 0],
}
const WINTER_CARDS := {
	FROST_HAVEN: ["Frost Haven", "blue", "town"],
	"snowman": ["Snowman", "blue", "unit", 1, 1, 2, ""],
	"two_headed_snowman": ["Two Headed Snowman", "blue", "unit", 4, 2, 4, "Twin Blow"],
	"sam_snowman": ["Sam", "blue", "unit", 2, 1, 2, ""],
	"elijah_snowman": ["Elijah", "blue", "unit", 3, 1, 4, "Watchful"],
	FROST_MAYOR: ["The Mayor", "blue", "unit", 4, 2, 4, ""],
	"abominable_snowman": ["Abominable Snowman", "green", "unit", 6, 6, 6, "Trample"],
	"snowman_sentry": ["Snowman Sentry", "blue", "unit", 3, 2, 2, "Reach"],
	"scold": ["Scold", "green", "unit", 4, 4, 4, "First Strike"],
	"frost_haven_penguin": ["Penguin", "blue", "unit", 1, 1, 1, "Haste"],
	"poofy_snowball": ["Poofy Snowball", "blue", "damage", 1, 1],
	"frost_iceball": ["Iceball", "blue", "damage", 2, 2],
	"winter_orb": ["Winter Orb", "blue", "artifact", 2, 0, 2, "First Strike"],
	"snowman_snowglobe": ["Snowman Snowglobe", "blue", "artifact", 2, 1, 1, "Reach"],
	"robert_snowman": ["Robert", "green", "unit", 2, 1, 3, ""],
	"carrot_dagger": ["Carrot Dagger", "blue", "artifact", 2, 1, 0, ""],
	"cold_shield": ["Cold Shield", "blue", "artifact", 2, 0, 1, ""],
	"ice_badge": ["Ice Badge", "blue", "artifact", 1, 0, 1, ""],
	"ice_box": ["Ice Box", "blue", "artifact", 3, 0, 0, ""],
	"honorary_snowman_token": ["Honorary Snowman Token", "blue", "artifact", 1, 0, 0, ""],
	"snowflake": ["Snowflake", "blue", "artifact", 2, 0, 0, ""],
	"deadly_iceball": ["Deadly Iceball", "blue", "damage", 3, 3],
	"huge_snowball": ["Huge Snowball", "blue", "sorcery", 4, 2],
	"snow_pie": ["Snow Pie", "green", "sorcery", 2, 3],
}
const SNOWBALL_SPELLS := ["poofy_snowball", "frost_iceball", "deadly_iceball", "huge_snowball"]
const CONFLUENCE := {
	"mosswart_shaman": ["blue", "This summon gains Watchful."],
	"ben_ten_tachi": ["red", "The fitted bearer gains Twin Blow."],
	"thunder_chicken": ["blue", "This summon gains Twin Blow."],
	COLONEL: ["red", "Hatch an extra Chicken."],
}
const KEYWORD_HINTS := {
	"Assembly": "Pay 1 less generic mana for each artifact you control, including unfitted gear, relics, artifact summons and artifact locations. Required colors still apply.",
	"Prismwork": "Spend 1 mana from each available color before paying any remainder. The effect counts the colors actually spent.",
	"Reclaim": "Return your most recent eligible artifact from the graveyard to your hand. Imprinting Mote cannot be reclaimed.",
	"Raise": "Move the latest eligible Undead from your graveyard directly into play. It skips its summon ability.",
	"Seal": "Remove the specified cards from the graveyard for the rest of the duel.",
	"Wager": "Reveal the top card of your deck. The wager’s card text determines what happens to it.",
	"Twin Blow": "Deals combat damage in both the early and regular combat steps if it survives to the second step.",
	"Watchful": "Attacks without tapping, leaving its tap abilities available. Ready it with another effect to attack again.",
	"Bulwark": "Can block normally and cannot attack.",
	"Spellfury": "When you play a spell, enchantment, or artifact, this summon gains +1 attack until the turn ends. The bonus applies even if a prepared counter dispels the spell.",
	"Confluence": "If the bonus color is in your mana pool, one mana of that color automatically pays part of this card's cost and activates its bonus.",
	"Hatch": "Add a 1/1 Chicken to a friendly flock or start one in an empty lane. A flock holds up to six Chickens and fights as one summon.",
	"Rush": "Can attack or use a tap ability on the turn it enters play.",
	"Opening Blow": "Deals combat damage before summons that only deal regular combat damage.",
	"Breakthrough": "Combat damage beyond what is needed to defeat a blocker hits the opposing player.",
	"Airborne": "Can block ground attackers. When attacking, can only be blocked by a summon with Airborne or Skyguard.",
	"Skyguard": "Can block Airborne attackers.",
	"Fatal Touch": "Any combat damage this deals to a summon defeats it.",
	"Life Siphon": "Recover player health equal to the combat damage this deals.",
	"Venom": "Combat damage to the opposing player gives them the listed number of poison counters. Ten poison counters cause defeat.",
	"Hive": "Each distinct Olthoi you control shares one bonus with all of your Olthoi, including itself.",
	"Pack": "Up to four Grave Rats can share a position. Each additional Rat gives the pack +1 health. Each pack’s base attack equals the number of friendly Grave Rats across all positions.",
	"Fit": "Pay the listed amount of mana to attach or move this artifact to a friendly summon.",
	"Bury": "Move cards from the top of that player's deck to their graveyard.",
	"Channel": "Tap this source to add the listed mana to your pool.",
	"Barrier": "Absorbs up to the listed amount of damage from the next hit.",
	"Bind": "A bound summon skips the next time it would ready at the start of its owner's turn.",
	"Temper": "While fitted with Equipment, a Sandstone or Obsidian Golem gains +1 attack and Breakthrough.",
	"Reaction": "Play this on your turn or when offered a response before a spell or combat damage resolves.",
	"Spell Chain": "Spells resolve from newest to oldest. Pass to let the other player react. Two passes resolve the newest spell.",
	"Redraw": "Once before your first action, shuffle your hand back and draw one fewer card.",
	"Intercept": "Choose up to two eligible summons to block an attack. Each blocker can intercept once per opposing turn.",
	"Foresee": "Inspect cards from the top of your deck. Keep each on top in its original relative order or send it to the bottom.",
	"Sift": "Inspect cards from the top of your deck. Keep each on top in its original relative order or bury it.",
	"Recast": "Pay the listed cost to play this spell from your graveyard. Seal it as soon as you pay.",
	"Infuse": "Apply a Fire Infusion to a Sword of Lost Light fitted to an ally. Each color can be applied once per Sword and stays on the blade when you move it.",
	"Reed Crew": "This summon gains +1 attack for each other Reed Mask role you control. Count each role once.",
}
const PRACTICE_PRESETS := {
	Grave.GRAVE_DECK: "Try Mhoire After Dark",
	Grave.JESTER_DECK: "Try Jester’s Madness",
	Drudge.DECK: "Try Drudge Horde",
	Forge.SANCTUM_DECK: "Try Sanctum deck",
	Forge.WORKSHOP_DECK: "Try Atamarr’s Workshop",
	Forge.PRISM_DECK: "Try Prismwork deck",
	OLTHOI_DECK: "Try brood deck", GRAVE_RAT_DECK: "Try graveyard deck",
	FOUNDRY_DECK: "Try foundry deck", ARSENAL_DECK: "Try arsenal deck",
	KNATH_DECK: "Try leyline deck", FLOCK_DECK: "Try flock deck", FROST_DECK: "Try snowman deck",
	LOST_LIGHT_DECK: "Try Lost Light deck",
	ICE_TACHI_DECK: "Try Ice Tachi deck", REED_MASKS_DECK: "Try Reed Masks deck",
}
const TEMPERED_GOLEMS := ["sandstone_golem", "obsidian_golem"]
const PACK_LIMIT := 4
# Each distinct living Olthoi shares its gift with the friendly Hive.
const OLTHOI_HIVE := {
	"olthoi_worker": [0, 1, ""],
	"olthoi_gardener": [1, 0, ""],
	"olthoi_warrior": [0, 0, "Haste"],
	"olthoi_needler": [0, 0, "Venom 1"],
	"olthoi_legionary": [0, 0, "Reach"],
	"adolescent_olthoi_brood_matron": [1, 0, ""],
	"olthoi_soldier": [0, 0, "First Strike"],
	"olthoi_eviscerator": [0, 0, "Deathtouch"],
	"adolescent_olthoi": [0, 0, "Trample"],
	"olthoi_noble": [0, 0, "Lifelink"],
	"young_olthoi_queen": [2, 2, "Trample"],
}
const EXTRA_FEATS := {
	"bronze_gauntlet_guardian": ["Bulwark"],
	"virindi_adjudicator": ["Spellfury"],
	"blue_wasp": ["Flying"],
	"green_wasp": ["Flying"],
	"red_phyntos_wasp": ["Flying", "Venom 1"],
	"mire_phyntos_wasp": ["Flying", "Venom 2"],
	"gold_phyntos_wasp": ["Flying", "Venom 3"],
	"angry_desert_phyntos_swarm": ["Flying"],
	"agitated_desert_phyntos_swarm": ["Flying"],
	"mu_miyah_channeller": ["Reach"],
	"virulent_grievver": ["Deathtouch", "Venom 2"],
	"tunnelling_grievver": ["Venom 1"],
	"archer": ["Reach"],
	"spectral_archer": ["Reach"],
	"bow_minion": ["Reach"],
	"elysa_legend": ["Reach"],
	"black_cloud_bow": ["Reach"],
	"elysa_longbow": ["Reach"],
	"bow_of_the_fallen": ["Reach"],
	"spectral_emerald_assassin": ["Deathtouch"],
	"aerfalle_legend": ["Lifelink"],
	"filinuvekta_hieromancer": ["Lifelink"],
}
const MECHANIC_CARDS := {
	CHICKEN: ["Chicken", "green", "unit", 0, 1, 1, ""],
	"rooster": ["Rooster", "red", "unit", 2, 2, 1, "Haste"],
	"thunder_chicken": ["Thunder Chicken", "red", "unit", 4, 3, 3, "Watchful"],
	"farmer_pogget": ["Farmer Pogget", "green", "unit", 2, 1, 2, ""],
	COLONEL: ["the colonel", "green", "unit", 4, 3, 4, "Watchful"],
	FEED_SACK: ["Pogget’s Feed Sack", "green", "artifact", 2, 0, 0, ""],
	"scatter_feed": ["Scatter Feed", "green", "sorcery", 2, 2],
	"knath_shard": ["K’nath Shard", "blue", "unit", 2, 2, 3, "Flying"],
	"knath_resonator": ["K’nath Resonator", "blue", "unit", 2, 2, 4, "Reach"],
	"knath_ynda": ["K’nath Y’nda", "violet", "unit", 2, 2, 3, ""],
	"knath_borret": ["K’nath B’orret", "violet", "unit", 4, 3, 4, "Lifelink"],
	"knath_mother": ["K’nath Mother", "violet", "unit", 6, 5, 6, "Trample"],
	CONDUIT: ["Leyline Conduit", "colorless", "artifact", 3, 0, 0, ""],
	"iron_blade_trooper": ["Iron Blade Trooper", "blue", "unit", 2, 2, 2, "First Strike"],
	"copper_cog_guardian": ["Copper Cog Guardian", "blue", "unit", 3, 2, 4, ""],
	"kierien_watcher": ["Kierien the Watcher", "blue", "unit", 5, 4, 5, "Reach"],
	"aetherium_power_core": ["Aetherium Power Core", "blue", "artifact", 2, 1, 1, ""],
	"grave_rat": ["Grave Rat", "violet", "unit", 2, 1, 4, ""],
	"might_of_the_lugians": ["Might of the Lugians", "green", "sorcery", 4, 2],
	"devour_all_magic_other": ["Devour All Magic Other", "blue", "sorcery", 2],
}
const BASE_LEGENDS := {
	BRAGARA: ["Aerbax’s Prodigal Mosswart", "Bragara gathered the Mosswarts against Kryst."],
	LOST_LIGHT_GUARDIAN: ["Keeper of the Blade", "The undead Guardian watches over the sword and shield in the Halls of the Lost Light."],
	FROST_MAYOR: ["Mayor of Frost Haven", "Your other Snowmen gain +1 attack while the Mayor is in play."],
	COLONEL: ["Holtburg’s Chicken Marshal", "An Aluvian officer with a well-drilled flock."],
	"knath_mother": ["Leyline Wake", "On summon, ready your Leyline Conduits."],
	"kierien_watcher": ["Aetherium Lockdown", "On summon, bind each opposing summon across from one of your equipped Constructs."],
	"asheron_legend": ["Crystal Prison", "On summon, the opposing summon in this lane skips its next ready step."],
	"baelzharon_legend": ["The Fourth Sending", "When Bael’Zharon attacks, deal 1 extra damage to the opposing player, even through a blocker."],
	"martine_legend": ["Virindi Resonance", "Once each turn while Martine is in play, your next War Magic spell deals 1 extra damage."],
	"thorsten_legend": ["Last Stand", "When Thorsten is defeated, each other friendly summon gains +1 attack and +1 health."],
	"elysa_legend": ["Arrow of Deliverance", "On summon, deal 2 damage to the opposing summon in this lane, or 4 damage if it’s an Olthoi."],
	"gaerlan_legend": ["Elemental Conjuration", "On summon, ready your other Elementals."],
	"nuhmudira_legend": ["Blood Magic", "On summon, if you have more than 2 health and there is an opposing summon in this lane, pay 2 health to deal 3 damage to it."],
	"oswald_legend": ["Oswald’s Dagger", "First Strike."],
}
const CREATURE_TYPES := {
	"Snowman": ["snowman", "two_headed_snowman", "sam_snowman", "elijah_snowman", FROST_MAYOR, "abominable_snowman", "snowman_sentry", "robert_snowman"],
	"Penguin": ["frost_haven_penguin"],
	"Chicken": [CHICKEN, "rooster", "thunder_chicken"],
	"Virindi": ["virindi_servant", "virindi_puppet", "virindi_master", "virindi_desecrator", "virindi_director",
		"virindi_inquisitor", "virindi_interrogator", "virindi_executor"],
	"Sclavus": ["sclavus_attacker", "sclavus_raider", "sclavus_marauder", "sclavus_ritualist"],
	"Olthoi": ["olthoi_worker", "olthoi_soldier", "young_olthoi_queen", "olthoi_warrior", "olthoi_eviscerator", "olthoi_noble"],
	"Isparian": ["rebel", "guard", "archer", "scout", "vanguard", "royal_guardian", "thorsten_legend",
		"martine_legend", "elysa_legend", "nuhmudira_legend", "elite_zharalim_agent", "celestial_hand_warrior", "mactavish", "oswald_legend"],
	"Construct": ["ben_ten_statue"],
	"Gear Knight": ["iron_blade_trooper", "copper_cog_guardian", "kierien_watcher"],
	"K’nath": ["knath_shard", "knath_resonator", "knath_ynda", "knath_borret", "knath_mother"],
	"Empyrean": ["asheron_legend", "gaerlan_legend"],
	"Shadow": ["baelzharon_legend", "shadow_child", "shadow_captain", "black_ferah", "ler_rhan", "shadow_lieutenant", "shadow_phantom"],
	"Elemental": ["cinder", "frost", "earth", "harbinger"],
	"Undead": [LOST_LIGHT_GUARDIAN, "halls_lich", "halls_lich_lord"],
	"Golem": ["halls_granite_golem", "water_golem", "glacial_golem", "coral_golem", "diamond_golem", "sandstone_golem",
		"obsidian_golem", "magma_golem", "platinum_golem", "asheron_servant"],
	"Phyntos Wasp": ["green_wasp", "blue_wasp"],
	"Lugian": ["laigus_lugian", "obeloth_lugian"],
	"Drudge": ["drudge_skulker"], "Banderling": ["banderling_scout"],
	"Mosswart": ["creeper_mosswart", "mosswart_shaman", MUCKER, "mosswart_mire_witch", "mosswart_swamp_lord", "mudlurk_mosswart", BRAGARA] + REED_MASKS,
	"Mattekar": ["great_mattekar"], "Reedshark": ["reedshark_elder"], "Gromnie": ["gromnie_hatchling"],
	"Auroch": ["auroch_bull"], "Armoredillo": ["bronze_armoredillo"],
	"Tusker": ["tusker_guard", "tusker_crimsonback", "tusker_liberator", "tusker_redeemer"],
	"Rat": ["grave_rat"],
	"Tumerok": ["aun_drumspeaker", "aun_warrior", "aun_shaman", "aun_windreave", "hea_windreave"],
	"Burun": ["ruuk_scamp", "ruuk_seer", "guruk_hulk"],
	"Moarsman": ["lava_moarsman", "verdant_moarsman"],
	"Falatacot": ["falatacot_missionary"],
}
const BASE_ENCHANTMENTS := {
	"edicts_quiddity": ["Virindi", 1, ""],
	"hastening": ["Sclavus", 1, "Haste"],
	"strength_earth": ["Olthoi", 1, "Trample"],
}
const BASE_SPECIAL_TEXT := {
	MUCKER: "When summoned, take an Ice Tachi from your deck into your hand if there is one.",
	"mosswart_mire_witch": "When summoned, give all friendly Mosswarts Ward 1.",
	BRAGARA: "When summoned, take a Reed Mask you don’t control from your deck into your hand if there is one.",
	ICE_TACHI: "When fitted, Bind the opposing summon across that lane. Each blade can Bind this way once per turn.",
	"green_mire_directions": "Take a Mosswart Mucker from your deck into your hand. If none remain, draw a card.",
	"mosswart_war_paint": "When fitted to a Mosswart, give it Ward 2.",
	LOST_LIGHT_GUARDIAN: "When summoned, take Sword of Lost Light from your deck into hand. If no Sword remains in your deck, take Superior Shield instead.",
	LOST_LIGHT_SWORD: "Infuse this blade with Blue, Red, or White Fire while fitted. With all three, its bearer gains Twin Blow.",
	"superior_shield": "When fitted, give the bearer Ward 2.",
	"silvery_mysterious_key": "Take Sword of Lost Light from your deck into your hand. If no Sword remains in your deck, draw a card.",
	"blue_fire_infusion": "Infuse a fitted Sword of Lost Light. Its bearer gains Watchful.",
	"red_fire_infusion": "Infuse a fitted Sword of Lost Light. Its bearer gains +1 attack.",
	"white_fire_infusion": "Infuse a fitted Sword of Lost Light. Give its bearer Ward 2 now and whenever that Sword is fitted again.",
	"robert_snowman": "When summoned, take a Carrot Dagger from your deck into your hand if there is one.",
	"carrot_dagger": "After attacking, Bind a surviving blocker if the bearer dealt combat damage to it.",
	"cold_shield": "Give the bearer Ward 2 when this is fitted and at the start of your turn.",
	"ice_badge": "A Snowman bearer gains Watchful.",
	"ice_box": "At the start of your turn, give all friendly Snowmen Ward 1.",
	"honorary_snowman_token": "The bearer also counts as a Snowman for Frost Haven cards.",
	"snowflake": "Draw a card the first time each turn one of your snowball or iceball spells damages an opposing summon.",
	"deadly_iceball": "Deal 3 damage to an opposing unit or player. Bind a surviving summon if it takes damage.",
	"huge_snowball": "Deal 2 damage to each opposing summon.",
	"snow_pie": "Restore 3 player health. Give all friendly Snowmen Ward 1.",
	"sam_snowman": "When summoned, add a Poofy Snowball to your hand.",
	"elijah_snowman": "When summoned, give each Snowman in an adjacent friendly lane Ward 2.",
	"snowman_sentry": "When summoned, Bind the opposing summon in this lane so it misses its next ready step.",
	CHICKEN: "Token. Hatch creates or grows a Chicken flock of up to six in one lane. Each Chicken adds +1 attack and +1 health.",
	"rooster": "After attacking, hatch one Chicken if Rooster dealt combat damage to the opposing player.",
	"farmer_pogget": "When summoned, hatch one Chicken.",
	COLONEL: "When summoned, hatch one Chicken. Your Chicken summons gain +1 attack while the colonel is in play.",
	FEED_SACK: "At the start of your turn, hatch one Chicken.",
	"scatter_feed": "Hatch two Chickens.",
	CONDUIT: "Costs 3 mana of any color. Choose a color when played. Exhaust this to channel 2 mana of that color. The first Conduit channel each turn gives your K’nath +1 attack until end of turn.",
	"sandstone_golem": "Temper — While equipped, this golem has +1 attack and Trample.",
	"obsidian_golem": "Temper — While equipped, this golem has +1 attack and Trample.",
	"copper_cog_guardian": "On summon, give each equipped friendly Construct a ward that absorbs 2 damage from its next hit.",
	"aetherium_power_core": "On equip, ward the bearer against 2 damage. The first time this attaches to a Gear Knight, draw a card.",
	"edicts_quiddity": "Your Virindi get +1 attack. When you summon a Virindi, bind the opposing summon in its lane.",
	"hastening": "Your Sclavus get +1 attack and Haste.",
	"strength_earth": "Your Olthoi get +1 attack and Trample.",
	"portal_recall": "Return an opposing summon to its owner’s hand. Its Equipment stays in play unattached.",
	"flame_wave": "Deal 2 damage to every opposing summon.",
	"strength_other": "Choose a friendly summon. It and allies of its creature type get +2 attack this turn.",
	"quiddity_orb": "The first time this attaches, draw up to two cards.",
	"singularity_staff": "When the bearer attacks, bind its blocker if it survives.",
	"atlan_sword": "When the bearer attacks, deal 1 damage to the opposing player, even through a blocker.",
	"singularity_axe": "When the bearer defeats a blocker and survives, ready it once per turn.",
	"hive_queen_carapace": "When the bearer defeats a blocker and survives, it gains +1 attack and +1 health.",
	"focusing_stone": "Tap this Equipment to add 1 green mana, even while unattached.",
	"ben_ten_crystal": "The first time this attaches, draw a card if your deck has one.",
	"nullify_creature_magic": "Remove one opposing persistent enchantment.",
	"nullify_item_magic": "Destroy one opposing artifact, attached or unattached.",
	"belly_of_lead": "An opposing summon skips its next ready step.",
	"shadow_lieutenant": "When this attacks, your other Shadows get +1 attack this turn.",
	"mosswart_shaman": "Tap this ready summon to add 1 green mana instead of attacking.",
	"weakening_curse": "An opposing summon gets −2 attack until your next turn. Extra copies refresh the curse.",
	"aun_drumspeaker": "On summon, your other Aun Tumeroks get +1 attack this turn.",
	"aun_shaman": "On summon, restore 2 health to your other summons.",
	"ruuk_seer": "On summon, the opposing summon in this lane gets −2 attack until your next turn.",
	"falatacot_missionary": "On summon, curse the opposing summon in this lane for 2 damage at the start of each of your next two turns.",
	"falatacot_crest": "When the bearer attacks, restore 1 health to your player.",
	"destructive_curse": "An opposing summon takes 2 damage at the start of each of your next two turns. Extra copies refresh the curse.",
	"drain_health": "Deal 2 damage to an opposing summon. Restore health to your player equal to damage dealt.",
	"armor_other": "Give a friendly summon +2 maximum health and restore 2 of its health.",
	"regeneration_other": "Restore 2 health to each friendly summon.",
	"mana_renewal": "Add 2 green mana to your pool this turn.",
	"imperil_other": "An opposing summon takes 2 extra damage from your attacks this turn.",
	"might_of_the_lugians": "Your summons in play get +2 attack and Trample until end of turn.",
	"devour_all_magic_other": "Prepare a counter. Stop the opponent’s next spell before it resolves. Summons, mana sources, and artifacts pass through.",
}
const STARTERS := {
	"Elysa": {
		"home": "lin",
		"opening": ["cragstone", "rebel", "guard", "force", "drink"],
		"first": ["glenden", "archer"],
		"rest": {
			"lin": 4, "glenden": 3, "dryreach": 2, "thistledown": 2, "holtburg_menhir": 2,
			"cragstone": 3, "mayoi": 2, "eastham": 2, "linvak_menhir": 2,
			"rebel": 3, "guard": 3, "archer": 3, "scout": 3, "vanguard": 3,
			"olthoi_worker": 2, "reedshark_elder": 1, "water_golem": 2, "royal_guardian": 2,
			"force": 3, "drink": 1, "rally": 2, "cragstone_axe": 2, "black_cloud_bow": 1,
		},
	},
	"Gaerlan": {
		"home": "tufa",
		"opening": ["mayoi", "cinder", "frost", "flame", "ice"],
		"first": ["ayan", "earth"],
		"rest": {
			"tufa": 4, "ayan": 3, "cistern": 2, "tufa_menhir": 2, "obsidian_menhir": 2,
			"mayoi": 3, "eastham": 2, "frostCistern": 2, "nanto": 2,
			"cinder": 3, "frost": 3, "earth": 3, "harbinger": 3, "magma_golem": 2,
			"sclavus_attacker": 2, "water_golem": 2, "coral_golem": 2,
			"flame": 3, "ice": 2, "infernae": 2, "heal": 1, "tusked_axe": 2, "iasparailaun": 1,
		},
	},
}

const MENHIR_CARDS := ["holtburg_menhir", "alphus_menhir", "linvak_menhir",
	"east_linvak_menhir", "tufa_menhir", "obsidian_menhir"]

const BASE_CARDS := {
	"lin": ["Lin", "green", "town"],
	"glenden": ["Glenden Wood", "green", "town"],
	"dryreach": ["Dryreach", "green", "town"],
	"thistledown": ["Thistledown Festival Stone", "green", "town"],
	"cragstone": ["Cragstone", "blue", "town"],
	"mayoi": ["Mayoi", "blue", "town"],
	"eastham": ["Eastham", "blue", "town"],
	"sawato": ["Sawato", "blue", "town"],
	"tufa": ["Tufa", "red", "town"],
	"ayan": ["Ayan Baqur", "red", "town"],
	"cistern": ["Fire Cistern", "red", "town"],
	"frostCistern": ["Ice Cistern", "blue", "town"],
	"rebel": ["Isparian Rebel", "green", "unit", 1, 1, 2, ""],
	"guard": ["Cragstone Guard", "green", "unit", 2, 2, 4, ""],
	"archer": ["Glenden Bowman", "green", "unit", 2, 2, 2, "First Strike"],
	"scout": ["Dryreach Scout", "green", "unit", 2, 2, 2, "Haste"],
	"vanguard": ["Royal Vanguard", "green", "unit", 4, 4, 5, "Trample"],
	"cinder": ["Lesser Fire Elemental", "red", "unit", 1, 2, 1, "Haste"],
	"frost": ["Ice Elemental", "blue", "unit", 2, 2, 2, "First Strike"],
	"earth": ["Earth Elemental", "red", "unit", 3, 3, 4, "Trample"],
	"harbinger": ["Gaerlan’s Harbinger", "red", "unit", 4, 4, 4, "Trample"],
	"force": ["Force Bolt", "blue", "damage", 1, 3],
	"flame": ["Flame Bolt", "red", "damage", 1, 2],
	"ice": ["Frost Bolt", "blue", "damage", 2, 3],
	"infernae": ["Infernae", "red", "damage", 4, 5],
	"heal": ["Heal Other", "blue", "heal", 1, 3],
	"drink": ["Blood Drinker", "green", "boost", 1, 2],
	"rally": ["Thistledown Rally", "green", "rally", 3, 1],
	# Expansion cards begin
	"olthoi_worker": ["Olthoi Worker", "green", "unit", 1, 0, 2, ""],
	"olthoi_soldier": ["Olthoi Soldier", "green", "unit", 4, 4, 4, "First Strike"],
	"drudge_skulker": ["Drudge Skulker", "green", "unit", 1, 2, 1, "Haste"],
	"banderling_scout": ["Banderling Scout", "green", "unit", 2, 2, 3, ""],
	"creeper_mosswart": ["Creeper Mosswart", "green", "unit", 2, 3, 2, ""],
	"green_wasp": ["Green Phyntos Wasp", "green", "unit", 2, 2, 2, "First Strike"],
	"laigus_lugian": ["Laigus Lugian", "green", "unit", 4, 3, 6, ""],
	"great_mattekar": ["Great Mattekar", "green", "unit", 5, 5, 6, "Trample"],
	"water_golem": ["Water Golem", "blue", "unit", 2, 1, 4, ""],
	"glacial_golem": ["Glacial Golem", "blue", "unit", 5, 4, 7, ""],
	"coral_golem": ["Coral Golem", "blue", "unit", 3, 2, 5, ""],
	"diamond_golem": ["Diamond Golem", "blue", "unit", 4, 3, 5, "First Strike"],
	"reedshark_elder": ["Reedshark Elder", "blue", "unit", 3, 3, 3, "First Strike"],
	"blue_wasp": ["Blue Phyntos Wasp", "blue", "unit", 1, 1, 2, "First Strike"],
	"gromnie_hatchling": ["Gromnie Hatchling", "blue", "unit", 1, 1, 3, ""],
	"virindi_servant": ["Virindi Servant", "blue", "unit", 3, 3, 4, ""],
	"sandstone_golem": ["Sandstone Golem", "red", "unit", 2, 2, 3, ""],
	"obsidian_golem": ["Obsidian Golem", "red", "unit", 4, 4, 4, ""],
	"magma_golem": ["Magma Golem", "red", "unit", 5, 5, 5, "Trample"],
	"auroch_bull": ["Auroch Bull", "red", "unit", 3, 4, 2, "Trample"],
	"obeloth_lugian": ["Obeloth Lugian", "red", "unit", 4, 5, 3, "Trample"],
	"tusker_guard": ["Tusker Guard", "red", "unit", 3, 3, 4, ""],
	"bronze_armoredillo": ["Bronze Armoredillo", "red", "unit", 2, 3, 2, ""],
	"sclavus_attacker": ["Sclavus Attacker", "red", "unit", 2, 2, 2, "Haste"],
	"holtburg": ["Holtburg", "green", "town"],
	"stonehold": ["Stonehold", "green", "town"],
	"arwic": ["Arwic", "green", "town"],
	"yanshi": ["Yanshi", "green", "town"],
	"hebian_to": ["Hebian-To", "blue", "town"],
	"nanto": ["Nanto", "blue", "town"],
	"kara": ["Kara", "blue", "town"],
	"shoushi": ["Shoushi", "blue", "town"],
	"yaraq": ["Yaraq", "red", "town"],
	"al_arqas": ["Al-Arqas", "red", "town"],
	"samsur": ["Samsur", "red", "town"],
	"khayyaban": ["Khayyaban", "red", "town"],
	"holtburg_menhir": ["Holtburg Menhir Ring", "green", "town", "Landmark"],
	"alphus_menhir": ["Mount Alphus Menhir Ring", "green", "town", "Landmark"],
	"linvak_menhir": ["West Linvak Menhir Ring", "blue", "town", "Landmark"],
	"east_linvak_menhir": ["East Linvak Menhir Ring", "blue", "town", "Landmark"],
	"tufa_menhir": ["Tufa Menhir Ring", "red", "town", "Landmark"],
	"obsidian_menhir": ["Obsidian Rim Menhir Ring", "red", "town", "Landmark"],
	"cragstone_axe": ["Cragstone’s Axe", "green", "artifact", 2, 2, 0, "Trample"],
	"malachite_slasher": ["Malachite Slasher", "green", "artifact", 2, 1, 1, "First Strike"],
	"black_cloud_bow": ["Black Cloud Bow", "blue", "artifact", 2, 2, 0, "First Strike"],
	"sword_lost_light": ["Sword of Lost Light", "blue", "artifact", 3, 2, 2, ""],
	"tusked_axe": ["Tusked Axe of Ayan Baqur", "red", "artifact", 2, 3, 0, ""],
	"iasparailaun": ["Iasparailaun", "red", "artifact", 4, 3, 1, "Trample"],
	# Expansion cards end
	"asheron_legend": ["Asheron Realaidain", "blue", "unit", 5, 2, 6, ""],
	"baelzharon_legend": ["Bael’Zharon, the Hopeslayer", "red", "unit", 6, 6, 5, "Trample"],
	"martine_legend": ["Martine", "blue", "unit", 4, 3, 4, ""],
	"thorsten_legend": ["Thorsten Cragstone", "green", "unit", 4, 4, 5, ""],
	"asheron_servant": ["Asheron’s Servant", "blue", "unit", 1, 1, 2, ""],
	"platinum_golem": ["Asheron’s Platinum Golem", "blue", "unit", 4, 3, 6, ""],
	"royal_guardian": ["Balthazar, Royal Guardian", "green", "unit", 2, 2, 3, ""],
	"shadow_child": ["Shadow Child", "red", "unit", 1, 2, 1, ""],
	"shadow_captain": ["Shadow Captain", "red", "unit", 3, 3, 3, "Haste"],
	"black_ferah": ["Black Ferah", "red", "unit", 4, 4, 3, "First Strike"],
	"ler_rhan": ["Ler Rhan", "red", "unit", 4, 4, 4, ""],
	"virindi_puppet": ["Virindi Puppet", "blue", "unit", 1, 1, 3, ""],
	"virindi_master": ["Virindi Master", "blue", "unit", 3, 2, 4, ""],
	"virindi_desecrator": ["Virindi Desecrator", "blue", "unit", 4, 4, 3, "First Strike"],
	"virindi_director": ["Virindi Director", "blue", "unit", 5, 3, 6, ""],
	"young_olthoi_queen": ["Young Olthoi Queen", "green", "unit", 6, 6, 6, "Trample"],
	"asheron_raiment": ["Asheron’s Raiment", "blue", "artifact", 2, 0, 3, ""],
	"thorsten_armor": ["Thorsten Cragstone’s Armor", "green", "artifact", 2, 1, 2, ""],
	"heart_of_shadow": ["Heart of Shadow", "red", "artifact", 3, 2, 1, ""],
	"sword_lost_hope": ["Sword of Lost Hope", "red", "artifact", 4, 3, 1, "Trample"],
	"elysa_longbow": ["Elysa’s Longbow", "green", "artifact", 2, 1, 0, "First Strike"],
	"martine_mask": ["Martine’s Mask", "blue", "artifact", 2, 1, 1, "First Strike"],
	"martine_robe": ["Martine’s Robe", "blue", "artifact", 4, 2, 2, ""],
	"lightning_bolt": ["Lightning Bolt", "blue", "damage", 2, 4],
	"acid_stream": ["Acid Stream", "green", "damage", 2, 3],
	"shock_wave": ["Shock Wave", "red", "damage", 3, 5],
	"virindi_inquisitor": ["Virindi Inquisitor", "blue", "unit", 2, 1, 4, ""],
	"virindi_interrogator": ["Virindi Interrogator", "blue", "unit", 3, 2, 5, ""],
	"virindi_executor": ["Virindi Executor", "blue", "unit", 5, 4, 5, "First Strike"],
	"sclavus_raider": ["Sclavus Raider", "red", "unit", 1, 2, 1, "Haste"],
	"sclavus_marauder": ["Sclavus Marauder", "red", "unit", 3, 3, 2, "Haste"],
	"sclavus_ritualist": ["Sclavus Ritualist", "red", "unit", 2, 2, 3, ""],
	"olthoi_warrior": ["Olthoi Warrior", "green", "unit", 3, 2, 2, ""],
	"olthoi_eviscerator": ["Olthoi Eviscerator", "green", "unit", 4, 4, 3, "Trample"],
	"olthoi_noble": ["Olthoi Noble", "green", "unit", 5, 5, 5, "Trample"],
	"quiddity_orb": ["Quiddity Orb", "blue", "artifact", 2, 0, 1, ""],
	"singularity_staff": ["Singularity Staff", "blue", "artifact", 3, 1, 1, ""],
	"atlan_sword": ["Atlan Sword", "red", "artifact", 2, 1, 0, "Haste"],
	"singularity_axe": ["Singularity Axe", "red", "artifact", 3, 2, 0, ""],
	"hive_queen_carapace": ["Olthoi Hive Queen Carapace", "green", "artifact", 3, 0, 2, "Trample"],
	"focusing_stone": ["Focusing Stone", "green", "artifact", 2, 0, 1, ""],
	"edicts_quiddity": ["Edicts of the Quiddity", "blue", "enchantment", 3],
	"hastening": ["Hastening", "red", "enchantment", 3],
	"strength_earth": ["Strength of Earth", "green", "enchantment", 3],
	"portal_recall": ["Portal Recall", "blue", "sorcery", 3],
	"flame_wave": ["Flame Wave", "red", "sorcery", 3, 2],
	"strength_other": ["Strength Other", "green", "sorcery", 2, 2],
	"elysa_legend": ["Elysa Strathelar", "green", "unit", 4, 3, 5, "First Strike"],
	"gaerlan_legend": ["Gaerlan", "red", "unit", 5, 4, 5, ""],
	"nuhmudira_legend": ["Nuhmudira", "red", "unit", 4, 3, 4, ""],
	"oswald_legend": ["Oswald", "red", "unit", 4, 3, 4, "First Strike"],
	"elite_zharalim_agent": ["Elite Zharalim Agent", "red", "unit", 3, 3, 3, "Haste"],
	"celestial_hand_warrior": ["Celestial Hand Warrior", "green", "unit", 3, 3, 4, "First Strike"],
	"mactavish": ["Master MacTavish", "red", "unit", 3, 3, 3, "First Strike"],
	"oswald_dagger": ["Oswald’s Dagger", "red", "artifact", 2, 2, 0, "First Strike"],
	"oswald_dirk": ["Oswald’s Dirk", "red", "artifact", 2, 1, 1, "Haste"],
	"ben_ten_tachi": ["Ben Ten’s Tachi", "green", "artifact", 3, 2, 1, "First Strike"],
	"ben_ten_crystal": ["Ben Ten’s Crystal", "blue", "artifact", 2, 0, 2, ""],
	"ben_ten_statue": ["Bronze Statue of Ben Ten", "green", "unit", 3, 1, 6, ""],
	"nuhmudira_charm": ["Nuhmudira’s Charm", "red", "artifact", 2, 2, 1, ""],
	"nullify_creature_magic": ["Nullify Creature Magic Other", "blue", "sorcery", 2],
	"nullify_item_magic": ["Nullify Item Magic", "blue", "sorcery", 2],
	"belly_of_lead": ["Belly of Lead", "blue", "sorcery", 1],
	"shadow_lieutenant": ["Shadow Lieutenant", "red", "unit", 3, 2, 3, ""],
	"mosswart_shaman": ["Mosswart Shaman", "green", "unit", 2, 1, 2, ""],
	"dark_isle": ["Dark Isle", "violet", "town", "Landmark"],
	"singularity_caul": ["Singularity Caul", "violet", "town", "Landmark"],
	"tou_tou": ["Tou-Tou", "violet", "town"],
	"shadow_phantom": ["Shadow Phantom", "violet", "unit", 2, 2, 3, ""],
	"nether_bolt": ["Nether Bolt", "violet", "damage", 2, 3],
	"weakening_curse": ["Weakening Curse", "violet", "sorcery", 2, 2],
	# Frontier cards
	"timaru": ["Timaru", "green", "town"],
	"blackmire_swamp": ["Blackmire Swamp", "violet", "town", "Landmark"],
	"oolutanga_refuge": ["Oolutanga’s Refuge", "red", "town", "Landmark"],
	"aun_drumspeaker": ["Aun Drumspeaker", "green", "unit", 3, 2, 3, ""],
	"aun_warrior": ["Aun Warrior", "green", "unit", 2, 2, 3, "First Strike"],
	"aun_shaman": ["Aun Shaman", "green", "unit", 2, 1, 3, ""],
	"aun_windreave": ["Aun Windreave", "blue", "unit", 3, 3, 3, "First Strike"],
	"hea_windreave": ["Hea Windreave", "red", "unit", 2, 2, 2, "Haste"],
	"ruuk_scamp": ["Burun Ruuk Scamp", "violet", "unit", 1, 1, 2, "Haste"],
	"ruuk_seer": ["Burun Ruuk Seer", "violet", "unit", 3, 2, 3, ""],
	"guruk_hulk": ["Guruk Hulk", "red", "unit", 5, 6, 5, "Trample"],
	"lava_moarsman": ["Lava Moarsman", "red", "unit", 3, 3, 3, "Haste"],
	"verdant_moarsman": ["Verdant Moarsman", "green", "unit", 3, 3, 4, "Trample"],
	"falatacot_missionary": ["Falatacot Missionary", "violet", "unit", 4, 3, 4, ""],
	"tusker_crimsonback": ["Tusker Crimsonback", "red", "unit", 4, 4, 4, "Trample"],
	"tusker_liberator": ["Tusker Liberator", "red", "unit", 3, 3, 2, "Haste"],
	"tusker_redeemer": ["Tusker Redeemer", "green", "unit", 4, 3, 5, "Trample"],
	"aun_pendant": ["Aun Pendant", "green", "artifact", 2, 1, 2, ""],
	"hea_totem": ["Hea Totem", "red", "artifact", 2, 2, 0, "Haste"],
	"falatacot_crest": ["Crest of the Falatacot Lords", "violet", "artifact", 3, 1, 2, ""],
	"fabled_tusker_paw": ["Fabled Tusker Paw", "red", "artifact", 3, 3, 1, "Trample"],
	"tusker_wand": ["Tusker Wand", "red", "artifact", 2, 1, 1, "First Strike"],
	"nether_streak": ["Nether Streak", "violet", "damage", 1, 2],
	"destructive_curse": ["Destructive Curse", "violet", "sorcery", 2, 2],
	"drain_health": ["Drain Health Other", "red", "sorcery", 2, 2],
	"armor_other": ["Armor Other", "green", "sorcery", 2, 2],
	"regeneration_other": ["Regeneration Other", "green", "sorcery", 2, 2],
	"mana_renewal": ["Mana Renewal Other", "green", "sorcery", 1, 2],
	"imperil_other": ["Imperil Other", "blue", "sorcery", 1, 2],
}

static var CARDS: Dictionary = BASE_CARDS.merged(Chronicle.CARDS).merged(MECHANIC_CARDS).merged(WINTER_CARDS) \
	.merged(LOST_LIGHT_CARDS).merged(MOSSWART_CARDS).merged(Forge.CARDS).merged(Drudge.CARDS).merged(Grave.CARDS).merged(Tactics.CARDS)
static var LEGENDS: Dictionary = BASE_LEGENDS.merged(Chronicle.LEGENDS).merged(Drudge.LEGENDS).merged(Grave.LEGENDS)
static var SPECIAL_TEXT: Dictionary = BASE_SPECIAL_TEXT.merged(Chronicle.SPECIAL_TEXT).merged(Forge.SPECIAL_TEXT).merged(Drudge.SPECIAL_TEXT).merged(Grave.SPECIAL_TEXT).merged(Tactics.TEXT)
static var ENCHANTMENTS: Dictionary = BASE_ENCHANTMENTS.merged(Forge.ENCHANTMENTS).merged(Drudge.ENCHANTMENTS)

static func story_for(key: String) -> String:
	if key in Tactics.CARDS:
		return {Tactics.DISPEL: "The Virindi Quiddity", Tactics.SHIELD: "Holtburg Wilds", Tactics.FLAME: "Gaerlan’s Citadel",
			Tactics.OMENS: "Linvak Waters", Tactics.WHISPERS: "Dericost and the Book of Eibhil"}[key]
	if key in Grave.CARDS: return Grave.story_for(key)
	if key in Drudge.CARDS: return Drudge.STORY
	if key in Forge.CARDS: return Forge.SET_NAME
	if key == BRAGARA or key in REED_MASKS: return REED_MASKS_DECK
	if key in MOSSWART_CARDS: return ICE_TACHI_DECK
	if key == LOST_LIGHT_SWORD or key in LOST_LIGHT_CARDS: return LOST_LIGHT_DECK
	if key in WINTER_CARDS: return FROST_DECK
	if key in [CHICKEN, COLONEL, FEED_SACK, "farmer_pogget", "rooster", "thunder_chicken", "scatter_feed"]:
		return FLOCK_DECK
	if key in CREATURE_TYPES["K’nath"] or key == CONDUIT: return "Disturbance in the Ley Lines"
	if key in CREATURE_TYPES["Gear Knight"] or key == "aetherium_power_core": return "Gears of Change"
	if key in MECHANIC_CARDS: return "Battle Mechanics"
	return Chronicle.ARCS.get(key, "Earlier sets")

static func story_names() -> Array:
	var names := {"Earlier sets": true}
	for title: String in Chronicle.ARCS.values(): names[title] = true
	names["Battle Mechanics"] = true
	names["Gears of Change"] = true
	names["Disturbance in the Ley Lines"] = true
	names[FLOCK_DECK] = true
	names[FROST_DECK] = true
	names[LOST_LIGHT_DECK] = true
	names[ICE_TACHI_DECK] = true
	names[REED_MASKS_DECK] = true
	names[Forge.SET_NAME] = true
	names[Drudge.STORY] = true
	names[Grave.GRAVE_SET] = true
	names[Grave.JESTER_DECK] = true
	return names.keys()

static func card_name(key: String) -> String:
	return CARDS[key][0]

static func creature_type(key: String) -> String:
	if Grave.FAMILY.has(key): return Grave.FAMILY[key]
	if Drudge.FAMILY.has(key): return Drudge.FAMILY[key]
	if Forge.FAMILY.has(key): return Forge.FAMILY[key]
	if Chronicle.FAMILIES.has(key): return Chronicle.FAMILIES[key]
	for name_text: String in CREATURE_TYPES:
		if key in CREATURE_TYPES[name_text]: return name_text
	return ""

static func is_construct(key: String) -> bool:
	return creature_type(key) in ["Golem", "Construct", "Hollow Minion", "Gear Knight"]

static func is_artifact(key: String) -> bool:
	return CARDS[key][2] == "artifact" or key in [Forge.RELAY, Drudge.BALLOON] or key in Forge.ARTIFACT_SUMMONS

static func land_colors(key: String) -> Array:
	return DUAL_LANDS.get(key, [CARDS[key][1]])

static func is_basic_town(key: String) -> bool:
	return is_home(key) and CARDS[key].size() == 3 and key not in DUAL_LANDS \
		and key not in ["thistledown", "cistern", "frostCistern"]

static func is_equipment(key: String) -> bool:
	return CARDS[key][2] == "artifact" and key not in [CONDUIT, FEED_SACK, "ice_box", "snowflake"] \
		and key != Chronicle.CHORIZITE and key not in Forge.RELICS and key not in Grave.RELICS

static func visual_key(key: String) -> String:
	return Tactics.VISUALS.get(key, Grave.VISUALS.get(key, Forge.VISUALS.get(key, Drudge.VISUALS.get(key, key))))

static func kind_name(key: String) -> String:
	if key == CHICKEN: return "Token Summon"
	if key in Tactics.REACTIONS: return "Reaction"
	match CARDS[key][2]:
		"town":
			if key == Forge.RELAY: return "Artifact Location"
			if key in DUAL_LANDS: return "Dual Land"
			return "Basic Town" if is_basic_town(key) else "Landmark"
		"unit":
			if is_artifact(key): return "Artifact Summon"
			return "Legendary" if LEGENDS.has(key) else "Summon"
		"artifact": return "Artifact"
		"enchantment", "boost": return "Enchantment"
		"sorcery": return "War Magic Sorcery" if key == "flame_wave" else "Sorcery"
		"damage": return "Void Magic" if key == "nether_bolt" else "War Magic"
		"heal": return "Life Magic"
		_: return "Rally"

static func card_feats(key: String) -> Array[String]:
	var feats: Array[String] = []
	var card: Array = CARDS[key]
	if card[2] in ["unit", "artifact"] and not card[6].is_empty():
		feats.append(card[6])
	for feat: String in EXTRA_FEATS.get(key, []):
		feats.append(feat)
	return feats

static func hive_text(key: String, short := false) -> String:
	var gift: Array = OLTHOI_HIVE.get(key, [])
	if gift.is_empty(): return ""
	var effects: Array[String] = []
	if gift[0] > 0: effects.append("+%d %s" % [gift[0], "ATK" if short else "attack"])
	if gift[1] > 0: effects.append("+%d %s" % [gift[1], "HP" if short else "health"])
	if not gift[2].is_empty(): effects.append(gift[2])
	var joined := (" · " if short else " and ").join(effects)
	return "Hive · " + joined if short else "Hive — Your Olthoi gain %s while you control at least one %s." % [joined, card_name(key)]

static func display_mechanics(text: String) -> String:
	var result := text
	for found: RegExMatch in reverse_matches(_mechanic_pattern.search_all(text)):
		var word := found.get_string()
		var name: String = MECHANIC_NAMES.get(word.to_lower(), "")
		if name.is_empty(): continue
		if word == word.to_lower():
			name = name.to_lower()
		result = result.left(found.get_start()) + name + result.substr(found.get_end())
	return result

static func rules_text(key: String) -> String:
	var detail := _rules_text(key)
	if CONFLUENCE.has(key):
		var pair: Array = CONFLUENCE[key]
		detail += "\nConfluence (%s) — %s" % [pair[0], pair[1]]
	return display_mechanics(detail)

static func hinted_rules(key: String) -> String:
	var rules := rules_text(key).replace("[", "[lb]")
	var keywords := RegEx.create_from_string("(?i)\\b(" + "|".join(KEYWORD_HINTS.keys()) + ")\\b")
	for match_text: RegExMatch in reverse_matches(keywords.search_all(rules)):
		var word := match_text.get_string()
		var hint: String = KEYWORD_HINTS[word.capitalize()]
		rules = rules.left(match_text.get_start()) + "[hint=\"%s\"][u]%s[/u][/hint]" % [hint, word] + rules.substr(match_text.get_end())
	return rules

static func reverse_matches(matches: Array[RegExMatch]) -> Array[RegExMatch]:
	matches.reverse()
	return matches

static func _rules_text(key: String) -> String:
	var info: Array = CARDS[key]
	match info[2]:
		"town":
			if key in DUAL_LANDS: return "Tap to choose 1 water (blue) or 1 void (violet) mana. Readies at the start of your turn."
			return SPECIAL_TEXT.get(key, "Tap to add 1 %s mana. Readies at the start of your turn." % " or ".join(land_colors(key)))
		"unit":
			var family := creature_type(key)
			var detail := "%d attack · %d health" % [info[4], info[5]]
			if not family.is_empty(): detail += " · " + family
			var feats := card_feats(key)
			if not feats.is_empty(): detail += " · " + " · ".join(feats)
			if key in REED_MASKS: detail += "\nReed Crew — +1 attack for each other Reed Mask role you control."
			if key in OLTHOI_HIVE: detail += "\n" + hive_text(key)
			if SPECIAL_TEXT.has(key): detail += "\n" + SPECIAL_TEXT[key]
			if LEGENDS.has(key):
				detail += "\n%s — %s\nOne copy of this legend in play per side." % [LEGENDS[key][0], LEGENDS[key][1]]
			return detail
		"artifact":
			if not is_equipment(key): return SPECIAL_TEXT[key]
			var feats := card_feats(key)
			var detail := "Fit %d. Attach or move to a friendly summon on your turn. While attached, grants +%d attack, +%d health%s." % [
				equip_cost(key), info[4], info[5], " and " + ", ".join(feats) if not feats.is_empty() else ""]
			return detail + ("\n" + SPECIAL_TEXT[key] if SPECIAL_TEXT.has(key) else "")
		"enchantment":
			var text: String = SPECIAL_TEXT.get(key, "")
			if Forge.ENCHANTMENTS.has(key) or Drudge.ENCHANTMENTS.has(key):
				var aura: Array = ENCHANTMENTS[key]
				var benefits: Array[String] = []
				if aura[1] > 0: benefits.append("+%d attack" % aura[1])
				if not aura[2].is_empty(): benefits.append(aura[2])
				text = "Your %s summons gain %s." % [aura[0], " and ".join(benefits)]
			return text + "\nPersists. One copy in play per side."
		"sorcery": return SPECIAL_TEXT[key]
		"damage": return SPECIAL_TEXT.get(key, "Deal %d damage to an opposing unit or player." % info[4])
		"heal": return "Restore %d health to a friendly unit." % info[4]
		"boost": return "Give a friendly unit +%d attack." % info[4]
		_: return "Give each friendly unit +1 attack and +1 health."

static func is_home(key: Variant) -> bool:
	return key is String and CARDS.has(key) and CARDS[key][2] == "town"

static func is_deck_list(value: Variant) -> bool:
	if not value is Dictionary or not is_home(value.get("home")) or not value.get("cards") is Array:
		return false
	var cards: Array = value.cards
	if cards.size() > DECK_SIZE: return false
	for key: Variant in cards:
		if not key is String or not CARDS.has(key) or key == CHICKEN:
			return false
	return true

static func unlimited_deck_copies(key: String) -> bool:
	return key == "grave_rat" or is_basic_town(key)

static func deck_copy_count(cards: Array, key: String) -> int:
	var printed_name := card_name(key)
	return cards.count(key) if unlimited_deck_copies(key) else cards.filter(
		func(candidate: String) -> bool: return card_name(candidate) == printed_name).size()

static func deck_problem(value: Variant, allow_draft := false) -> String:
	if not is_deck_list(value): return "This deck contains an invalid card, home, or deck size."
	var counts := {}
	for key: String in value.cards:
		if unlimited_deck_copies(key): continue
		var printed_name := card_name(key)
		counts[printed_name] = int(counts.get(printed_name, 0)) + 1
		if counts[printed_name] > STANDARD_COPY_LIMIT:
			return "Use at most %d copies of %s in your deck." % [STANDARD_COPY_LIMIT, printed_name]
	if not allow_draft and value.cards.size() != DECK_SIZE:
		return "Finish a %d-card deck to start a duel." % DECK_SIZE
	return ""

static func valid_deck(value: Variant, allow_draft := false) -> bool:
	return deck_problem(value, allow_draft).is_empty()

static func equip_cost(key: String) -> int:
	return Forge.FIT_COSTS.get(key, 2 if CARDS[key][3] >= 4 else 1)

static func starter(seat: String) -> Dictionary:
	var source: Dictionary = STARTERS[seat]
	return {"name": "%s starter" % seat, "home": source.home, "cards": source.opening + source.first + _expand_counts(source.rest)}

const RECIPES := {
	Grave.GRAVE_DECK: ["dereth_graveyard", {
		"dereth_graveyard": 4, "singularity_caul": 4, "dark_isle": 4, "tou_tou": 4, "blackmire_swamp": 4, "cragstone": 4,
		"pyre_skeleton": 4, "corrupted_dread": 2, "wight_captain": 4, "wight_blade_sorcerer": 4,
		"spectral_archer": 2, "deathtail": 2, "grave_rat": 2, "skeleton_bone_knight": 3, "skeleton_lord": 2,
		Grave.BONES: 4, Grave.EVENSONG: 1, Grave.KEY: 1, "nether_streak": 3, "eibhil_page": 2,
	}],
	Grave.JESTER_DECK: ["dereth_graveyard", {
		"dereth_graveyard": 4, "singularity_caul": 2, "dark_isle": 4, "tou_tou": 4, "mayoi": 4, "cragstone": 4, "eastham": 2,
		Grave.JESTER: 3, "pyre_skeleton": 3, "wight_captain": 3, "deathtail": 2, "spectral_archer": 4, "rytherans_apprentice": 2,
		"spectral_minion": 4, "wight_blade_sorcerer": 1,
		Grave.EYES: 3, Grave.HANDS: 2, Grave.BATON: 2, Grave.MARBLES: 2, Grave.WILD: 1, "nether_streak": 4,
	}],
	Drudge.DECK: [Drudge.FORT, {
		Drudge.FORT: 4, "cragstone": 4, "holtburg": 4, "mayoi": 4, "glenden": 4, "linvak_menhir": 4,
		"drudge_skulker": 4, "drudge_stalker": 4, "drudge_laborer": 4, Drudge.AVIATOR: 4, Drudge.BALLOON: 4,
		Drudge.BONECRUNCH: 2, "drudge_woodland_wasp": 2, "drudge_white_wasp": 2,
		"drudge_prowler": 2, "drudge_robber_baron": 2, Drudge.PLANS: 1, Drudge.RALLY: 3, "force": 2,
	}],
	Forge.SANCTUM_DECK: ["tufa", {
		"tufa": 4, "obsidian_menhir": 4, "lin": 4, "holtburg": 4, "dryreach": 4, "ayan": 4,
		"sparring_golem": 2, "invading_copper_cog_squire": 2, "invading_iron_blade_phalanx": 2,
		"wood_golem": 2, "small_obsidian_golem": 2, "copper_cog_craftsmaster": 2,
		"forge_sanctum_runner": 3, "forge_golem_frame": 4,
		"forge_copper_observer": 2, "forge_aetherium_warden": 2, "forge_pyreal_guard": 2,
		"forge_iron_rivets": 1, Forge.INFUSED_GEAR: 2, "forge_kierien_spear": 1,
		Forge.MAUL: 3, "forge_pyreal_ram": 1, "forge_sentinel_lens": 1,
		Forge.ARRAY: 1, Forge.REFIT: 1,
	}],
	Forge.WORKSHOP_DECK: [Forge.RELAY, {
		Forge.RELAY: 4, "mayoi": 4, "cragstone": 4, "nanto": 4, "tufa": 4, "ayan": 4,
		"wood_golem": 3, "small_obsidian_golem": 2, "invading_copper_cog_squire": 3, "invading_iron_blade_phalanx": 3,
		"forge_sanctum_runner": 2, "forge_pyreal_guard": 2, "forge_golem_frame": 2,
		Forge.INFUSED_GEAR: 3, Forge.ATAMARR_AEGIS: 2, Forge.LARGE_CORE: 2,
		"forge_iron_rivets": 2, Forge.MAUL: 2, "aetherium_power_core": 2, "forge_pyreal_ram": 1, "forge_sentinel_lens": 1,
		Forge.CONSTRUCTION: 2, "flame": 1, "forge_fracture": 1,
	}],
	Forge.PRISM_DECK: ["mayoi", {
		"mayoi": 4, Forge.RELAY: 3, "tufa": 4, "dryreach": 4, "tou_tou": 4, "dark_isle": 1, "dereth_graveyard": 4,
		"invading_copper_cog_squire": 2, "invading_iron_blade_phalanx": 3,
		"forge_knight_courier": 4, "forge_copper_observer": 2, "forge_aetherium_warden": 1,
		"forge_burial_golem": 2, "forge_hollow_iron": 1,
		"wood_golem": 2, "forge_sanctum_runner": 2, "forge_pyreal_guard": 3, "forge_golem_frame": 2,
		"forge_menhir_calibrator": 1, "forge_kierien_spear": 1, "forge_sentinel_lens": 1, "quiddity_orb": 1,
		Forge.ARRAY: 1, Forge.INFUSED_GEAR: 1, Forge.MAUL: 1,
		"forge_stasis_lattice": 1, "forge_unravel": 1, "force": 1, Forge.SALVAGE: 1, Chronicle.CHORIZITE: 1,
	}],
	"Holtburg Wilds": ["holtburg", {
		"holtburg": 4, "stonehold": 3, "arwic": 3, "yanshi": 3, "holtburg_menhir": 3, "alphus_menhir": 2, "lin": 4, "glenden": 2,
		"olthoi_worker": 3, "olthoi_soldier": 2, "mosswart_shaman": 2, "banderling_scout": 1,
		"creeper_mosswart": 2, "green_wasp": 3, "archer": 4, "laigus_lugian": 1, "verdant_moarsman": 1,
		"plate_armoredillo": 2, "hoary_mattekar": 2, "dire_champion_monouga": 1,
		"cragstone_axe": 1, "elysa_longbow": 2, "piercing_protection_other": 1, "rally": 2, Tactics.SHIELD: 1,
		"adjas_intervention": 2, Chronicle.HEALTH_DRAUGHT: 2, Chronicle.DISPEL_POTION: 1,
	}],
	"Linvak Waters": ["hebian_to", {
		"hebian_to": 4, "nanto": 3, "kara": 3, "shoushi": 3, "linvak_menhir": 3, "east_linvak_menhir": 2, "mayoi": 3, "cragstone": 3,
		"water_golem": 4, "glacial_golem": 3, "coral_golem": 3, "diamond_golem": 3,
		"reedshark_elder": 3, "blue_wasp": 3, "gromnie_hatchling": 2, "virindi_servant": 3,
		"black_cloud_bow": 1, "frost_iceball": 2, "sword_lost_light": 2, "force": 1, "heal": 2, Tactics.OMENS: 1,
		"ice": 1, "belly_of_lead": 1, "nullify_item_magic": 1,
	}],
	"Obsidian Badlands": ["yaraq", {
		"yaraq": 4, "al_arqas": 3, "samsur": 3, "khayyaban": 3, "tufa_menhir": 3, "obsidian_menhir": 2, "tufa": 3, "ayan": 3,
		"sandstone_golem": 2, "obsidian_golem": 3, "magma_golem": 3, "auroch_bull": 3,
		"obeloth_lugian": 3, "tusker_guard": 3, "bronze_armoredillo": 1, "sclavus_attacker": 3, "hea_windreave": 3,
		"tusked_axe": 1, "iasparailaun": 2, "hea_totem": 3, "flame": 3, "infernae": 3,
	}],
	FOUNDRY_DECK: ["tufa", {
		"tufa": 4, "ayan": 4, "obsidian_menhir": 4, "mayoi": 4, "cragstone": 4, "nanto": 4,
		"sandstone_golem": 4, "water_golem": 4, "obsidian_golem": 4, "magma_golem": 3,
		"basalt_golem": 3, "diamond_golem": 2,
		"atlan_sword": 4, "singularity_axe": 3, "quiddity_orb": 3, "asheron_raiment": 2,
		"tusked_axe": 2, "singularity_staff": 2,
	}],
	ARSENAL_DECK: ["mayoi", {
		"mayoi": 4, "cragstone": 4, "nanto": 4, "kara": 4, "linvak_menhir": 4, "east_linvak_menhir": 4,
		"iron_blade_trooper": 4, "copper_cog_guardian": 4, "kierien_watcher": 3,
		"hollow_minion": 4, "hollow_minion_invader": 3, "platinum_golem": 2,
		"aetherium_power_core": 4, "singularity_staff": 3, "quiddity_orb": 3, "asheron_raiment": 2,
		"martine_mask": 2, "sword_lost_light": 2,
	}],
	KNATH_DECK: ["dereth_graveyard", {
		"dereth_graveyard": 4, "dark_isle": 4, "tou_tou": 4, "mayoi": 4, "cragstone": 4, "hebian_to": 4,
		"knath_shard": 4, "knath_resonator": 4, "knath_ynda": 4, "knath_borret": 4, "knath_mother": 3,
		CONDUIT: 4, "quiddity_orb": 2, "belly_of_lead": 3, "nether_bolt": 4, "destructive_curse": 1,
		"forge_sanctum_runner": 2, Forge.INFUSED_GEAR: 1,
	}],
	"Asheron’s Crystal Ward": ["hebian_to", {
		"hebian_to": 4, "cragstone": 4, "mayoi": 3, "linvak_menhir": 3, "east_linvak_menhir": 2, "eastham": 2,
		"lin": 2, "holtburg": 2, "holtburg_menhir": 2,
		"asheron_legend": 3, "asheron_servant": 4, "platinum_golem": 4, "water_golem": 3, "diamond_golem": 2,
		"royal_guardian": 3, "guard": 2,
		"asheron_raiment": 3, "heal": 4, "force": 3, "lightning_bolt": 2, "sword_lost_light": 2, "rally": 1,
	}],
	"Hopeslayer’s Sending": ["tufa_menhir", {
		"tufa": 4, "ayan": 4, "yaraq": 3, "al_arqas": 3, "tufa_menhir": 4, "obsidian_menhir": 4, "cistern": 2,
		"baelzharon_legend": 2, "shadow_child": 2, "shadow_lieutenant": 2, "shadow_captain": 4, "black_ferah": 3, "ler_rhan": 3,
		"cinder": 3, "obsidian_golem": 2,
		"heart_of_shadow": 3, "sword_lost_hope": 2, "flame": 4, "infernae": 3, "shock_wave": 3,
	}],
	"Martine’s Singularity": ["mayoi", {
		"mayoi": 4, "hebian_to": 3, "nanto": 3, "shoushi": 2, "linvak_menhir": 3, "tufa": 3, "ayan": 3, "tufa_menhir": 3,
		"martine_legend": 3, "virindi_puppet": 4, "virindi_master": 3, "virindi_desecrator": 3, "virindi_director": 2,
		"lightning_bolt": 4, "force": 4, "ice": 3, "heal": 2, "shock_wave": 3, "martine_mask": 3, "martine_robe": 2,
	}],
	"Cragstone’s Rebellion": ["glenden", {
		"lin": 4, "holtburg": 4, "glenden": 4, "arwic": 3, "yanshi": 3, "holtburg_menhir": 4, "thistledown": 2,
		"thorsten_legend": 3, "rebel": 4, "guard": 4, "scout": 4, "archer": 3, "royal_guardian": 3, "vanguard": 2,
		"thorsten_armor": 3, "elysa_longbow": 2, "cragstone_axe": 2, "rally": 3, "drink": 2, "acid_stream": 1,
	}],
	"The Virindi Quiddity": ["hebian_to", {
		"hebian_to": 4, "nanto": 4, "mayoi": 4, "eastham": 4, "linvak_menhir": 4, "east_linvak_menhir": 4,
		"virindi_puppet": 3, "virindi_servant": 3, "virindi_inquisitor": 3, "virindi_interrogator": 3,
		"virindi_executor": 3, "virindi_director": 3, "portal_recall": 3, "edicts_quiddity": 3,
		"belly_of_lead": 3, "nullify_creature_magic": 2, "nullify_item_magic": 1, "singularity_staff": 3, "quiddity_orb": 3,
	}],
	"Sclavus Warband": ["tufa", {
		"tufa": 4, "ayan": 4, "yaraq": 4, "al_arqas": 4, "tufa_menhir": 4, "obsidian_menhir": 4,
		"cinder": 3, "sclavus_attacker": 3, "sclavus_raider": 3, "sclavus_marauder": 3,
		"sclavus_ritualist": 3, "shadow_captain": 3, "hastening": 3, "flame_wave": 3,
		"flame": 3, "infernae": 3, "atlan_sword": 3, "singularity_axe": 3,
	}],
	"The Olthoi Brood": ["dryreach", {
		"dryreach": 4, "lin": 4, "glenden": 4, "holtburg": 4, "holtburg_menhir": 4, "alphus_menhir": 4,
		"olthoi_worker": 4, "olthoi_gardener": 4, "olthoi_warrior": 4, "olthoi_needler": 4,
		"olthoi_legionary": 3, "adolescent_olthoi_brood_matron": 3, "olthoi_soldier": 2, "olthoi_eviscerator": 2,
		"adolescent_olthoi": 1, "olthoi_noble": 1, "young_olthoi_queen": 2,
		"strength_earth": 2, "hive_queen_carapace": 2, "acid_stream": 2,
	}],
	OLTHOI_QUEEN_DECK: ["lin", {
		"dryreach": 4, "lin": 4, "glenden": 4, "holtburg": 4, "holtburg_menhir": 4, "alphus_menhir": 4,
		"olthoi_worker": 4, "olthoi_gardener": 4, "olthoi_warrior": 4, "olthoi_needler": 4,
		"olthoi_legionary": 2, "adolescent_olthoi_brood_matron": 3, "olthoi_soldier": 2, "olthoi_eviscerator": 2,
		"olthoi_noble": 1, "young_olthoi_queen": 3,
		"strength_earth": 3, "hive_queen_carapace": 2, "acid_stream": 2,
	}],
	"Elysa’s Deliverance": ["holtburg", {
		"holtburg": 4, "lin": 4, "glenden": 4, "dryreach": 4, "holtburg_menhir": 4, "cragstone": 4,
		"elysa_legend": 3, "thorsten_legend": 3, "rebel": 3, "guard": 3, "archer": 3, "vanguard": 3,
		"elysa_longbow": 3, "cragstone_axe": 3, "rally": 3, "strength_other": 3, "heal": 3, "force": 3,
	}],
	"Gaerlan’s Citadel": ["cistern", {
		"cistern": 4, "tufa": 4, "tufa_menhir": 4, "obsidian_menhir": 4, "frostCistern": 4, "mayoi": 4,
		"gaerlan_legend": 3, "harbinger": 3, "cinder": 3, "frost": 3, "earth": 3, "magma_golem": 3,
		"flame_wave": 3, "ice": 3, "shock_wave": 2, Tactics.FLAME: 1, "portal_recall": 3, "singularity_staff": 3, "atlan_sword": 3,
	}],
	"Nuhmudira’s Blood Magic": ["al_arqas", {
		"al_arqas": 4, "samsur": 4, "tufa": 4, "khayyaban": 4, "tufa_menhir": 4, "ayan": 4,
		"nuhmudira_legend": 3, "elite_zharalim_agent": 4, "sclavus_ritualist": 3, "sclavus_attacker": 3,
		"cinder": 3, "sclavus_marauder": 2, "nuhmudira_charm": 3, "oswald_dagger": 3, "flame_wave": 3,
		"flame": 3, "shock_wave": 3, "drain_health": 3,
	}],
	"Oswald’s Daggers": ["samsur", {
		"samsur": 4, "khayyaban": 4, "tufa": 4, "yaraq": 4, "al_arqas": 4, "obsidian_menhir": 4,
		"elite_zharalim_agent": 3, "sclavus_attacker": 3, "sclavus_raider": 3, "mactavish": 3,
		"cinder": 3, "oswald_legend": 3, "oswald_dagger": 4, "oswald_dirk": 4, "atlan_sword": 1,
		"hastening": 3, "flame": 3, "flame_wave": 3,
	}],
	"Ben Ten’s Celestial Hand": ["yanshi", {
		"yanshi": 4, "lin": 4, "glenden": 4, "holtburg_menhir": 4, "hebian_to": 4, "nanto": 4,
		"celestial_hand_warrior": 4, "guard": 3, "archer": 3, "vanguard": 3, "scout": 3, "diamond_golem": 2,
		"ben_ten_tachi": 4, "ben_ten_crystal": 3, "ben_ten_statue": 3,
		"rally": 3, "heal": 3, "strength_other": 2,
	}],
	"Shadows of Tou-Tou": ["tou_tou", {
		"dark_isle": 4, "singularity_caul": 4, "tou_tou": 4, "dereth_graveyard": 4, "tufa": 4, "obsidian_menhir": 4,
		"shadow_child": 4, "shadow_lieutenant": 4, "shadow_captain": 3, "shadow_phantom": 4,
		"ler_rhan": 2, "black_ferah": 2, "baelzharon_legend": 2,
		"nether_bolt": 2, "nether_streak": 2, "weakening_curse": 2, "destructive_curse": 1,
		"forge_shadow_courier": 3, "atlan_sword": 3, "oswald_dagger": 2,
	}],
	"Defenders of Timaru": ["timaru", {
		"timaru": 8, "glenden": 4, "holtburg_menhir": 4, "cragstone": 4, "mayoi": 4,
		"aun_drumspeaker": 4, "aun_warrior": 4, "aun_shaman": 4, "aun_windreave": 4, "royal_guardian": 3, "archer": 2,
		"aun_pendant": 3, "armor_other": 1, "mana_renewal": 1, "imperil_other": 2,
		"strength_other": 3, "acid_stream": 2, "piercing_protection_other": 2, Chronicle.HEALTH_DRAUGHT: 1,
	}],
	"Blackmire Rising": ["blackmire_swamp", {
		"blackmire_swamp": 4, "dereth_graveyard": 4, "dark_isle": 4, "singularity_caul": 4, "al_arqas": 4, "yaraq": 4,
		"ruuk_scamp": 4, "ruuk_seer": 3, "guruk_hulk": 2, "lava_moarsman": 3, "falatacot_missionary": 3,
		"burun_ruuk_lout": 2, "burun_ruuk_ruffian": 2, "burun_ruuk_shaman": 2,
		"sclavus_ritualist": 2, "falatacot_crest": 3, "nether_streak": 4, "destructive_curse": 3,
		"drain_health": 2, "weakening_curse": 1,
	}],
	"Tuskers of Aphus Lassel": ["oolutanga_refuge", {
		"oolutanga_refuge": 4, "samsur": 4, "ayan": 4, "yaraq": 4, "lin": 4, "holtburg_menhir": 4,
		"tusker_guard": 1, "oolutanga_legend": 3, "tusker_crimsonback": 4, "tusker_liberator": 4, "tusker_redeemer": 4,
		"fabled_tusker_paw": 3, "tusker_wand": 3, "drink": 3, "strength_other": 3,
		"armor_other": 2, "regeneration_other": 2, "drain_health": 2, "flame": 2,
	}],
	"Hoshino Must Die": ["hoshino_fortress", {
		"hoshino_fortress": 4, "dereth_graveyard": 3, "dark_isle": 4, "blackmire_swamp": 4, "singularity_caul": 3, "cragstone": 3, "mayoi": 3,
		"hoshino_legend": 3, "spectral_minion": 4, "spectral_bushi": 3, "spectral_archer": 3,
		"spectral_bloodmage": 3, "spectral_samurai": 3, "spectral_samurai_daimyo": 2, "iron_golem_samurai": 2,
		"mirror_shard": 3, "enchanted_mnemosyne": 2, "mouryou_katana": 2, "nether_streak": 3, "weakening_curse": 3,
	}],
	"Aerbax’s Citadel": ["aerbax_citadel", {
		"aerbax_citadel": 4, "eastham": 4, "cragstone": 4, "mayoi": 4, "hebian_to": 4, "linvak_menhir": 4,
		"aerbax_legend": 3, "aerbaxs_apprentice": 3, "virindi_artificer": 3,
		"hollow_minion": 3, "minion_leader": 3, "virindi_interrogator": 3,
		"aerbaxs_shadow": 2, "virindi_desecrator": 2, "tamed_virindi": 2,
		"aerbax_mask_shard": 1, "east_gate_harmonic_crystal": 1, "quiddity_orb": 1,
		"edicts_quiddity": 3, "belly_of_lead": 1, "force_arc": 1, "force": 2, "lightning_bolt": 2,
	}],
	"Geraine’s Hosts": ["dereth_graveyard", {
		"dereth_graveyard": 4, "singularity_caul": 2, "dark_isle": 4, "blackmire_swamp": 4, "city_neftet": 4, "ayan": 3, "tufa": 3,
		"geraine_legend": 2, "filinuvekta_hieromancer": 2, "filinuvekta_exarch": 3, "gurog_henchman": 2,
		"gurog_soldier": 3, "bloodstone": 2, "skeleton_lord": 3, "falatacot_missionary": 3, "filinuvekta_emissary": 1,
		"destructive_curse": 1, "nether_streak": 3, "drain_health": 3, "dericost_blade": 3,
		"fester_other": 2, "falatacot_crest": 2, "weakening_curse": 1,
	}],
	"The Book of Eibhil": ["dereth_graveyard", {
		"dereth_graveyard": 4, "hoshino_fortress": 4, "dark_isle": 4, "tou_tou": 4, "singularity_caul": 4, "blackmire_swamp": 4,
		"geraine_legend": 2, "rytheran_legend": 3, "aerfalle_legend": 3, "skeleton": 4,
		"spectral_minion": 3, "filinuvekta_hieromancer": 4, "shade_of_lord_rytheran": 1, "filinuvekta_emissary": 1,
		"book_of_eibhil": 3, "eibhil_page": 3, "staff_of_aerfalle": 2,
		"destructive_curse": 1, "nether_arc": 2, "fester_other": 3, Tactics.WHISPERS: 1,
	}],
	ICE_TACHI_DECK: ["shoushi", {
		"shoushi": 4, "yanshi": 4, "lin": 4, "glenden": 4, "mayoi": 4, "nanto": 4,
		MUCKER: 4, "mosswart_mire_witch": 4, "mosswart_swamp_lord": 3,
		"creeper_mosswart": 4, "mosswart_shaman": 4, "mudlurk_mosswart": 4,
		ICE_TACHI: 4, "green_mire_directions": 3, "mosswart_war_paint": 2, "ice": 2, "belly_of_lead": 2,
	}],
	REED_MASKS_DECK: ["lin", {
		"lin": 4, "yanshi": 4, "shoushi": 4, "mayoi": 4, "blackmire_swamp": 4, "tou_tou": 4,
		"reed_mirestep": 4, "reed_blade": 4, "reed_siltwatch": 4, "reed_fenhook": 4,
		BRAGARA: 2, MUCKER: 3, "mosswart_mire_witch": 3, "mosswart_shaman": 3,
		ICE_TACHI: 3, "mosswart_war_paint": 2, "belly_of_lead": 2, "nether_bolt": 2,
	}],
	LOST_LIGHT_DECK: ["holtburg", {
		"holtburg": 4, "mayoi": 4, "cragstone": 4, "eastham": 4,
		"ayan": 2, "tufa": 2, "tou_tou": 2, "dereth_graveyard": 2,
		LOST_LIGHT_GUARDIAN: 3, "halls_lich": 4, "halls_lich_lord": 3, "halls_granite_golem": 4,
		"spectral_archer": 3, "skeleton_lord": 3,
		LOST_LIGHT_SWORD: 3, "superior_shield": 3, "silvery_mysterious_key": 3,
		"blue_fire_infusion": 2, "red_fire_infusion": 2, "white_fire_infusion": 2, "force": 1,
	}],
	FROST_DECK: [FROST_HAVEN, {
		FROST_HAVEN: 8, "kara": 4, "east_linvak_menhir": 4, "glenden": 4, "lin": 4,
		"snowman": 4, "snowman_sentry": 4, "two_headed_snowman": 3, "sam_snowman": 2, "elijah_snowman": 2,
		FROST_MAYOR: 2, "abominable_snowman": 2, "frost_haven_penguin": 1, "scold": 1, "robert_snowman": 3,
		"carrot_dagger": 3, "cold_shield": 3, "ice_badge": 1, "ice_box": 1,
		"snowflake": 1, "deadly_iceball": 2, "huge_snowball": 1,
	}],
	FLOCK_DECK: ["holtburg", {
		"holtburg": 4, "lin": 4, "glenden": 4, "tufa": 4, "ayan": 4, "mayoi": 4,
		"farmer_pogget": 4, "rooster": 4, "thunder_chicken": 3, COLONEL: 2, "mosswart_shaman": 4,
		FEED_SACK: 4, "scatter_feed": 4, "ben_ten_tachi": 3, "armor_other": 3, "quiddity_orb": 3, "strength_other": 2,
	}],
	GRAVE_RAT_DECK: ["dereth_graveyard", {
		"dereth_graveyard": 4, "hoshino_fortress": 4, "dark_isle": 4, "tou_tou": 4, "singularity_caul": 4, "blackmire_swamp": 4,
		"grave_rat": 18, "dericost_tome": 4, "rytherans_apprentice": 4,
		"skeleton": 3, "skeleton_bone_knight": 2, "book_of_eibhil": 2, "nether_bolt": 3,
	}],
	"House Mhoire": ["dereth_graveyard", {
		"dereth_graveyard": 4, "singularity_caul": 4, "dark_isle": 4, "blackmire_swamp": 4, "timaru": 4, "glenden": 4,
		"mhoire_legend": 3, "lady_tairla_mhoire": 3, "mhoire_soldier": 4,
		"mhoire_lieutenant": 4, "skeleton_warrior": 4,
		"mhoire_sword_virtue": 4, "house_mhoire_shield": 4, "lord_cynreft_mhoires_signet_ring": 2,
		"armor_other": 3, "regeneration_other": 3, "life_giver": 2,
	}],
	"Alliance of Linvak Tukal": ["linvak_menhir", {
		"glenden": 6, "lin": 4, "alphus_menhir": 4, "holtburg": 4, "linvak_menhir": 3, "east_linvak_menhir": 3,
		"kresovus_legend": 3, "laigus_lugian": 4, "lithos_lugian": 4, "gigas_lugian": 4,
		"royal_guardian": 3, "elysa_legend": 3,
		"star_of_tukal": 3, "armor_other": 3, "mana_renewal": 3, "heal": 3, "strength_other": 3,
	}],
	"Lost City of Neftet": ["city_neftet", {
		"city_neftet": 4, "samsur": 4, "al_arqas": 4, "yaraq": 4, "tufa": 4, "ayan": 4,
		"lesser_mu_miyah": 3, "greater_mu_miyah": 3, "guardian_mu_miyah": 3, "horrible_mu_miyah": 3,
		"baktshay_guard": 3, "anekshay": 3, "angry_desert_phyntos_swarm": 2, "agitated_desert_phyntos_swarm": 2,
		"mu_miyah_channeller": 2, "ancient_tablet_of_the_crystal_staff_level_180": 3,
		"reforged_ashbane": 3, "flame_arc": 3, "drain_health": 3,
	}],
	"Blackmire Venom": ["blackmire_swamp", {
		"holtburg": 4, "lin": 4, "dryreach": 4, "holtburg_menhir": 4, "blackmire_swamp": 4, "dark_isle": 4,
		"red_phyntos_wasp": 2, "mire_phyntos_wasp": 3, "gold_phyntos_wasp": 2, "virulent_grievver": 4,
		"tunnelling_grievver": 4, "spectral_emerald_assassin": 2, "filinuvekta_hieromancer": 3,
		"spiked_grievver": 3, "forge_mire_venom": 2, "grievver_spawn": 2,
		"fester_other": 3, "acid_stream": 4, "armor_other": 2,
	}],
	"Glenden Sky Patrol": ["glenden", {
		"glenden": 5, "lin": 4, "holtburg_menhir": 3, "cragstone": 4, "mayoi": 4, "linvak_menhir": 4,
		"blue_wasp": 4, "green_wasp": 4, "gold_phyntos_wasp": 3, "archer": 4, "bow_minion": 3, "elysa_legend": 3,
		"black_cloud_bow": 3, "elysa_longbow": 3, "force": 3, "belly_of_lead": 2, "portal_recall": 3, Chronicle.DISPEL_POTION: 1,
	}],
	"Linvak Overrun": ["glenden", {
		"glenden": 5, "lin": 4, "stonehold": 4, "alphus_menhir": 4, "arwic": 4, "tufa_menhir": 3,
		"mosswart_shaman": 4, "laigus_lugian": 4, "lithos_lugian": 4, "gigas_lugian": 4, "obeloth_lugian": 3,
		"kresovus_legend": 3, "might_of_the_lugians": 4, "mana_renewal": 4, "armor_other": 3, "flame_wave": 3,
	}],
	"Quiddity Countermagic": ["aerbax_citadel", {
		"aerbax_citadel": 4, "hebian_to": 1, "cragstone": 4, "mayoi": 4, "eastham": 4, "linvak_menhir": 4, "east_linvak_menhir": 3,
		"virindi_puppet": 4, "virindi_servant": 4, "virindi_director": 1, "virindi_executor": 2, "aerbax_legend": 1,
		"virindi_inquisitor": 2, "virindi_desecrator": 2, "virindi_artificer": 2,
		"devour_all_magic_other": 2, "belly_of_lead": 2, "portal_recall": 2, "nullify_creature_magic": 1, Chronicle.DISPEL_POTION: 1,
		"nullify_item_magic": 2, "edicts_quiddity": 2, "force": 1, Tactics.DISPEL: 1, "forge_stasis_lattice": 2, "quiddity_orb": 2,
	}],
}

const PRESET_FEATURED := {
	Grave.GRAVE_DECK: ["wight_captain", "Hold off flyers with Spectral Archers, recover fallen summons with the Page of Eibhil, and raise the Undead at Evensong."],
	Grave.JESTER_DECK: [Grave.JESTER, "Hold the lanes with Spectral Archers while you wager with the Decks of Eyes and Hands. Raise buried Undead at night."],
	Drudge.DECK: [Drudge.AVIATOR, "Send Prowlers and Robber Barons along the ground while the Aviator launches Balloons. Bonecrunch strengthens the whole horde."],
	Forge.SANCTUM_DECK: [Forge.MAUL, "Discount Assembly with free Constructs and hold the line with Foundry Guardians. Fit Aetherium-infused Gear to draw a card, then stack Equipment for the Sanctum Maul."],
	Forge.WORKSHOP_DECK: [Forge.ATAMARR_AEGIS, "Give one Construct three different upgrades to unlock Twin Blow. Protect your bearer with Atamarr’s shield and rebuild after removal with Gear Knight Construction."],
	Forge.PRISM_DECK: ["forge_knight_courier", "Tap different colors for Prismwork and use cheap artifacts to assemble Guardians and Colossi. Use the Array to turn opposing permanents into targets for artifact removal."],
	ICE_TACHI_DECK: [ICE_TACHI, "Follow the Green Mire directions to the Mucker. Fit the Ice Tachi to bind opposing lanes while your Mosswarts attack."],
	REED_MASKS_DECK: [BRAGARA, "Aerbax’s altered Mosswarts train four young scouts. Each distinct Reed Mask makes the others hit harder."],
	LOST_LIGHT_DECK: [LOST_LIGHT_SWORD, "Find the Sword, fit it to a Guardian or Lich, then use all three Fire Infusions to unlock Twin Blow."],
	FROST_DECK: [FROST_MAYOR, "Robert finds a Carrot Dagger. Cold Shields and the Ice Box protect the Snowmen with Barriers. Snowflake rewards throwing iceballs at enemy summons."],
	FLOCK_DECK: [COLONEL, "Pogget, Feed Sacks and Roosters hatch Chicken flocks. Mix green, red and blue mana to activate Confluence."],
	KNATH_DECK: ["knath_mother", "Tune a Leyline Conduit to the mana you need. Its first channel each turn gives the K’nath +1 attack, and the Mother readies spent Conduits."],
	FOUNDRY_DECK: ["obsidian_golem", "Equip Sandstone and Obsidian Golems to unlock Temper. Atlan Sword starts the attack and Singularity Axe can ready its bearer for another swing."],
	ARSENAL_DECK: ["kierien_watcher", "Power Gear Knights with Aetherium Cores. Copper Cog Guardian gives Constructs with fitted gear Barriers, and Kierien binds the enemies across from them."],
	"Elysa starter": ["rebel", "Learn the lanes with Elysa’s Isparian troops and green-blue magic."],
	"Gaerlan starter": ["harbinger", "Learn the lanes with Gaerlan’s fire, frost, and earth summons."],
	"Holtburg Wilds": ["hoary_mattekar", "Glenden Bowmen guard the sky while Mosswart Shamans help summon Mattekars. Keep mana ready for Last-Second Shield."],
	"Linvak Waters": ["water_golem", "Set up aquatic Golems and use Portal Omens to find the next threat. Recast it when you need another look."],
	"Asheron’s Crystal Ward": ["asheron_legend", "Bind enemy lanes and hold the line with Asheron’s golems."],
	"Hopeslayer’s Sending": ["baelzharon_legend", "Break through with the Hopeslayer’s Shadows and direct damage."],
	"Martine’s Singularity": ["martine_legend", "Turn Martine’s Virindi Resonance into stronger War Magic."],
	"Cragstone’s Rebellion": ["thorsten_legend", "Rally the Isparian resistance around Thorsten’s Last Stand."],
	"The Virindi Quiddity": ["virindi_executor", "Bind lanes with Belly of Lead, then clear opposing enchantments and equipment with Nullify."],
	"Sclavus Warband": ["sclavus_marauder", "Strike early with Haste and clear a crowded board with Flame Wave."],
	"The Olthoi Brood": ["young_olthoi_queen", "Fill the lanes with cheap Olthoi. Grow the hive with shared stats, Haste, Venom, and Trample."],
	OLTHOI_QUEEN_DECK: [OLTHOI_QUEEN_CARD, "The Royal Hive’s story deck. Workers, Warriors, and Needlers establish the brood before the Queen and Strength of Earth take over."],
	"Elysa’s Deliverance": ["elysa_legend", "Bring the Isparian resistance together and punish Olthoi with Elysa’s arrow."],
	"Gaerlan’s Citadel": ["gaerlan_legend", "Ready Gaerlan’s Elementals for another attack. Keep Quick Flame available to finish a wounded summon or the opposing player."],
	"Nuhmudira’s Blood Magic": ["nuhmudira_legend", "Fight alongside the Zharalim and trade health for power over the opposing lane."],
	"Oswald’s Daggers": ["oswald_legend", "Take the lane with Oswald, his blades, and MacTavish."],
	"Ben Ten’s Celestial Hand": ["ben_ten_statue", "Start in Yanshi and fight with Celestial Hand warriors, Ben Ten’s Tachi, and her Crystal."],
	"Shadows of Tou-Tou": ["shadow_lieutenant", "Weaken blockers with Void Magic, then attack with a fitted Shadow Courier to rally your other Shadows."],
	"Defenders of Timaru": ["aun_drumspeaker", "Build a line of Aun Tumeroks, clear a blocker with Acid Stream, then use Strength Other to power up the whole line."],
	"Blackmire Rising": ["falatacot_missionary", "Contest early lanes with Ruuk Louts and Ruffians. Shamans and Seers weaken blockers before the Guruks charge."],
	"Tuskers of Aphus Lassel": ["tusker_liberator", "Fight from Oolutanga’s Refuge with hasty Tuskers, shared strength, and the Fabled Tusker Paw."],
	"Hoshino Must Die": ["hoshino_legend", "Raise Spectral Bushi and Samurai Golems. Use Enchanted Mnemosynes to shield the fortress line."],
	"Aerbax’s Citadel": ["aerbax_legend", "Deploy Virindi and Hollow Minions early. Use bolts to clear a position, then let Aerbax augment the formation."],
	"Geraine’s Hosts": ["geraine_legend", "Geraine drains enemy summons while Gurog and Filinuvekta hold the lanes."],
	"The Book of Eibhil": ["book_of_eibhil", "Use Dericost Whispers to bury Undead for Rytheran, then Recast it to dig for the Book and the loose page."],
	GRAVE_RAT_DECK: ["grave_rat", "Eighteen Grave Rats form packs that grow across the board. Stock your graveyard with Dericost Tomes, then raise Undead with Rytheran’s Apprentice."],
	"House Mhoire": ["mhoire_legend", "Rebuild the Mhoire line with the Sword of Virtue, the House shield, and group healing."],
	"Alliance of Linvak Tukal": ["kresovus_legend", "Kresovus strengthens the Lugians, and the Star of Tukal hits Shadow blockers harder."],
	"Lost City of Neftet": ["guardian_mu_miyah", "Send desert swarms over the front line and use the Mu-miyah Channeller to intercept enemy flyers."],
	"Blackmire Venom": ["virulent_grievver", "Send venomous Phyntos Wasps and Grievvers through to win at ten poison counters."],
	"Glenden Sky Patrol": ["archer", "Phyntos Wasps fly over ground defenders while Glenden Bowmen and equipped archers guard the sky."],
	"Linvak Overrun": ["kresovus_legend", "Ramp into Kresovus’s Lugians and give the whole formation Trample for a finishing attack."],
	"Quiddity Countermagic": ["virindi_director", "Hold the lanes with early Virindi and Stasis Lattice. Save Dispel Weave to counter a spell and Nullify to remove a permanent."],
}

static func preset_names() -> Array:
	return ["Elysa starter", "Gaerlan starter"] + RECIPES.keys()

static func recipe(name_text: String) -> Dictionary:
	if not RECIPES.has(name_text):
		return starter(name_text.trim_suffix(" starter"))
	var source: Array = RECIPES[name_text]
	return {"name": name_text, "home": source[0], "cards": _expand_counts(source[1])}

static func _expand_counts(counts: Dictionary) -> Array:
	var cards := []
	for key: String in counts:
		for _copy in counts[key]:
			cards.append(key)
	return cards

static func color_summary(deck: Dictionary) -> String:
	var colors := {}
	for key: String in [deck.home] + deck.cards:
		if is_home(key):
			for color: String in land_colors(key): colors[color] = true
	var display: Array[String] = []
	for color: String in COLORS:
		if colors.has(color):
			display.append(color.capitalize())
	return " / ".join(display)
