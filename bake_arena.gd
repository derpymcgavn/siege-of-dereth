extends SceneTree

const DEST := "res://assets/arena"
const TERRAIN := preload("res://arena_terrain.gdshader")
const WATER := preload("res://span_water.gdshader")
const BRICK_PAVING := ["06004857", "06004757", "060041CA"]
const OBSIDIAN_RINGS := ["06004369", "0600436C"]
const UNTEXTURED_RING := "134220668"
const MENHIR := preload("res://menhir_preview.gd")
const BATTLEFIELDS := preload("res://battlefields.gd")
var scratch: String
var issues := 0
var combat_motions := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	scratch = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	if args.size() > 1 and args[1] == "royal-hive":
		var floor_height := BATTLEFIELDS.ROYAL_HIVE_FLOOR
		_save_indoor_arena("royal-hive", BATTLEFIELDS.ROYAL_HIVE_CELL,
			AABB(Vector3(34, floor_height - .25, 50), Vector3(52, 12, 41)))
		quit(1 if issues else 0)
		return
	if args.size() > 1 and args[1] == "lost-light-halls":
		_save_indoor_arena("lost-light-halls", BATTLEFIELDS.LOST_LIGHT_CELL,
			AABB(Vector3(34, -18.25, 24), Vector3(33, 12, 34)))
		quit(1 if issues else 0)
		return
	if args.size() > 1 and args[1] == "defeat-cues":
		_save_defeat_cues()
		quit(1 if issues else 0)
		return
	if args.size() > 1 and args[1] == "card-lands":
		call_deferred("_capture_lands", args.slice(2))
		return
	if args.size() > 1 and args[1] == "card-interiors":
		call_deferred("_capture_interiors", args.slice(2))
		return
	if args.size() > 1 and args[1] == "card-menhirs":
		call_deferred("_capture_menhirs")
		return
	if args.size() > 1 and args[1] in ["frost-haven", "green-mire", "drudge-fort", "dereth-graveyard"]:
		var site: String = args[1]
		var folder := "card-lands/frost_haven" if site == "frost-haven" else site
		var data: Dictionary = read_json(folder + "/terrain.json")
		var terrain := make_terrain(data, false)
		if terrain != null:
			terrain.name = site.to_pascal_case()
			terrain.set_meta("center_landblock", data.Center)
			save_node(terrain, site + ".res")
		quit(1 if issues else 0)
		return
	if args.size() > 1 and args[1] == "card-items":
		var items: Array = read_json("%s-items.json" % args[2] if args.size() > 2 else "card-items.json")
		for item: Dictionary in items:
			var relic := Node3D.new()
			relic.name = "CardItem"
			relic.set_meta("dat_setup", item.Setup)
			relic.set_meta("palette_ranges", item.get("PaletteRanges", []))
			var materials := make_materials(item.Materials, make_textures(item.Textures))
			for material: StandardMaterial3D in materials.values():
				material.roughness = .54
			for batch: Dictionary in item.Batches:
				var mesh := mesh_batch(batch, materials)
				if mesh != null: own_node(relic, relic, mesh)
			save_node(relic, "card-item-%s.res" % item.Key)
		print("Baked %d native DAT card items." % items.size())
		quit(1 if issues else 0)
		return
	if args.size() > 1 and args[1] in ["terrain", "span"]:
		if DisplayServer.get_name() == "headless":
			printerr("Run the terrain bake with a rendering device so Godot can save the texture array.")
			quit(1)
			return
		var span := args[1] == "span"
		save_terrain(read_json("obsidian-span/terrain.json" if span else "detail-terrain/terrain.json"), span)
		quit(1 if issues else 0)
		return
	if FileAccess.file_exists(scratch.path_join("span-combat-motions.json")):
		combat_motions = read_json("span-combat-motions.json")
	var batch := args[2] if args.size() > 2 and args[1] == "rig-batch" else (args[1] if args.size() > 1 else "")
	if not batch.is_empty() and FileAccess.file_exists(scratch.path_join(batch + "-combat-motions.json")):
		combat_motions.merge(read_json(batch + "-combat-motions.json"), true)
	if args.size() > 1 and args[1] == "card-elementals":
		var effects: Dictionary = read_json("card-elementals.json")
		for filename in ["expansion", "legend"]:
			for source: Dictionary in read_json(filename + "-rigs.json"):
				if not effects.has(source.Key): continue
				var actor := rig_data(source)
				actor.Particles = effects[source.Key]
				save_actor(actor, "card-preview-" + str(source.Key))
		quit(1 if issues else 0)
		return
	if args.size() > 1 and args[1] in ["expansion", "legend", "factions", "oswald", "void", "frontier", "rig-batch"]:
		var creatures: Array = read_json(batch + "-rigs.json")
		for model: Dictionary in creatures: save_actor(rig_data(model))
		print("Baked %d native rigs." % creatures.size())
		quit(1 if issues else 0)
		return
	var cast: Array = read_json("card-scene-data/cast.json")
	cast = cast.filter(func(model: Dictionary) -> bool: return model.Key == "inferno")
	var extra: Dictionary = read_json("godot-stage-models-export.json")
	var dressed: Array = read_json("polished-arena-cast.json")
	for model: Dictionary in dressed + extra.Packages.filter(func(model: Dictionary) -> bool: return model.Key != "gaerlan"):
		cast.append(rig_data(model))
	for model: Dictionary in cast:
		save_actor(model)
	var wild: Dictionary = cast[0].Particles.filter(func(event: Dictionary) -> bool: return int(event.Emitter.Type) < 6)[0]
	save_effect_texture("ember", wild.Textures)
	for effect in ["portal", "force", "life", "frost"]:
		var source = read_json("siege-fx-%s.json" % effect)
		for event: Dictionary in source.Events:
			if event.get("Kind") == "Create" and not event.Textures.is_empty():
				save_effect_texture(effect, event.Textures)
				break
	for sound in ["swing", "hit", "cast", "portal"]:
		var source = read_json("siege-sound-%s.json" % sound)
		if source.Sounds.is_empty():
			printerr("Missing DAT sound: " + sound)
			issues += 1
			continue
		write_resource(_pcm_clip(source.Sounds[0]), "audio-%s.res" % sound)
	print("Baked %d animated DAT rigs, particle textures and PCM effects." % cast.size())
	quit(1 if issues else 0)

