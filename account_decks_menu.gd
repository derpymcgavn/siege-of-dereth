extends Window

const Catalog := preload("res://catalog.gd")
const UI := preload("res://dat_ui.gd")

var request: Callable
var load_deck: Callable
var current: Dictionary
var entries: ItemList
var save_new: Button
var load_copy: Button
var replace: Button
var remove: Button
var refresh: Button
var status: Label
var busy := false
var loaded := false

func _ready() -> void:
	title = "Account decks"
	close_requested.connect(queue_free)
	var body := UI.window_body(self)
	var top := UI.row(body, 8)
	var selected_title := UI.label("Current deck · " + str(current.name), 15, UI.PAPER, true)
	selected_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	selected_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(selected_title)
	refresh = UI.button("Refresh", _load.bind({}))
	top.add_child(refresh)
	entries = ItemList.new()
	entries.name = "AccountDeckList"
	entries.size_flags_vertical = Control.SIZE_EXPAND_FILL
	entries.custom_minimum_size.y = 195
	entries.item_selected.connect(func(_index: int) -> void: _update_actions())
	body.add_child(entries)
	var actions := UI.row(body, 8)
	save_new = UI.button("Save current", _load.bind({"action": "add", "deck": _deck_payload()}))
	save_new.name = "SaveAccountDeck"
	load_copy = UI.button("Load copy", _load_copy)
	load_copy.name = "LoadAccountDeck"
	replace = UI.button("Replace selected", _confirm.bind("update"))
	remove = UI.button("Delete", _confirm.bind("remove"))
	for button in [save_new, load_copy, replace, remove]: actions.add_child(button)
	status = UI.label("", 14, UI.PAPER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	_load({})

func _deck_payload() -> Dictionary:
	return {"name": current.name, "home": current.home, "cards": current.cards}

func _selected() -> Dictionary:
	var selection := entries.get_selected_items()
	return {} if selection.is_empty() else entries.get_item_metadata(selection[0])

func _load_copy() -> void:
	if load_deck.call(_selected()): queue_free()
	else: status.text = "This build cannot open the selected deck."

func _confirm(action: String) -> void:
	var deck := _selected()
	if deck.is_empty(): return
	var prompt := ConfirmationDialog.new()
	prompt.title = "Replace account deck" if action == "update" else "Delete account deck"
	prompt.dialog_text = "Replace “%s” on your account with “%s”?" % [deck.name, current.name] if action == "update" \
		else "Delete “%s” from your account library?" % deck.name
	prompt.confirmed.connect(func() -> void:
		prompt.queue_free()
		var payload := {"action": action, "id": deck.id, "revision": int(deck.revision)}
		if action == "update": payload.deck = _deck_payload()
		_load(payload)
	)
	prompt.canceled.connect(prompt.queue_free)
	prompt.popup_exclusive_centered(self, Vector2i(430, 110))

func _load(payload: Dictionary) -> void:
	if busy: return
	busy = true
	_update_actions()
	status.text = "Loading account decks…" if payload.is_empty() else "Saving account decks…"
	var result: Dictionary = await request.call(payload)
	if is_queued_for_deletion(): return
	busy = false
	if result.code != 200 or not result.data is Array:
		status.text = str(result.data.get("message", "Account decks are unavailable.")) if result.data is Dictionary else "Account decks are unavailable."
		if result.code == 429: status.text = "Too many changes. Try again in a minute."
		_update_actions()
		return
	loaded = true
	entries.clear()
	for deck: Variant in result.data:
		if not deck is Dictionary or not deck.get("id") is String or not deck.get("name") is String or not deck.get("cards") is Array: continue
		var index := entries.add_item("%s  ·  %d / %d cards" % [deck.name, deck.cards.size(), Catalog.DECK_SIZE])
		entries.set_item_metadata(index, deck)
		if not Catalog.is_deck_list(deck):
			entries.set_item_tooltip(index, "Update the game to open this deck.")
		else:
			var problem := Catalog.deck_problem(deck, true)
			if not problem.is_empty(): entries.set_item_tooltip(index, problem)
	if payload.is_empty(): status.text = "No account decks yet." if entries.item_count == 0 else ""
	else: status.text = "Account deck deleted." if payload.action == "remove" else "Deck saved to your account."
	_update_actions()

func _update_actions() -> void:
	var picked := _selected()
	save_new.disabled = busy or not loaded
	refresh.disabled = busy
	load_copy.disabled = busy or not Catalog.is_deck_list(picked)
	replace.disabled = busy or picked.is_empty()
	remove.disabled = busy or picked.is_empty()
