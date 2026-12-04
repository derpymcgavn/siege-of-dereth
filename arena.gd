extends PanelContainer

signal target_clicked(seat: int, lane: int)
signal ray_status_changed

const UI := preload("res://dat_ui.gd")
const Catalog := preload("res://catalog.gd")
const LiveRays := preload("res://rt_terrain.gd")
const Graphics := preload("res://graphics_settings.gd")
const Battlefields := preload("res://battlefields.gd")
const DATMaterials := preload("res://dat_materials.gd")
const IMPACT := preload("res://span_impact.gdshader")
const SKY_SHADER := preload("res://span_sky.gdshader")
const ART := "res://assets/arena/"
const RIVER_HEIGHT := 28.11
const CLOSE_FOV := 34.0
const WIDE_FOV := 42.0
const ACTORS := {
	"elysa_legend": "elysa", "gaerlan_legend": "gaerlan",
	"rebel": "rebel", "guard": "guard", "archer": "archer", "scout": "scout", "vanguard": "vanguard",
	"cinder": "inferno", "frost": "ice-golem", "earth": "granite", "harbinger": "harbinger",
	"angry_desert_phyntos_swarm": "desert_phyntos_swarm",
	"agitated_desert_phyntos_swarm": "desert_phyntos_swarm",
}
const ELEMENT_INK := {"green": Color("#8ef591"), "blue": Color("#7ad6ff"), "red": Color("#ff9861"), "violet": Color("#c18dff")}

var stage: Node3D
var landscape: Node3D
var pieces: Node3D
var particles: Node3D
var camera: Camera3D
var scene_label: Label
var voices: Array[AudioStreamPlayer] = []
var voice_index := 0
var actors := {}
var leaders: Array[Node3D] = []
var units := {}
var textures := {}
var sounds := {}
var contact_maps := {}
var active_generation := -1
var last_effect := 0
var sound_enabled := true
var wide_camera := false
var camera_tween: Tween
var lit := false
var viewport: SubViewport
var holder: TextureRect
var selection_layer: Control
var target_buttons := {}
var cinematic: Tween
var stage_environment: Environment
var grave_night := false
var grave_light := 0.0
var grave_light_tween: Tween
var high_quality := false
var allow_live_rays := true
var live_ray: RefCounted
var sun: DirectionalLight3D
var using_ray_shadows := false
var ray_supported := false
var reflection: SubViewport
var reflection_camera: Camera3D
var water_material: ShaderMaterial
var graphics_options := Graphics.defaults()
var auto_render_size := true
var battlefield := Battlefields.DEFAULT
var center := Vector2.ZERO
var leader_keys: Array[String] = ["elysa", "gaerlan"]
var leader_names: Array[String] = ["Elysa", "Gaerlan"]
var material_cache := {}
var ring_fx_time := .0
var defeat_cues: AnimationLibrary
var defeat_motion: Tween
var defeated_seat := -1

func _ready() -> void:
	custom_minimum_size.y = 263
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", UI.surface(UI.INK, UI.LINE, 9, 3, 3))
	holder = TextureRect.new()
	holder.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	holder.stretch_mode = TextureRect.STRETCH_SCALE
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(holder)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	high_quality = Graphics.uses_forward_plus()
	if high_quality:
		viewport.use_debanding = true
		viewport.positional_shadow_atlas_size = 2048
	add_child(viewport)
	holder.texture = viewport.get_texture()
	holder.resized.connect(_resize_render_target)
	get_viewport().size_changed.connect(_resize_render_target)
	visibility_changed.connect(_update_render_visibility)
	stage = Node3D.new()
	stage.name = "World"
	viewport.add_child(stage)
	selection_layer = Control.new()
	selection_layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(selection_layer)
	var banner := MarginContainer.new()
	banner.add_theme_constant_override("margin_left", 10)
	banner.add_theme_constant_override("margin_top", 8)
	banner.size_flags_vertical = SIZE_SHRINK_BEGIN
	banner.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(banner)
	var title_plate := PanelContainer.new()
	title_plate.size_flags_horizontal = SIZE_SHRINK_BEGIN
	title_plate.mouse_filter = MOUSE_FILTER_IGNORE
	title_plate.add_theme_stylebox_override("panel", UI.surface(Color("#0d1618e3"), Color("#718480"), 5, 8, 3))
	banner.add_child(title_plate)
	scene_label = UI.label(Battlefields.title(battlefield), 13, UI.PAPER, true)
	scene_label.mouse_filter = MOUSE_FILTER_IGNORE
	title_plate.add_child(scene_label)

	var location: Array = Battlefields.MAPS[battlefield]
	var native_terrain := load("%s%s.res" % [ART, location[1]]) as PackedScene
	if native_terrain == null:
		scene_label.text = "%s · 3D resources unavailable" % location[0]
		return
	landscape = native_terrain.instantiate() as Node3D
	center = location[2]
	if landscape.has_method("animate_ring"):
		var site: Vector3 = landscape.get_meta("camera_target")
		center += Vector2(site.x, site.z)
		for child in landscape.get_children():
			if child is WorldEnvironment or child is DirectionalLight3D: child.free()
		DATMaterials.matte(landscape, .96, .09, {})
	stage.add_child(landscape)
	pieces = Node3D.new()
	pieces.name = "Actors"
	stage.add_child(pieces)
	particles = Node3D.new()
	particles.name = "Effects"
	stage.add_child(particles)
	for index in 6:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -15.0
		add_child(voice)
		voices.append(voice)
	_configure_light()
	if battlefield == Battlefields.FROST_HAVEN and DisplayServer.get_name() != "headless": _add_snowfall()
	if battlefield == Battlefields.DRUDGE_FORT: _add_drudge_spectators()
	for seat in 2:
		var height := 2.88 if leader_keys[seat] == Catalog.OLTHOI_QUEEN_CARD else 1.78
		var leader := _actor(leader_keys[seat], seat, _location(seat, -1), height)
		leaders.append(leader)
	_configure_camera()
	if landscape.has_node("River") and high_quality and DisplayServer.get_name() != "headless":
		_configure_reflection()
	lit = true
	if battlefield == Battlefields.DEFAULT and allow_live_rays and high_quality and DisplayServer.get_name() != "headless":
		live_ray = LiveRays.new()
		live_ray.prepare(stage, _ground, Rect2(55.5, 56.7, 19.0, 6.6))
	apply_graphics(graphics_options)
	set_process(live_ray != null or reflection != null or landscape.has_method("animate_ring"))

func apply_graphics(options: Dictionary) -> void:
	graphics_options = options.duplicate()
	viewport.msaa_3d = options.msaa
	if live_ray != null:
		live_ray.set_active(options.ray_tracing)
		ray_status_changed.emit()
	if water_material != null:
		water_material.set_shader_parameter("use_planar", options.reflections > 0)
	_update_render_visibility()
	_resize_render_target()

func _resize_render_target() -> void:
	if not auto_render_size or not is_visible_in_tree() or holder.size.x < 1 or holder.size.y < 1: return
	var display_area := holder.size * get_viewport().get_stretch_transform().get_scale().abs()
	var pixels := Graphics.render_size(display_area, graphics_options.render_scale)
	if viewport.size != pixels: viewport.size = pixels

func _update_render_visibility() -> void:
	var visible_now := is_visible_in_tree()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible_now else SubViewport.UPDATE_DISABLED
	if reflection != null:
		var show_reflection: bool = visible_now and graphics_options.reflections > 0
		reflection.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_reflection else SubViewport.UPDATE_DISABLED
	if visible_now: _resize_render_target.call_deferred()