func read_json(file: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(scratch.path_join(file)))

func _save_indoor_arena(key: String, chamber_cell: String, frame: AABB) -> void:
	var data: Dictionary = read_json(key + ".json")
	var room := Node3D.new()
	room.name = key.replace("-", "_").to_pascal_case()
	var cell_ids: Array[String] = []
	var shell: Array = []
	for cell: Dictionary in data.Interiors:
		if not cell.Vertices.any(func(p: Array) -> bool: return frame.has_point(read_point(p))): continue
		cell_ids.append(cell.Id)
		shell.append_array(cell.Batches)
	if chamber_cell not in cell_ids:
		printerr("The original chamber %s was not in the export." % chamber_cell)
		issues += 1
		room.free()
		return
	var scenery: Array = data.Models.filter(func(batch: Dictionary) -> bool:
		return batch.InteriorScenery and batch.Vertices.any(func(p: Array) -> bool: return frame.has_point(read_point(p))))
	var materials := make_materials(data.Materials, make_textures(data.Textures))
	_bake_hive_surfaces(room, "Cells", shell, materials)
	_bake_hive_surfaces(room, "Scenery", scenery, materials)
	var fixtures := Node3D.new()
	fixtures.name = "DATLights"
	own_node(room, room, fixtures)
	for source: Dictionary in data.Lights:
		var point := read_point(source.Position)
		if not frame.has_point(point): continue
		var light := OmniLight3D.new()
		light.position = point
		light.light_color = Color.hex(((int(source.Color) & 0xffffff) << 8) | 255)
		light.omni_range = maxf(3.0, float(source.Falloff) * 1.9)
		light.light_energy = .0045 * float(source.Intensity)
		light.light_specular = .22
		own_node(room, fixtures, light)
	room.set_meta("dat_cell", chamber_cell)
	room.set_meta("dat_cells", cell_ids)
	room.set_meta("native_scenery_batches", scenery.size())
	print("Baked %s with %d native cells, %d scenery batches and %d DAT light positions." %
		[chamber_cell, cell_ids.size(), scenery.size(), fixtures.get_child_count()])
	save_node(room, key + ".res")

func _bake_hive_surfaces(room: Node3D, group_name: String, batches: Array, materials: Dictionary) -> void:
	var section := Node3D.new()
	section.name = group_name
	own_node(room, room, section)
	var surfaces := {}
	for batch: Dictionary in batches:
		if not surfaces.has(batch.Surface): surfaces[batch.Surface] = []
		surfaces[batch.Surface].append_array(batch.Vertices)
	for surface: float in surfaces:
		var display := mesh_batch({"Surface": surface, "Vertices": surfaces[surface]}, materials)
		if display == null: continue
		display.name = "Surface_%08X" % int(surface)
		own_node(room, section, display)

func _pcm_clip(record: Dictionary) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS if int(record.Bits) == 16 else AudioStreamWAV.FORMAT_8_BITS
	clip.stereo = int(record.Channels) == 2
	clip.mix_rate = int(record.Rate)
	clip.data = Marshalls.base64_to_raw(record.Data)
	clip.set_meta("dat_wave", int(record.Id))
	return clip

func _save_defeat_cues() -> void:
	var source: Dictionary = read_json("defeat-cues.json")
	var library := AnimationLibrary.new()
	var voices := {}
	var waves := {}
	for key: String in source:
		var entry: Dictionary = source[key]
		var scene := load("%s/%s.res" % [DEST, key]) as PackedScene
		var actor := scene.instantiate()
		var parts := {}
		for part: Node in actor.get_node("Rig").get_children():
			if part.name.begins_with("Part_"): parts[str(part.name).trim_prefix("Part_").to_int()] = true
		actor.free()
		for action in ["cry", "gait"]:
			var clip: Variant = entry.get(action)
			if not clip is Dictionary: continue
			var name_text: String = "%s_%s" % [key, action]
			add_motion(library, name_text, clip, parts, action == "gait")
			var motion := library.get_animation(name_text)
			motion.set_meta("dat_motion_table", entry.table)
			motion.set_meta("dat_command", clip.Name)
		if entry.has("vocal"):
			var wave := int(entry.vocal.Id)
			if not waves.has(wave): waves[wave] = _pcm_clip(entry.vocal)
			voices[key] = waves[wave]
	library.set_meta("voices", voices)
	write_resource(library, "defeat-cues.res")
	print("Baked %d native defeat motions and %d vocal samples." % [library.get_animation_list().size(), waves.size()])

