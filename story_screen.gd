extends VBoxContainer

const Progression := preload("res://progression.gd")
const Catalog := preload("res://catalog.gd")
const Battlefields := preload("res://battlefields.gd")
const UI := preload("res://dat_ui.gd")
const CardTile := preload("res://card_tile.gd")

var store: RefCounted
var profile: RefCounted
var inspector: Control
var start: Callable
var detail: VBoxContainer
var rows: Array[Button] = []
var pack_button: Button
var reward_status: Label
var pack_cards: HBoxContainer

func configure(deck_store: RefCounted, card_inspector: Control, launch: Callable, message: String) -> void:
	store = deck_store
	profile = store.collection
	inspector = card_inspector
	start = launch
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var top := UI.row(self, 12)
	var title := UI.label("Story duels", 30, UI.PAPER, true)
	top.add_child(title)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(UI.badge("%d / %d cleared" % [profile.cleared.size(), Progression.CHAPTERS.size()], UI.MINT, UI.INK))
	var layout := UI.row(self, 12)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	var chapter_pane := UI.panel(layout, 8)
	chapter_pane.custom_minimum_size.x = 325
	chapter_pane.get_parent().size_flags_horizontal = SIZE_FILL
	var chapter_scroll := UI.scroll(chapter_pane)
	chapter_scroll.follow_focus = true
	var chapter_list := VBoxContainer.new()
	chapter_list.size_flags_horizontal = SIZE_EXPAND_FILL
	chapter_list.add_theme_constant_override("separation", 5)
	chapter_scroll.add_child(chapter_list)
	var first_uncleared := 0
	for index in Progression.CHAPTERS.size():
		var key: String = Progression.CHAPTERS[index][0]
		var won: bool = key in profile.cleared
		var available: bool = profile.available(index)
		var row := UI.button("%02d  %s%s" % [index + 1, Progression.chapter_title(key), "  ✓" if won else ""], _show_chapter.bind(index))
		row.name = "Chapter_" + key
		row.toggle_mode = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 37
		row.disabled = not available
		row.tooltip_text = Battlefields.title(Progression.CHAPTERS[index][2]) if available else (
			"Defeat %s to unlock." % Catalog.card_name(Progression.prerequisite(index)))
		if won or available: first_uncleared = index
		rows.append(row)
		chapter_list.add_child(row)
	detail = UI.panel(layout, 9)
	detail.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	var rewards := UI.panel(self, 5)
	rewards.get_parent().size_flags_vertical = SIZE_FILL
	var reward_row := UI.row(rewards, 10)
	reward_status = UI.label(message if not message.is_empty() else "%d owned card designs · %d multiplayer wins" % [profile.owned.size(), profile.lan_wins], 15, UI.PAPER)
	reward_status.size_flags_horizontal = SIZE_EXPAND_FILL
	reward_row.add_child(reward_status)
	pack_button = UI.button("", _open_pack)
	pack_button.name = "OpenBooster"
	reward_row.add_child(pack_button)
	pack_cards = UI.row(rewards, 9)
	pack_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_update_pack_button()
	_show_chapter(first_uncleared)
	_focus_chapter.call_deferred(rows[first_uncleared])

func _focus_chapter(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree(): button.grab_focus()

func _show_chapter(index: int) -> void:
	if not profile.available(index): return
	for row_index in rows.size(): rows[row_index].set_pressed_no_signal(row_index == index)
	UI.clear(detail)
	var entry: Array = Progression.CHAPTERS[index]
	var key: String = entry[0]
	var deck := Progression.opponent(key)
	detail.add_child(UI.label(Progression.chapter_title(key), 28, UI.PAPER, true))
	detail.add_child(UI.label("%s · %s" % [Battlefields.title(entry[2]), deck.name], 16, UI.GOLD))
	var briefing := UI.label(Catalog.display_mechanics(Progression.BRIEFINGS[index]), 15, UI.MUTED)
	briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(briefing)
	var matchup := UI.row(detail, 16)
	matchup.size_flags_vertical = SIZE_EXPAND_FILL
	var card := CardTile.new()
	card.configure(key, 218)
	card.size_flags_vertical = SIZE_SHRINK_CENTER
	card.pressed.connect(inspector.inspect.bind(key))
	card.inspect_requested.connect(inspector.inspect)
	card.preview_requested.connect(inspector.preview_on)
	matchup.add_child(card)
	var list := UI.scroll(matchup)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_child(cards)
	cards.add_child(UI.label("Opponent’s deck · %d cards" % deck.cards.size(), 15, UI.MUTED))
	var count := {}
	for card_key: String in deck.cards: count[card_key] = int(count.get(card_key, 0)) + 1
	for card_key: String in count:
		var item := UI.button("%d×  %s" % [count[card_key], Catalog.card_name(card_key)], inspector.inspect.bind(card_key))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cards.add_child(item)
	var buttons := UI.row(detail)
	var won: bool = key in profile.cleared
	var loot := " + ".join(Progression.first_clear_cards(key).map(Catalog.card_name))
	var claim := UI.label("Replay reward · 1 booster" if won else "First win · %s + 2 boosters" % loot, 15, UI.MUTED)
	if key == Catalog.BRAGARA and not won:
		claim.text = "First win · %s + 2 Reed Masks boosters" % loot
	claim.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if key == Progression.GRAVE_RAT_UNLOCK and profile.count("grave_rat") == 0: claim.text += " · Grave Rat unlock"
	claim.size_flags_horizontal = SIZE_EXPAND_FILL
	buttons.add_child(claim)
	var challenge := UI.button("Replay" if won else "Challenge", start.bind(index), "icon-solo")
	challenge.name = "ChallengeStory"
	challenge.disabled = not store.can_play(store.current())
	challenge.tooltip_text = "Play with %s." % store.current().name if not challenge.disabled else "Choose a complete deck from your collection."
	challenge.theme_type_variation = &"PrimaryButton"
	buttons.add_child(challenge)

func _open_pack() -> void:
	var is_reed_pack: bool = not profile.packs.is_empty() and profile.packs.front() == Catalog.BRAGARA
	var keys: Array[String] = profile.open_pack()
	if keys.is_empty():
		reward_status.text = "Could not open and save this booster."
		return
	UI.clear(pack_cards)
	for key: String in keys:
		var card := CardTile.new()
		card.configure(key, 86)
		card.pressed.connect(inspector.inspect.bind(key))
		card.inspect_requested.connect(inspector.inspect)
		pack_cards.add_child(card)
	var opened := "Reed Masks booster opened" if is_reed_pack else "Five cards added"
	reward_status.text = "%s · %d owned card designs" % [opened, profile.owned.size()]
	_update_pack_button()

func _update_pack_button() -> void:
	pack_button.text = "Open booster (%d)" % profile.packs.size()
	pack_button.disabled = profile.packs.is_empty()
	pack_button.tooltip_text = "Next pack · Reed Masks" if not pack_button.disabled and profile.packs.front() == Catalog.BRAGARA else ""
