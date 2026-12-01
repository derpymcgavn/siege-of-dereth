extends SceneTree

const Arena := preload("res://arena.gd")
const Catalog := preload("res://catalog.gd")

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.size = Vector2i(840, 460)
	var arena := Arena.new()
	arena.allow_live_rays = false
	arena.auto_render_size = false
	root.add_child(arena)
	arena.viewport.size = Vector2i(720, 408)
	arena.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for leader: Node3D in arena.leaders: leader.hide()
	var location: Vector3 = arena._location(0, 1)
	var extras := OS.get_cmdline_user_args()
	var expansion := extras.has("expansion") or extras.size() > 1
	var cards: Array = Arena.ACTORS.keys()
	if extras.has("selected"):
		cards = Array(extras.slice(1))
	elif expansion:
		cards = Catalog.CARDS.keys().filter(func(key: String) -> bool: return Catalog.CARDS[key][2] == "unit" and not Arena.ACTORS.has(key))
	for card: String in cards:
		var model := arena._actor(Arena.ACTORS.get(card, card), 0, location, 1.60)
		model.rotation.y = 2.65
		arena.camera.fov = 31
		arena.camera.position = location + Vector3(-.72, 1.37, 3.32) if expansion else location + Vector3(-.5, 1.23, 3.12)
		if card == "young_olthoi_queen": arena.camera.position = location + Vector3(-1.1, 1.55, 4.8)
		arena.camera.look_at(location + Vector3.UP * .83)
		var portrait := await _frame(arena.viewport)
		if portrait.save_png("res://assets/card-%s.png" % card) != OK:
			printerr("Could not capture " + card)
			quit(1)
			return
		model.queue_free()
	if expansion:
		print("Captured %d expansion creature portraits." % cards.size())
		quit()
		return
	arena.viewport.size = Vector2i(256, 256)
	for hero: String in ["elysa", "gaerlan"]:
		var model := arena._actor(hero, 0, location, 1.62)
		model.rotation.y = 2.80
		arena.camera.fov = 30
		arena.camera.position = location + Vector3(-.25, 1.55, 1.65)
		arena.camera.look_at(location + Vector3.UP * 1.35)
		var portrait := await _frame(arena.viewport)
		if portrait.save_png("res://assets/icon-%s.png" % hero) != OK:
			printerr("Could not capture " + hero)
			quit(1)
			return
		model.queue_free()
	print("Captured %d live DAT costume and creature portraits." % Arena.ACTORS.size())
	quit()

func _frame(viewport: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()