func rig_data(model: Dictionary) -> Dictionary:
	var clips := {}
	for clip: Dictionary in model.Clips:
		clips[str(clip.Name).to_lower()] = clip
	return {"Key": model.Key, "Parts": model.Parts, "Idle": clips.idle, "Walk": clips.get("walk", {}), "Run": clips.get("run", {}),
		"CharacterGeneration": model.get("CharacterGeneration", {}),
		"Textures": model.Textures, "Materials": model.Materials, "Particles": [],
		"Attachments": model.get("Attachments", []), "Clothes": model.get("Clothes", []), "Weenie": model.get("Weenie", 0)}

func save_actor(data: Dictionary, file_key := "") -> void:
	var model := Node3D.new()
	model.name = str(data.Key).capitalize()
	var rig := Node3D.new()
	rig.name = "Rig"
	own_node(model, model, rig)
	var materials := make_materials(data.Materials, make_textures(data.Textures))
	var parts := {}
	var lowest := INF
	var highest := -INF
	for part: Dictionary in data.Parts:
		var bone := Node3D.new()
		var part_id := int(part.Index)
		bone.name = "Part_%d" % part_id
		bone.position = read_point(part.Pose)
		bone.quaternion = read_rotation(part.Pose)
		own_node(model, rig, bone)
		parts[part_id] = bone
		for batch: Dictionary in part.Batches:
			var body := mesh_batch(batch, materials)
			if body == null:
				continue
			own_node(model, bone, body)
			var box: AABB = bone.transform * body.mesh.get_aabb()
			lowest = minf(lowest, box.position.y)
			highest = maxf(highest, box.end.y)
	var items: Array[int] = []
	for item: Dictionary in data.get("Attachments", []):
		var handle := Node3D.new()
		handle.name = "Equipment_%d" % int(item.Item)
		handle.position = read_point(item.Pose)
		handle.quaternion = read_rotation(item.Pose)
		own_node(model, parts[int(item.Part)], handle)
		var item_materials := make_materials(item.Materials, make_textures(item.Textures))
		for batch: Dictionary in item.Batches:
			var equipment := mesh_batch(batch, item_materials)
			if equipment != null: own_node(model, handle, equipment)
		items.append(int(item.Item))
	if not is_finite(lowest) or highest <= lowest:
		printerr("Invalid body bounds for " + str(data.Key))
		issues += 1
		model.free()
		return
	rig.position.y = -lowest
	model.set_meta("height", highest - lowest)
	model.set_meta("world_record", int(data.get("Weenie", 0)))
	if not data.get("CharacterGeneration", {}).is_empty():
		model.set_meta("character_generation", data.CharacterGeneration)
	model.set_meta("clothing", data.get("Clothes", []))
	model.set_meta("gear", items)

	var animator := AnimationPlayer.new()
	animator.name = "AnimationPlayer"
	own_node(model, model, animator)
	var library := AnimationLibrary.new()
	add_motion(library, "idle", data.Idle, parts, true)
	var walk: Dictionary = data.get("Walk", combat_motions.get(data.Key, {}).get("walk", {}))
	if not walk.is_empty():
		add_motion(library, "walk", walk, parts, true)
	var run: Dictionary = data.get("Run", combat_motions.get(data.Key, {}).get("run", {}))
	if not run.is_empty():
		add_motion(library, "run", run, parts, true)
	var motion_source := {"elysa": "elysa-attack", "rebel": "elysa-attack", "guard": "elysa-attack",
		"scout": "elysa-attack", "vanguard": "elysa-attack", "granite": "granite-attack", "ice-golem": "granite-attack"}
	for action in ["attack", "cast"]:
		var clip: Dictionary = combat_motions.get(data.Key, {}).get(action, {})
		if not clip.is_empty():
			add_motion(library, action, clip, parts, false)
			continue
		var path := "siege-motion-%s-%s.json" % [data.Key, action]
		if action == "attack" and not FileAccess.file_exists(scratch.path_join(path)) and motion_source.has(data.Key):
			path = "siege-motion-%s.json" % motion_source[data.Key]
		if not FileAccess.file_exists(scratch.path_join(path)): continue
		var native: Dictionary = read_json(path)
		if native.Frames.size() > 1 and not native.get("Hold", false):
			add_motion(library, action, native, parts, false)
		elif native.get("Entry", {}).get("Frames", []).size() > 1:
			var frames: Array = native.Entry.Frames.slice(-24).duplicate(true)
			var first_stamp: float = frames[0].Time
			for frame: Dictionary in frames: frame.Time -= first_stamp
			add_motion(library, action, {"Frames": frames, "Duration": float(frames.back().Time) + .05}, parts, false)
	animator.add_animation_library("", library)
	animator.autoplay = "idle"
	if not data.Particles.is_empty():
		add_native_flames(model, parts, data.Particles, not file_key.is_empty())
	save_node(model, "%s.res" % (data.Key if file_key.is_empty() else file_key))

