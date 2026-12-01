extends SceneTree

const Catalog := preload("res://catalog.gd")
const Inspector := preload("res://card_inspector.gd")
const Face := preload("res://card_face.gd")

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.size = Vector2i(640, 420)
	var studio := Inspector.new()
	root.add_child(studio)
	var cards: Array = Catalog.CARDS.keys().filter(func(key: String) -> bool:
		return Catalog.CARDS[key][2] in ["unit", "artifact"] or ResourceLoader.exists("res://assets/arena/card-item-%s.res" % key)
	)
	var selected := OS.get_cmdline_user_args()
	if not selected.is_empty(): cards = Array(selected)
	var report := OS.get_environment("SIEGE_PORTRAIT_REPORT")
	var failed: Array[String] = []
	for key: String in cards:
		var face := Face.new()
		studio.add_child(face)
		face.configure(key)
		studio._play_on(face)
		if studio.preview_viewport == null or not bool(face.art_material.get_shader_parameter("live")):
			printerr("Missing preview scene for " + key)
			if report.is_empty():
				quit(1)
				return
			failed.append(key)
			studio._clear_preview()
			face.queue_free()
			continue
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image: Image = studio.preview_viewport.get_texture().get_image()
		if image == null or image.is_empty() or not _has_model_pixels(image) or image.save_png("res://assets/card-%s.png" % key) != OK:
			printerr("Could not capture native 3D art for " + key)
			if report.is_empty():
				quit(1)
				return
			failed.append(key)
		studio._clear_preview()
		face.queue_free()
	if not report.is_empty():
		var result := FileAccess.open(report, FileAccess.WRITE)
		if result == null:
			quit(1)
			return
		result.store_string(JSON.stringify(failed))
		result.close()
	print("Captured %d native 3D card portraits at 960 × 720." % (cards.size() - failed.size()))
	quit()

func _has_model_pixels(image: Image) -> bool:
	for y in range(0, image.get_height(), 16):
		for x in range(0, image.get_width(), 16):
			var pixel := image.get_pixel(x, y)
			if maxf(pixel.a, maxf(pixel.r, maxf(pixel.g, pixel.b))) > .06: return true
	return false
