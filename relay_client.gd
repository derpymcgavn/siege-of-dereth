extends Node

signal room_ready(code: String)
signal received(packet: Dictionary)
signal ended(message: String)

const PROTOCOL := 1
const MAX_BYTES := 65536
const CODE_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var socket: WebSocketPeer
var admission := {}
var admitted := false
var heartbeat := 0.0

static func valid_url(url: String) -> bool:
	return url.length() <= 300 and not url.contains("#") and not url.contains(" ") \
		and (url.begins_with("wss://") or url.begins_with("ws://")) \
		and not url.get_slice("://", 1).get_slice("/", 0).is_empty()

static func clean_code(code: String) -> String:
	return code.strip_edges().to_upper().replace("-", "")

static func valid_code(code: String) -> bool:
	if code.length() != 8: return false
	for letter: String in code:
		if not CODE_ALPHABET.contains(letter): return false
	return true

func connect_room(url: String, code: String, token: String, listed: bool, battlefield: String) -> Error:
	disconnect_room()
	var connection := WebSocketPeer.new()
	connection.inbound_buffer_size = MAX_BYTES * 2
	connection.outbound_buffer_size = MAX_BYTES * 2
	connection.max_queued_packets = 32
	var error := connection.connect_to_url(url)
	if error != OK: return error
	socket = connection
	admission = {"type": "host" if code.is_empty() else "join", "code": code, "protocol": PROTOCOL,
		"token": token, "listed": listed, "battlefield": battlefield}
	heartbeat = 0.0
	return OK

func disconnect_room() -> void:
	if socket != null: socket.close()
	socket = null
	admission.clear()
	admitted = false

func send(packet: Dictionary) -> bool:
	if socket == null or not admitted: return false
	var data := var_to_bytes(packet)
	return data.size() <= MAX_BYTES and socket.put_packet(data) == OK

func report(winner: int) -> bool:
	return socket != null and admitted and socket.send_text(JSON.stringify({"type": "result", "winner": winner})) == OK

func _process(delta: float) -> void:
	var current := socket
	if current == null: return
	current.poll()
	if current.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_finish("Lost the online relay connection." if admitted else "Could not connect to the online relay.")
		return
	if current.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	if not admission.is_empty():
		if current.send_text(JSON.stringify(admission)) != OK:
			_finish("Could not enter the online room.")
			return
		admission.clear()
	heartbeat += delta
	if admitted and heartbeat >= 20.0:
		heartbeat = 0.0
		current.send_text('{"type":"ping"}')
	while socket == current and current.get_available_packet_count() > 0:
		var data := current.get_packet()
		if data.size() > MAX_BYTES: continue
		if current.was_string_packet():
			_control(JSON.parse_string(data.get_string_from_utf8()))
		elif admitted:
			var packet: Variant = bytes_to_var(data)
			if packet is Dictionary: received.emit(packet)

func _control(packet: Variant) -> void:
	if not packet is Dictionary: return
	match packet.get("type"):
		"room":
			var code: Variant = packet.get("code")
			if not admitted and code is String and valid_code(code):
				admitted = true
				room_ready.emit(code)
		"closed", "error":
			var message: Variant = packet.get("message")
			_finish(str(message).left(180) if message is String else "The relay closed the room.")

func _finish(message: String) -> void:
	disconnect_room()
	ended.emit(message)
