extends RefCounted

const DEFAULT := "obsidian_span"
const ROYAL_HIVE := "royal_hive"
const ROYAL_HIVE_CELL := "0288010B"
const ROYAL_HIVE_FLOOR := -90.0
const FROST_HAVEN := "frost_haven"
const LOST_LIGHT := "lost_light_halls"
const GREEN_MIRE := "green_mire_camp"
const DRUDGE_FORT := "drudge_fort"
const GRAVEYARD := "dereth_graveyard"
const LOST_LIGHT_CELL := "01CE011E"
const LOST_LIGHT_FLOOR := -18.0
# Menhir offsets put the duel beside the original ring and keep it in the camera's background.
const MAPS := {
	DEFAULT: ["Obsidian Span", "obsidian-span", Vector2(65, 60)],
	"holtburg_menhir": ["Holtburg Menhir Ring", "menhir-holtburg_menhir", Vector2(15, 12)],
	"tufa_menhir": ["Tufa Menhir Ring", "menhir-tufa_menhir", Vector2(14, -23)],
	"linvak_menhir": ["West Linvak Menhir Ring", "menhir-linvak_menhir", Vector2(12, 12)],
	"east_linvak_menhir": ["East Linvak Menhir Ring", "menhir-east_linvak_menhir", Vector2(12, 8)],
	"alphus_menhir": ["Mount Alphus Menhir Ring", "menhir-alphus_menhir", Vector2(14, 12)],
	"obsidian_menhir": ["Obsidian Rim Menhir Ring", "menhir-obsidian_menhir", Vector2(12, 8)],
	ROYAL_HIVE: ["Royal Hive · Queen’s Chamber", "royal-hive", Vector2(60, 70)],
	FROST_HAVEN: ["Frost Haven", "frost-haven", Vector2(36, -136)],
	LOST_LIGHT: ["Halls of the Lost Light", "lost-light-halls", Vector2(50, 42)],
	GREEN_MIRE: ["Green Mire Mosswart Camp", "green-mire", Vector2(29.4, -11.7)],
	DRUDGE_FORT: ["Drudge Fort · West of Cragstone", "drudge-fort", Vector2(11, -117)],
	GRAVEYARD: ["Dereth Graveyard", "dereth-graveyard", Vector2(96, -144)],
}

static func title(key: String) -> String:
	return MAPS.get(key, MAPS[DEFAULT])[0]
