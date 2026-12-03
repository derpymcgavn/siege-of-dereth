extends AcceptDialog

const UI := preload("res://dat_ui.gd")

var request: Callable
var player_name: LineEdit
var send_button: Button
var refresh_button: Button
var accept_button: Button
var remove_button: Button
var entries: ItemList
var status: Label
var busy := false

func _ready() -> void:
	title = "Friends"
	get_ok_button().hide()
	close_requested.connect(queue_free)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	var add_row := UI.row(body, 8)
	player_name = LineEdit.new()
	player_name.name = "FriendUsername"
	player_name.placeholder_text = "Player username"
	player_name.max_length = 20
	player_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_name.text_submitted.connect(func(_text: String) -> void: _send_request())
	add_row.add_child(player_name)
	send_button = UI.button("Send request", _send_request)
	add_row.add_child(send_button)
	refresh_button = UI.button("Refresh", _load.bind({}))
	add_row.add_child(refresh_button)
	entries = ItemList.new()
	entries.name = "FriendsList"
	entries.size_flags_vertical = Control.SIZE_EXPAND_FILL
	entries.custom_minimum_size.y = 210
	entries.item_selected.connect(func(_index: int) -> void: _update_actions())
	entries.empty_clicked.connect(func(_position: Vector2, _button: int) -> void:
		entries.deselect_all()
		_update_actions()
	)
	body.add_child(entries)
	var actions := UI.row(body, 8)
	accept_button = UI.button("Accept request", _change_selected.bind("accept"))
	remove_button = UI.button("Remove friend", _change_selected.bind("remove"))
	actions.add_child(accept_button)
	actions.add_child(remove_button)
	status = UI.label("", 14, UI.PAPER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	_load({})

func _send_request() -> void:
	var target := player_name.text.strip_edges()
	if not target.is_empty(): _load({"username": target, "action": "request"})

func _selected() -> Dictionary:
	var indices := entries.get_selected_items()
	return {} if indices.is_empty() else entries.get_item_metadata(indices[0])

func _change_selected(action: String) -> void:
	var entry := _selected()
	if not entry.is_empty(): _load({"username": entry.username, "action": action})

func _load(payload: Dictionary) -> void:
	if busy: return
	busy = true
	_update_actions()
	status.text = "Loading friends…" if payload.is_empty() else "Updating friends…"
	var result: Dictionary = await request.call(payload)
	if is_queued_for_deletion(): return
	busy = false
	if result.code == 200 and result.data is Dictionary:
		entries.clear()
		_add_entries(result.data, "incoming", "Request received")
		_add_entries(result.data, "friends", "Friend")
		_add_entries(result.data, "outgoing", "Request sent")
		if payload.get("action") == "request": player_name.clear()
		status.text = "No friends or requests yet." if entries.item_count == 0 else ""
	elif result.code == 429:
		status.text = "Too many changes. Try again in a minute."
	else:
		status.text = str(result.data.get("message", "Friends list is unavailable.")) if result.data is Dictionary else "Friends list is unavailable."
	_update_actions()

func _add_entries(data: Dictionary, group: String, label: String) -> void:
	var names: Variant = data.get(group)
	if not names is Array: return
	for username: Variant in names:
		if not username is String: continue
		var index := entries.add_item("%s  ·  %s" % [username, label])
		entries.set_item_metadata(index, {"username": username, "group": group})

func _update_actions() -> void:
	var group: String = _selected().get("group", "")
	send_button.disabled = busy
	refresh_button.disabled = busy
	accept_button.visible = group == "incoming"
	accept_button.disabled = busy
	remove_button.visible = not group.is_empty()
	remove_button.disabled = busy
	remove_button.text = {"incoming": "Decline request", "outgoing": "Cancel request"}.get(group, "Remove friend")
