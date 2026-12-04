extends VBoxContainer

const Catalog := preload("res://catalog.gd")
const UI := preload("res://dat_ui.gd")
const CardTile := preload("res://card_tile.gd")
const CardFace := preload("res://card_face.gd")
const TYPES := ["All types", "Mana lands", "Summons", "Spells", "Artifacts", "Legends", "Sorceries", "Enchantments"]
const PAGE_SIZE := 40

var store: RefCounted
var play_solo: Callable
var deck_menu: OptionButton
var home_menu: OptionButton
var name_field: LineEdit
var filter: LineEdit
var affinity: OptionButton
var kind_filter: OptionButton
var story_filter: OptionButton
var collection_scroll: ScrollContainer
var previous_page: Button
var next_page: Button
var page_label: Label
var matching_cards: Array[String] = []
var page := 0
var count_label: Label
var mana_label: Label
var save_label: Label
var grid: GridContainer
var list: VBoxContainer
var play_button: Button
var home_keys: Array[String] = []
var available_cards: Dictionary = {}
var card_inspector: Control
var preset_preview: ColorRect

func configure(deck_store: RefCounted, play_callback: Callable, inspector: Control, account_decks := Callable()) -> void:
	store = deck_store
	play_solo = play_callback
	card_inspector = inspector
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var split := UI.row(self, 12)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var collection := UI.panel(split)
	collection.get_parent().size_flags_stretch_ratio = 2.5
	var collection_header := UI.row(collection)
	var collection_title := UI.label("Card collection", 27, UI.PAPER, true)
	collection_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	collection_header.add_child(collection_title)
	var owned_designs: int = store.collection.owned.size() if store.collection != null else Catalog.CARDS.size()
	var collection_status := "Admin · All collectible cards" if store.admin_collection else "%d / %d owned" % [owned_designs, Catalog.CARDS.size()]
	collection_header.add_child(UI.badge(collection_status, UI.MUTED, UI.INK))
	collection.add_child(UI.label("Click to add a copy. Right-click or focus a card and press I to inspect.", 14, UI.MUTED))
	var fields := UI.row(collection)
	filter = LineEdit.new()
	filter.name = "CardSearch"
	filter.placeholder_text = "Search card names"
	filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields.add_child(filter)
	filter.text_changed.connect(func(_text: String) -> void: _populate_collection())
	affinity = _options(["All colors"] + Catalog.CARD_COLORS.map(func(color: String) -> String: return color.capitalize()))
	fields.add_child(affinity)
	affinity.item_selected.connect(func(_index: int) -> void: _populate_collection())
	kind_filter = _options(TYPES)
	fields.add_child(kind_filter)
	kind_filter.item_selected.connect(func(_index: int) -> void: _populate_collection())
	var paging := UI.row(collection, 8)
	story_filter = _options(["All stories"] + Catalog.story_names())
	story_filter.name = "StoryFilter"
	story_filter.size_flags_horizontal = SIZE_EXPAND_FILL
	story_filter.fit_to_longest_item = false
	paging.add_child(story_filter)
	story_filter.item_selected.connect(func(_index: int) -> void: _populate_collection())
	previous_page = UI.button("‹", _change_page.bind(-1))
	previous_page.name = "PreviousCards"
	previous_page.tooltip_text = "Previous page of cards"
	paging.add_child(previous_page)
	page_label = UI.label("", 14, UI.MUTED)
	page_label.name = "CollectionPage"
	page_label.custom_minimum_size.x = 130
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paging.add_child(page_label)
	next_page = UI.button("›", _change_page.bind(1))
	next_page.name = "NextCards"
	next_page.tooltip_text = "Next page of cards"
	paging.add_child(next_page)
	collection_scroll = UI.scroll(collection)
	grid = GridContainer.new()
	grid.name = "CollectionGrid"
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 9)
	collection_scroll.add_child(grid)

	var editing := UI.panel(split)
	editing.custom_minimum_size.x = 330
	var deck_header := UI.row(editing, 8)
	var deck_title := UI.label("Your deck", 27, UI.PAPER, true)
	deck_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_header.add_child(deck_title)
	if account_decks.is_valid():
		var library := UI.button("Account decks", account_decks)
		library.name = "AccountDecksButton"
		deck_header.add_child(library)
	deck_menu = OptionButton.new()
	deck_menu.name = "SavedDecks"
	editing.add_child(deck_menu)
	deck_menu.item_selected.connect(func(index: int) -> void:
		store.selected = index
		store.save()
		_refresh_deck_fields()
	)
	var edit_actions := UI.row(editing, 6)
	edit_actions.add_child(UI.button("New deck", func() -> void:
		store.add_deck()
		_refresh_deck_fields()
	))
	edit_actions.add_child(UI.button("Duplicate", func() -> void:
		store.copy_deck()
		_refresh_deck_fields()
	))
	var recipes := OptionButton.new()
	recipes.name = "ExpansionDecks"
	recipes.add_item("Load preset…")
	recipes.set_item_disabled(0, true)
	var recipe_names := Catalog.preset_names()
	for recipe: String in recipe_names:
		recipes.add_item(recipe)
		recipes.set_item_disabled(recipes.item_count - 1, not store.can_play(Catalog.recipe(recipe)))
	recipes.select(0)
	var recipe_row := UI.row(editing, 6)
	recipes.size_flags_horizontal = SIZE_EXPAND_FILL
	recipes.fit_to_longest_item = false
	recipe_row.add_child(recipes)
	var preview := UI.button("Preview presets", _preview_presets)
	preview.name = "PreviewPresets"
	recipe_row.add_child(preview)
	recipes.item_selected.connect(func(index: int) -> void:
		store.add_recipe(recipe_names[index - 1])
		recipes.select(0)
		_refresh_deck_fields()
	)
	name_field = LineEdit.new()
	name_field.name = "DeckName"
	name_field.max_length = 36
	name_field.placeholder_text = "Deck name"
	name_field.tooltip_text = "Rename this deck"
	editing.add_child(name_field)
	name_field.text_changed.connect(_rename_deck)
	editing.add_child(UI.label("Starting location", 14, UI.MUTED))
	home_menu = OptionButton.new()
	home_menu.name = "HomeTown"
	for key: String in _collection_order():
		if Catalog.is_home(key):
			home_keys.append(key)
			home_menu.add_icon_item(UI.art("icon-" + Catalog.CARDS[key][1]), Catalog.card_name(key))
			home_menu.set_item_disabled(home_menu.item_count - 1, store.owned_copies(key) < 1)
	editing.add_child(home_menu)
	home_menu.item_selected.connect(func(index: int) -> void:
		if store.owned_copies(home_keys[index]) < 1: return
		store.current().home = home_keys[index]
		store.save()
		_refresh_deck_list()
	)
	var status_row := UI.row(editing, 10)
	count_label = UI.label("", 18, UI.MINT, true)
	count_label.name = "DeckCount"
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(count_label)
	mana_label = UI.label("", 14, UI.MUTED)
	status_row.add_child(mana_label)

	var deck_scroll := UI.scroll(editing)
	list = VBoxContainer.new()
	list.name = "DeckCards"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3)
	deck_scroll.add_child(list)
	save_label = UI.label("", 13, UI.MUTED)
	save_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	editing.add_child(save_label)
	play_button = UI.button("Play solo with this deck", func() -> void: play_solo.call(), "icon-solo")
	play_button.name = "PlayDeck"
	editing.add_child(play_button)
	play_button.theme_type_variation = &"PrimaryButton"
	play_button.custom_minimum_size.y = 42
	_refresh_deck_fields()