func add_motion(library: AnimationLibrary, name_text: String, clip: Dictionary, parts: Dictionary, looping: bool) -> void:
	var animation := Animation.new()
	animation.length = maxf(float(clip.Duration), .1)
	animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	if clip.has("Animations"):
		animation.set_meta("dat_animation_ids", clip.Animations)
		animation.set_meta("dat_motion_table", clip.Table)
		animation.set_meta("dat_stance", clip.Stance)
		animation.set_meta("contact", float(clip.Contact))
	for number: int in parts:
		var location := animation.add_track(Animation.TYPE_POSITION_3D)
		var rotation := animation.add_track(Animation.TYPE_ROTATION_3D)
		var path := NodePath("Rig/Part_%d" % number)
		animation.track_set_path(location, path)
		animation.track_set_path(rotation, path)
		for frame: Dictionary in clip.Frames:
			if frame.Parts.size() <= number:
				continue
			var value: Array = frame.Parts[number]
			animation.position_track_insert_key(location, float(frame.Time), read_point(value))
			animation.rotation_track_insert_key(rotation, float(frame.Time), read_rotation(value))
	library.add_animation(name_text, animation)

func add_native_flames(root_node: Node3D, parts: Dictionary, stream: Array, card_preview := false) -> void:
	var cache := {}
	for effect: Dictionary in stream:
		var definition: Dictionary = effect.Emitter
		var part_id := int(effect.Part)
		if int(definition.Type) >= 6 or not parts.has(part_id) or effect.Textures.is_empty():
			continue
		var source_key: String = effect.Textures.keys()[0]
		if not cache.has(source_key):
			cache[source_key] = ImageTexture.create_from_image(effect_image(effect.Textures[source_key]))
		var flare := Sprite3D.new()
		flare.name = "NativeFlame"
		flare.texture = cache[source_key]
		flare.pixel_size = (float(definition.FinalScale) + float(definition.StartScale)) * .016
		flare.position = read_point(effect.Pose) + Vector3(0, .12, 0)
		flare.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		flare.shaded = false
		flare.modulate = Color(1, 1, 1, .88) if card_preview else Color(1, .98, .92, .64)
		flare.set_meta("native_flame", true)
		own_node(root_node, parts[part_id], flare)

func save_terrain(data: Dictionary, span: bool) -> void:
	var terrain := make_terrain(data, span)
	if terrain != null: save_node(terrain, "obsidian-span.res" if span else "terrain.res")

