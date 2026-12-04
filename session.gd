extends Node

const Catalog := preload("res://catalog.gd")
const GameRules := preload("res://match_rules.gd")
const Battlefields := preload("res://battlefields.gd")
const RelayClient := preload("res://relay_client.gd")
const PROTOCOL := 34
const DEFAULT_PORT := 27881
const PORTAL := "https://siege.derptide.net"
const OFFICIAL_RELAY := "wss://siege.derptide.net/duel"
signal updated

var mode := "idle"
var message := ""
var local_seat := 0
var view := {}
var game: RefCounted
var local_deck := {}
var guest_id := 0
var generation := 0
var join_deadline: Timer
var battlefield := Battlefields.DEFAULT
var story_opponent := ""
var match_id := ""
var relay: RelayClient
var relay_url := ""
var invite := ""
var account_token := ""
var browser_account := false
var online_chat_enabled := true
var official_score := false
var reported := false

static func default_relay() -> String:
	if OS.has_feature("web"):
		var location := JavaScriptBridge.get_interface("location")
		if location != null and str(location.hostname) in ["127.0.0.1", "localhost"]:
			return "ws://%s/duel" % str(location.host)
		return OFFICIAL_RELAY
	var configured := OS.get_environment("SIEGE_RELAY").strip_edges()
	return configured if RelayClient.valid_url(configured) else OFFICIAL_RELAY

static func portal_url() -> String:
	if OS.has_feature("web"):
		var location := JavaScriptBridge.get_interface("location")
		if location != null: return str(location.origin)
	return PORTAL

static func lobby_url() -> String:
	var portal := portal_url()
	return ("wss://" if portal.begins_with("https://") else "ws://") + portal.get_slice("://", 1) + "/api/lobby"

func _ready() -> void:
	multiplayer.connected_to_server.connect(_joined)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_left)
	multiplayer.peer_disconnected.connect(_peer_left)
	join_deadline = Timer.new()
	join_deadline.one_shot = true
	join_deadline.wait_time = 12.0
	add_child(join_deadline)
	join_deadline.timeout.connect(_join_timed_out)
	relay = RelayClient.new()
	add_child(relay)
	relay.room_ready.connect(_relay_ready)
	relay.received.connect(_relay_packet)
	relay.ended.connect(leave)

func solo(deck: Dictionary, opponent := {}, site := Battlefields.DEFAULT, chapter := "") -> void:
	var problem := Catalog.deck_problem(deck)
	if not problem.is_empty():
		_set_message(problem)
		return
	_stop()
	mode = "solo"
	local_seat = 0
	battlefield = site if Battlefields.MAPS.has(site) else Battlefields.DEFAULT
	story_opponent = chapter if Catalog.CARDS.has(chapter) and Catalog.CARDS[chapter][2] == "unit" else ""
	_start(deck, opponent if Catalog.valid_deck(opponent) else Catalog.starter("Gaerlan"), true)

func host(deck: Dictionary, port: int, site := Battlefields.DEFAULT) -> void:
	var problem := Catalog.deck_problem(deck)
	if not problem.is_empty():
		_set_message(problem)
		return
	_stop()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 1)
	if error != OK:
		_set_message("Could not listen on UDP port %d. %s" % [port, error_string(error)])
		return
	multiplayer.multiplayer_peer = peer
	local_seat = 0
	local_deck = _network_deck(deck)
	battlefield = site if Battlefields.MAPS.has(site) else Battlefields.DEFAULT
	mode = "host"
	var addresses: Array[String] = []
	for address: String in IP.get_local_addresses():
		if address.contains(".") and not address.contains(":") and not address.begins_with("127."):
			addresses.append(address)
	var lan := ", ".join(addresses) if not addresses.is_empty() else "127.0.0.1"
	_set_message("Waiting for another player on UDP %d. Join using %s." % [port, lan])

