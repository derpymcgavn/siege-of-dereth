extends RefCounted

const DISPEL := "dispel_weave"
const SHIELD := "last_second_shield"
const FLAME := "quick_flame"
const OMENS := "portal_omens"
const WHISPERS := "dericost_whispers"
const REACTIONS := [DISPEL, SHIELD, FLAME]
const RECAST_COSTS := {OMENS: 2, WHISPERS: 3}
const MAX_CHAIN := 8

const CARDS := {
	DISPEL: ["Dispel Weave", "blue", "sorcery", 2, 0],
	SHIELD: ["Last-Second Shield", "green", "sorcery", 1, 0],
	FLAME: ["Quick Flame", "red", "damage", 2, 2],
	OMENS: ["Portal Omens", "blue", "sorcery", 1, 0],
	WHISPERS: ["Dericost Whispers", "violet", "sorcery", 2, 0],
}
const TEXT := {
	DISPEL: "Reaction — Dispel an opposing spell in the Spell Chain.",
	SHIELD: "Reaction — Give a friendly summon Barrier 2.",
	FLAME: "Reaction — Deal 2 damage to an opposing summon or player.",
	OMENS: "Foresee 2, then draw a card. Recast 2.",
	WHISPERS: "Sift 2, then draw a card. Recast 3.",
}
const VISUALS := {
	DISPEL: "devour_all_magic_other", SHIELD: "piercing_protection_other", FLAME: "flame",
	OMENS: "portal_recall", WHISPERS: "dericost_tome",
}