func make_terrain(data: Dictionary, span: bool) -> Node3D:
	var terrain := Node3D.new()
	terrain.name = "ObsidianSpan" if span else "Thistledown"
	var texture_ids: Array = []
	for key: Variant in data.Layers.values():
		if key != null and key not in texture_ids: texture_ids.append(key)
	var tiles: Array[Image] = []
	var native_sizes := {}
	for key: String in texture_ids:
		var image := decode(data.Textures[key])
		native_sizes[key] = image.get_size()
		image.convert(Image.FORMAT_RGBA8)
		image.generate_mipmaps()
		tiles.append(image)
	var layered := Texture2DArray.new()
	if layered.create_from_images(tiles) != OK:
		printerr("Could not create the native terrain layer array.")
		issues += 1
		terrain.free()
		return null
	var scenery_pixels := {}
	for entry: Dictionary in data.Materials.values():
		var key: String = entry.Texture if entry.Texture != null else ""
		if data.Textures.has(key): scenery_pixels[key] = data.Textures[key]
	var materials := make_materials(data.Materials, make_textures(scenery_pixels))
	var span_surfaces := {}
	if span:
		for id: String in materials:
			var material: StandardMaterial3D = materials[id]
			var texture_key: Variant = data.Materials[id].Texture
			var did: String = texture_key.get_slice("-", 0) if texture_key is String else ""
			var brick := did in BRICK_PAVING
			var ring := did in OBSIDIAN_RINGS or id == UNTEXTURED_RING
			material.roughness = .82 if ring else (.94 if brick else .96)
			material.metallic_specular = .16 if ring else (.10 if brick else .09)
			if brick or ring:
				span_surfaces[id] = {"finish": "brick" if brick else "obsidian", "texture": did}
			if (brick or ring) and not did.is_empty():
				var relief := decode(data.Textures[texture_key])
				relief.bump_map_to_normal_map(.60)
				relief.generate_mipmaps(true)
				material.normal_enabled = true
				material.normal_scale = .29 if brick else .18
				material.normal_texture = ImageTexture.create_from_image(relief)
	var water_vertices := PackedVector3Array()
	var layout := []
	for block: Dictionary in data.Blocks:
		var origin := Vector2(float(block.X) * 192, float(block.Z) * 192)
		var boundary: Array = block.Heights
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var uv := PackedVector2Array()
		var triangles := PackedInt32Array()
		for x in 9:
			for north in 9:
				vertices.append(Vector3(origin.x + x * 24, float(boundary[x * 9 + north]), origin.y - north * 24))
				var x0 := maxi(0, x - 1)
				var x1 := mini(8, x + 1)
				var y0 := maxi(0, north - 1)
				var y1 := mini(8, north + 1)
				var east_slope := (float(boundary[x1 * 9 + north]) - float(boundary[x0 * 9 + north])) / (24.0 * (x1 - x0))
				var north_slope := (float(boundary[x * 9 + y1]) - float(boundary[x * 9 + y0])) / (24.0 * (y1 - y0))
				normals.append(Vector3(-east_slope, 1.0, north_slope).normalized())
				uv.append(Vector2(x, north) / 8.0)
		for x in 8:
			for north in 8:
				var sw := x * 9 + north
				var nw := sw + 1
				var se := sw + 9
				var ne := sw + 10
				triangles.append_array([sw, ne, se, sw, nw, ne] if block.Splits[x * 8 + north] else [sw, nw, se, se, nw, ne])
				if span and [sw, nw, se, ne].any(func(index: int) -> bool: return int(block.Terrain[index]) == 16):
					for index in [sw, nw, se, se, nw, ne]:
						var position := vertices[index]
						position.y = 28.11
						water_vertices.append(position)
		var mesh_data := mesh_arrays(vertices, uv, triangles)
		mesh_data[Mesh.ARRAY_NORMAL] = normals
		var land := MeshInstance3D.new()
		var ground := ArrayMesh.new()
		ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_data)
		var material := ShaderMaterial.new()
		material.shader = TERRAIN
		material.set_shader_parameter("native_tiles", layered)
		material.set_shader_parameter("terrain_corners", terrain_corners(block, data.Layers, texture_ids))
		if span: material.set_shader_parameter("exposed_riverbed", false)
		ground.surface_set_material(0, material)
		land.mesh = ground
		land.name = "Landblock_%s" % block.Id
		if span: land.layers = 8
		own_node(terrain, terrain, land)
		layout.append({"x": origin.x, "z": origin.y, "heights": boundary, "splits": block.Splits})
	for batch: Dictionary in data.Batches:
		var scenery := mesh_batch(batch, materials)
		if scenery == null: continue
		var finish: Dictionary = span_surfaces.get(str(int(batch.Surface)), {})
		if not finish.is_empty():
			scenery.set_meta("span_finish", finish.finish)
			scenery.set_meta("span_texture_did", finish.texture)
		own_node(terrain, terrain, scenery)
	terrain.set_meta("landblocks", layout)
	terrain.set_meta("native_texture_sizes", native_sizes)
	if span:
		var water := MeshInstance3D.new()
		water.name = "River"
		water.layers = 2
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mesh := ArrayMesh.new()
		var arrays := mesh_arrays(water_vertices, PackedVector2Array())
		arrays[Mesh.ARRAY_TEX_UV] = null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		water.mesh = mesh
		var material := ShaderMaterial.new()
		material.shader = WATER
		var surface := decode(data.Textures[data.Layers["16"]])
		surface.generate_mipmaps()
		material.set_shader_parameter("dat_ripples", ImageTexture.create_from_image(surface))
		water.material_override = material
		own_node(terrain, terrain, water)
	print("Baked %d native terrain layers at %d × %d." % [tiles.size(), layered.get_width(), layered.get_height()])
	return terrain

func _capture_menhirs() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Menhir previews need a rendering device.")
		quit(1)
		return
	root.size = Vector2i(640, 460)
	var studio := SubViewport.new()
	studio.own_world_3d = true
	studio.size = Vector2i(960, 720)
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	studio.msaa_3d = Viewport.MSAA_4X
	root.add_child(studio)
	var camera := Camera3D.new()
	camera.fov = 39.0
	camera.far = 780.0
	studio.add_child(camera)
	camera.current = true
	var sites: Dictionary = read_json("menhir-sites/sites.json")
	var setups: Dictionary = read_json("menhir-sites/setups.json")
	for key: String in sites:
		var site: Dictionary = sites[key]
		var data: Dictionary = read_json("menhir-sites/%s/terrain.json" % key)
		var terrain := make_terrain(data, false)
		if terrain == null:
			quit(1)
			return
		terrain.set_script(MENHIR)
		terrain.name = "MenhirRing"
		terrain.set_meta("landblock", site.id)
		terrain.set_meta("camera_target", read_point(site.center) + Vector3.UP * 1.5)
		terrain.set_meta("camera_offset", read_point(site.camera_offset))
		var world := WorldEnvironment.new()
		var environment := Environment.new()
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color("#a8b7cd")
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("#bbccea")
		environment.ambient_light_energy = .80
		environment.tonemap_mode = Environment.TONE_MAPPER_AGX
		environment.fog_enabled = true
		environment.fog_density = .0027
		environment.fog_light_color = Color("#a8b7cd")
		environment.fog_sky_affect = .0
		world.environment = environment
		own_node(terrain, terrain, world)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-36, -52, 0)
		sun.light_color = Color("#ffe1b1")
		sun.light_energy = 2.2
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 95.0
		own_node(terrain, terrain, sun)
		var emitters := Node3D.new()
		emitters.name = "Emitters"
		own_node(terrain, terrain, emitters)
		for prop: Dictionary in data.Props:
			var position := Vector3(prop.X, prop.Y, prop.Z)
			if position.distance_to(read_point(site.center)) > 32.0 or not setups.has(prop.Model):
				continue
			var effect: Variant = setups[prop.Model].Effect
			if effect != null:
				_add_menhir_emitters(terrain, emitters, prop, effect)
		studio.add_child(terrain)
		terrain.preview(camera, .0)
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := studio.get_texture().get_image()
		if image == null or image.save_png("res://assets/card-%s.png" % key) != OK:
			printerr("Could not capture Menhir Ring " + key)
			quit(1)
			return
		print("Captured %s at %s with %d native emitters." % [key, site.id, emitters.get_child_count()])
		save_node(terrain, "menhir-%s.res" % key)
	quit(1 if issues else 0)

