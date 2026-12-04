extends RefCounted

const Catalog := preload("res://catalog.gd")
const Battlefields := preload("res://battlefields.gd")
const PATH := "user://collection-v1.json"
const PACK_SIZE := 5
const GRAVE_RAT_UNLOCK := "rytheran_legend"
const CHAPTERS := [
	["gaerlan_legend", "Gaerlan starter", "obsidian_span"],
	["elysa_legend", "Elysa’s Deliverance", "holtburg_menhir"],
	[Catalog.COLONEL, Catalog.FLOCK_DECK, "holtburg_menhir"],
	["thorsten_legend", "Cragstone’s Rebellion", "holtburg_menhir", "elysa_legend"],
	[Catalog.OLTHOI_QUEEN_CARD, Catalog.OLTHOI_QUEEN_DECK, Battlefields.ROYAL_HIVE],
	[Catalog.FROST_MAYOR, Catalog.FROST_DECK, Battlefields.FROST_HAVEN, "thorsten_legend"],
	[Catalog.LOST_LIGHT_GUARDIAN, Catalog.LOST_LIGHT_DECK, Battlefields.LOST_LIGHT, "thorsten_legend"],
	[Catalog.MUCKER, Catalog.ICE_TACHI_DECK, Battlefields.GREEN_MIRE, "elysa_legend"],
	[Catalog.BRAGARA, Catalog.REED_MASKS_DECK, Battlefields.GREEN_MIRE, Catalog.MUCKER],
	["oswald_legend", "Oswald’s Daggers", "tufa_menhir", "thorsten_legend"],
	["ben_ten_statue", "Ben Ten’s Celestial Hand", "east_linvak_menhir"],
	["kresovus_legend", "Alliance of Linvak Tukal", "linvak_menhir"],
	["oolutanga_legend", "Tuskers of Aphus Lassel", "holtburg_menhir"],
	["nuhmudira_legend", "Nuhmudira’s Blood Magic", "tufa_menhir"],
	["brem_legend", "The Virindi Quiddity", "alphus_menhir"],
	["martine_legend", "Martine’s Singularity", "alphus_menhir"],
	["aerbax_legend", "Aerbax’s Citadel", "obsidian_menhir"],
	["hoshino_legend", "Hoshino Must Die", "east_linvak_menhir"],
	["mhoire_legend", "House Mhoire", "obsidian_menhir"],
	["rytheran_legend", "The Book of Eibhil", "obsidian_menhir"],
	["aerfalle_legend", "The Book of Eibhil", "east_linvak_menhir"],
	["geraine_legend", "Geraine’s Hosts", "tufa_menhir"],
	["asheron_legend", "Asheron’s Crystal Ward", "linvak_menhir"],
	["baelzharon_legend", "Hopeslayer’s Sending", "obsidian_span"],
]
const BRIEFINGS := [
	"Gaerlan's elementals hold the crossing. Break through and carry word of the attack to Holtburg.",
	"Elysa will hear your warning once you can hold your own against the Isparian defenders.",
	"Farmer Pogget’s Chickens are drilling near the Holtburg menhir. Challenge the colonel before his flocks take over the field.",
	"Cragstone calls the resistance to the stones. Hold the line when his troops rally.",
	"Descend into the Royal Hive beneath Marae Lassel. The Queen’s Workers toughen the brood and her Warriors give it Haste. Take out the Needlers before their venom spreads.",
	"Winter has reached the Linvak Mountains. The Mayor and his Snowmen challenge you to a snowball duel in Frost Haven.",
	"The last of the seven keys opens the Halls of the Lost Light. Face the Guardian who keeps the Sword of Lost Light and the Superior Shield.",
	"Follow the directions from Shoushi to the Mosswart camp near Green Mire. Defeat the Mucker to claim Ice Tachi.",
	"Bragara’s four young scouts have taken the field. Break up the Reed Masks before their different fighting styles reinforce one another.",
	"Oswald steps out of the dunes with his dagger drawn. Keep an eye on his first strike.",
	"The Celestial Hand brings its warriors and relics to the ring. Face Ben Ten's champion in bronze.",
	"Lord Kresovus stands with the Lugians of Linvak. Keep their warband from overrunning the lanes.",
	"The Tusker King sends his toughest brawlers. Survive their first charge.",
	"Nuhmudira and the Zharalim defend the desert crossing. Her blood magic comes at a price.",
	"Lord Brem commands a Virindi formation. Break its enchantments before the lanes close.",
	"Martine turns the Singularity's resonance into stronger War Magic. Make every cast count.",
	"Aerbax marches his Hollow Minions to the ring. Break their formation before he can strengthen it.",
	"Hoshino Kei meets you with spectral warriors shielded by Mnemosynes. Break through their Barriers.",
	"House Mhoire rallies around its old relics. Stop the fallen line from rebuilding.",
	"Lord Rytheran carries the Book of Eibhil. Keep its curses from deciding the duel.",
	"Lady Aerfalle and her Dericost guards turn damage into recovery. Press the attack before they can heal.",
	"Geraine's hosts bring Falatacot magic to the desert. Deal with the curses before committing a full line.",
	"Asheron guards the crystal ward with his golems. Find an opening while your summons are bound.",
	"Bael’Zharon returns to the Span. Face the Hopeslayer and withstand the Fourth Sending.",
]

