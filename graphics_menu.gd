extends ConfirmationDialog

signal applied(values: Dictionary)

const Settings := preload("res://graphics_settings.gd")
const UI := preload("res://dat_ui.gd")

var settings: RefCounted
var display: Window
var screen_mode: OptionButton
var resolution: OptionButton
var scale: OptionButton
var antialiasing: OptionButton
var water: OptionButton
var rays: CheckButton
var notice: Label

func _ready() -> void:
	name = "GraphicsSettings"
	title = "Graphics settings"
	min_size = Vector2i(490, 330)
	ok_button_text = "Apply"
	dialog_hide_on_ok = false
	dialog_close_on_escape = true
	add_theme_stylebox_override("panel", UI.surface(UI.INK, UI.LINE, 8, 16, 12))
	confirmed.connect(_apply)
	canceled.connect(_close)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 8)
	add_child(form)
	var forward := Settings.uses_forward_plus()
	var renderer := "Vulkan Forward+" if forward else "OpenGL Compatibility"
	form.add_child(UI.label("%s · %s" % [renderer, _size_text(display.size)], 14, UI.MUTED))
	screen_mode = _choice(form, "Display mode", "DisplayMode")
	screen_mode.add_item("Windowed")
	var desktop := DisplayServer.screen_get_size(display.current_screen)
	screen_mode.add_item("Fullscreen · %s" % _size_text(desktop) if desktop.x > 0 else "Fullscreen")
	screen_mode.select(int(settings.values.fullscreen))
	resolution = _choice(form, "Window resolution", "WindowResolution")
	resolution.add_item("Automatic")
	resolution.set_item_metadata(0, Vector2i.ZERO)
	resolution.select(0)
	var limit := Settings.window_limits(Settings.usable_area(display))
	for size: Vector2i in Settings.WINDOW_SIZES:
		if not Settings.fits(size, limit): continue
		resolution.add_item(_size_text(size))
		resolution.set_item_metadata(resolution.item_count - 1, size)
		if size == settings.values.window_size: resolution.select(resolution.item_count - 1)
	resolution.disabled = screen_mode.selected == 1
	screen_mode.item_selected.connect(func(index: int) -> void: resolution.disabled = index == 1)
	scale = _choice(form, "3D render resolution", "RenderScale")
	for percent: int in Settings.RENDER_SCALES:
		scale.add_item("%d%% · Native" % percent if percent == 100 else "%d%%" % percent, percent)
	scale.select(scale.get_item_index(settings.values.render_scale))
	scale.tooltip_text = "Scales the 3D battlefield and live card previews. Higher values sharpen edges and use more GPU power."
	antialiasing = _choice(form, "Anti-aliasing", "MultisampleAA")
	for index in Settings.MSAA_MODES.size():
		antialiasing.add_item(["Off", "2× MSAA", "4× MSAA"][index], Settings.MSAA_MODES[index])
	antialiasing.select(antialiasing.get_item_index(settings.values.msaa))
	water = _choice(form, "Live water reflections", "WaterReflections")
	for index in Settings.REFLECTION_SCALES.size():
		water.add_item(["Off", "Half resolution", "Full resolution"][index], Settings.REFLECTION_SCALES[index])
	water.select(water.get_item_index(settings.values.reflections))
	water.disabled = not forward
	water.tooltip_text = "Live planar reflections are available in Forward+."
	rays = CheckButton.new()
	rays.name = "RayTracing"
	rays.button_pressed = settings.values.ray_tracing
	rays.disabled = not forward
	rays.tooltip_text = "Uses hardware ray tracing for moving shadows and reflections on supported GPUs."
	_row(form, "Ray tracing", rays)
	notice = UI.label("", 13, UI.MUTED)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.hide()
	form.add_child(notice)

func _apply() -> void:
	var candidate: Dictionary = settings.values.duplicate()
	var fullscreen := screen_mode.selected == 1
	var window_size: Vector2i = resolution.get_selected_metadata()
	var change_window: bool = fullscreen != candidate.fullscreen or (not fullscreen and (
		window_size != candidate.window_size or (window_size != Vector2i.ZERO and display.size != window_size)))
	candidate.fullscreen = fullscreen
	if not fullscreen: candidate.window_size = window_size
	candidate.render_scale = scale.get_selected_id()
	candidate.msaa = antialiasing.get_selected_id()
	candidate.reflections = water.get_selected_id()
	candidate.ray_tracing = rays.button_pressed
	if settings.save(candidate) != OK:
		notice.text = "Graphics settings could not be saved. Try applying again."
		notice.show()
		return
	_close()
	if change_window: settings.apply_window(display)
	applied.emit(settings.values)

func _close() -> void:
	hide()
	# The embedded window must outlive the layout updates queued for this frame.
	get_tree().process_frame.connect(queue_free, CONNECT_ONE_SHOT)

func _choice(form: VBoxContainer, caption: String, control_name: String) -> OptionButton:
	var selection := OptionButton.new()
	selection.name = control_name
	selection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row(form, caption, selection)
	return selection

func _row(form: VBoxContainer, caption: String, input: Control) -> void:
	var row := UI.row(form, 12)
	var label := UI.label(caption, 15)
	label.custom_minimum_size.x = 173
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	input.accessibility_name = caption
	row.add_child(input)

static func _size_text(size: Vector2i) -> String:
	return "%d × %d" % [size.x, size.y]
