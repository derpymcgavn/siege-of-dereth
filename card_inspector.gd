extends Control

const Catalog := preload("res://catalog.gd")
const Face := preload("res://card_face.gd")
const UI := preload("res://dat_ui.gd")
const Arena := preload("res://arena.gd")
const Graphics := preload("res://graphics_settings.gd")
const DATMaterials := preload("res://dat_materials.gd")
const CardStand := preload("res://card_stand.gd")
const PREVIEW_SIZE := Vector2(960, 720)

var overlay: ColorRect
var inspection: Control
var camera: Camera3D
var preview_viewport: SubViewport
var stage: Node3D
var portrait_environment: Environment
var studio_lights: Array[DirectionalLight3D] = []
var model: Node3D
var animator: AnimationPlayer
var active_face: Control
var current_model := ""
var is_relic := false
var is_menhir := false
var last_focus: Control
var tick := 0.0
var preview_yaw := 2.9
var pending_face: Control
var hover_timer: Timer
var graphics_options := Graphics.defaults()

func apply_graphics(options: Dictionary) -> void:
	graphics_options = options.duplicate()
	if preview_viewport != null:
		preview_viewport.size = Graphics.render_size(PREVIEW_SIZE, options.render_scale)
		preview_viewport.msaa_3d = options.msaa

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	set_process(false)
	hover_timer = Timer.new()
	hover_timer.one_shot = true
	hover_timer.wait_time = .13
	hover_timer.timeout.connect(_begin_hover)
	add_child(hover_timer)

func preview_on(face: Control, active: bool) -> void:
	if is_instance_valid(overlay): return
	if active:
		if pending_face != face and active_face != face:
			pending_face = face
			hover_timer.start()
	elif pending_face == face:
		pending_face = null
		hover_timer.stop()
	elif active_face == face:
		_clear_preview()

func _begin_hover() -> void:
	var face := pending_face
	pending_face = null
	if is_instance_valid(face) and face.is_visible_in_tree() and not is_instance_valid(overlay):
		_play_on(face)