func _preview_presets() -> void:
	if is_instance_valid(preset_preview): return
	var dialog := ColorRect.new()
	preset_preview = dialog
	dialog.name = "PresetPreview"
	dialog.color = Color("#070e13db")
	var screen := card_inspector.get_parent()
	screen.add_child(dialog)
	screen.move_child(dialog, card_inspector.get_index())
	dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tree_exiting.connect(dialog.queue_free, CONNECT_ONE_SHOT)
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	dialog.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 830
	panel.add_theme_stylebox_override("panel", UI.surface(Color("#142022"), Color("#627271"), 14, 22, 18))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var top := UI.row(content, 10)
	var heading := UI.label("Preview 60-card decks", 26, UI.PAPER, true)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(heading)
	var close := UI.button("Close", _close_preset_preview)
	top.add_child(close)
	var presets := Catalog.preset_names()
	var selector := _options(presets)
	selector.name = "PresetChoice"
	content.add_child(selector)
	var layout := UI.row(content, 18)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	var showcase := VBoxContainer.new()
	showcase.custom_minimum_size.x = 260
	layout.add_child(showcase)
	var deck_info := UI.label("", 15, UI.MINT, true)
	deck_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	showcase.add_child(deck_info)
	var card_host := MarginContainer.new()
	showcase.add_child(card_host)
	var summary := UI.label("", 14, UI.MUTED)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	showcase.add_child(summary)
	var scroll := UI.scroll(layout)
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 458
	var cards := VBoxContainer.new()
	cards.name = "PresetCardList"
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 2)
	scroll.add_child(cards)
	var footer := UI.row(content)
	var try_deck := UI.button("Try brood deck", func() -> void:
		_close_preset_preview()
		play_solo.call(presets[selector.selected])
	, "icon-solo")
	try_deck.name = "TryPresetDeck"
	try_deck.custom_minimum_size.y = 40
	footer.add_child(try_deck)
	var load_preset := UI.button("Add this deck", func() -> void:
		store.add_recipe(presets[selector.selected])
		_refresh_deck_fields()
		_close_preset_preview()
	)
	load_preset.name = "AddPreviewDeck"
	load_preset.theme_type_variation = &"PrimaryButton"
	load_preset.custom_minimum_size = Vector2(160, 40)
	load_preset.size_flags_horizontal = SIZE_SHRINK_END | SIZE_EXPAND
	footer.add_child(load_preset)
	var show_preset := func(index: int) -> void:
		var title: String = presets[index]
		var deck := Catalog.recipe(title)
		var featured: Array = Catalog.PRESET_FEATURED.get(title, [deck.cards.filter(func(key: String) -> bool: return not Catalog.is_home(key))[0], ""])
		deck_info.text = "%s · %d cards\nStarts at %s" % [Catalog.color_summary(deck), deck.cards.size(), Catalog.card_name(deck.home)]
		summary.text = Catalog.display_mechanics(featured[1])
		var can_add: bool = store.can_play(deck)
		load_preset.disabled = not can_add
		load_preset.text = "Add this deck" if can_add else "Missing cards"
		try_deck.visible = title in Catalog.PRACTICE_PRESETS
		try_deck.text = Catalog.PRACTICE_PRESETS.get(title, "")
		selector.focus_next = try_deck.get_path() if try_deck.visible else (load_preset.get_path() if can_add else close.get_path())
		try_deck.focus_next = load_preset.get_path() if can_add else close.get_path()
		load_preset.focus_previous = try_deck.get_path() if try_deck.visible else selector.get_path()
		close.focus_previous = load_preset.get_path() if can_add else (try_deck.get_path() if try_deck.visible else selector.get_path())
		UI.clear(card_host)
		var face := CardFace.new()
		face.custom_minimum_size = Vector2(260, ceilf(260 / CardFace.RATIO))
		card_host.add_child(face)
		face.configure(featured[0], true)
		card_host.mouse_filter = Control.MOUSE_FILTER_STOP
		if not card_host.has_meta("preview_ready"):
			card_host.set_meta("preview_ready", true)
			card_host.mouse_entered.connect(func() -> void:
				if card_host.get_child_count() > 0: card_inspector.preview_on(card_host.get_child(0), true)
			)
			card_host.mouse_exited.connect(func() -> void:
				if card_host.get_child_count() > 0: card_inspector.preview_on(card_host.get_child(0), false)
			)
		face.tree_exiting.connect(func() -> void: card_inspector.preview_on(face, false))
		UI.clear(cards)
		var counts := {}
		for key: String in deck.cards: counts[key] = int(counts.get(key, 0)) + 1
		for key: String in counts:
			var text := "%d×  %s" % [counts[key], Catalog.card_name(key)]
			var row := UI.button(text, card_inspector.inspect.bind(key), "card-" + key)
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.custom_minimum_size.y = 27
			row.focus_mode = FOCUS_NONE
			row.tooltip_text = Catalog.rules_text(key)
			cards.add_child(row)
		scroll.scroll_vertical = 0
	selector.item_selected.connect(show_preset)
	show_preset.call(0)
	selector.focus_previous = close.get_path()
	try_deck.focus_previous = selector.get_path()
	load_preset.focus_next = close.get_path()
	close.focus_next = selector.get_path()
	selector.grab_focus()

