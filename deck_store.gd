extends RefCounted

const Catalog := preload("res://catalog.gd")
const SAVE_PATH := "user://decks-v1.json"
var decks: Array[Dictionary] = []
var selected := 0
var save_failed := false
var collection: RefCounted
var admin_collection := false

func restore() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH)) if FileAccess.file_exists(SAVE_PATH) else null
	if data is Dictionary and data.get("decks") is Array:
		for candidate: Variant in data.decks:
			if Catalog.is_deck_list(candidate):
				var name_text: String = str(candidate.get("name", "")).strip_edges().substr(0, 36)
				var deck := {"name": "Custom deck" if name_text.is_empty() else name_text,
					"home": candidate.home, "cards": candidate.cards.duplicate()}
				if candidate.get("from_account") == true: deck.from_account = true
				decks.append(deck)
		if not decks.is_empty() and (data.get("selected") is float or data.get("selected") is int):
			selected = clampi(int(data.selected), 0, decks.size() - 1)
	if decks.is_empty():
		decks = [Catalog.starter("Elysa")]

func current() -> Dictionary:
	return decks[selected]

func add_deck() -> void:
	decks.append({"name": "Deck %d" % (decks.size() + 1), "home": "lin", "cards": []})
	selected = decks.size() - 1
	save()

func owned_copies(key: String) -> int:
	if admin_collection: return Catalog.DECK_SIZE if Catalog.CARDS.has(key) and key != Catalog.CHICKEN else 0
	return collection.copies_available(key) if collection != null else Catalog.DECK_SIZE

func can_play(deck: Dictionary) -> bool:
	return play_problem(deck).is_empty()

func play_problem(deck: Dictionary) -> String:
	var problem := Catalog.deck_problem(deck)
	if not problem.is_empty(): return problem
	if not admin_collection and collection != null and not collection.supports(deck):
		return "Unlock the missing cards on this device to play this deck."
	return ""

func can_add_card(key: String) -> bool:
	var cards: Array = current().cards
	return cards.size() < Catalog.DECK_SIZE and cards.count(key) < owned_copies(key) \
		and (Catalog.unlimited_deck_copies(key) or Catalog.deck_copy_count(cards, key) < Catalog.STANDARD_COPY_LIMIT)

func add_recipe(name_text: String) -> void:
	var deck := Catalog.recipe(name_text)
	if not can_play(deck): return
	decks.append(deck)
	selected = decks.size() - 1
	save()

func copy_deck() -> void:
	var source: Dictionary = current().duplicate(true)
	source.name = str(source.name).substr(0, 29) + " copy"
	decks.append(source)
	selected = decks.size() - 1
	save()

func import_account_deck(source: Dictionary) -> bool:
	if not Catalog.is_deck_list(source) or not source.get("name") is String: return false
	var title: String = source.name.strip_edges().left(36)
	if title.is_empty(): return false
	for index in decks.size():
		var deck := decks[index]
		if deck.name == title and deck.home == source.home and deck.cards == source.cards:
			selected = index
			save()
			return true
	decks.append({"name": title, "home": source.home, "cards": source.cards.duplicate(), "from_account": true})
	selected = decks.size() - 1
	save()
	return true

func save() -> void:
	if admin_collection and collection != null:
		for deck: Dictionary in decks:
			if not collection.supports(deck): deck.from_account = true
	var temporary := "%s.%d.tmp" % [SAVE_PATH, OS.get_process_id()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		save_failed = true
		return
	file.store_string(JSON.stringify({"decks": decks, "selected": selected}, "\t"))
	save_failed = file.get_error() != OK
	file.close()
	if not save_failed:
		save_failed = DirAccess.rename_absolute(temporary, SAVE_PATH) != OK
