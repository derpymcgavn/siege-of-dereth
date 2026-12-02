extends RefCounted

const GRAVE_SET := "Graveyard at Evensong"
const JESTER_DECK := "Jester’s Madness"
const GRAVE_DECK := "Mhoire After Dark"
const JESTER := "grave_jester"
const BONES := "exhumed_bones"
const SEAL := "dawnsong_seal"
const EVENSONG := "call_evensong"
const KEY := "ornate_bone_key"
const EYES := "jester_eyes"
const HANDS := "jester_hands"
const TOKEN := "jester_token"
const MARBLES := "jester_marbles"
const BATON := "jester_baton"
const WILD := "jester_wild"

const CARDS := {
	"pyre_skeleton": ["Pyre Skeleton", "violet", "unit", 2, 2, 2, ""],
	"corrupted_dread": ["Corrupted Dread", "violet", "unit", 3, 2, 4, ""],
	"wight_captain": ["Wight Captain", "violet", "unit", 3, 2, 3, "Watchful"],
	"wight_blade_sorcerer": ["Wight Blade Sorcerer", "violet", "unit", 4, 2, 3, ""],
	"corrupted_pyre_oak": ["Corrupted Pyre Oak", "violet", "unit", 5, 4, 5, "Reach"],
	"deathtail": ["DeathTail", "violet", "unit", 4, 3, 4, "Haste"],
	JESTER: ["The Jester", "blue", "unit", 4, 2, 4, ""],
	BONES: ["Exhumed Bones", "violet", "sorcery", 2, 0],
	SEAL: ["Dawnsong Seal", "blue", "sorcery", 2, 0],
	EVENSONG: ["Call of Evensong", "violet", "sorcery", 1, 0],
	KEY: ["Ornate Bone Key", "colorless", "artifact", 2, 0, 0, ""],
	EYES: ["Deck of Eyes", "blue", "artifact", 2, 0, 0, ""],
	HANDS: ["Deck of Hands", "colorless", "artifact", 3, 0, 0, ""],
	TOKEN: ["Jester’s Token", "colorless", "artifact", 1, 0, 0, ""],
	MARBLES: ["Jester’s Lost Marbles", "blue", "sorcery", 2, 0],
	BATON: ["Jester’s Baton", "violet", "artifact", 2, 1, 1, ""],
	WILD: ["The Jester’s Wild Card", "violet", "sorcery", 2, 0],
}
const FAMILY := {
	"pyre_skeleton": "Undead", "corrupted_dread": "Undead", "wight_captain": "Undead",
	"wight_blade_sorcerer": "Undead", "corrupted_pyre_oak": "Elemental", "deathtail": "Rat", JESTER: "Undead",
}
const NIGHT_ATTACK := {"wight_captain": 2, "corrupted_pyre_oak": 2}
const LEGENDS := {
	"corrupted_pyre_oak": ["Burning Wood", "While it’s night, this summon has +2 attack and Breakthrough."],
	"deathtail": ["Rat Burrow", "When summoned, bury two of your cards. At night, also give your Grave Rat packs Ward 2."],
	JESTER: ["Missing Decks", "Wager when summoned. If you reveal a summon, take it into hand and bind the enemy facing the Jester. Otherwise bury it, then each player buries one more card."],
}
const SPECIAL_TEXT := {
	"pyre_skeleton": "By day, gain Ward 1 when summoned.",
	"corrupted_dread": "By day, restore 2 health to your player when summoned.",
	"wight_captain": "While it’s night, this summon has +2 attack.",
	"wight_blade_sorcerer": "At night, when summoned, Raise your latest nonlegendary Undead costing up to 3 into the first open position.",
	BONES: "Bury two of your cards. At night, then Raise your latest nonlegendary Undead costing up to 3 into the first open position.",
	SEAL: "Set the battlefield to day. Seal up to two of the latest Undead summons in the opposing graveyard.",
	EVENSONG: "Set the battlefield to night. Bury two of your cards.",
	KEY: "When played at night, Raise your latest nonlegendary Undead costing up to 2 into the first open position.",
	EYES: "Wager. If you reveal a spell, take it into hand and the opponent buries two cards. Otherwise bury it, then draw a card.",
	HANDS: "Wager. If you reveal a nonlegendary summon costing up to 3 and have room, put it in the first open position without triggering its summon ability. Otherwise bury it and restore 2 player health.",
	TOKEN: "When played, each player buries one card.",
	MARBLES: "Bury two of your cards, then draw a card. At night, the opponent also buries two cards.",
	BATON: "At night, the fitted summon gains Opening Blow.",
	WILD: "Repeat the wager of the latest Deck of Eyes or Deck of Hands in your graveyard. If neither is there, each player buries two cards.",
}
const RELICS := [KEY, EYES, HANDS, TOKEN]
const VISUALS := {BONES: "dericost_tome", EVENSONG: "destructive_curse", SEAL: "nullify_creature_magic", WILD: EYES}

static func story_for(key: String) -> String:
	return JESTER_DECK if key in [JESTER, EYES, HANDS, TOKEN, MARBLES, BATON, WILD] else GRAVE_SET