func _close_preset_preview() -> void:
	if not is_instance_valid(preset_preview): return
	preset_preview.hide()
	preset_preview.queue_free()
	preset_preview = null
	find_child("PreviewPresets", true, false).grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(preset_preview) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_preset_preview()

func _refresh_deck_fields() -> void:
	deck_menu.clear()
	for item: Dictionary in store.decks:
		deck_menu.add_item(item.name)
	deck_menu.select(store.selected)
	var deck: Dictionary = store.current()
	name_field.text = deck.name
	home_menu.select(home_keys.find(deck.home))
	_refresh_deck_list()
	_populate_collection()

func _rename_deck(text: String) -> void:
	var safe := text.strip_edges()
	if safe.is_empty():
		safe = "Untitled deck"
	store.current().name = safe
	deck_menu.set_item_text(store.selected, safe)
	store.save()
	_update_count()

func _populate_collection() -> void:
	matching_cards.clear()
	page = 0
	var legend_gallery := kind_filter.selected == 5
	var query := filter.text.strip_edges().to_lower()
	for key: String in _collection_order():
		var data: Array = Catalog.CARDS[key]
		var story := Catalog.story_for(key)
		if story_filter.selected > 0 and story != story_filter.get_item_text(story_filter.selected): continue
		var searchable := "%s %s %s %s %s" % [data[0], data[1], Catalog.kind_name(key), Catalog.rules_text(key), story]
		if not query.is_empty() and not searchable.to_lower().contains(query):
			continue
		if affinity.selected > 0:
			var colors := Catalog.land_colors(key) if data[2] == "town" else [data[1]]
			if Catalog.CARD_COLORS[affinity.selected - 1] not in colors: continue
		if legend_gallery:
			if not Catalog.LEGENDS.has(key): continue
		elif kind_filter.selected == 6:
			if data[2] != "sorcery": continue
		elif kind_filter.selected == 7:
			if data[2] not in ["enchantment", "boost"]: continue
		elif kind_filter.selected == 4:
			if not Catalog.is_artifact(key): continue
		elif kind_filter.selected > 0 and _type_group(data[2]) != kind_filter.selected:
			continue
		matching_cards.append(key)
	_render_collection_page()