var owned := {}
var cleared: Array[String] = []
var packs: Array[String] = []
var rewarded: Array[String] = []
var lan_wins := 0
var save_path := PATH
var rng := RandomNumberGenerator.new()

static func counts_for(deck: Dictionary) -> Dictionary:
	var counts := {}
	for key: String in deck.cards: counts[key] = int(counts.get(key, 0)) + 1
	counts[deck.home] = maxi(1, int(counts.get(deck.home, 0)))
	return counts

static func chapter(key: String) -> Array:
	for entry: Array in CHAPTERS:
		if entry[0] == key: return entry
	return []

static func chapter_title(key: String) -> String:
	match key:
		Catalog.LOST_LIGHT_GUARDIAN: return "Sword of Lost Light Quest"
		Catalog.MUCKER: return "Ice Tachi Quest"
		Catalog.BRAGARA: return Catalog.REED_MASKS_DECK
	return Catalog.card_name(key)

static func first_clear_cards(key: String) -> Array[String]:
	if key == Catalog.LOST_LIGHT_GUARDIAN: return [Catalog.LOST_LIGHT_SWORD, "superior_shield"]
	if key == Catalog.MUCKER: return [Catalog.ICE_TACHI]
	return [key]

static func opponent(key: String) -> Dictionary:
	var entry := chapter(key)
	var deck := Catalog.recipe(entry[1])
	if key == "aerfalle_legend":
		deck.name = "Aerfalle’s Dericost Guard"
		for index in deck.cards.size():
			if deck.cards[index] == "rytheran_legend": deck.cards[index] = "mana_infused_acid_war_staff_of_aerfalle"
	if key not in deck.cards:
		for index in deck.cards.size():
			if not Catalog.is_home(deck.cards[index]):
				deck.cards[index] = key
				break
	return deck

func restore(existing_decks: Array) -> void:
	rng.randomize()
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path)) if FileAccess.file_exists(save_path) else null
	if stored is Dictionary:
		_load(stored)
		if _grant_deck_cards(Catalog.starter("Elysa")): _save()
		return
	for deck: Dictionary in [Catalog.starter("Elysa")] + existing_decks:
		if deck.get("from_account") == true: continue
		_grant_deck_cards(deck)
	_save()

func _grant_deck_cards(deck: Dictionary) -> bool:
	var changed := false
	var counts := counts_for(deck)
	for key: String in counts:
		if counts[key] <= count(key): continue
		owned[key] = counts[key]
		changed = true
	return changed

func count(key: String) -> int:
	return int(owned.get(key, 0))

func copies_available(key: String) -> int:
	var collected := count(key)
	return Catalog.DECK_SIZE if collected > 0 and Catalog.unlimited_deck_copies(key) else collected

func supports(deck: Dictionary) -> bool:
	var counts := counts_for(deck)
	for key: String in counts:
		if copies_available(key) < counts[key]: return false
	return true

static func prerequisite(index: int) -> String:
	if index == 0: return ""
	var entry: Array = CHAPTERS[index]
	return entry[3] if entry.size() > 3 else CHAPTERS[index - 1][0]

