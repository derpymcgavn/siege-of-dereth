extends Node

const RelayClient := preload("res://relay_client.gd")
const MAX_PACKET := 2048
const HEARTBEAT_SECONDS := 20.0

signal presence_changed
signal chat_availability_changed(available: bool)
signal chat_received(text: String, own: bool, username: String)
signal chat_notice(message: String)

var online := -1
var chat_available := false
var socket: WebSocketPeer
var endpoint := ""
var account_token := ""
var hello_sent := false
var elapsed := 0.0
var retry_in := 0.0
var retry_delay := 3.0

func _ready() -> void:
	set_process(false)

func start(address: String, token: String) -> void:
	endpoint = address
	account_token = token
	_clear_socket()
	retry_in = 0.0
	retry_delay = 3.0
	set_process(not endpoint.is_empty())

func send_chat(text: String) -> bool:
	return chat_available and socket != null and not text.is_empty() and text.length() <= RelayClient.MAX_CHAT_CHARACTERS \
		and socket.send_text(JSON.stringify({"type": "chat", "text": text})) == OK

func _process(delta: float) -> void:
	if socket == null:
		retry_in -= delta
		if retry_in <= 0.0:
			var peer := WebSocketPeer.new()
			peer.inbound_buffer_size = MAX_PACKET * 32
			peer.outbound_buffer_size = MAX_PACKET * 4
			peer.max_queued_packets = 40
			if peer.connect_to_url(endpoint) == OK: socket = peer
			else: _retry()
		return
	socket.poll()
	elapsed += delta
	if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or (online < 0 and elapsed >= 12.0):
		_retry()
		return
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	if not hello_sent:
		if socket.send_text(JSON.stringify({"type": "hello", "protocol": 1, "token": account_token})) != OK:
			_retry()
			return
		hello_sent = true
	elif online >= 0 and elapsed >= HEARTBEAT_SECONDS:
		elapsed = 0.0
		if socket.send_text('{"type":"ping"}') != OK:
			_retry()
			return
	while socket.get_available_packet_count() > 0:
		var packet := socket.get_packet()
		if packet.size() <= MAX_PACKET and socket.was_string_packet():
			_receive(JSON.parse_string(packet.get_string_from_utf8()))

func _receive(packet: Variant) -> void:
	if not packet is Dictionary: return
	match packet.get("type"):
		"ready":
			var count: Variant = packet.get("online")
			if online >= 0 or not (count is float or count is int) or count < 1: return
			online = int(count)
			elapsed = 0.0
			retry_delay = 3.0
			var username: Variant = packet.get("username")
			chat_available = username is String and not username.is_empty()
			chat_availability_changed.emit(chat_available)
			presence_changed.emit()
		"presence":
			var count: Variant = packet.get("online")
			if online >= 0 and (count is float or count is int) and count > 0:
				online = int(count)
				presence_changed.emit()
		"chat":
			var username: Variant = packet.get("username")
			var text: Variant = packet.get("text")
			var own: Variant = packet.get("own")
			if chat_available and username is String and username.length() <= 20 and text is String \
				and text.length() <= RelayClient.MAX_CHAT_CHARACTERS and own is bool:
				chat_received.emit(text, own, username)
		"chat_notice":
			var notice: Variant = packet.get("message")
			if chat_available and notice is String: chat_notice.emit(notice.left(180))

func _retry() -> void:
	_clear_socket()
	retry_in = retry_delay
	retry_delay = minf(retry_delay * 2.0, 30.0)

func _clear_socket() -> void:
	if socket != null: socket.close()
	socket = null
	hello_sent = false
	elapsed = 0.0
	if chat_available:
		chat_available = false
		chat_availability_changed.emit(false)
	if online >= 0:
		online = -1
		presence_changed.emit()
