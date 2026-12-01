extends Button

signal inspect_requested(key: String)
signal preview_requested(face: Control, active: bool)

const Face := preload("res://card_face.gd")
const UI := preload("res://dat_ui.gd")
const Catalog := preload("res://catalog.gd")

var key: String
var face: Control
var copies: Label
var selected_style: StyleBoxFlat
var unselected_style: StyleBoxFlat

func configure(card: String, width: int, collection := false, tabletop := false) -> void:
	key = card
	var accent := Color(Catalog.COLOR_INK[Catalog.CARDS[key][1]])
	var count_height := 22 if collection else 0
	custom_minimum_size = Vector2(width + 6, ceilf(width / Face.RATIO) + 6 + count_height)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var rule := Catalog.rules_text(key)
	tooltip_text = "%s\n%s\nRight-click to inspect" % [Catalog.card_name(key), rule]
	accessibility_name = Catalog.card_name(key)
	unselected_style = UI.surface(Color("#0f191b"), Color.TRANSPARENT, 8, 0, 0)
	selected_style = UI.surface(Color("#2d403a"), accent, 8, 0, 0)
	add_theme_stylebox_override("normal", unselected_style)
	add_theme_stylebox_override("disabled", unselected_style)
	add_theme_stylebox_override("hover", selected_style)
	add_theme_stylebox_override("pressed", selected_style)
	var ratio := AspectRatioContainer.new()
	ratio.mouse_filter = MOUSE_FILTER_IGNORE
	ratio.ratio = Face.RATIO
	ratio.stretch_mode = AspectRatioContainer.STRETCH_FIT
	add_child(ratio)
	ratio.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ratio.offset_left = 3
	ratio.offset_right = -3
	ratio.offset_top = 3
	ratio.offset_bottom = -3 - count_height
	face = Face.new()
	face.name = "Face"
	ratio.add_child(face)
	face.configure(key, false, tabletop)
	if collection:
		copies = UI.label("", 13, UI.MUTED)
		copies.mouse_filter = MOUSE_FILTER_IGNORE
		copies.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(copies)
		copies.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		copies.offset_top = -24
		copies.offset_bottom = -2
	mouse_entered.connect(_update_preview)
	mouse_exited.connect(_update_preview)
	focus_entered.connect(_update_preview)
	focus_exited.connect(_update_preview)
	tree_exiting.connect(func() -> void: preview_requested.emit(face, false))

func set_count(count: int) -> void:
	if copies != null: copies.text = "%d in deck" % count

func set_selected(selected: bool) -> void:
	add_theme_stylebox_override("normal", selected_style if selected else unselected_style)

func _update_preview() -> void:
	preview_requested.emit(face, is_hovered() or has_focus())

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		accept_event()
		inspect_requested.emit(key)
	elif event is InputEventKey and event.keycode == KEY_I and event.pressed and not event.echo:
		accept_event()
		inspect_requested.emit(key)