func sync(snapshot: Dictionary, match_generation: int) -> void:
	if not lit or snapshot.is_empty():
		return
	var first_view := match_generation != active_generation
	if battlefield == Battlefields.GRAVEYARD:
		_sync_graveyard_light(snapshot.get("night", false), first_view)
	if first_view:
		active_generation = match_generation
		_reset_defeat()
		last_effect = int(snapshot.revision)
		for id: Vector2i in units:
			units[id].queue_free()
		units.clear()
		for child: Node in particles.get_children():
			child.queue_free()
		scene_label.text = Battlefields.title(battlefield)
		_stop_sounds()
	var old_units := units.duplicate()
	var cue: Dictionary = snapshot.get("effect", {})
	for seat in 2:
		var side: Dictionary = snapshot.sides[seat]
		for lane in 3:
			var id := Vector2i(seat, lane)
			var card: Variant = side.field[lane]
			var active: Node3D = units.get(id)
			if card == null:
				if is_instance_valid(active):
					units.erase(id)
					if first_view:
						active.queue_free()
					else:
						var delay := .98 if cue.get("kind") in ["attack", "damage"] else .57
						if cue.get("strikes", []).size() > 1: delay += .62
						_retire(active, delay)
				continue
			if not is_instance_valid(active) or active.get_meta("card", "") != card.key:
				if is_instance_valid(active): active.queue_free()
				var visual := Catalog.visual_key(card.key)
				var skin: String = ACTORS.get(visual, visual)
				var height := 1.37 if card.key in ["rebel", "guard", "archer", "scout", "vanguard"] else 1.56
				if Catalog.LEGENDS.has(card.key): height = 1.80 if card.key != "baelzharon_legend" else 2.05
				if card.key == "grave_rat": height = .63
				if card.key == Catalog.CHICKEN: height = .39
				if card.key == "rooster": height = .58
				if card.key == "thunder_chicken": height = .92
				if card.key == "frost_haven_penguin": height = .68
				if Catalog.creature_type(card.key) == "Mosswart": height = 1.50 if card.key == Catalog.BRAGARA else 1.10
				if card.key == "abominable_snowman": height = 2.28
				if Catalog.creature_type(card.key) == "K’nath": height = .90 if card.key == "knath_mother" else .64
				if card.key == Catalog.Drudge.BALLOON: height = 2.5
				match card.key:
					"plate_armoredillo": height = 1.2
					"hoary_mattekar": height = 1.85
					"dire_champion_monouga": height = 2.45
				var pawn := _actor(skin, seat, _location(seat, lane), height)
				pawn.set_meta("card", card.key)
				units[id] = pawn
			if card.key in ["grave_rat", Catalog.CHICKEN]: _sync_swarm(units[id], card.key, int(card.get("pack_size", 1)))
	if not cue.is_empty() and int(cue.id) > last_effect:
		last_effect = int(cue.id)
		_animate(cue, old_units, snapshot)
	if snapshot.winner >= 0 and defeated_seat < 0:
		_queue_defeat(snapshot.winner, cue.get("kind", ""))

func toggle_camera() -> bool:
	wide_camera = not wide_camera
	if not lit:
		return wide_camera
	if camera_tween != null and camera_tween.is_valid(): camera_tween.kill()
	var points := _camera_positions()
	if cinematic != null and cinematic.is_valid(): cinematic.kill()
	camera_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	camera_tween.tween_property(camera, "position", points[0], .65)
	camera_tween.tween_property(camera, "quaternion", Basis.looking_at(points[1] - points[0]).get_rotation_quaternion(), .65)
	camera_tween.tween_property(camera, "fov", WIDE_FOV if wide_camera else CLOSE_FOV, .65)
	return wide_camera

func show_targets(targets: Array[Vector2i]) -> void:
	for key: Vector2i in target_buttons:
		if key in targets: continue
		target_buttons[key].hide()
		target_buttons[key].queue_free()
		target_buttons.erase(key)
	for key: Vector2i in targets:
		if target_buttons.has(key): continue
		var marker := Button.new()
		marker.text = leader_names[key.x] if key.y < 0 else Catalog.LANES[key.y]
		marker.add_theme_font_size_override("font_size", 12)
		marker.add_theme_stylebox_override("normal", UI.surface(Color("#152a29"), UI.MINT, 6, 8, 4))
		marker.add_theme_stylebox_override("hover", UI.surface(Color("#3d6257"), UI.MINT, 6, 8, 4))
		marker.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		marker.focus_mode = Control.FOCUS_NONE
		marker.hide()
		marker.pressed.connect(func() -> void: target_clicked.emit(key.x, key.y))
		selection_layer.add_child(marker)
		target_buttons[key] = marker
		marker.modulate.a = 0
		UI.fade_control(marker, Color.WHITE)
	set_process(lit and (live_ray != null or reflection != null or landscape.has_method("animate_ring") or not target_buttons.is_empty()))

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if landscape.has_method("animate_ring"):
		ring_fx_time += delta
		landscape.animate_ring(camera, ring_fx_time, .18)
	if reflection_camera != null and graphics_options.reflections > 0: _sync_reflection()
	if live_ray != null:
		live_ray.update(delta, pieces, particles, camera, sun)
		var active: bool = live_ray.enabled and live_ray.frames_rendered > 0
		var support_changed: bool = live_ray.supported != ray_supported
		var shadow_mode_changed := active != using_ray_shadows
		if shadow_mode_changed:
			using_ray_shadows = active
			for actor: Node3D in pieces.get_children(): _refresh_raster_shadows(actor)
		if shadow_mode_changed or support_changed:
			ray_supported = live_ray.supported
			ray_status_changed.emit()
	for key: Vector2i in target_buttons:
		var marker: Button = target_buttons[key]
		var point := _location(key.x, key.y) + Vector3.UP * (1.90 if key.y < 0 else .21)
		var pixel := _screen_position(point)
		if key.y >= 0: pixel.x += 49.0 * (key.y - 1)
		marker.position = pixel - selection_layer.position - marker.size * .5
		marker.visible = Rect2(holder.position, holder.size).grow(-18).has_point(pixel)

func _screen_position(point: Vector3) -> Vector2:
	return camera.unproject_position(point) * holder.size / Vector2(viewport.size) + holder.position

func toggle_ray_tracing() -> bool:
	if live_ray == null or not live_ray.supported: return false
	live_ray.set_active(not live_ray.enabled)
	return live_ray.enabled

func _refresh_raster_shadows(actor: Node3D) -> void:
	var decal := actor.get_node_or_null("RayContactShadow") as MeshInstance3D
	if decal != null: decal.visible = not using_ray_shadows
	for part: MeshInstance3D in actor.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var original: int = part.get_meta("raster_shadow", part.cast_shadow)
		part.set_meta("raster_shadow", original)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if using_ray_shadows else original

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and live_ray != null:
		live_ray.release()

func _configure_light() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	stage_environment = environment
	if battlefield in [Battlefields.ROYAL_HIVE, Battlefields.LOST_LIGHT]:
		var lost_light := battlefield == Battlefields.LOST_LIGHT
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color("#120e16")
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("#b4b8b9")
		environment.ambient_light_energy = .86 if high_quality else .80
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		if high_quality:
			environment.tonemap_mode = Environment.TONE_MAPPER_AGX
			environment.tonemap_exposure = 1.32
			environment.ssao_enabled = true
			environment.ssao_radius = .8
			environment.ssao_intensity = 1.5
			environment.glow_enabled = true
			environment.glow_intensity = .45
		world.environment = environment
		stage.add_child(world)
		var origin := Vector3(center.x, _ground(center.x, center.y), center.y)
		if lost_light:
			_hive_fill(origin + Vector3(-3.0, 3.5, 2.8), Color("#ffd3a4"), 5.2, 12, true)
			_hive_fill(origin + Vector3(3.1, 3.15, 2.4), Color("#a0bcff"), 4.4, 13, false)
			_hive_fill(origin + Vector3(.1, 3.15, -2.9), Color("#f2d7ab"), 4.7, 10, false)
		else:
			_hive_fill(origin + Vector3(-3.7, 4.55, 4), Color("#ffcfaa"), 4.8, 16, true)
			_hive_fill(origin + Vector3(5.3, 3.85, 2.9), Color("#bcdec0"), 5.4, 16, false)
			_hive_fill(origin + Vector3(1, 3.7, -10.5), Color("#e9b1dc"), 4.0, 20, false)
		return
	var gradient: ShaderMaterial
	if battlefield != Battlefields.FROST_HAVEN:
		gradient = ShaderMaterial.new()
		gradient.shader = SKY_SHADER
		var sky := Sky.new()
		sky.sky_material = gradient
		environment.sky = sky
		environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b5c3d6")
	environment.ambient_light_energy = .66 if high_quality else .74
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	environment.fog_light_color = Color("#8792a6")
	environment.fog_density = .00094 if high_quality else .00135
	environment.fog_light_energy = .80
	environment.fog_sky_affect = .19
	if battlefield == Battlefields.FROST_HAVEN:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color("#adbdce")
		environment.fog_light_color = Color("#b3c0ce")
		environment.fog_density = .005
		environment.ambient_light_color = Color("#ccdcec")
	if high_quality:
		environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		environment.tonemap_exposure = 1.12
		environment.ssao_enabled = true
		environment.ssao_radius = 1.5
		environment.ssao_intensity = 1.4
		environment.ssil_enabled = true
		environment.ssil_radius = 3.0
		environment.ssil_intensity = .38
		environment.glow_enabled = true
		environment.glow_bloom = .015
		environment.glow_intensity = .64
		environment.glow_hdr_threshold = 1.40
		environment.volumetric_fog_enabled = true
		environment.volumetric_fog_length = 156.0
		environment.volumetric_fog_density = .0017
		environment.volumetric_fog_albedo = Color("#d8dfed")
		environment.volumetric_fog_sky_affect = .42
	world.environment = environment
	stage.add_child(world)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("#ffd0a1")
	if battlefield == "tufa_menhir": sun.light_color = Color("#ffd4a5")
	if battlefield in ["alphus_menhir", "east_linvak_menhir", "linvak_menhir"]: sun.light_color = Color("#f1e0cd")
	sun.light_energy = 1.85 if high_quality else 1.18
	sun.light_angular_distance = 1.7 if high_quality else 0.0
	sun.light_specular = .45
	sun.light_volumetric_fog_energy = .57
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 125
	sun.rotation_degrees = Vector3(-19, 116, 0)
	if battlefield == Battlefields.FROST_HAVEN:
		sun.rotation_degrees = Vector3(-36, 108, 0)
		sun.light_color = Color("#e8efff")
		sun.light_energy = 1.36 if high_quality else .95
	stage.add_child(sun)
	if gradient != null: gradient.set_shader_parameter("sun_direction", sun.global_basis.z)
	var river := landscape.get_node_or_null("River") as MeshInstance3D
	if river != null:
		var material := river.material_override as ShaderMaterial
		material.set_shader_parameter("sun_direction", sun.global_basis.z)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("#adc5e5")
	rim.light_energy = .65 if high_quality else .55
	rim.light_specular = .26
	rim.light_volumetric_fog_energy = .0
	rim.rotation_degrees = Vector3(-42, -53, 0)
	stage.add_child(rim)

