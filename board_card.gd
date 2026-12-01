extends "res://card_face.gd"

const SPENT_TINT := Color("#d2d7df")
const TAP_TIME := .32

var tapped := false
var retiring := false
var motion: Tween
var outline: StyleBoxFlat
var outline_panel: Panel

static func flatten_button(button: Button) -> void:
	var blank := StyleBoxEmpty.new()
	for style in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		button.add_theme_stylebox_override(style, blank)

func place(card: String, center: Vector2, height: float, starts_tapped := false) -> void:
	# Lay out the full face at double resolution before scaling it to the slot.
	size = Vector2(height * RATIO, height) * 2.0
	scale = Vector2(.5, .5)
	pivot_offset = size / 2.0
	position = center - pivot_offset
	configure(card, false, true)
	outline = StyleBoxFlat.new()
	outline.draw_center = false
	outline.set_border_width_all(5)
	outline.set_corner_radius_all(13)
	outline_panel = Panel.new()
	outline_panel.mouse_filter = MOUSE_FILTER_IGNORE
	outline_panel.add_theme_stylebox_override("panel", outline)
	add_child(outline_panel)
	outline_panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	outline_panel.hide()
	tapped = starts_tapped
	rotation_degrees = 90.0 if tapped else 0.0
	modulate = SPENT_TINT if tapped else Color.WHITE

func set_outline(ink: Color) -> void:
	outline.border_color = ink
	outline_panel.visible = ink.a > 0.0

func set_tapped(value: bool) -> void:
	if tapped == value:
		return
	tapped = value
	_start_motion()
	_turn_to(tapped)

func strike_and_ready() -> void:
	tapped = false
	_start_motion()
	_turn_to(true)
	motion.tween_interval(.16)
	_turn_to(false)

func retire_after_strike() -> void:
	retiring = true
	tapped = true
	_start_motion()
	_turn_to(true)
	motion.tween_interval(.22)
	motion.tween_property(self, "modulate", Color.TRANSPARENT, .24)

func _start_motion() -> void:
	if motion != null:
		motion.kill()
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _turn_to(sideways: bool) -> void:
	motion.tween_property(self, "rotation_degrees", 90.0 if sideways else 0.0, TAP_TIME)
	motion.parallel().tween_property(self, "modulate", SPENT_TINT if sideways else Color.WHITE, TAP_TIME)