func _add_menhir_emitters(site: Node3D, parent: Node3D, prop: Dictionary, effect: Dictionary) -> void:
	var orientation := Quaternion(prop.Rotation[0], prop.Rotation[1], prop.Rotation[2], prop.Rotation[3]).normalized()
	for event: Dictionary in effect.Events:
		if event.Kind != "Create" or event.Models.is_empty():
			continue
		var materials := make_materials(event.Materials, make_textures(event.Textures))
		for material: StandardMaterial3D in materials.values():
			material.disable_fog = true
		var particle_model := mesh_batch(event.Models[0], materials)
		if particle_model == null:
			continue
		var emitter := Node3D.new()
		emitter.name = "Emitter_%08X" % int(event.Emitter.Id)
		emitter.position = Vector3(prop.X, prop.Y, prop.Z) + orientation * read_point(event.Pose)
		emitter.quaternion = orientation * read_rotation(event.Pose)
		emitter.set_meta("emitter", event.Emitter)
		emitter.set_meta("particle_mesh", particle_model.mesh)
		emitter.set_meta("native_script", int(effect.Script))
		particle_model.free()
		own_node(site, parent, emitter)

func _capture_lands(selected: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Mana land portraits need a rendering device.")
		quit(1)
		return
	root.size = Vector2i(640, 460)
	var studio := SubViewport.new()
	studio.own_world_3d = true
	studio.size = Vector2i(960, 720)
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	studio.msaa_3d = Viewport.MSAA_4X
	root.add_child(studio)
	var camera := Camera3D.new()
	camera.fov = 35
	camera.far = 870
	studio.add_child(camera)
	camera.current = true
	var environment := Environment.new()
	var sky := Sky.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("#2a73b2")
	atmosphere.sky_horizon_color = Color("#dfd7b9")
	atmosphere.ground_horizon_color = Color("#9fa9b2")
	sky.sky_material = atmosphere
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b4ccf0")
	environment.ambient_light_energy = .65
	environment.fog_enabled = true
	environment.fog_sky_affect = .22
	environment.fog_density = .0009
	environment.fog_light_color = Color("#a5bfd1")
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	camera.environment = environment
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -54, 0)
	sun.light_color = Color("#ffe0a8")
	sun.light_energy = 2.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180
	studio.add_child(sun)
	var locations: Dictionary = read_json("card-lands/locations.json")
	for key: String in locations:
		if not selected.is_empty() and key not in selected: continue
		var capture: Dictionary = locations[key]
		var winter := key == BATTLEFIELDS.FROST_HAVEN
		sun.light_energy = .80 if winter else 2.45
		sun.light_color = Color("#eef1ff") if winter else Color("#ffe0a8")
		environment.ambient_light_energy = .50 if winter else .65
		var data: Dictionary = read_json("card-lands/%s/terrain.json" % key)
		var terrain := make_terrain(data, false)
		if terrain == null:
			quit(1)
			return
		studio.add_child(terrain)
		var center := Vector2(float(capture.x), float(capture.z))
		var candidates: Array = data.Props.filter(func(prop: Dictionary) -> bool:
			if prop.Min == null: return false
			var footprint := Vector2(prop.Max[0] - prop.Min[0], prop.Max[2] - prop.Min[2])
			return minf(footprint.x, footprint.y) >= 4 and prop.Max[1] - prop.Min[1] > 4 and center.distance_to(Vector2(prop.X, prop.Z)) < 270
		)
		var target := Vector3(center.x, _land_height(data.Blocks, center), center.y)
		var nearby: Array = []
		var best := -INF
		for prop: Dictionary in candidates:
			var point := Vector2(prop.X, prop.Z)
			var cluster := candidates.filter(func(other: Dictionary) -> bool:
				return point.distance_to(Vector2(other.X, other.Z)) < 63 and absf(prop.Y - other.Y) < 14
			)
			var score := minf(cluster.size(), 8) * 1.0 - center.distance_to(point) / 73.0
			if score > best:
				best = score
				nearby = cluster
		if not nearby.is_empty():
			target = Vector3.ZERO
			for prop: Dictionary in nearby:
				target += Vector3((prop.Min[0] + prop.Max[0]) * .5, (prop.Min[1] + prop.Max[1]) * .5, (prop.Min[2] + prop.Max[2]) * .5)
			target /= float(nearby.size())
		var offset := Vector3(-48, 62, 55)
		if key in ["dryreach", "holtburg", "tufa", "samsur"]: offset.x *= -1.0
		if capture.has("overview"):
			target = read_point(capture.overview.target)
			offset = read_point(capture.overview.offset)
		camera.position = target + offset
		for ratio in [.25, .50, .75, 1.0]:
			var along := target.lerp(camera.position, ratio)
			var height := _land_height(data.Blocks, Vector2(along.x, along.z))
			if height + 8.0 > along.y:
				camera.position.y += (height + 8.0 - along.y) / ratio
		camera.look_at(target)
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := studio.get_texture().get_image()
		if image == null or image.save_png("res://assets/card-%s.png" % key) != OK:
			printerr("Could not capture native landscape for " + key)
			quit(1)
			return
		print("Captured %s (%s, %d nearby structures)." % [key, capture.id, nearby.size()])
		studio.remove_child(terrain)
		terrain.queue_free()
	quit(1 if issues else 0)