func _change_page(direction: int) -> void:
	page = clampi(page + direction, 0, maxi(0, ceili(float(matching_cards.size()) / PAGE_SIZE) - 1))
	_render_collection_page()

func _render_collection_page() -> void:
	UI.clear(grid)
	available_cards.clear()
	var first := page * PAGE_SIZE
	var last := mini(first + PAGE_SIZE, matching_cards.size())
	for key: String in matching_cards.slice(first, last):
		var tile := CardTile.new()
		tile.configure(key, 184, true)
		tile.pressed.connect(func() -> void: _change_count(key, 1))
		tile.preview_requested.connect(card_inspector.preview_on)
		tile.inspect_requested.connect(card_inspector.inspect)
		tile.name = "Add_" + key
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		available_cards[key] = tile
		grid.add_child(tile)
	if available_cards.is_empty():
		grid.add_child(UI.label("No matching cards.", 16, UI.MUTED))
	page_label.text = "%d–%d of %d" % [first + 1, last, matching_cards.size()] if last > 0 else "0 cards"
	previous_page.disabled = page == 0
	next_page.disabled = last >= matching_cards.size()
	collection_scroll.set_deferred("scroll_vertical", 0)
	_refresh_collection_counts()

func _collection_order() -> Array:
	return Catalog.MENHIR_CARDS + Catalog.CARDS.keys().filter(func(key: String) -> bool:
		return key not in Catalog.MENHIR_CARDS and key != Catalog.CHICKEN
	)

