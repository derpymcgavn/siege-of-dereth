extends SceneTree

const TOWNS := {
	"lin": Vector2(73.1, -54.4), "glenden": Vector2(27.4, 29.7),
	"dryreach": Vector2(73.1, -7.9), "thistledown": Vector2(43.6, 28.4),
	"cragstone": Vector2(48.7, 25.5), "mayoi": Vector2(82.1, -61.8),
	"eastham": Vector2(64.0, 17.2), "sawato": Vector2(59.4, -28.8),
	"tufa": Vector2(5.0, -14.7), "ayan": Vector2(-87.9, -59.8),
}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var files: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var mapping: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets"))
	for key: String in mapping:
		var id := str(mapping[key].hex_to_int())
		if not files.Icons.has(id):
			printerr("Missing DAT image %s for %s" % [mapping[key], key])
			quit(1)
			return
		var image := decode(files.Icons[id])
		if image.is_empty() or image.save_png("res://assets/%s.png" % key) != OK:
			printerr("Failed to bake " + key)
			quit(1)
			return
	var whole := decode(files.Icons[str(mapping["world-map"].hex_to_int())])
	for town: String in TOWNS:
		var center: Vector2 = (Vector2(102, 102) + Vector2(TOWNS[town].x, -TOWNS[town].y)) / 204.0 * Vector2(whole.get_size())
		var size := Vector2i(roundi(whole.get_width() * .17), roundi(whole.get_height() * .10))
		var origin := Vector2i(center) - size / 2
		origin = origin.clamp(Vector2i.ZERO, whole.get_size() - size)
		var crop := whole.get_region(Rect2i(origin, size))
		crop.save_png("res://assets/card-%s.png" % town)
	if args.size() >= 3:
		for key: String in ["cragstone", "rebel", "thistledown"]:
			var art := Image.load_from_file(args[2].path_join(key + ".webp"))
			if art == null or art.is_empty():
				printerr("Missing native DAT capture " + key)
				quit(1)
				return
			art.save_png("res://assets/card-%s.png" % key)
			if key == "rebel":
				art.get_region(Rect2i(306, 101, 158, 158)).save_png("res://assets/icon-elysa.png")
	print("Prepared %d DAT textures and %d town map crops." % [mapping.size(), TOWNS.size()])
	quit()

func decode(source: Dictionary) -> Image:
	var bytes := Marshalls.base64_to_raw(source.Data)
	var format := Image.FORMAT_RGBA8
	match source.Encoding:
		"jpeg":
			var photo := Image.new()
			photo.load_jpg_from_buffer(bytes)
			return photo
		"dxt1": format = Image.FORMAT_DXT1
		"dxt3": format = Image.FORMAT_DXT3
		"dxt5": format = Image.FORMAT_DXT5
	var image := Image.create_from_data(int(source.Width), int(source.Height), false, format, bytes)
	if image.is_compressed():
		image.decompress()
	return image