func inspect(key: String) -> void:
	if is_instance_valid(overlay): close()
	pending_face = null
	hover_timer.stop()
	_clear_preview()
	last_focus = get_viewport().gui_get_focus_owner()
	overlay = ColorRect.new()
	overlay.color = Color("#080e14df")
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed: close()
	)
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", UI.surface(Color("#142022"), Color("#627271"), 14, 22, 20))
	center.add_child(shell)
	var layout := UI.row(shell, 28)
	var stand: CardStand
	if DisplayServer.get_name() == "headless":
		inspection = Face.new()
		inspection.name = "InspectedCard"
		inspection.custom_minimum_size = Vector2(420, ceilf(420 / Face.RATIO))
		layout.add_child(inspection)
		inspection.configure(key, true)
	else:
		stand = CardStand.new()
		stand.name = "InspectedCardStand"
		layout.add_child(stand)
		inspection = stand.build(key)

	var details := VBoxContainer.new()
	details.custom_minimum_size.x = 317
	details.add_theme_constant_override("separation", 13)
	layout.add_child(details)
	var heading := UI.row(details)
	var kind := UI.label(Catalog.kind_name(key), 14, UI.GOLD, true)
	kind.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(kind)
	var close_button := UI.button("Close", close)
	close_button.name = "CloseCardInspector"
	heading.add_child(close_button)
	close_button.focus_next = close_button.get_path()
	close_button.focus_previous = close_button.get_path()
	var title := UI.label(Catalog.card_name(key), 30, UI.PAPER, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(title)
	var data: Array = Catalog.CARDS[key]
	var color := str(data[1]).capitalize()
	var mana := "Tap for %s mana" % color.to_lower() if data[2] == "town" else "%d mana · %s" % [data[3], color]
	if data[1] == "colorless": mana = "%d mana of any color" % data[3]
	details.add_child(UI.label(mana, 16, Color(Catalog.COLOR_INK[data[1]]), true))
	UI.separator(details)
	var rules := RichTextLabel.new()
	rules.name = "CardRules"
	rules.bbcode_enabled = true
	rules.fit_content = true
	rules.scroll_active = false
	rules.add_theme_font_size_override("normal_font_size", 17)
	rules.add_theme_color_override("default_color", UI.PAPER)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.text = Catalog.hinted_rules(key)
	rules.meta_underlined = false
	details.add_child(rules)
	_play_on(inspection)
	if key in Catalog.MENHIR_CARDS:
		if is_menhir and is_instance_valid(model):
			details.add_child(UI.label("Dereth landblock %s" % model.get_meta("landblock"), 14, UI.MUTED))
	elif data[2] == "unit" and animator != null and animator.has_animation("attack"):
		var attack := UI.button("Play attack animation", _play_attack)
		attack.name = "PlayCardAttack"
		details.add_child(attack)
		close_button.focus_next = attack.get_path()
		close_button.focus_previous = attack.get_path()
		attack.focus_next = close_button.get_path()
		attack.focus_previous = close_button.get_path()
	elif data[2] == "town" and ResourceLoader.exists("res://assets/card-interior-%s.png" % key):
		var views := OptionButton.new()
		views.name = "LandView"
		views.add_item("Town exterior")
		views.add_item("Building interior")
		views.add_item("BSP edges")
		views.item_selected.connect(func(index: int) -> void:
			inspection.show_land_view(["exterior", "interior", "bsp"][index])
			inspection.set_animated(index != 2)
		)
		details.add_child(views)
		var legend := UI.label("Gold marks collision faces. Cyan marks room portals.", 14, UI.MUTED)
		legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(legend)
		legend.hide()
		views.item_selected.connect(func(index: int) -> void: legend.visible = index == 2)
		close_button.focus_next = views.get_path()
		close_button.focus_previous = views.get_path()
		views.focus_next = close_button.get_path()
		views.focus_previous = close_button.get_path()
	if stand != null:
		var flip := UI.button("Flip card", stand.flip)
		flip.name = "FlipInspectedCard"
		details.add_child(flip)
		close_button.focus_previous = flip.get_path()
		flip.focus_next = close_button.get_path()
	close_button.grab_focus()

func close() -> void:
	_clear_preview()
	if not is_instance_valid(overlay): return
	overlay.hide()
	overlay.queue_free()
	overlay = null
	inspection = null
	if is_instance_valid(last_focus) and last_focus.is_visible_in_tree(): last_focus.grab_focus()
	last_focus = null

func _input(event: InputEvent) -> void:
	if is_instance_valid(overlay) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func _play_on(face: Control) -> void:
	_clear_preview()
	active_face = face
	face.set_animated(true)
	if DisplayServer.get_name() == "headless": return
	var kind: String = Catalog.CARDS[face.key][2]
	is_menhir = face.key in Catalog.MENHIR_CARDS
	var visual := Catalog.visual_key(face.key)
	is_relic = kind != "unit" and ResourceLoader.exists("res://assets/arena/card-item-%s.res" % visual)
	var model_key: String = Arena.ACTORS.get(visual, visual) if kind == "unit" else "card-item-" + visual
	if is_menhir: model_key = "menhir-" + face.key
	var model_path := "res://assets/arena/%s.res" % model_key
	if kind == "unit" and ResourceLoader.exists("res://assets/arena/card-preview-%s.res" % model_key):
		model_path = "res://assets/arena/card-preview-%s.res" % model_key
	if (kind != "unit" and not is_relic and not is_menhir) or not ResourceLoader.exists(model_path): return
	if preview_viewport == null: _setup_stage()
	if current_model != model_key:
		if is_instance_valid(model):
			stage.remove_child(model)
			model.queue_free()
		var scene := load(model_path) as PackedScene
		model = scene.instantiate()
		DATMaterials.matte(model, .84, .17, {})
		stage.add_child(model)
		if kind == "unit":
			model.scale = Vector3.ONE / maxf(float(model.get_meta("height", 1.0)), .1)
		animator = model.get_node_or_null("AnimationPlayer") as AnimationPlayer
		current_model = model_key
	preview_viewport.transparent_bg = not is_menhir
	var neutral_portrait: bool = face.key in ["oswald_legend", Catalog.COLONEL]
	portrait_environment.ambient_light_color = Color("#d3d6b6") if neutral_portrait else Color("#9eabd9")
	studio_lights[1].light_color = Color("#f1f0ca") if neutral_portrait else Color("#87acff")
	camera.environment = null if is_menhir else portrait_environment
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE if is_menhir else Camera3D.PROJECTION_ORTHOGONAL
	camera.near = .08 if is_menhir else .02
	camera.far = 780.0 if is_menhir else 16.0
	for light in studio_lights: light.visible = not is_menhir
	if is_menhir:
		model.preview(camera, .0)
	else:
		_frame_model(face.key)
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	face.show_live(preview_viewport.get_texture())
	tick = .0
	set_process(true)

func _frame_model(key: String) -> void:
	if animator != null:
		animator.play("idle")
		animator.advance(0)
	preview_yaw = 2.72 if key == "oswald_legend" else 2.9
	model.rotation.y = preview_yaw
	model.rotation.x = -.99 if key == "edicts_quiddity" else .0
	model.rotation.z = -.52 if key in Face.WEAPONS or key in ["carrot_dagger", Catalog.ICE_TACHI] else .0
	var bounds := AABB()
	var first := true
	for part: VisualInstance3D in model.find_children("*", "VisualInstance3D", true, false):
		var local := part.global_transform * part.get_aabb()
		bounds = local if first else bounds.merge(local)
		first = false
	var center := bounds.get_center()
	camera.size = maxf(bounds.size.y * 1.25, maxf(bounds.size.x, bounds.size.z) * 1.07)
	if key == "oswald_legend":
		camera.size = bounds.size.y * .90
		center.y += bounds.size.y * .095
	elif key == Catalog.COLONEL:
		camera.size = bounds.size.y * .64
		center.y += bounds.size.y * .21
	camera.position = center + Vector3(.04, .09, 2.8)
	camera.look_at(center)

func _setup_stage() -> void:
	preview_viewport = SubViewport.new()
	preview_viewport.name = "CardModelViewport"
	preview_viewport.own_world_3d = true
	preview_viewport.transparent_bg = true
	apply_graphics(graphics_options)
	add_child(preview_viewport)
	stage = Node3D.new()
	preview_viewport.add_child(stage)
	camera = Camera3D.new()
	camera.fov = 39.0
	stage.add_child(camera)
	camera.current = true
	portrait_environment = Environment.new()
	portrait_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	portrait_environment.ambient_light_color = Color("#9eabd9")
	portrait_environment.ambient_light_energy = .67
	portrait_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	for settings in [[Color("#ffe2bf"), 1.34, Vector3(-34, -29, 0)], [Color("#9bb9e6"), 1.06, Vector3(-25, 142, 0)]]:
		var light := DirectionalLight3D.new()
		light.light_color = settings[0]
		light.light_energy = settings[1]
		light.light_specular = .30
		light.rotation_degrees = settings[2]
		stage.add_child(light)
		studio_lights.append(light)

func _clear_preview() -> void:
	if is_instance_valid(active_face):
		active_face.set_animated(false)
		active_face.show_live(null)
	active_face = null
	if is_instance_valid(preview_viewport): preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if animator != null: animator.pause()
	set_process(false)

func _process(delta: float) -> void:
	tick += delta
	if is_menhir:
		model.preview(camera, tick)
	else:
		model.rotation.y = preview_yaw + (tick * .7 if is_relic else sin(tick * 1.15) * .31)

func _play_attack() -> void:
	animator.play("attack", .12)
	animator.queue("idle")