func available(index: int) -> bool:
	var required := prerequisite(index)
	return required.is_empty() or required in cleared

func reward(match_id: String, chapter_key: String, is_multiplayer: bool, is_online := false) -> String:
	if match_id.is_empty() or match_id in rewarded: return ""
	var entry := chapter(chapter_key)
	if not is_multiplayer and (entry.is_empty() or not available(CHAPTERS.find(entry))): return ""
	var previous := _profile().duplicate(true)
	rewarded.append(match_id)
	if rewarded.size() > 256: rewarded.pop_front()
	var message: String
	if is_multiplayer:
		lan_wins += 1
		packs.append("")
		message = "Online victory earned 1 booster pack." if is_online else "LAN victory earned 1 booster pack."
	elif chapter_key in cleared:
		packs.append(chapter_key)
		message = "Story victory earned 1 booster pack."
	else:
		cleared.append(chapter_key)
		var loot := first_clear_cards(chapter_key)
		for card: String in loot: owned[card] = count(card) + 1
		packs.append(chapter_key)
		packs.append(chapter_key)
		message = "First clear unlocked %s plus 2 booster packs." % " and ".join(loot.map(Catalog.card_name))
	if not is_multiplayer and chapter_key == GRAVE_RAT_UNLOCK and count("grave_rat") == 0:
		owned.grave_rat = 1
		message += " Grave Rat is now unlocked for any number of deck copies."
	if _save(): return message
	_load(previous)
	return "Could not save your victory rewards."

func open_pack() -> Array[String]:
	if packs.is_empty(): return []
	var previous := _profile().duplicate(true)
	var source: String = packs.pop_front()
	var theme: Array = [] if source.is_empty() else counts_for(opponent(source)).keys()
	if source == Catalog.BRAGARA: theme = Catalog.REED_MASKS
	var cards: Array[String] = []
	var collectible := Catalog.CARDS.keys()
	collectible.erase(Catalog.CHICKEN)
	for slot in PACK_SIZE:
		var pool: Array = theme if slot < 3 and not theme.is_empty() else collectible
		var candidates := pool.filter(func(key: String) -> bool: return key not in cards and (slot >= 3 or count(key) == 0))
		if candidates.is_empty() and slot < 3 and source == Catalog.BRAGARA:
			candidates = pool.filter(func(key: String) -> bool: return key not in cards)
		if candidates.is_empty() and slot < 3:
			candidates = collectible.filter(func(key: String) -> bool: return count(key) == 0 and key not in cards)
		if candidates.is_empty():
			candidates = pool.filter(func(key: String) -> bool: return key not in cards)
		var key: String = candidates[rng.randi_range(0, candidates.size() - 1)]
		cards.append(key)
		owned[key] = count(key) + 1
	if _save(): return cards
	_load(previous)
	return []

func _profile() -> Dictionary:
	return {"owned": owned, "cleared": cleared, "packs": packs, "rewarded": rewarded, "lan_wins": lan_wins}

func _load(data: Dictionary) -> void:
	owned.clear()
	var counts: Variant = data.get("owned")
	if counts is Dictionary:
		for key: String in counts:
			if Catalog.CARDS.has(key) and (counts[key] is float or counts[key] is int) and int(counts[key]) > 0:
				owned[key] = int(counts[key])
	cleared.assign(_valid_chapters(data.get("cleared")))
	packs.assign(_valid_chapters(data.get("packs"), true))
	var ids: Variant = data.get("rewarded")
	rewarded.assign(ids.filter(func(id: Variant) -> bool: return id is String).slice(-256) if ids is Array else [])
	lan_wins = maxi(0, int(data.get("lan_wins", 0)))

func _valid_chapters(keys: Variant, allow_generic := false) -> Array:
	if not keys is Array: return []
	return keys.filter(func(key: Variant) -> bool:
		return key is String and ((allow_generic and key.is_empty()) or not chapter(key).is_empty())
	)

func _save() -> bool:
	var temporary := "%s.%d.tmp" % [save_path, OS.get_process_id()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(_profile()))
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(temporary, save_path) == OK
