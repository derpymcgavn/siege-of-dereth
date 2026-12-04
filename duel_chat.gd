extends PanelContainer

const UI := preload("res://dat_ui.gd")
const RelayClient := preload("res://relay_client.gd")
const HISTORY_LIMIT := 50

signal indicator_changed

var relay: Node
var heading_text := "Duel chat"
var input_hint := "Message your opponent"
var unread := 0
var muted := false
var history: Array[String] = []
var transcript: RichTextLabel
var input: LineEdit
var submit: Button
var status: Label
var mute_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -433
	offset_right = -22
	offset_top = -543
	offset_bottom = -253
	add_theme_stylebox_override("panel", UI.surface(UI.INK, UI.GOLD, 8, 12, 10))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	add_child(body)
	var heading := UI.row(body, 7)
	var title := UI.label(heading_text, 18, UI.GOLD, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	mute_button = UI.button("Mute", _toggle_mute)
	heading.add_child(mute_button)
	heading.add_child(UI.button("Close", hide))
	transcript = RichTextLabel.new()
	transcript.name = "ChatTranscript"
	transcript.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	transcript.scroll_following = true
	transcript.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(transcript)
	status = UI.label("", 13, UI.PAPER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	var compose := UI.row(body, 6)
	input = LineEdit.new()
	input.name = "ChatInput"
	input.placeholder_text = input_hint
	input.max_length = RelayClient.MAX_CHAT_CHARACTERS
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.text_submitted.connect(func(_text: String) -> void: _send())
	compose.add_child(input)
	submit = UI.button("Send", _send)
	compose.add_child(submit)
	relay.chat_availability_changed.connect(_availability)
	relay.chat_received.connect(_receive)
	relay.chat_notice.connect(_notice)
	hide()

func toggle() -> void:
	if visible:
		hide()
	elif relay.chat_available:
		show()
		unread = 0
		input.grab_focus()
		indicator_changed.emit()

func _send() -> void:
	if submit.disabled: return
	var text := input.text.strip_edges()
	if text.is_empty(): return
	status.text = ""
	if relay.send_chat(text):
		submit.disabled = true
		input.editable = false
	else:
		_notice("Couldn't send the message.")

func _receive(text: String, own: bool, username: String) -> void:
	if own:
		input.clear()
		_notice("")
	elif muted:
		return
	var speaker := ("You" if own else "Opponent") if username.is_empty() else username
	history.append(speaker + "  " + text)
	if history.size() > HISTORY_LIMIT: history.pop_front()
	transcript.text = "\n".join(history)
	if not own and not visible:
		unread = mini(unread + 1, HISTORY_LIMIT)
		indicator_changed.emit()

func _notice(message: String) -> void:
	status.text = message
	submit.disabled = false
	input.editable = true
	if visible: input.grab_focus()

func _toggle_mute() -> void:
	muted = not muted
	mute_button.text = "Unmute" if muted else "Mute"

func _availability(available: bool) -> void:
	if not available:
		hide()
		history.clear()
		transcript.clear()
		input.clear()
		unread = 0
		muted = false
		mute_button.text = "Mute"
		_notice("")
	indicator_changed.emit()