func _sync_graveyard_light(night: bool, immediate: bool) -> void:
	if not immediate and grave_night == night: return
	grave_night = night
	if grave_light_tween != null: grave_light_tween.kill()
	var target := 1.0 if night else 0.0
	if immediate:
		_apply_graveyard_light(target)
	else:
		grave_light_tween = create_tween().set_trans(Tween.TRANS_SINE)
		grave_light_tween.tween_method(_apply_graveyard_light, grave_light, target, 1.1)

func _apply_graveyard_light(amount: float) -> void:
	grave_light = amount
	sun.light_color = Color("#d9ba98").lerp(Color("#adbbff"), amount)
	sun.light_energy = lerpf(1.23, .26, amount)
	stage_environment.ambient_light_color = Color("#c1c1c9").lerp(Color("#af9ce4"), amount)
	stage_environment.ambient_light_energy = lerpf(.72, .51, amount)
	stage_environment.fog_light_color = Color("#9395a5").lerp(Color("#382c66"), amount)
	stage_environment.fog_density = lerpf(.0026, .009, amount)
	stage_environment.sky.sky_material.set_shader_parameter("graveyard_night", amount)

func _add_snowfall() -> void:
	var snow := CPUParticles3D.new()
	snow.name = "FrostHavenSnowfall"
	snow.amount = 380
	snow.lifetime = 8.5
	snow.preprocess = snow.lifetime
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(15, .6, 13)
	snow.direction = Vector3(.36, -1, -.14).normalized()
	snow.spread = 16
	snow.gravity = Vector3(.08, -.12, 0)
	snow.initial_velocity_min = .48
	snow.initial_velocity_max = .98
	snow.scale_amount_min = .30
	snow.scale_amount_max = 1.1
	snow.position = Vector3(center.x, _ground(center.x, center.y) + 7, center.y)
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flake := QuadMesh.new()
	flake.size = Vector2(.12, .12)
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(ART + "fx-frost.png") as Texture2D
	material.albedo_color = Color("#e3efffd0")
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.material = material
	snow.mesh = flake
	stage.add_child(snow)

func _hive_fill(point: Vector3, color: Color, energy: float, radius: float, shadows: bool) -> void:
	var light := OmniLight3D.new()
	light.position = point
	light.light_color = color
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = .73
	light.shadow_enabled = shadows and high_quality
	stage.add_child(light)

func _configure_camera() -> void:
	camera = Camera3D.new()
	camera.fov = CLOSE_FOV
	camera.near = .12
	camera.far = 1500
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	stage.add_child(camera)
	var viewpoints := _camera_positions()
	camera.position = viewpoints[0]
	camera.look_at(viewpoints[1])
	camera.current = true

func _configure_reflection() -> void:
	reflection = SubViewport.new()
	reflection.name = "RiverReflection"
	reflection.world_3d = viewport.find_world_3d()
	add_child(reflection)
	reflection_camera = Camera3D.new()
	reflection_camera.near = camera.near
	reflection_camera.far = camera.far
	reflection_camera.set_cull_mask_value(2, false)
	reflection_camera.set_cull_mask_value(3, false)
	var mirror_light := stage_environment.duplicate() as Environment
	mirror_light.ssr_enabled = false
	mirror_light.ssao_enabled = false
	mirror_light.ssil_enabled = false
	mirror_light.volumetric_fog_enabled = false
	reflection_camera.environment = mirror_light
	reflection.add_child(reflection_camera)
	reflection_camera.current = true
	var water := landscape.get_node("River") as MeshInstance3D
	water_material = water.material_override.duplicate() as ShaderMaterial
	water_material.set_shader_parameter("reflected_scene", reflection.get_texture())
	water.material_override = water_material
	_sync_reflection()

func _sync_reflection() -> void:
	var reduced := Graphics.render_size(Vector2(viewport.size), graphics_options.reflections, Vector2(3840, 2160))
	if reflection.size != reduced: reflection.size = reduced
	var eye := camera.global_position
	eye.y = 2.0 * RIVER_HEIGHT - eye.y
	var mirror_axis := Vector3(1, -1, 1)
	var heading := -camera.global_basis.z * mirror_axis
	var up := -camera.global_basis.y * mirror_axis
	reflection_camera.global_position = eye
	reflection_camera.look_at(eye + heading, up)
	reflection_camera.fov = camera.fov

func _camera_positions() -> Array[Vector3]:
	var ground := _ground(center.x, center.y)
	var origin := Vector3(center.x, ground, center.y)
	if battlefield == Battlefields.LOST_LIGHT:
		if wide_camera: return [origin + Vector3(-.2, 4.82, 2.72), origin + Vector3(.05, .9, .18)]
		return [origin + Vector3(-.28, 4.12, 2.72), origin + Vector3(.15, .95, .35)]
	if battlefield == Battlefields.ROYAL_HIVE:
		if wide_camera:
			return [origin + Vector3(-8.5, 4.1, 11.25), origin + Vector3(.4, 1.5, -.5)]
		return [origin + Vector3(-4.9, 2.4, 7.8), origin + Vector3(.45, 1.25, .1)]
	if battlefield == Battlefields.GREEN_MIRE:
		if wide_camera: return [origin + Vector3(-10, 6.8, -12), origin + Vector3(2.0, .3, 2.6)]
		return [origin + Vector3(-3.3, 3.4, -7.7), origin + Vector3(.55, .68, 1.0)]
	if battlefield == Battlefields.DRUDGE_FORT:
		if wide_camera: return [origin + Vector3(-13, 10, -21), origin + Vector3(3, 2.6, 4)]
		return [origin + Vector3(-5, 5.0, -15), origin + Vector3(1.0, 2.1, 2.8)]
	if battlefield == Battlefields.GRAVEYARD:
		if wide_camera: return [origin + Vector3(-12, 9, 23), origin + Vector3(4, 2.2, -4)]
		return [origin + Vector3(-7, 4.4, 13), origin + Vector3(1.2, 1.3, -2.2)]
	if battlefield != Battlefields.DEFAULT:
		var direction := -1.0 if battlefield == "tufa_menhir" else 1.0
		var eye := origin + (Vector3(17, 12, 19 * direction) if wide_camera else Vector3(6.7, 3.9, 9.8 * direction))
		eye.y = maxf(eye.y, _ground(eye.x, eye.z) + 1.5)
		return [eye, origin + Vector3(-1.4, 1.05, -2.2 * direction)]
	if wide_camera:
		return [origin + Vector3(-35, 19, 30), origin + Vector3(12, 6.4, -7)]
	return [origin + Vector3(-6.5, 2.9, 7.3), origin + Vector3(.65, .96, -.20)]

func _ground(x: float, z: float) -> float:
	if battlefield == Battlefields.LOST_LIGHT:
		return Battlefields.LOST_LIGHT_FLOOR
	if battlefield == Battlefields.ROYAL_HIVE:
		return Battlefields.ROYAL_HIVE_FLOOR
	# Heights sampled from the native bridge deck between the two Empyrean rings.
	if battlefield == Battlefields.DEFAULT and x >= 55.0 and x <= 76.0 and absf(z - center.y) <= 3.4:
		return 62.28 + (x - 60.0) * .030
	for block: Dictionary in landscape.get_meta("landblocks"):
		var coords := Vector2(x - float(block.x), float(block.z) - z) / 24.0
		if coords.x < 0 or coords.y < 0 or coords.x > 8 or coords.y > 8: continue
		var ix := mini(7, floori(coords.x))
		var iz := mini(7, floori(coords.y))
		var wx := coords.x - ix
		var wz := coords.y - iz
		var heights: Array = block.heights
		var i := ix * 9 + iz
		var sw := float(heights[i])
		var nw := float(heights[i + 1])
		var se := float(heights[i + 9])
		var ne := float(heights[i + 10])
		if block.splits[ix * 8 + iz]:
			if wx >= wz: return sw * (1 - wx) + se * (wx - wz) + ne * wz
			return sw * (1 - wz) + nw * (wz - wx) + ne * wx
		if wx + wz <= 1.0: return sw * (1 - wx - wz) + se * wx + nw * wz
		return ne * (wx + wz - 1) + nw * (1 - wx) + se * (1 - wz)
	return 0.0

