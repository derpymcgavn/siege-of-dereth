extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var pack := PCKPacker.new()
	var result := pack.pck_start(args[0])
	if result != OK:
		quit(1)
		return
	for source: String in FileAccess.get_file_as_string(args[1]).split("\n", false):
		result = pack.add_file("res://assets/arena/" + source.get_file(), source)
		if result != OK:
			printerr("Could not pack " + source)
			quit(1)
			return
	quit(0 if pack.flush() == OK else 1)