func _change_count(key: String, difference: int) -> void:
	var cards: Array = store.current().cards
	if difference > 0 and store.can_add_card(key):
		cards.append(key)
	elif difference < 0 and cards.has(key):
		cards.erase(key)
	else:
		return
	store.save()
	_refresh_deck_list()
	_refresh_collection_counts()

func _refresh_deck_list() -> void:
	UI.clear(list)
	var counts := {}
	for key: String in store.current().cards:
		counts[key] = int(counts.get(key, 0)) + 1
	for key: String in Catalog.CARDS:
		if not counts.has(key):
			continue
		var line := UI.row(list, 5)
		var thumbnail := UI.picture(UI.art_for_card(key), 26, false)
		thumbnail.custom_minimum_size.x = 29
		line.add_child(thumbnail)
		var title := UI.label("%d× %s" % [counts[key], Catalog.card_name(key)], 15)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if not Catalog.unlimited_deck_copies(key) and Catalog.deck_copy_count(store.current().cards, key) > Catalog.STANDARD_COPY_LIMIT:
			title.add_theme_color_override("font_color", UI.GOLD)
			title.tooltip_text = "Remove copies to meet the %d-copy limit." % Catalog.STANDARD_COPY_LIMIT
		line.add_child(title)
		var remove := UI.button("−", func() -> void: _change_count(key, -1))
		remove.name = "Remove_" + key
		remove.custom_minimum_size = Vector2(34, 29)
		remove.tooltip_text = "Remove one %s" % Catalog.card_name(key)
		line.add_child(remove)
	_update_count()

func _refresh_collection_counts() -> void:
	for key: String in available_cards:
		var tile: Button = available_cards[key]
		var held: int = store.owned_copies(key)
		var in_deck: int = store.current().cards.count(key)
		tile.disabled = not store.can_add_card(key)
		tile.set_count(in_deck)
		var format_hint := "Any number" if Catalog.unlimited_deck_copies(key) else "Max %d" % Catalog.STANDARD_COPY_LIMIT
		if held == 0:
			tile.copies.text = "Locked · Defeat Lord Rytheran" if key == "grave_rat" else "Locked"
		elif Catalog.unlimited_deck_copies(key) or store.admin_collection or store.collection == null:
			tile.copies.text = "%d in deck · %s" % [in_deck, format_hint]
		else:
			tile.copies.text = "%d in deck · %d owned" % [in_deck, held]
		var details: String = tile.copies.text
		if not details.ends_with(format_hint): details += " · " + format_hint
		tile.tooltip_text = "%s\n%s\n%s" % [Catalog.card_name(key), details, Catalog.rules_text(key)]

func _update_count() -> void:
	var deck: Dictionary = store.current()
	count_label.text = "%d / %d cards" % [deck.cards.size(), Catalog.DECK_SIZE]
	var sources := 0
	for key: String in deck.cards:
		if Catalog.is_home(key): sources += 1
	mana_label.text = "%d locations" % sources
	var problem: String = store.play_problem(deck)
	play_button.disabled = not problem.is_empty()
	count_label.add_theme_color_override("font_color", UI.GOLD if play_button.disabled else UI.MINT)
	save_label.text = "Decks are saved on this device."
	if store.save_failed:
		save_label.text = "Could not save; edits are available for this session."
	elif not problem.is_empty():
		save_label.text = problem

func _type_group(kind: String) -> int:
	if kind == "town": return 1
	if kind == "unit": return 2
	if kind == "artifact": return 4
	return 3

func _options(labels: Array) -> OptionButton:
	var options := OptionButton.new()
	for text: String in labels:
		options.add_item(text)
	return options