func _location(seat: int, lane: int) -> Vector3:
	var direction := -1.0 if seat == 0 else 1.0
	var hero_offset := 3.68 if battlefield == Battlefields.LOST_LIGHT else 4.15
	var world_x := center.x + direction * (hero_offset if lane < 0 else 1.62)
	var lane_spacing := 1.10 if battlefield == Battlefields.LOST_LIGHT else 1.72
	var world_z := center.y + .50 if lane < 0 else center.y + (float(lane) - 1.0) * lane_spacing
	return Vector3(world_x, _ground(world_x, world_z) + .05, world_z)

func _add_drudge_spectators() -> void:
	var spectators := [
		["drudge_stalker", Vector2(5, -111)], ["drudge_laborer", Vector2(8, -109.8)],
		["drudge_aviator", Vector2(14.5, -110.5)], ["drudge_stalker", Vector2(18, -110)],
		["drudge_laborer", Vector2(21, -108.8)], ["drudge_stalker", Vector2(2, -113.5)],
	]
	for spectator: Array in spectators:
		var point: Vector2 = spectator[1]
		var watcher := _actor(spectator[0], 0, Vector3(point.x, _ground(point.x, point.y), point.y), 1.55)
		watcher.name = "DrudgeSpectator"
		watcher.look_at(Vector3(center.x, watcher.position.y, center.y), Vector3.UP, true)
	var balloon := _actor(Catalog.Drudge.BALLOON, 0, Vector3(11, 65.5, -106), 3.7)
	balloon.name = "FortBalloon"
	var drift := balloon.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(balloon, "position", Vector3(13, 66.2, -104.5), 5.4)
	drift.tween_property(balloon, "position", balloon.position, 5.4)

func _actor(key: String, seat: int, position: Vector3, height: float) -> Node3D:
	if not actors.has(key):
		var path := ART + key + ".res"
		if OS.has_feature("web") and not ResourceLoader.exists(path): path = ART + "guard.res"
		actors[key] = load(path) as PackedScene
	var actor := Node3D.new()
	var rig: Node3D = actors[key].instantiate()
	DATMaterials.matte(rig, .86, .16, material_cache)
	rig.name = "Model"
	var factor := height / maxf(float(rig.get_meta("height", 1.0)), .1)
	rig.scale = Vector3.ONE * factor
	if key == Catalog.Drudge.BALLOON: rig.position.y = .5
	actor.add_child(rig)
	pieces.add_child(actor)
	actor.position = position
	actor.rotation.y = -1.20 if seat == 0 else 1.36
	_add_contact_shadow(actor, key, height)
	if using_ray_shadows: _refresh_raster_shadows(actor)
	var animator := rig.get_node("AnimationPlayer") as AnimationPlayer
	animator.play("idle")
	animator.seek(.17 * float(pieces.get_child_count()), true)
	return actor

func _sync_swarm(actor: Node3D, key: String, size: int) -> void:
	var pack := actor.get_node_or_null("Pack") as Node3D
	if pack == null:
		pack = Node3D.new()
		pack.name = "Pack"
		actor.add_child(pack)
	var offsets := [Vector3(-.73, 0, .26), Vector3(.72, 0, .38), Vector3(-.42, 0, .97)]
	if key == Catalog.CHICKEN:
		offsets = [Vector3(-.36, 0, .30), Vector3(.38, 0, .32), Vector3(-.43, 0, .68),
			Vector3(.03, 0, .68), Vector3(.48, 0, .72)]
	while pack.get_child_count() < size - 1:
		var index := pack.get_child_count()
		var rig: Node3D = actors[key].instantiate()
		rig.scale = actor.get_node("Model").scale
		rig.position = offsets[index]
		DATMaterials.matte(rig, .86, .16, material_cache)
		pack.add_child(rig)
		var animator := rig.get_node("AnimationPlayer") as AnimationPlayer
		animator.play("idle")
		animator.seek(.19 * (index + 1), true)

func _add_contact_shadow(actor: Node3D, key: String, height: float) -> void:
	if key == "inferno": return
	if not contact_maps.has(key):
		var path := ART + "contact-" + key + ".png"
		if not ResourceLoader.exists(path): return
		contact_maps[key] = load(path) as Texture2D
	var surface := PlaneMesh.new()
	surface.size = Vector2.ONE * 2.5 * height / 1.60
	var decal := MeshInstance3D.new()
	decal.name = "RayContactShadow"
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decal.mesh = surface
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = contact_maps[key]
	material.albedo_color.a = .80
	decal.material_override = material
	actor.add_child(decal)
	decal.position.y = -.014
	var point := actor.position
	var slope_x := (_ground(point.x + .4, point.z) - _ground(point.x - .4, point.z)) / .8
	var slope_z := (_ground(point.x, point.z + .4) - _ground(point.x, point.z - .4)) / .8
	var normal := Vector3(-slope_x, 1, -slope_z).normalized().rotated(Vector3.UP, -actor.rotation.y)
	var tangent := Vector3.RIGHT.slide(normal).normalized()
	decal.basis = Basis(tangent, normal, tangent.cross(normal))

func _retire(actor: Node3D, after: float) -> void:
	var motion := actor.create_tween()
	motion.tween_interval(after)
	motion.tween_property(actor, "scale", Vector3.ONE * .02, .20).set_trans(Tween.TRANS_QUAD)
	motion.tween_callback(actor.queue_free)

