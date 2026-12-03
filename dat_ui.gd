extends RefCounted

const Catalog := preload("res://catalog.gd")

const PAPER := Color("#f1f5f2")
const MUTED := Color("#acbeba")
const GOLD := Color("#f0ce91")
const MINT := Color("#9be6d0")
const INK := Color("#0d1618")
const PANEL := Color("#152124")
const LINE := Color("#304346")
static var textures: Dictionary = {}
static var strong_font: FontVariation

static func art(key: String) -> Texture2D:
	if key.begins_with("card-"):
		key = "card-" + Catalog.visual_key(key.trim_prefix("card-"))
		return load("res://assets/%s.png" % key) as Texture2D
	if not textures.has(key):
		var path := "res://assets/%s.png" % key
		var picture := load(path) as Texture2D
		textures[key] = picture
	return textures[key] as Texture2D

static func crop(texture: Texture2D, region: Rect2i) -> AtlasTexture:
	var picture := AtlasTexture.new()
	picture.atlas = texture
	picture.region = region
	return picture

static func surface(fill: Color, outline: Color, radius: int, pad_x: float, pad_y: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = outline
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.set_content_margin(SIDE_LEFT, pad_x)
	box.set_content_margin(SIDE_RIGHT, pad_x)
	box.set_content_margin(SIDE_TOP, pad_y)
	box.set_content_margin(SIDE_BOTTOM, pad_y)
	return box

static func window_body(window: Window) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", surface(INK, LINE, 0, 14, 12))
	window.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	panel.add_child(body)
	return body

static func theme_skin() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	var normal := surface(Color("#203033"), LINE, 7, 13, 5)
	var hover := surface(Color("#2c4244"), Color("#587777"), 7, 13, 5)
	var pressed := surface(Color("#294943"), Color("#6fa394"), 7, 13, 5)
	var disabled := surface(Color("#192628"), LINE, 7, 13, 5)
	var focus := surface(Color.TRANSPARENT, MINT, 7, 0, 0)
	focus.draw_center = false
	focus.set_border_width_all(2)
	for kind in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", kind, normal)
		theme.set_stylebox("hover", kind, hover)
		theme.set_stylebox("pressed", kind, pressed)
		theme.set_stylebox("disabled", kind, disabled)
		theme.set_stylebox("focus", kind, focus)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			theme.set_color(state, kind, PAPER)
		theme.set_color("font_disabled_color", kind, MUTED)
		theme.set_constant("h_separation", kind, 7)
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", surface(MINT, MINT, 7, 15, 5))
	theme.set_stylebox("hover", "PrimaryButton", surface(Color("#c0f3e3"), MINT, 7, 15, 5))
	theme.set_stylebox("pressed", "PrimaryButton", surface(Color("#77c8af"), MINT, 7, 15, 5))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "PrimaryButton", INK)
	theme.set_stylebox("panel", "PanelContainer", surface(PANEL, LINE, 11, 13, 12))
	theme.set_stylebox("panel", "PopupMenu", surface(PANEL, LINE, 7, 8, 7))
	theme.set_stylebox("hover", "PopupMenu", hover)
	theme.set_color("font_color", "PopupMenu", PAPER)
	theme.set_color("font_disabled_color", "PopupMenu", MUTED)
	theme.set_stylebox("panel", "TooltipPanel", surface(INK, LINE, 7, 9, 6))
	theme.set_color("font_color", "TooltipLabel", PAPER)
	for kind in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", kind, surface(INK, Color.TRANSPARENT, 5, 5, 5))
		theme.set_stylebox("grabber", kind, surface(Color("#455f60"), Color.TRANSPARENT, 5, 5, 5))
		theme.set_stylebox("grabber_highlight", kind, surface(Color("#648785"), Color.TRANSPARENT, 5, 5, 5))
		theme.set_stylebox("grabber_pressed", kind, surface(Color("#77a6a0"), Color.TRANSPARENT, 5, 5, 5))
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("caret_color", "LineEdit", MINT)
	theme.set_color("selection_color", "LineEdit", Color("#3c6258"))
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_stylebox("normal", "LineEdit", surface(INK, LINE, 7, 10, 8))
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_stylebox("read_only", "LineEdit", disabled)
	return theme

static func label(text: String, size := 16, ink := PAPER, strong := false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", ink)
	if strong:
		if strong_font == null:
			strong_font = FontVariation.new()
			strong_font.base_font = ThemeDB.fallback_font
			strong_font.variation_embolden = .38
		node.add_theme_font_override("font", strong_font)
	return node

static func button(text: String, call: Callable, icon_key := "") -> Button:
	var control := Button.new()
	control.text = text
	control.custom_minimum_size.y = 34
	if not icon_key.is_empty():
		control.icon = art(icon_key)
		control.add_theme_constant_override("icon_max_width", 24)
	if call.is_valid():
		control.pressed.connect(call)
	return control

static func badge(text: String, ink: Color, fill: Color) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_stylebox_override("panel", surface(fill, ink.darkened(.55), 6, 8, 3))
	var caption := label(text, 13, ink, true)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(caption)
	return box

static func picture(texture: Texture2D, height: float, cover := true) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size.y = height
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

static func panel(parent: Node, gap := 8) -> VBoxContainer:
	var panel_box := PanelContainer.new()
	panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel_box)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", gap)
	panel_box.add_child(content)
	return content

static func row(parent: Node, gap := 8) -> HBoxContainer:
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", gap)
	parent.add_child(content)
	return content

static func scroll(parent: Node) -> ScrollContainer:
	var node := ScrollContainer.new()
	node.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node

static func separator(parent: Node) -> void:
	var line := HSeparator.new()
	var rule := StyleBoxLine.new()
	rule.color = LINE
	rule.thickness = 1
	line.add_theme_stylebox_override("separator", rule)
	line.add_theme_constant_override("separation", 9)
	parent.add_child(line)

static func art_for_card(key: String) -> Texture2D:
	return art("card-" + key)

static func fade_control(control: Control, ink: Color, time := .17) -> void:
	if control.has_meta("color_transition"):
		var old: Tween = control.get_meta("color_transition")
		old.kill()
	if control.modulate.is_equal_approx(ink):
		return
	var ease := control.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	control.set_meta("color_transition", ease)
	ease.tween_property(control, "modulate", ink, time)
	ease.tween_callback(control.remove_meta.bind("color_transition"))

static func clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
