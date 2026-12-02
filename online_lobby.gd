extends Node

const Session := preload("res://session.gd")
const UI := preload("res://dat_ui.gd")
const CatalogFields := preload("res://battlefields.gd")
const RelayClient := preload("res://relay_client.gd")
signal account_changed(username: String, token: String)
signal room_chosen(code: String)

var username := ""
var token := ""
var refreshing_web_account := false

func _dialog(title: String, dimensions: Vector2i) -> VBoxContainer:
	var dialog := AcceptDialog.new()
	dialog.title = title
	dialog.get_ok_button().hide()
	dialog.close_requested.connect(dialog.queue_free)
	get_parent().add_child(dialog)
	dialog.theme = get_parent().theme
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	dialog.add_child(body)
	dialog.popup_centered(dimensions)
	return body

func browse() -> void:
	var body := _dialog("Online games", Vector2i(520, 380))
	var header := UI.row(body, 8)
	var status := UI.label("", 16, UI.PAPER)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(status)
	var refresh := Button.new()
	refresh.text = "Refresh"
	header.add_child(refresh)
	var rooms := ItemList.new()
	rooms.name = "PublicRoomList"
	rooms.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rooms.auto_height = false
	rooms.custom_minimum_size.y = 205
	body.add_child(rooms)
	var join := Button.new()
	join.text = "Join selected game"
	join.disabled = true
	body.add_child(join)
	rooms.item_selected.connect(func(_index: int) -> void: join.disabled = false)
	var choose := func() -> void:
		var selected := rooms.get_selected_items()
		if selected.is_empty(): return
		var code: String = rooms.get_item_metadata(selected[0])
		body.get_parent().queue_free()
		room_chosen.emit(code)
	join.pressed.connect(choose)
	rooms.item_activated.connect(func(_index: int) -> void: choose.call())
	refresh.pressed.connect(_refresh.bind(rooms, status, refresh, join))
	_refresh(rooms, status, refresh, join)

func _refresh(rooms: ItemList, status: Label, refresh: Button, join: Button) -> void:
	refresh.disabled = true
	join.disabled = true
	rooms.clear()
	status.text = "Looking for public rooms…"
	var reply := await _request("/api/rooms")
	if not is_instance_valid(rooms): return
	refresh.disabled = false
	if reply.code != 200 or not reply.data is Array:
		status.text = "The room browser is unavailable."
		return
	for entry: Variant in reply.data:
		if not entry is Dictionary or not entry.get("code") is String or not RelayClient.valid_code(entry.code): continue
		var index := rooms.add_item("%s  ·  %s" % [str(entry.get("host", "Guest")).left(20), CatalogFields.title(str(entry.get("battlefield", "")))])
		rooms.set_item_metadata(index, entry.code)
	status.text = "No public rooms are waiting." if rooms.item_count == 0 else "%d open games" % rooms.item_count

