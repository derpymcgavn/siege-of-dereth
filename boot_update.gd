extends Node

const RELEASE_API := "https://api.github.com/repos/derpymcgavn/siege-of-dereth/releases/latest"

func check() -> void:
	if OS.get_name() != "Windows" or OS.has_feature("editor"): return
	var helper := OS.get_executable_path().get_base_dir().path_join("SiegeUpdater.exe")
	if not FileAccess.file_exists(helper): return
	var current := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	var request := HTTPRequest.new()
	request.timeout = 8.0
	request.body_size_limit = 512_000
	add_child(request)
	var result := request.request(RELEASE_API, PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: Siege-of-Dereth-Updater/1"]))
	if result != OK:
		request.queue_free()
		return
	var response: Array = await request.request_completed
	request.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200: return
	var release: Variant = JSON.parse_string(response[3].get_string_from_utf8())
	if not release is Dictionary: return
	var tag := str(release.get("tag_name", ""))
	if not tag.begins_with("v") or _version(tag.substr(1)) <= _version(current): return
	var expected := "Siege-of-Dereth-%s-Windows-x64.zip" % tag
	var assets: Variant = release.get("assets")
	if not assets is Array or not assets.any(func(asset: Variant) -> bool:
		return asset is Dictionary and asset.get("name") == expected and str(asset.get("digest", "")).begins_with("sha256:")
	): return
	_prompt(tag, current, helper)

static func _version(value: String) -> int:
	var parts := value.split(".")
	if parts.size() != 3: return -1
	var total := 0
	for part: String in parts:
		if part.is_empty() or part.length() > 3 or not part.is_valid_int() or int(part) < 0 or str(int(part)) != part: return -1
		total = total * 1000 + int(part)
	return total

func _prompt(tag: String, current: String, helper: String) -> void:
	var prompt := ConfirmationDialog.new()
	prompt.title = "Siege of Dereth update"
	prompt.dialog_text = "Version %s is available. Download and install it now?" % tag
	prompt.ok_button_text = "Update now"
	prompt.cancel_button_text = "Later"
	prompt.dialog_hide_on_ok = false
	prompt.canceled.connect(prompt.queue_free)
	prompt.confirmed.connect(func() -> void:
		var renderer := "gl_compatibility" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "forward_plus"
		var started := OS.create_process(helper, PackedStringArray([str(OS.get_process_id()), current, tag, renderer]), true)
		if started < 0:
			prompt.dialog_text = "The updater could not start."
		else:
			get_tree().quit()
	)
	add_child(prompt)
	prompt.popup_centered(Vector2i(455, 155))
