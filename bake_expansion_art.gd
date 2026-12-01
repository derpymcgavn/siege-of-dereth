extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var work := args[0]
	var batch := args[1] if args.size() > 1 else "expansion"
	var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work.path_join(batch + "-art.json")))
	var icon_export: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work.path_join(batch + "-icon-pixels.json")))
	for card: String in art:
		var entry: Dictionary = art[card]
		var image: Image
		if entry.has("map"):
			var world := Image.load_from_file("res://assets/world-map.png")
			var size := Vector2i(roundi(world.get_width() * .15), roundi(world.get_height() * .10))
			var center := Vector2(float(entry.map[0]), float(entry.map[1])) * Vector2(world.get_size())
			var origin := (Vector2i(center) - size / 2).clamp(Vector2i.ZERO, world.get_size() - size)
			image = world.get_region(Rect2i(origin, size))
		else:
			var source: Dictionary = icon_export.Icons[str(int(entry.icon))]
			var bytes := Marshalls.base64_to_raw(source.Data)
			if source.Encoding == "jpeg":
				image = Image.new()
				image.load_jpg_from_buffer(bytes)
			else:
				var format: Image.Format = {"dxt1": Image.FORMAT_DXT1, "dxt3": Image.FORMAT_DXT3, "dxt5": Image.FORMAT_DXT5}.get(source.Encoding, Image.FORMAT_RGBA8)
				image = Image.create_from_data(int(source.Width), int(source.Height), false, format, bytes)
				if image.is_compressed(): image.decompress()
		if image.is_empty() or image.save_png("res://assets/card-%s.png" % card) != OK:
			printerr("Could not prepare DAT art for " + card)
			quit(1)
			return
	print("Prepared %d card images from DAT map crops or icons." % art.size())
	quit()