func sign_in() -> void:
	if OS.has_feature("web"):
		var location := JavaScriptBridge.get_interface("location")
		if location != null: location.assign(Session.portal_url() + "/#account-title")
		return
	var options := await _request("/api/account-options")
	if options.code == 200 and options.data is Dictionary and options.data.get("captchaRequired", false):
		_sign_in_with_code()
		return
	var body := _dialog("Player account", Vector2i(420, 290))
	body.add_child(UI.label("Sign in to earn a scoreboard result.", 16, UI.PAPER))
	var name := LineEdit.new()
	name.name = "AccountUsername"
	name.placeholder_text = "Username"
	name.max_length = 20
	body.add_child(name)
	var password := LineEdit.new()
	password.name = "AccountPassword"
	password.placeholder_text = "Password"
	password.secret = true
	password.max_length = 128
	body.add_child(password)
	var status := UI.label("", 15, UI.PAPER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	var actions := UI.row(body, 8)
	var submit := Button.new()
	submit.text = "Sign in"
	actions.add_child(submit)
	actions.add_child(UI.button("Create account", func() -> void: OS.shell_open(Session.portal_url() + "/#account-title")))
	submit.pressed.connect(_login.bind(name, password, status, submit))
	password.text_submitted.connect(func(_text: String) -> void:
		if not submit.disabled: submit.pressed.emit()
	)
	name.grab_focus()

func _sign_in_with_code() -> void:
	var body := _dialog("Connect player account", Vector2i(420, 230))
	var help := UI.label("Sign in on the website and generate a one-time desktop sign-in code.", 16, UI.PAPER)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(help)
	body.add_child(UI.button("Open player account", func() -> void: OS.shell_open(Session.PORTAL + "/#link-game")))
	var code := LineEdit.new()
	code.placeholder_text = "Paste the sign-in code"
	code.secret = true
	code.max_length = 40
	body.add_child(code)
	var status := UI.label("", 15, UI.PAPER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	var connect_account := UI.button("Connect account", Callable())
	body.add_child(connect_account)
	var redeem := func() -> void:
		if connect_account.disabled: return
		connect_account.disabled = true
		var payload := {"code": code.text.strip_edges()}
		code.clear()
		var reply := await _request("/api/game-code/redeem", payload)
		if reply.code == 200 and reply.data is Dictionary and str(reply.data.get("token", "")).length() == 64:
			_set_account(reply.data.username, reply.data.token)
			if is_instance_valid(body): body.get_parent().queue_free()
		elif is_instance_valid(connect_account):
			status.text = "Code expired or invalid. Generate a new code on the website."
			connect_account.disabled = false
	connect_account.pressed.connect(redeem)
	code.text_submitted.connect(func(_text: String) -> void: redeem.call())
	code.grab_focus()

func _login(name: LineEdit, password: LineEdit, status: Label, submit: Button) -> void:
	submit.disabled = true
	status.text = "Signing in…"
	var payload := {"username": name.text.strip_edges(), "password": password.text, "client": "game"}
	password.clear()
	var reply := await _request("/api/login", payload)
	if reply.code == 200 and reply.data is Dictionary and reply.data.get("username") is String and str(reply.data.get("token", "")).length() == 64:
		_set_account(reply.data.username, reply.data.token)
		if is_instance_valid(submit): submit.get_parent().get_parent().get_parent().queue_free()
	elif is_instance_valid(submit):
		status.text = str(reply.data.get("message", "Couldn't sign in.")) if reply.data is Dictionary else "Couldn't reach the account server."
		submit.disabled = false

func sign_out() -> void:
	var old_token := token
	if OS.has_feature("web"):
		var reply := await _request("/api/logout")
		if reply.code == 204: _set_account("", "")
	else:
		_set_account("", "")
		await _request("/api/logout", {}, old_token)

func restore_web_account() -> void:
	if not OS.has_feature("web") or refreshing_web_account: return
	refreshing_web_account = true
	var reply := await _request("/api/me")
	refreshing_web_account = false
	if reply.code != 200 or not reply.data is Dictionary: return
	var name := str(reply.data.username) if reply.data.get("username") is String else ""
	if name != username: _set_account(name, "")

func _set_account(name: String, new_token: String) -> void:
	username = name
	token = new_token
	account_changed.emit(username, token)

func _request(path: String, payload := {}, bearer := "") -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 10.0
	request.body_size_limit = 64_000
	add_child(request)
	var method := HTTPClient.METHOD_GET if path in ["/api/rooms", "/api/me", "/api/account-options"] else HTTPClient.METHOD_POST
	var headers := PackedStringArray(["Content-Type: application/json"]) if method == HTTPClient.METHOD_POST else PackedStringArray()
	if not bearer.is_empty(): headers.append("Authorization: Bearer " + bearer)
	var error := request.request(Session.portal_url() + path, headers, method, "" if method == HTTPClient.METHOD_GET else JSON.stringify(payload))
	if error != OK:
		request.queue_free()
		return {"code": 0, "data": null}
	var result: Array = await request.request_completed
	request.queue_free()
	return {"code": int(result[1]), "data": JSON.parse_string(result[3].get_string_from_utf8()) if not result[3].is_empty() else null}
