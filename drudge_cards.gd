extends RefCounted

const STORY := "Drudge Fort"
const DECK := "Drudge Horde"
const FORT := "drudge_fort"
const AVIATOR := "drudge_aviator"
const BALLOON := "drudge_balloon"
const BONECRUNCH := "drudge_bonecrunch"
const PLANS := "drudge_flying_plans"
const RALLY := "drudge_horde_rally"

const CARDS := {
	FORT: ["Drudge Fort", "green", "town", "Landmark"],
	"drudge_stalker": ["Drudge Stalker", "green", "unit", 2, 2, 2, "Haste"],
	"drudge_laborer": ["Drudge Laborer", "green", "unit", 2, 1, 3, "Reach"],
	AVIATOR: ["Drudge Aviator", "blue", "unit", 4, 2, 3, "Flying"],
	BALLOON: ["Drudge Balloon", "colorless", "unit", 2, 1, 3, "Flying"],
	BONECRUNCH: ["Bonecrunch", "green", "unit", 5, 4, 5, "Trample"],
	PLANS: ["Flying Machine Plans", "blue", "sorcery", 2, 0],
	RALLY: ["Drudge Horde Rally", "green", "enchantment", 3, 0],
	"drudge_woodland_wasp": ["Woodland Phyntos Wasp", "green", "unit", 2, 1, 2, "Flying"],
	"drudge_white_wasp": ["White Phyntos Wasp", "blue", "unit", 2, 2, 1, "Flying"],
	"drudge_virindi_observer": ["Virindi Observer", "violet", "unit", 3, 2, 3, "Flying"],
}
const FAMILY := {
	AVIATOR: "Drudge", BALLOON: "Drudge", BONECRUNCH: "Drudge",
	"drudge_stalker": "Drudge", "drudge_laborer": "Drudge",
	"drudge_woodland_wasp": "Wasp", "drudge_white_wasp": "Wasp", "drudge_virindi_observer": "Virindi",
}
const LEGENDS := {
	BONECRUNCH: ["Prodigal Drudge", "When summoned, give your other Drudge summons +1 attack and +1 health."],
}
const SPECIAL_TEXT := {
	AVIATOR: "When summoned, launch a Drudge Balloon from your deck into an open adjacent lane.",
	PLANS: "Put a Drudge Balloon from your deck into your hand. If none remain, draw a card.",
}
const ENCHANTMENTS := {RALLY: ["Drudge", 1, ""]}
const VISUALS := {PLANS: "green_mire_directions", RALLY: "drudge_bonecrunch"}
