extends HBoxContainer

signal tap_requested(index: int)
signal inspect_requested(key: String)

const Catalog := preload("res://catalog.gd")
const BoardCard := preload("res://board_card.gd")
const UI := preload("res://dat_ui.gd")

const SLOT_SIZE := Vector2(104, 132)
const CARD_HEIGHT := 122.0

var stacks := {}
var lands: Array[Dictionary] = []
var actionable := false

func _ready() -> void:
	add_theme_constant_override("separation", 3)
	for color: String in Catalog.COLORS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 1)
		add_child(column)
		var pile := Control.new()
		pile.custom_minimum_size = SLOT_SIZE + Vector2(6, 0)
		column.add_child(pile)
		var menu := MenuButton.new()
		menu.name = "LandStack_" + color
		menu.add_theme_color_override("font_color", Color(Catalog.COLOR_INK[color]))
		menu.add_theme_font_size_override("font_size", 12)
		menu.tooltip_text = "Choose an individual land. The top card channels the next ready land."
		menu.get_popup().id_pressed.connect(_select_land)
		column.add_child(menu)
		stacks[color] = {"column": column, "pile": pile, "menu": menu, "members": [], "animating": -1}
		column.hide()

func sync(side: Dictionary, can_channel: bool) -> void:
	actionable = can_channel
	for index in side.towns.size():
		var key: String = side.towns[index]
		var color: String = Catalog.CARDS[key][1]
		var tapped: bool = side.tapped_towns[index]
		if index == lands.size():
			_add_land(key, index, tapped)
		var button: Button = lands[index].button
		var face: BoardCard = lands[index].face
		var rotating := face.tapped != tapped
		button.disabled = tapped or not actionable
		button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
		var caption := Catalog.card_name(key)
		var card_state := "Tapped" if tapped else "Ready"
		button.accessibility_description = card_state
		button.tooltip_text = "%s · %s\n%s\nRight-click to inspect" % [caption, card_state, Catalog.rules_text(key)]
		face.set_tapped(tapped)
		if rotating and tapped and face.motion != null:
			var stack: Dictionary = stacks[color]
			stack.animating = index
			face.motion.finished.connect(func() -> void:
				if stack.animating == index:
					stack.animating = -1
					_layout_stack(color)
			)
		elif rotating and not tapped and stacks[color].animating == index:
			stacks[color].animating = -1
		_refresh_outline(button, face)
	for color: String in Catalog.COLORS:
		_layout_stack(color)

func _add_land(key: String, index: int, tapped: bool) -> void:
	var stack: Dictionary = stacks[Catalog.CARDS[key][1]]
	var button := Button.new()
	button.name = "TapLand_%d" % index
	button.accessibility_name = Catalog.card_name(key)
	button.size = SLOT_SIZE
	BoardCard.flatten_button(button)
	button.pressed.connect(func() -> void: tap_requested.emit(index))
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			button.accept_event()
			inspect_requested.emit(key)
		elif event is InputEventKey and event.keycode == KEY_I and event.pressed and not event.echo:
			button.accept_event()
			inspect_requested.emit(key)
	)
	stack.pile.add_child(button)

	var face := BoardCard.new()
	face.name = "Face"
	button.add_child(face)
	face.place(key, SLOT_SIZE / 2.0, CARD_HEIGHT, tapped)
	var refresh := _refresh_outline.bind(button, face)
	button.mouse_entered.connect(refresh)
	button.mouse_exited.connect(refresh)
	button.focus_entered.connect(refresh)
	button.focus_exited.connect(refresh)
	lands.append({"button": button, "face": face, "key": key})
	stack.members.append(index)

func _layout_stack(color: String) -> void:
	var stack: Dictionary = stacks[color]
	var members: Array = stack.members
	stack.column.visible = not members.is_empty()
	if members.is_empty(): return
	var ready: Array = members.filter(func(index: int) -> bool: return not lands[index].face.tapped)
	var front: int = ready[0] if not ready.is_empty() else members.back()
	var visible_cards: Array = []
	for index: int in members:
		if index != front and index != stack.animating:
			visible_cards.append(index)
			if visible_cards.size() == 2: break
	visible_cards.append(front)
	if stack.animating >= 0 and stack.animating != front: visible_cards.append(stack.animating)
	for index: int in members:
		var button: Button = lands[index].button
		var layer := visible_cards.find(index)
		button.visible = layer >= 0
		button.position = Vector2(3 * mini(layer, 2), -2 * (visible_cards.size() - 1 - layer))
		button.z_index = maxi(0, layer)
		button.mouse_filter = MOUSE_FILTER_STOP if index == front else MOUSE_FILTER_IGNORE
		button.focus_mode = FOCUS_ALL if index == front else FOCUS_NONE
	var menu: MenuButton = stack.menu
	menu.text = "%s  %d/%d" % [color.capitalize(), ready.size(), members.size()]
	var popup := menu.get_popup()
	popup.clear()
	for index: int in members:
		var land: Dictionary = lands[index]
		popup.add_item("%s · %s" % [Catalog.card_name(land.key), "Tapped" if land.face.tapped else "Ready"], index)

func _select_land(index: int) -> void:
	var land := lands[index]
	if actionable and not land.face.tapped:
		tap_requested.emit(index)
	else:
		inspect_requested.emit(land.key)

func _refresh_outline(button: Button, face: BoardCard) -> void:
	var highlight := not button.disabled and (button.is_hovered() or button.has_focus())
	face.set_outline(UI.MINT if highlight else Color.TRANSPARENT)