func _animate(cue: Dictionary, previous: Dictionary, snapshot: Dictionary) -> void:
	var seat := int(cue.seat)
	var lane := int(cue.lane)
	var zone: String = cue.zone
	var card: String = cue.get("card", "")
	var title: String = Catalog.card_name(card) if Catalog.CARDS.has(card) else ""
	var color := Color("#ffe4a6")
	if not title.is_empty(): color = ELEMENT_INK.get(cue.get("mana_color", Catalog.CARDS[card][1]), color)
	var hero := _location(seat, -1) + Vector3.UP * 1.12
	var target_lane := -1 if zone in ["face", "foe_enchantment", "foe_land"] else lane
	if cue.kind == "attack" and zone == "foe": target_lane = int(cue.get("block_lane", lane))
	if zone == "foe_equipment": target_lane = int(cue.get("equipment_lane", -1))
	var end := _location(seat if zone == "own" or zone == "none" else 1 - seat, target_lane) + Vector3.UP * .89
	if cue.has("wager"):
		_float_text(hero, "Wager · " + Catalog.card_name(cue.wager), ELEMENT_INK.violet)
	if cue.has("wager_lane"):
		_aid_lanes(seat, [cue.wager_lane], ELEMENT_INK.blue, "Wager")
	if cue.has("raised_lane") and cue.kind != "unit":
		_aid_lanes(seat, [cue.raised_lane], ELEMENT_INK.violet, "Raised")
	match cue.kind:
		"unit":
			scene_label.text = "%s enters the %s lane" % [title, Catalog.LANES[lane].to_lower()]
			if cue.get("mustered", false): scene_label.text = "Grave Rats reinforce their pack"
			_burst(end, color, "portal", 7, .52)
			_glow_at(end, color, 2.7, .52)
			_sound("portal")
			var pawn: Node3D = units.get(Vector2i(seat, lane))
			if is_instance_valid(pawn) and not cue.get("mustered", false):
				pawn.scale = Vector3.ONE * .14
				pawn.create_tween().tween_property(pawn, "scale", Vector3.ONE, .31).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if cue.get("snowman_bind", false):
				_aid_lanes(1 - seat, [lane], ELEMENT_INK.blue, "Bound")
			if (cue.get("crystal_prison", false) or cue.get("edicts_bind", false)) and is_instance_valid(pawn):
				var captive := _location(1 - seat, lane) + Vector3.UP * .85
				_native_cast(pawn)
				_after(.22, func() -> void:
					scene_label.text = "Crystal Prison" if cue.has("crystal_prison") else "Edicts of the Quiddity"
					_burst(captive, Color("#a5e4ff"), "frost", 13, .92)
					_glow_at(captive, Color("#6bbefa"), 3.3, .62)
					_float_text(captive, "Bound", Color("#b7ebff"))
				)
			if cue.has("summon_damage") and is_instance_valid(pawn):
				var victim := _location(1 - seat, lane) + Vector3.UP * .90
				var release := _native_cast(pawn) if card == "nuhmudira_legend" else _play_native(pawn, "attack", .42)
				_after(release, func() -> void:
					scene_label.text = Catalog.LEGENDS[card][0]
					_projectile(end, victim, color, "force" if card == "elysa_legend" else "ember", int(cue.summon_damage), Callable())
					_sound("cast")
				)
			for readied: int in cue.get("readied", []):
				var elemental := _location(seat, readied) + Vector3.UP
				_burst(elemental, color, "ember", 8, .62)
				_float_text(elemental, "Ready", color)
			_aid_lanes(seat, cue.get("healed_lanes", []), color, "Healed")
			_aid_lanes(seat, cue.get("aun_rally", []), color, "+1 ATK")
			_aid_lanes(seat, cue.get("hive_lanes", []), color, "Hive")
			_aid_lanes(seat, cue.get("augmented", []), color, "+1 / +1")
			_aid_lanes(seat, cue.get("warded_lanes", []), ELEMENT_INK.blue, "Barrier")
			if cue.get("carrot_found", false): _float_text(end, "Carrot Dagger", Color("#ffd29a"))
			if cue.has("loot_found"): _float_text(end, Catalog.card_name(cue.loot_found), Color("#ffe6a6"))
			if not cue.get("bound_lanes", []).is_empty():
				scene_label.text = "Aetherium Lockdown"
				_native_cast(pawn)
				_aid_lanes(1 - seat, cue.bound_lanes, ELEMENT_INK.blue, "Bound")
			if cue.has("raised_lane"):
				scene_label.text = "%s raises the dead" % title
				_aid_lanes(seat, [cue.raised_lane], ELEMENT_INK.violet, "Raised")
			if cue.has("balloon_lane"):
				scene_label.text = "Drudge Aviator launches a balloon"
				_aid_lanes(seat, [cue.balloon_lane], ELEMENT_INK.blue, "Launch")
			if cue.has("chronicle_notice") or cue.has("chronicle_hit"):
				var victim := _location(1 - seat, lane) + Vector3.UP * .85
				if cue.has("chronicle_hit"):
					_spell_impact(victim, color, "portal", cue.chronicle_hit)
				else:
					_burst(victim, color, "portal", 9, .69)
					_float_text(victim, cue.chronicle_notice, color)
			if cue.get("seer_weakened", false) or cue.get("cursed_target", false):
				_native_cast(pawn)
				var captive := _location(1 - seat, lane) + Vector3.UP * .85
				_burst(captive, color, "portal", 9, .68)
				_float_text(captive, "Cursed" if cue.has("cursed_target") else "−2 ATK", color)
		"attack":
			scene_label.text = "%s swoops in" % title if cue.get("flying", false) else "%s strikes" % title
			var attacker: Node3D = previous.get(Vector2i(seat, lane))
			var defender: Node3D = leaders[1 - seat] if zone == "face" else previous.get(Vector2i(1 - seat, target_lane))
			var blockers: Array = cue.get("block_lanes", [])
			var attacker_point := _location(seat, lane) + Vector3.UP * .89
			var hits: Array = cue.get("strikes", [cue])
			var impact := func(hit: Dictionary) -> void:
				_combat_impact(hit, attacker, defender, end, attacker_point, seat)
			var strike := func() -> void:
				if not hits.is_empty(): impact.call(hits[0])
				if blockers.size() > 1:
					var support: Node3D = previous.get(Vector2i(1 - seat, blockers[1]))
					if is_instance_valid(support): _play_native(support, "attack", .40)
					_aid_lanes(1 - seat, [blockers[1]], color, "Intercept")
				var enemy_hero := _location(1 - seat, -1) + Vector3.UP * 1.30
				if cue.has("poison"):
					_after(.21, func() -> void:
						_burst(enemy_hero, ELEMENT_INK.green, "life", 10, .82)
						_float_text(enemy_hero, "+%d poison" % int(cue.poison), ELEMENT_INK.green)
					)
				if cue.has("poison_prevented"):
					_burst(enemy_hero, ELEMENT_INK.violet, "portal", 9, .72)
					_float_text(enemy_hero, "Poison blocked", UI.PAPER)
				if cue.has("lifelink"):
					_float_text(hero, "+%d HP" % int(cue.lifelink), ELEMENT_INK.green)
				if cue.has("blocker_lifelink"):
					_float_text(enemy_hero, "+%d HP" % int(cue.blocker_lifelink), ELEMENT_INK.green)
				if int(cue.get("fourth_sending", 0)) > 0:
					var opposing_player := _location(1 - seat, -1) + Vector3.UP
					scene_label.text = "The Fourth Sending"
					_spell_impact(opposing_player, Color("#ff653b"), "ember", 1 if zone != "face" else 0)
				if cue.get("atlan_sword", false):
					_spell_impact(_location(1 - seat, -1) + Vector3.UP, Color("#ff9252"), "ember", 1 if zone != "face" else 0)
				if cue.get("staff_bound", false) or cue.get("carrot_bound", false):
					_burst(end, Color("#a5e4ff"), "frost", 9, .75)
					_float_text(end, "Bound", Color("#b7ebff"))
				if cue.get("singularity_ready", false):
					_burst(attacker_point, color, "portal", 8, .60)
					_float_text(attacker_point, "Ready", color)
				if cue.get("carapace_growth", false):
					_burst(attacker_point, color, "life", 8, .60)
					_float_text(attacker_point, "+1/+1", color)
				if cue.get("crest_healed", false):
					_float_text(hero, "+%d HP" % int(cue.crest_healed), ELEMENT_INK.green)
				if cue.get("staff_healed", false):
					_float_text(hero, "+%d HP" % int(cue.staff_healed), ELEMENT_INK.green)
				if cue.get("book_curse", false):
					_float_text(end, "Cursed", ELEMENT_INK.violet)
				if int(cue.get("milled", 0)) > 0:
					_float_text(enemy_hero, "Buried %d" % cue.milled, ELEMENT_INK.violet)
				for ally_lane: int in cue.get("shadow_rally", []):
					var ally := _location(seat, ally_lane) + Vector3.UP
					_burst(ally, color, "ember", 8, .67)
					_float_text(ally, "+1 ATK", color)
			if card == "archer" and is_instance_valid(attacker) and hits.size() < 2:
				var release := _play_native(attacker, "attack", .62)
				_after(release, func() -> void:
					if is_instance_valid(attacker):
						_sound("swing")
						_projectile(attacker.position + Vector3.UP, end, Color("#f2d7a2"), "life", 0, strike)
				)
			else:
				var follow_up := Callable()
				if hits.size() > 1: follow_up = impact.bind(hits[1])
				_charge(attacker, end, strike, cue.get("flying", false), follow_up)
		"damage":
			scene_label.text = title
			var texture := "ember" if card in ["flame", "infernae", Catalog.Tactics.FLAME] else ("frost" if card in ["ice", "lightning_bolt"] else ("life" if card == "acid_stream" else "force"))
			var snowball := card in Catalog.SNOWBALL_SPELLS
			if snowball: texture = "frost"
			var caster := leaders[seat]
			if cue.get("virindi_resonance", false):
				scene_label.text = "Virindi Resonance · " + title
				caster = units.get(Vector2i(seat, cue.martine_lane), caster)
				hero = caster.position + Vector3.UP * 1.12
				color = Color("#c8a4ff")
			var launch := _native_cast(caster)
			_burst(hero, color, texture, 8, .38)
			_glow_at(hero, color, 3.2, .50)
			var target: Node3D = leaders[1 - seat] if zone == "face" else previous.get(Vector2i(1 - seat, lane))
			_after(launch, func() -> void:
				var impact := func() -> void:
					_recoil(target)
					if cue.get("iceball_bound", false):
						_float_text(end + Vector3.UP * .35, "Bound", Color("#b7ebff"))
				_projectile(hero, end, color, texture, int(cue.amount), impact, card if snowball else "")
			)
			_sound("cast")
		"equipment_play":
			scene_label.text = title + " enters play"
			if card == Catalog.CONDUIT: scene_label.text = "%s · %s" % [title, str(cue.mana_color).capitalize()]
			if card == Catalog.Forge.ARRAY:
				scene_label.text = "New Singularity Array · Both boards become artifacts"
				for side in 2:
					var player := _location(side, -1) + Vector3.UP
					_burst(player, ELEMENT_INK.violet, "portal", 15, .84)
					_glow_at(player, ELEMENT_INK.violet, 4.6, 1.0)
			else:
				_burst(hero, color, "portal", 8, .46)
			if cue.get("chorizite_dispelled", false):
				var target := _location(1 - seat, -1) + Vector3.UP
				_burst(target, ELEMENT_INK.violet, "portal", 10, .68)
				_float_text(target, "Counter cleared", UI.PAPER)
			_sound("portal")
		"heal", "boost", "rally", "artifact":
			scene_label.text = title + " fitted" if cue.kind == "artifact" else title
			_native_cast(leaders[seat])
			_burst(end, color, "frost" if card == Catalog.ICE_TACHI else "life", 9, .72)
			_glow_at(end, color, 2.6, .72)
			if cue.kind == "heal": _float_text(end, "+%d" % int(cue.amount), Color("#c5ffd1"))
			if cue.get("warded", false): _float_text(end, "Barrier", Color("#a5e4ff"))
			if cue.get("tachi_bound", false):
				var bound := _location(1 - seat, lane) + Vector3.UP * .7
				_burst(bound, ELEMENT_INK.blue, "frost", 17, .75)
				_glow_at(bound, ELEMENT_INK.blue, 3.5, .52)
				_float_text(bound, "Bound", Color("#b7ebff"))
			if int(cue.get("milled", 0)) > 0: _float_text(end, "Buried %d" % cue.milled, ELEMENT_INK.violet)
			_sound("portal")
		"sorcery", "enchantment":
			scene_label.text = title
			_native_cast(leaders[seat])
			_burst(hero, color, "portal", 7, .46)
			_sound("cast")
			if cue.has("infusion_count"):
				var flame := Color("#fff0cc") if card == "white_fire_infusion" else color
				_burst(end, flame, "ember", 17, .93)
				_glow_at(end, flame, 6.2, .68)
				var result := "Twin Blow" if cue.infusion_count == Catalog.FIRE_INFUSIONS.size() else "%d/3 Fire Infusions" % cue.infusion_count
				_float_text(end, result, flame)
			elif cue.has("loot_found"):
				_float_text(hero, Catalog.card_name(cue.loot_found), Color("#ffe6a6"))
			elif cue.has("refitted"):
				_aid_lanes(seat, [lane], color, "Refitted")
			elif cue.has("chronicle_spell"):
				match cue.chronicle_spell:
					"wave":
						for affected: int in cue.lanes:
							_spell_impact(_location(1 - seat, affected) + Vector3.UP * .87, color, "force",
								cue.get("wave_damage", {}).get(affected, int(cue.amount)))
					"heal_all":
						_aid_lanes(seat, cue.healed_lanes, color, "Healed")
					"heal_player":
						_float_text(hero, "+%d HP" % int(cue.amount), color)
					"cleanse":
						var notice := "+%d HP" % int(cue.amount)
						if cue.cleansed > 0: notice += " · −%d poison" % int(cue.cleansed)
						_float_text(hero, notice, ELEMENT_INK.green)
					"poison_ward":
						_float_text(hero, "Potion ready", ELEMENT_INK.violet)
					"ward":
						_aid_lanes(seat, cue.warded_lanes, color, "Barrier %d" % int(cue.amount))
					"mana":
						_float_text(hero, "+%d mana" % int(cue.amount), color)
					_:
						var label := {"ready": "Ready", "curse": "Cursed", "weaken": "Weakened",
							"armor": "+%d max HP" % int(cue.amount), "strength": "+%d ATK" % int(cue.amount)}
						_burst(end, color, "portal", 9, .69)
						_float_text(end, label[cue.chronicle_spell], color)
			elif card == "portal_recall":
				_burst(end, color, "portal", 15, .74)
				_float_text(end, "Recalled", color)
			elif card in ["nullify_item_magic", "nullify_creature_magic", "belly_of_lead", "weakening_curse"]:
				var notice := "Nullified"
				if card == "belly_of_lead": notice = "Bound"
				if card == "weakening_curse": notice = "−%d ATK" % int(cue.amount)
				_burst(end, color, "frost" if card == "belly_of_lead" else "portal", 12, .74)
				_float_text(end, notice, color)
				for affected: int in cue.get("lanes", []):
					_burst(_location(1 - seat, affected) + Vector3.UP, color, "portal", 7, .60)
			elif card == "destructive_curse" or card == "imperil_other":
				_burst(end, color, "portal", 11, .68)
				_float_text(end, "Cursed" if card == "destructive_curse" else "Imperiled", color)
			elif card == "drain_health":
				_projectile(end, hero, color, "life", 0, Callable())
				_float_text(end, "−%d HP" % int(cue.amount), color)
			elif card == "armor_other":
				_burst(end, color, "life", 11, .68)
				_float_text(end, "+%d max HP" % int(cue.amount), color)
			elif card == "regeneration_other":
				_aid_lanes(seat, cue.healed_lanes, color, "Healed")
			elif card == "mana_renewal":
				_float_text(hero, "+%d mana" % int(cue.amount), color)
			elif card == "might_of_the_lugians":
				_aid_lanes(seat, cue.lanes, color, "+%d ATK · Breakthrough" % int(cue.amount))
			elif card == "devour_all_magic_other":
				_float_text(hero, "Dispel ready", color)
			elif card == "huge_snowball":
				_roll_snowball(1 - seat, cue.wave_damage, color)
			elif card == "snow_pie":
				if cue.restored > 0: _float_text(hero, "+%d HP" % cue.restored, ELEMENT_INK.green)
				_aid_lanes(seat, cue.get("warded_lanes", []), ELEMENT_INK.blue, "Barrier")
			else:
				for affected: int in cue.get("lanes", []):
					var point := _location(1 - seat if card == "flame_wave" else seat, affected) + Vector3.UP * .87
					if card == "flame_wave":
						_spell_impact(point, color, "ember", cue.get("wave_damage", {}).get(affected, int(cue.amount)))
					else:
						_burst(point, color, "life", 8, .66)
						_float_text(point, "+%d ATK" % (int(cue.amount) if cue.kind == "sorcery" else 1), color)
		"countered":
			scene_label.text = "%s countered" % title
			var ward := ELEMENT_INK.blue
			var break_point := hero.lerp(_location(1 - seat, -1) + Vector3.UP, .42)
			_native_cast(leaders[seat])
			_native_cast(leaders[1 - seat])
			_projectile(hero, break_point, color, "portal", 0, func() -> void:
				_burst(break_point, ward, "frost", 19, .74)
				_glow_at(break_point, ward, 3.1, .69)
				_float_text(break_point, "Countered", ward)
				_sound("portal")
			)
		"town":
			scene_label.text = "%s established" % title
			_burst(hero, color, "portal", 5, .46)
			_sound("portal")
		"mana":
			scene_label.text = "%s channeled mana" % title
			_burst(end, color, "portal", 4, .44)
			_float_text(end, "+%d mana" % int(cue.get("amount", 1)), color)
			_aid_lanes(seat, cue.get("leyfed_lanes", []), color, "+1 ATK")
		"turn":
			scene_label.text = "Round %d · %s’s turn" % [int(snapshot.round), snapshot.sides[seat].name]
			_aid_lanes(seat, cue.get("warded_lanes", []), ELEMENT_INK.blue, "Barrier")
			for tick: Dictionary in cue.get("curse_ticks", []):
				var cursed := _location(1 - seat, tick.lane) + Vector3.UP * .89
				_spell_impact(cursed, ELEMENT_INK.violet, "portal", tick.damage)
	if cue.get("snowflake_drawn", false):
		_after(.62, func() -> void: _float_text(hero, "+1 card · Snowflake", ELEMENT_INK.blue))
	if cue.has("flock_lanes"):
		var delay := .88 if cue.kind == "attack" else .24
		_after(delay, func() -> void:
			_aid_lanes(int(cue.flock_seat), cue.flock_lanes, Color("#f4d586"), "Hatch")
		)
	if cue.has("last_stands"):
		_after(.46, func() -> void:
			scene_label.text = "Thorsten’s Last Stand"
			for rallied: int in cue.last_stands:
				for index in 3:
					if snapshot.sides[rallied].field[index] == null: continue
					var ally := _location(rallied, index) + Vector3.UP * .9
					_burst(ally, Color("#ffdd91"), "life", 8, .72)
					_float_text(ally, "+1/+1", Color("#fce6ac"))
		)