func join(deck: Dictionary, address: String, port: int) -> void:
	var problem := Catalog.deck_problem(deck)
	if not problem.is_empty():
		_set_message(problem)
		return
	address = address.strip_edges()
	if address.is_empty():
		_set_message("Enter the host’s address.")
		return
	_stop()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		_set_message("Could not start the connection. %s" % error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	mode = "guest"
	local_seat = 1
	local_deck = _network_deck(deck)
	join_deadline.start()
	_set_message("Connecting to %s:%d…" % [address, port])

func host_online(deck: Dictionary, url: String, site := Battlefields.DEFAULT, listed := false) -> void:
	_open_relay(deck, url.strip_edges(), "", site, listed)

func join_online(deck: Dictionary, url: String, invite_text: String) -> void:
	var code := invite_text.strip_edges()
	var separator := code.rfind("#")
	if separator >= 0:
		url = code.left(separator)
		code = code.substr(separator + 1)
	code = RelayClient.clean_code(code)
	if not RelayClient.valid_code(code):
		_set_message("Enter the eight-character room code or paste a full invite.")
		return
	_open_relay(deck, url.strip_edges(), code, Battlefields.DEFAULT, false)

func _open_relay(deck: Dictionary, url: String, code: String, site: String, listed: bool) -> void:
	var problem := Catalog.deck_problem(deck)
	if not problem.is_empty():
		_set_message(problem)
		return
	if not RelayClient.valid_url(url):
		_set_message("Enter a relay URL starting with wss:// or paste a full invite.")
		return
	_stop()
	var token := account_token if url == OFFICIAL_RELAY else ""
	var error := relay.connect_room(url, code, token, listed, site, online_chat_enabled)
	if error != OK:
		_set_message("Could not open the relay. " + error_string(error))
		return
	relay_url = url
	official_score = not token.is_empty() or (browser_account and url == default_relay())
	mode = "host" if code.is_empty() else "guest"
	local_seat = 0 if mode == "host" else 1
	local_deck = _network_deck(deck)
	battlefield = site if Battlefields.MAPS.has(site) else Battlefields.DEFAULT
	join_deadline.start()
	_set_message("Connecting to the online relay…")

func _relay_ready(code: String) -> void:
	if mode == "host":
		join_deadline.stop()
		var address := OS.get_environment("SIEGE_INVITE_RELAY").strip_edges()
		if relay_url != OS.get_environment("SIEGE_RELAY").strip_edges() or not RelayClient.valid_url(address):
			address = relay_url
		invite = address + "#" + code
		_set_message("Room %s is ready. Copy the invite to share it." % code)
	else:
		_send_relay({"type": "deck", "protocol": PROTOCOL, "deck": local_deck})

func _relay_packet(packet: Dictionary) -> void:
	var data: Variant = packet.get("data")
	match packet.get("type"):
		"deck":
			if mode != "host" or game != null: return
			var deck: Variant = packet.get("deck")
			var problem := Catalog.deck_problem(deck) if packet.get("protocol") == PROTOCOL else "Use the same game version as the host."
			if not problem.is_empty():
				_send_relay({"type": "message", "data": problem})
				return
			_start(local_deck, deck, false)
		"action":
			if mode != "host" or game == null or not data is Array or data.size() != 5: return
			if data[0] is int and data[1] is String and data[2] is int and data[3] is String and data[4] is int:
				_act(1, data[0], data[1], data[2], data[3], data[4])
		"view":
			if mode == "guest" and data is Dictionary and data.get("sides") is Array and data.sides.size() == 2:
				_receive_view(data)
		"message":
			if mode == "guest" and data is String: _receive_message(data.left(180))

func _send_relay(packet: Dictionary) -> void:
	if not relay.send(packet): call_deferred("_relay_send_failed", generation)

func _relay_send_failed(issued_generation: int) -> void:
	if generation == issued_generation and not relay_url.is_empty():
		leave("Could not send data through the relay.")

func leave(text := "Left the duel.") -> void:
	_stop()
	_set_message(text)

func request(action: String, index := -1, zone := "none", lane := -1) -> void:
	if view.is_empty():
		return
	if mode == "guest":
		if not relay_url.is_empty():
			_send_relay({"type": "action", "data": [int(view.revision), action, index, zone, lane]})
		else:
			_receive_action.rpc_id(1, int(view.revision), action, index, zone, lane)
	elif mode == "host" or mode == "solo":
		_act(0, int(view.revision), action, index, zone, lane)

@rpc("any_peer", "call_remote", "reliable")
func _offer_deck(protocol: int, home: String, cards: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode != "host" or sender <= 1 or game != null:
		return
	var proposed := {"home": home, "cards": cards}
	var problem := Catalog.deck_problem(proposed) if protocol == PROTOCOL else "Use the same game version as the host."
	if not problem.is_empty():
		_receive_message.rpc_id(sender, problem)
		return
	guest_id = sender
	_start(local_deck, proposed, false)

@rpc("any_peer", "call_remote", "reliable")
func _receive_action(expected: int, action: String, index: int, zone: String, lane: int) -> void:
	if mode != "host" or game == null or multiplayer.get_remote_sender_id() != guest_id:
		return
	_act(1, expected, action, index, zone, lane)

@rpc("authority", "call_remote", "reliable")
func _receive_view(snapshot: Dictionary) -> void:
	if mode != "guest":
		return
	join_deadline.stop()
	view = snapshot
	_report_result(int(view.get("winner", -1)))
	message = ""
	updated.emit()

@rpc("authority", "call_remote", "reliable")
func _receive_message(text: String) -> void:
	if mode == "guest":
		_set_message(text)

func _start(first_deck: Dictionary, second_deck: Dictionary, solo_match: bool) -> void:
	game = GameRules.new()
	game.rng.randomize()
	game.start([first_deck, second_deck], solo_match, story_opponent, true)
	match_id = Crypto.new().generate_random_bytes(16).hex_encode()
	message = ""
	_publish()

func _act(seat: int, expected: int, action: String, index: int, zone: String, lane: int) -> void:
	var error: String = "The board changed. Choose the move again."
	if expected == game.revision:
		error = game.apply(seat, action, index, zone, lane)
	if error != "":
		if seat == 1:
			if not relay_url.is_empty():
				_send_relay({"type": "message", "data": error})
			else:
				_receive_message.rpc_id(guest_id, error)
		else:
			_set_message(error)
		return
	message = ""
	_publish()
	if mode == "solo" and game.decision_owner() == 1 and game.winner == -1:
		_schedule_computer(generation)

func _schedule_computer(issued_generation: int) -> void:
	get_tree().create_timer(.38).timeout.connect(func() -> void:
		if generation != issued_generation or mode != "solo" or game.decision_owner() != 1 or game.winner != -1:
			return
		var move: Array = game.computer_action()
		var error: String = game.apply(1, move[0], move[1], move[2], move[3])
		if not error.is_empty():
			push_error("Computer move rejected: " + error)
			return
		_publish()
		if game.decision_owner() == 1 and game.winner == -1:
			_schedule_computer(issued_generation)
	)

func _publish() -> void:
	view = _snapshot(0)
	if mode == "host":
		if not relay_url.is_empty():
			_send_relay({"type": "view", "data": _snapshot(1)})
			_report_result(game.winner)
		elif guest_id > 1:
			_receive_view.rpc_id(guest_id, _snapshot(1))
	updated.emit()

func _report_result(winner: int) -> void:
	if official_score and not reported and winner in [0, 1]:
		reported = relay.report(winner)

func _snapshot(seat: int) -> Dictionary:
	var snapshot: Dictionary = game.snapshot(seat)
	snapshot.battlefield = battlefield
	snapshot.match_id = match_id
	return snapshot

func _joined() -> void:
	if mode == "guest":
		_offer_deck.rpc_id(1, PROTOCOL, local_deck.home, local_deck.cards)

func _connection_failed() -> void:
	if mode == "guest":
		leave("Could not reach the host. Check the address and UDP port.")

func _join_timed_out() -> void:
	if not relay_url.is_empty() and view.is_empty():
		leave("The online relay or duel host did not respond.")
	elif mode == "guest" and view.is_empty():
		leave("The host did not respond. Check the address and UDP port.")

func _server_left() -> void:
	if mode == "guest":
		leave("The host disconnected.")

func _peer_left(peer_id: int) -> void:
	if mode == "host" and peer_id == guest_id:
		leave("The other player disconnected.")

func _network_deck(deck: Dictionary) -> Dictionary:
	return {"home": deck.home, "cards": deck.cards.duplicate()}

func _stop() -> void:
	join_deadline.stop()
	generation += 1
	mode = "idle"
	message = ""
	view = {}
	game = null
	guest_id = 0
	battlefield = Battlefields.DEFAULT
	story_opponent = ""
	match_id = ""
	relay_url = ""
	invite = ""
	official_score = false
	reported = false
	relay.disconnect_room()
	var peer := multiplayer.multiplayer_peer
	if peer != null:
		multiplayer.multiplayer_peer = null
		peer.close()

func _set_message(text: String) -> void:
	message = text
	updated.emit()