func _capture_interiors(selected: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Interior screenshots need a rendering device.")
		quit(1)
		return
	root.size = Vector2i(640, 460)
	var studio := SubViewport.new()
	studio.own_world_3d = true
	studio.size = Vector2i(960, 720)
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	studio.msaa_3d = Viewport.MSAA_4X
	root.add_child(studio)
	var camera := Camera3D.new()
	camera.fov = 61
	camera.near = .04
	camera.far = 420
	studio.add_child(camera)
	camera.current = true
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#66798c")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b3bfd3")
	environment.ambient_light_energy = .78
	environment.ssao_enabled = true
	environment.ssao_radius = .48
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.12
	camera.environment = environment
	var daylight := DirectionalLight3D.new()
	daylight.rotation_degrees = Vector3(-48, -51, 0)
	daylight.light_color = Color("#ffeacb")
	daylight.light_energy = 1.12
	daylight.shadow_enabled = true
	daylight.directional_shadow_max_distance = 87
	studio.add_child(daylight)
	var key_light := OmniLight3D.new()
	key_light.light_color = Color("#ffdcb2")
	key_light.light_energy = 2.55
	key_light.omni_range = 11
	studio.add_child(key_light)
	var manifest: Dictionary = read_json("card-lands/interiors.json")
	for key: String in manifest:
		if not selected.is_empty() and key not in selected: continue
		var data: Dictionary = read_json("card-lands/%s/interior.json" % key)
		var terrain := make_terrain(read_json("card-lands/%s/terrain.json" % key), false)
		if terrain == null:
			quit(1)
			return
		if key == BATTLEFIELDS.FROST_HAVEN:
			# The igloo's outdoor shell overlaps the room surfaces from this camera.
			for mesh: MeshInstance3D in terrain.get_children():
				mesh.visible = String(mesh.name).begins_with("Landblock_")
			terrain.position.y -= .10
		studio.add_child(terrain)
		var rooms := Node3D.new()
		studio.add_child(rooms)
		var materials := make_materials(data.Materials, make_textures(data.Textures))
		for batch: Dictionary in data.Batches:
			var room_mesh := mesh_batch(batch, materials)
			if room_mesh != null: rooms.add_child(room_mesh)
		var eye := read_point(data.Eye)
		var target := read_point(data.Target)
		camera.position = eye
		camera.look_at(target)
		key_light.position = eye.lerp(target, .31) + Vector3.UP * .13
		key_light.omni_range = clampf(eye.distance_to(target) * 1.7, 7.0, 20.0)
		var edge_view := Node3D.new()
		rooms.add_child(edge_view)
		_add_bsp_loops(edge_view, data.SolidEdges, eye, Color("#ffba63"))
		_add_bsp_loops(edge_view, data.PortalEdges, eye, Color("#72fdfa"))
		edge_view.hide()
		for view in ["interior", "bsp"]:
			edge_view.visible = view == "bsp"
			await process_frame
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var image := studio.get_texture().get_image()
			if image == null or image.save_png("res://assets/card-%s-%s.png" % [view, key]) != OK:
				printerr("Could not capture %s view of %s." % [view, key])
				quit(1)
				return
		print("Captured %s interior and BSP from %s." % [key, data.Source.Cell])
		studio.remove_child(rooms)
		rooms.queue_free()
		studio.remove_child(terrain)
		terrain.queue_free()
	quit(1 if issues else 0)

func _add_bsp_loops(parent: Node3D, loops: Array, eye: Vector3, color: Color) -> void:
	if loops.is_empty(): return
	var lines := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	lines.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for loop: Array in loops:
		for index in loop.size():
			lines.surface_add_vertex(read_point(loop[index]).move_toward(eye, .021))
			lines.surface_add_vertex(read_point(loop[(index + 1) % loop.size()]).move_toward(eye, .021))
	lines.surface_end()
	var display := MeshInstance3D.new()
	display.mesh = lines
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(display)

func _land_height(blocks: Array, coordinate: Vector2) -> float:
	for block: Dictionary in blocks:
		var local := (coordinate - Vector2(block.X, block.Z) * 192) * Vector2(1, -1) / 24.0
		if local.x < 0 or local.y < 0 or local.x > 8 or local.y > 8: continue
		return block.Heights[roundi(local.x) * 9 + roundi(local.y)]
	return 0.0

func terrain_corners(block: Dictionary, layers: Dictionary, texture_ids: Array) -> Texture2D:
	var image := Image.create_empty(9, 9, false, Image.FORMAT_RGB8)
	for y in 9:
		for x in 9:
			var tag := int(block.Terrain[x * 9 + y])
			var layer := texture_ids.find(layers.get(str(tag)))
			if layer < 0:
				printerr("Native terrain type %d has no texture." % tag)
				issues += 1
			var water := 1.0 if tag in [16, 17, 18, 19, 20, 22] else 0.0
			image.set_pixel(x, y, Color(float(maxi(0, layer)) / 255.0, water, 0.0))
	return ImageTexture.create_from_image(image)

func make_textures(data: Dictionary) -> Dictionary:
	var textures := {}
	for key: String in data:
		var image := decode(data[key])
		if not image.is_empty():
			image.generate_mipmaps()
			textures[key] = ImageTexture.create_from_image(image)
	return textures

func make_materials(data: Dictionary, textures: Dictionary) -> Dictionary:
	var materials := {}
	for key: String in data:
		var source: Dictionary = data[key]
		var material := StandardMaterial3D.new()
		var rgb := int(source.Color) & 0xffffff
		var color := Color(float((rgb >> 16) & 255) / 255.0, float((rgb >> 8) & 255) / 255.0, float(rgb & 255) / 255.0)
		material.albedo_texture = textures.get(source.Texture)
		material.albedo_color = Color(1, 1, 1, source.Opacity) if material.albedo_texture else Color(color, source.Opacity)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.roughness = .92
		if source.Clip:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = maxf(.15, float(source.AlphaTest))
		elif source.Alpha or source.Additive or float(source.Opacity) < .99:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if source.Additive:
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[key] = material
	return materials

func mesh_batch(batch: Dictionary, materials: Dictionary) -> MeshInstance3D:
	var source: Array = batch.Vertices
	var material: StandardMaterial3D = materials.get(str(int(batch.Surface)))
	if source.size() < 3 or material == null or material.albedo_color.a <= .001:
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	for vertex: Array in source:
		vertices.append(read_point(vertex))
		normals.append(Vector3(vertex[3], vertex[4], vertex[5]))
		uv.append(Vector2(vertex[6], vertex[7]))
	var mesh_data := mesh_arrays(vertices, uv)
	mesh_data[Mesh.ARRAY_NORMAL] = normals
	var instance := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_data)
	if material.normal_enabled:
		var tangents := SurfaceTool.new()
		tangents.create_from(mesh, 0)
		tangents.generate_tangents()
		mesh = tangents.commit()
	mesh.surface_set_material(0, material)
	instance.mesh = mesh
	return instance

