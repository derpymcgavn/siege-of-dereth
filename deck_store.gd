extends RefCounted

const Catalog := preload("res://catalog.gd")
const SAVE_PATH := "user://decks-v1.json"
var decks: Array[Dictionary] = []
var selected := 0
var save_failed := false
var collection: RefCounted

func restore() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH)) if FileAccess.file_exists(SAVE_PATH) else null
	if data is Dictionary and data.get("decks") is Array:
		for candidate: Variant in data.decks:
			if Catalog.valid_deck(candidate, true):
				var name_text: String = str(candidate.get("name", "")).strip_edges().substr(0, 36)
				decks.append({"name": "Custom deck" if name_text.is_empty() else name_text,
					"home": candidate.home, "cards": candidate.cards.duplicate()})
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
	return collection.copies_available(key) if collection != null else Catalog.DECK_SIZE

func can_play(deck: Dictionary) -> bool:
	return Catalog.valid_deck(deck) and (collection == null or collection.supports(deck))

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

func save() -> void:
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
