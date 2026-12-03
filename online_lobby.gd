extends Node

const Session := preload("res://session.gd")
const UI := preload("res://dat_ui.gd")
const CatalogFields := preload("res://battlefields.gd")
const RelayClient := preload("res://relay_client.gd")
const FriendsMenu := preload("res://friends_menu.gd")
const AccountDecksMenu := preload("res://account_decks_menu.gd")
signal account_changed(username: String, token: String, admin: bool)
signal preferences_changed(duel_chat: bool, battle_sound: bool)
signal room_chosen(code: String)

var username := ""
var token := ""
var admin := false
var refreshing_web_account := false
var account_generation := 0
var preferences_request := 0
var account_dialog: Window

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

func open_friends() -> void:
	if username.is_empty():
		sign_in()
		return
	var menu := FriendsMenu.new()
	menu.request = func(payload: Dictionary) -> Dictionary: return await _request("/api/friends", payload, token)
	menu.theme = get_parent().theme
	get_parent().add_child(menu)
	menu.popup_centered(Vector2i(500, 400))

func open_account_decks(deck: Dictionary, load_deck: Callable) -> void:
	if username.is_empty():
		sign_in()
		return
	if is_instance_valid(account_dialog): return
	var menu := AccountDecksMenu.new()
	account_dialog = menu
	menu.current = deck.duplicate(true)
	menu.load_deck = load_deck
	menu.request = _account_request.bind("/api/player-decks")
	menu.theme = get_parent().theme
	menu.hide()
	menu.popup_exclusive_centered(get_parent(), Vector2i(575, 360))

func open_preferences() -> void:
	if username.is_empty() or is_instance_valid(account_dialog): return
	var settings := Window.new()
	account_dialog = settings
	settings.title = "Account settings"
	settings.theme = get_parent().theme
	settings.close_requested.connect(settings.queue_free)
	settings.hide()
	var body := UI.window_body(settings)
	var chat := CheckBox.new()
	chat.text = "Enable chat in signed-in online duels"
	chat.tooltip_text = "Applies when you enter your next online room."
	chat.disabled = true
	body.add_child(chat)
	var sound := CheckBox.new()
	sound.text = "Play battle sound by default"
	sound.disabled = true
	body.add_child(sound)
	var status := UI.label("Loading account settings…", 14, UI.PAPER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	var save := UI.button("Save settings", Callable())
	save.disabled = true
	body.add_child(save)
	settings.popup_exclusive_centered(get_parent(), Vector2i(440, 192))
	var reply := await _player_preferences({})
	if not is_instance_valid(body): return
	if reply.code != 200 or not reply.data is Dictionary:
		status.text = _account_error(reply, "Account settings are unavailable.")
		return
	chat.button_pressed = reply.data.duelChat == true
	sound.button_pressed = reply.data.battleSound == true
	chat.disabled = false
	sound.disabled = false
	save.disabled = false
	status.text = ""
	save.pressed.connect(func() -> void:
		save.disabled = true
		chat.disabled = true
		sound.disabled = true
		status.text = "Saving settings…"
		var saved := await _player_preferences({"duelChat": chat.button_pressed, "battleSound": sound.button_pressed})
		if not is_instance_valid(body): return
		status.text = "Settings saved to your account." if saved.code == 200 else _account_error(saved, "Could not save settings.")
		save.disabled = false
		chat.disabled = false
		sound.disabled = false
	)

func _player_preferences(payload: Dictionary) -> Dictionary:
	preferences_request += 1
	var revision := preferences_request
	var reply := await _account_request(payload, "/api/player-settings")
	if revision == preferences_request and reply.code == 200 and reply.data is Dictionary:
		preferences_changed.emit(reply.data.get("duelChat", true) == true, reply.data.get("battleSound", true) == true)
	return reply

func _account_request(payload: Dictionary, path: String) -> Dictionary:
	if username.is_empty(): return {"code": 401, "data": {"message": "Sign in first."}}
	var generation := account_generation
	var reply := await _request(path, payload, token)
	return reply if generation == account_generation else {"code": 401, "data": {"message": "Your sign-in changed."}}

func _account_error(reply: Dictionary, fallback: String) -> String:
	if reply.code == 429: return "Too many changes. Try again in a minute."
	return str(reply.data.get("message", fallback)) if reply.data is Dictionary else fallback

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
			_set_account(reply.data.username, reply.data.token, reply.data.get("admin") == true)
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
		_set_account(reply.data.username, reply.data.token, reply.data.get("admin") == true)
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
	var unlocked: bool = reply.data.get("admin") == true and not name.is_empty()
	if name != username or unlocked != admin: _set_account(name, "", unlocked)

func _set_account(name: String, new_token: String, is_admin := false) -> void:
	account_generation += 1
	if is_instance_valid(account_dialog): account_dialog.queue_free()
	username = name
	token = new_token
	admin = is_admin and not name.is_empty()
	account_changed.emit(username, token, admin)
	preferences_changed.emit(true, true)
	if not username.is_empty(): _player_preferences.call_deferred({})

func _request(path: String, payload := {}, bearer := "") -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 10.0
	request.body_size_limit = 150_000 if path == "/api/player-decks" else 64_000
	add_child(request)
	var method := HTTPClient.METHOD_GET if path in ["/api/rooms", "/api/me", "/api/account-options"] \
		or (path in ["/api/friends", "/api/player-settings", "/api/player-decks"] and payload.is_empty()) else HTTPClient.METHOD_POST
	var headers := PackedStringArray(["Content-Type: application/json"]) if method == HTTPClient.METHOD_POST else PackedStringArray()
	if not bearer.is_empty(): headers.append("Authorization: Bearer " + bearer)
	var error := request.request(Session.portal_url() + path, headers, method, "" if method == HTTPClient.METHOD_GET else JSON.stringify(payload))
	if error != OK:
		request.queue_free()
		return {"code": 0, "data": null}
	var result: Array = await request.request_completed
	request.queue_free()
	return {"code": int(result[1]), "data": JSON.parse_string(result[3].get_string_from_utf8()) if not result[3].is_empty() else null}