func mesh_arrays(vertices: PackedVector3Array, uv: PackedVector2Array, triangles := PackedInt32Array()) -> Array:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uv
	if not triangles.is_empty(): data[Mesh.ARRAY_INDEX] = triangles
	return data

func decode(source: Dictionary) -> Image:
	var data := Marshalls.base64_to_raw(source.Data)
	var format := Image.FORMAT_RGBA8
	match source.Encoding:
		"jpeg":
			var image := Image.new()
			image.load_jpg_from_buffer(data)
			return image
		"dxt1": format = Image.FORMAT_DXT1
		"dxt3": format = Image.FORMAT_DXT3
		"dxt5": format = Image.FORMAT_DXT5
	var image := Image.create_from_data(int(source.Width), int(source.Height), false, format, data)
	if image.is_compressed(): image.decompress()
	return image

func save_effect_texture(name_text: String, data: Dictionary) -> void:
	var image := effect_image(data.values()[0])
	image.save_png("%s/fx-%s.png" % [DEST, name_text])

func effect_image(source: Dictionary) -> Image:
	var image := decode(source)
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_size()
	for y in size.y:
		for x in size.x:
			var texel := image.get_pixel(x, y)
			var value := maxf(texel.r, maxf(texel.g, texel.b))
			var edge := mini(mini(x, size.x - 1 - x), mini(y, size.y - 1 - y))
			texel.a *= smoothstep(.025, .265, value) * smoothstep(0.0, 3.0, float(edge))
			image.set_pixel(x, y, texel)
	return image

func read_point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])

func read_rotation(values: Array) -> Quaternion:
	return Quaternion(values[3], values[4], values[5], values[6]).normalized()

func own_node(owner_node: Node, parent: Node, child: Node) -> void:
	parent.add_child(child, true)
	child.owner = owner_node

func save_node(value: Node, name_text: String) -> void:
	var scene := PackedScene.new()
	if scene.pack(value) == OK:
		write_resource(scene, name_text)
	else:
		issues += 1
	value.free()

func write_resource(resource: Resource, name_text: String) -> void:
	if ResourceSaver.save(resource, "%s/%s" % [DEST, name_text], ResourceSaver.FLAG_COMPRESS) == OK:
		return
	printerr("Could not write arena resource " + name_text)
	issues += 1