func _queue_defeat(winner: int, last_action: String) -> void:
	defeated_seat = 1 - winner
	var reaction_delay := 1.13 if last_action == "attack" else (.96 if last_action == "damage" else .58)
	_after(reaction_delay, _play_defeat.bind(winner))

func _reset_defeat() -> void:
	if defeat_motion != null and defeat_motion.is_valid(): defeat_motion.kill()
	defeat_motion = null
	if defeated_seat < 0: return
	var actor := leaders[defeated_seat]
	actor.position = _location(defeated_seat, -1)
	actor.rotation.y = -1.20 if defeated_seat == 0 else 1.36
	var model := actor.get_node("Model") as Node3D
	model.rotation.x = 0.0
	model.rotation.z = 0.0
	(model.get_node("AnimationPlayer") as AnimationPlayer).play("idle", .12)
	actor.show()
	defeated_seat = -1

func _play_defeat(winner: int) -> void:
	var loser := 1 - winner
	var actor := leaders[loser]
	var model := actor.get_node("Model") as Node3D
	var animator := model.get_node("AnimationPlayer") as AnimationPlayer
	var key := leader_keys[loser]
	if defeat_cues == null: defeat_cues = load(ART + "defeat-cues.res") as AnimationLibrary
	if not animator.has_animation_library("defeat") and defeat_cues != null:
		var reactions := AnimationLibrary.new()
		for action in ["cry", "gait"]:
			var clip := "%s_%s" % [key, action]
			if defeat_cues.has_animation(clip): reactions.add_animation(action, defeat_cues.get_animation(clip))
		animator.add_animation_library("defeat", reactions)
	scene_label.text = "%s is defeated" % leader_names[loser]
	_camera_impact(actor.position + Vector3.UP, 1.65)
	if defeat_cues != null:
		var cries: Dictionary = defeat_cues.get_meta("voices", {})
		_play_sound(cries.get(key))
	const CRY_SECONDS := 1.43
	defeat_motion = actor.create_tween()
	if animator.has_animation("defeat/cry"):
		animator.play("defeat/cry", .12, animator.get_animation("defeat/cry").length / CRY_SECONDS)
		defeat_motion.tween_interval(CRY_SECONDS)
	else:
		# Nonhumanoid rigs can recoil and shudder without a human emote.
		defeat_motion.tween_property(model, "rotation:x", .26, .30).set_trans(Tween.TRANS_QUAD)
		defeat_motion.tween_property(model, "rotation:z", -.10, .16)
		defeat_motion.tween_property(model, "rotation:z", .09, .17)
		defeat_motion.tween_property(model, "rotation:z", 0.0, .23)
		defeat_motion.tween_interval(.33)
		defeat_motion.tween_property(model, "rotation:x", 0.0, .24)
	var start := actor.position
	var retreat := Vector3(-1 if loser == 0 else 1, 0.0, .0)
	var finish := start + retreat * (6.0 if battlefield == Battlefields.DEFAULT else 9.0)
	if battlefield == Battlefields.DEFAULT: finish.x = clampf(finish.x, 55.15, 75.85)
	if battlefield == Battlefields.LOST_LIGHT:
		finish = Vector3(center.x, start.y, 35.25)
		retreat = (finish - start).normalized()
	defeat_motion.tween_property(actor, "rotation:y", lerp_angle(actor.rotation.y, atan2(-retreat.x, -retreat.z), 1.0), .23)
	defeat_motion.tween_callback(func() -> void:
		scene_label.text = "%s flees" % leader_names[loser]
		var gait := "defeat/gait" if animator.has_animation("defeat/gait") else "run"
		if animator.has_animation(gait): animator.play(gait, .11, 1.19)
	)
	defeat_motion.tween_method(func(fraction: float) -> void:
		var point := start.lerp(finish, fraction)
		actor.position = Vector3(point.x, _ground(point.x, point.z) + .05, point.z)
	, 0.0, 1.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	defeat_motion.tween_callback(func() -> void:
		animator.stop()
		actor.hide()
		scene_label.text = "%s wins the duel" % leader_names[winner]
		_burst(_location(winner, -1) + Vector3.UP, Color("#ffc968"), "life", 13, .91)
	)

func _aid_lanes(seat: int, lanes: Array, color: Color, message: String) -> void:
	for lane: int in lanes:
		var point := _location(seat, lane) + Vector3.UP
		_burst(point, color, "life", 8, .62)
		_float_text(point, message, color)

func _native_cast(actor: Node3D) -> float:
	return _play_native(actor, "cast", .61)

func _play_native(actor: Node3D, action: String, duration: float) -> float:
	if not is_instance_valid(actor): return duration * .52
	var animator := actor.get_node("Model/AnimationPlayer") as AnimationPlayer
	if not animator.has_animation(action): return duration * .52
	var motion := animator.get_animation(action)
	var rate := motion.length / duration
	animator.set_blend_time(action, "idle", .14)
	animator.play(action, .08, rate)
	animator.queue("idle")
	var pack := actor.get_node_or_null("Pack") as Node3D
	if pack != null:
		for rat: Node3D in pack.get_children():
			var motion_player := rat.get_node("AnimationPlayer") as AnimationPlayer
			motion_player.play(action, .08, rate)
			motion_player.queue("idle")
	return clampf(float(motion.get_meta("contact", motion.length * .52)) / rate, .08, duration)

func _melee_hit(point: Vector3, damage: int) -> void:
	if damage <= 0: return
	_burst(point, Color("#ffd98b"), "ember", 12, .48, 1.25)
	_glow_at(point, Color("#ffb864"), 3.4, .31)
	_float_text(point, "−%d" % damage, Color("#ffcaa9"))

func _camera_impact(impact: Vector3, strength: float) -> void:
	if wide_camera or (camera_tween != null and camera_tween.is_running()): return
	if cinematic != null and cinematic.is_valid(): cinematic.kill()
	var views := _camera_positions()
	var focus := views[1].lerp(impact, .30)
	var close := Basis.looking_at(focus - views[0]).get_rotation_quaternion()
	var rest := Basis.looking_at(views[1] - views[0]).get_rotation_quaternion()
	cinematic = create_tween().set_trans(Tween.TRANS_CUBIC)
	cinematic.tween_property(camera, "fov", CLOSE_FOV - strength, .10).set_ease(Tween.EASE_OUT)
	cinematic.parallel().tween_property(camera, "quaternion", close, .13)
	cinematic.tween_property(camera, "fov", CLOSE_FOV, .42).set_ease(Tween.EASE_IN_OUT)
	cinematic.parallel().tween_property(camera, "quaternion", rest, .42).set_ease(Tween.EASE_IN_OUT)

func _glow_at(point: Vector3, color: Color, energy: float, duration: float) -> void:
	if not high_quality: return
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 3.2 + sqrt(energy) * 1.29
	light.light_energy = energy
	particles.add_child(light)
	light.position = point
	var fade := light.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.tween_property(light, "light_energy", 0.0, duration)
	fade.tween_callback(light.queue_free)

func _combat_impact(hit: Dictionary, attacker: Node3D, defender: Node3D, target: Vector3, origin: Vector3, seat: int) -> void:
	var damage := int(hit.get("amount", 0))
	if damage > 0:
		_melee_hit(target, damage)
		_recoil(defender)
		_camera_impact(target, 3.0 if damage >= 3 else 1.8)
		_sound("hit")
	var counter := int(hit.get("counter", 0))
	if counter > 0:
		var contact := _play_native(defender, "attack", .42)
		_after(minf(contact, .20), func() -> void:
			_melee_hit(attacker.position + Vector3.UP * .89 if is_instance_valid(attacker) else origin, counter)
		)
	var overflow := int(hit.get("trample", 0))
	if overflow > 0:
		_after(.16, func() -> void: _melee_hit(_location(1 - seat, -1) + Vector3.UP * .89, overflow))

func _charge(actor: Node3D, target: Vector3, strike: Callable, flying := false, follow_up := Callable()) -> void:
	if not is_instance_valid(actor):
		strike.call()
		if follow_up.is_valid(): _after(.45, follow_up)
		return
	var previous: Variant = actor.get_meta("lunge") if actor.has_meta("lunge") else null
	if previous != null and previous.is_valid(): previous.kill()
	var rest: Vector3 = actor.get_meta("rest", actor.position)
	actor.set_meta("rest", rest)
	var heading := Vector3(target.x - rest.x, 0, target.z - rest.z)
	var step := rest + heading.limit_length(maxf(heading.length() - .98, .0))
	var rest_yaw: float = actor.get_meta("rest_yaw", actor.rotation.y)
	actor.set_meta("rest_yaw", rest_yaw)
	var attack_yaw := atan2(-heading.x, -heading.z)
	var animator := actor.get_node("Model/AnimationPlayer") as AnimationPlayer
	var gait := "run" if animator.has_animation("run") else "walk"
	if animator.has_animation(gait): animator.play(gait, .10, 1.25)
	var approach := clampf(heading.length() * .092, .26, .50)
	var swing := .62
	var attack := animator.get_animation("attack") if animator.has_animation("attack") else null
	var contact := clampf(float(attack.get_meta("contact", attack.length * .52)) / attack.length * swing, .08, swing) if attack else swing * .52
	var place := func(point: Vector3) -> void:
		var lift := .0
		if flying:
			var onward := clampf(Vector2(point.x - rest.x, point.z - rest.z).length() / maxf(rest.distance_to(step), .01), .0, 1.0)
			lift = sin(onward * PI) * .95 + onward * .48
		actor.position = Vector3(point.x, _ground(point.x, point.z) + .05 + lift, point.z)
	var move := actor.create_tween()
	actor.set_meta("lunge", move)
	move.tween_method(place, actor.position, step, approach).set_trans(Tween.TRANS_SINE)
	move.parallel().tween_property(actor, "rotation:y", lerp_angle(rest_yaw, attack_yaw, 1.0), .14)
	move.tween_callback(func() -> void:
		_play_native(actor, "attack", swing)
		_sound("swing")
	)
	move.tween_interval(contact)
	move.tween_callback(strike)
	move.tween_interval(maxf(swing - contact - .09, 0.0))
	if follow_up.is_valid():
		move.tween_callback(func() -> void:
			_play_native(actor, "attack", swing)
			_sound("swing")
		)
		move.tween_interval(contact)
		move.tween_callback(follow_up)
		move.tween_interval(maxf(swing - contact - .09, 0.0))
	move.tween_callback(func() -> void:
		if animator.has_animation(gait):
			animator.play_backwards(gait, .11)
	)
	move.tween_method(place, step, rest, .32).set_trans(Tween.TRANS_SINE)
	move.parallel().tween_property(actor, "rotation:y", rest_yaw, .32)
	move.tween_callback(func() -> void:
		animator.play("idle", .18)
		actor.remove_meta("lunge")
	)

func _recoil(actor: Node3D) -> void:
	if not is_instance_valid(actor): return
	var model := actor.get_node("Model") as Node3D
	var lean := model.create_tween().set_trans(Tween.TRANS_CUBIC)
	model.rotation.x = 0
	lean.tween_property(model, "rotation:x", .14, .075).set_ease(Tween.EASE_OUT)
	lean.tween_property(model, "rotation:x", 0.0, .28).set_ease(Tween.EASE_OUT)

func _roll_snowball(target_seat: int, damage: Dictionary, color: Color) -> void:
	var snowball := _spell_item_model("huge_snowball", 1.5)
	particles.add_child(snowball)
	snowball.position = _location(target_seat, 0) + Vector3(0, .69, -2.3)
	var roll := snowball.create_tween()
	for lane in 3:
		var contact := _location(target_seat, lane) + Vector3.UP * .69
		roll.tween_property(snowball, "position", contact, .22)
		roll.parallel().tween_property(snowball, "rotation:x", (lane + 1) * 2.8, .22)
		if damage.has(lane):
			roll.tween_callback(_spell_impact.bind(contact, color, "frost", int(damage[lane])))
	roll.tween_property(snowball, "scale", Vector3.ZERO, .14)
	roll.tween_callback(snowball.queue_free)

func _spell_item_model(key: String, width: float) -> Node3D:
	var path := ART + "card-item-" + key + ".res"
	if not ResourceLoader.exists(path): return null
	var scene := load(path) as PackedScene
	var item := scene.instantiate() as Node3D
	var bounds := AABB()
	for mesh: MeshInstance3D in item.get_children():
		var surface := mesh.transform * mesh.get_aabb()
		bounds = bounds.merge(surface) if bounds.has_volume() else surface
	for mesh: MeshInstance3D in item.get_children():
		mesh.position -= bounds.get_center()
	item.scale = Vector3.ONE * width / maxf(.01, bounds.size[bounds.get_longest_axis_index()])
	return item

func _projectile(start: Vector3, end: Vector3, color: Color, texture: String, amount: int, on_hit: Callable, item_key := "") -> void:
	var spark := _fire_sprite(start, color, texture, .65 if amount == 0 else 1.12)
	if not item_key.is_empty():
		var ice := _spell_item_model(item_key, .46)
		spark.add_child(ice)
		spark.material_override.albedo_color.a = .4
	spark.set_meta("reflective_spell", color)
	var travel := .28 if amount == 0 else .43
	var flight := spark.create_tween()
	flight.tween_method(func(ratio: float) -> void:
		spark.position = start.lerp(end, ratio) + Vector3.UP * (sin(ratio * PI) * .62)
	, 0.0, 1.0, travel)
	for segment in range(1, 11):
		_after(segment * travel / 11.0, func() -> void:
			if is_instance_valid(spark):
				_burst(spark.position, color, texture, 2, .22)
		)
	flight.tween_callback(func() -> void:
		spark.queue_free()
		if amount > 0: _spell_impact(end, color, texture, amount)
		if on_hit.is_valid(): on_hit.call()
	)

func _spell_impact(point: Vector3, color: Color, texture: String, amount: int) -> void:
	var core := _fire_sprite(point, color.lightened(.37), texture, 1.50)
	core.set_meta("reflective_spell", color)
	var flash := core.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	flash.tween_property(core, "scale", Vector3.ONE * 2.05, .33).set_ease(Tween.EASE_OUT)
	flash.tween_property(core.material_override, "albedo_color:a", 0.0, .33)
	flash.chain().tween_callback(core.queue_free)
	_burst(point, color, texture, 25, .70, 2.1)
	_shockwave(point, color)
	_glow_at(point, color, 10.5, .67)
	_camera_impact(point, 3.4)
	if amount > 0: _float_text(point, "−%d" % amount, Color("#fce5cf"))
	_sound("hit")

func _shockwave(point: Vector3, color: Color) -> void:
	var pulse := MeshInstance3D.new()
	pulse.name = "SpellShockwave"
	pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disk := QuadMesh.new()
	disk.size = Vector2(4.6, 4.6)
	pulse.mesh = disk
	var material := ShaderMaterial.new()
	material.shader = IMPACT
	material.set_shader_parameter("tint", color)
	pulse.material_override = material
	particles.add_child(pulse)
	pulse.position = Vector3(point.x, _ground(point.x, point.z) + .082, point.z)
	pulse.rotation.x = -PI * .5
	pulse.scale = Vector3.ONE * .17
	var spread := pulse.create_tween().set_parallel()
	spread.tween_property(pulse, "scale", Vector3.ONE, .64).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	spread.tween_method(func(age: float) -> void: material.set_shader_parameter("age", age), .0, 1.0, .64)
	spread.chain().tween_callback(pulse.queue_free)

func _fire_sprite(position: Vector3, color: Color, key: String, width: float) -> MeshInstance3D:
	if not textures.has(key):
		var path := ART + "fx-" + key + ".png"
		textures[key] = load(path if ResourceLoader.exists(path) else ART + "fx-life.png")
	var sprite := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(width, width)
	sprite.mesh = plane
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.disable_fog = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = textures[key]
	material.albedo_color = Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, color.a) if high_quality else color
	sprite.material_override = material
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.add_child(sprite)
	sprite.position = position
	return sprite

func _burst(position: Vector3, color: Color, texture: String, count: int, lifetime: float, distance := .91) -> void:
	for index in count:
		var theta := float(index) * 2.39996
		var direction := Vector3(cos(theta), .28 + float(index % 4) * .17, sin(theta))
		var spark := _fire_sprite(position + direction * .08, color, texture, .32 + float(index % 3) * .13)
		var bloom := spark.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD)
		bloom.tween_property(spark, "position", position + direction * distance, lifetime).set_ease(Tween.EASE_OUT)
		bloom.tween_property(spark, "scale", Vector3.ONE * .3, lifetime)
		bloom.tween_property(spark.material_override, "albedo_color:a", 0.0, lifetime)
		bloom.chain().tween_callback(spark.queue_free)

func _float_text(position: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 57
	label.outline_size = 13
	label.pixel_size = .009
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	particles.add_child(label)
	label.position = position + Vector3.UP * .33
	var float_up := label.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD)
	float_up.tween_property(label, "position", label.position + Vector3.UP * .86, .69)
	float_up.tween_property(label, "modulate:a", .0, .69)
	float_up.tween_property(label, "outline_modulate:a", .0, .69)
	float_up.chain().tween_callback(label.queue_free)

func _sound(key: String) -> void:
	if not sound_enabled or not is_visible_in_tree() or DisplayServer.get_name() == "headless":
		return
	if not sounds.has(key):
		sounds[key] = load(ART + "audio-" + key + ".res") as AudioStream
	_play_sound(sounds[key])

func _play_sound(stream: AudioStream) -> void:
	if stream == null or not sound_enabled or not is_visible_in_tree() or DisplayServer.get_name() == "headless": return
	var voice := voices[voice_index]
	voice_index = (voice_index + 1) % voices.size()
	voice.stream = stream
	voice.play()

func toggle_sound() -> bool:
	set_sound_enabled(not sound_enabled)
	return sound_enabled

func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	if not sound_enabled: _stop_sounds()

func _stop_sounds() -> void:
	for voice: AudioStreamPlayer in voices: voice.stop()

func _after(duration: float, action: Callable) -> void:
	var generation := active_generation
	create_tween().tween_callback(func() -> void:
		if generation == active_generation: action.call()
	).set_delay(duration)
