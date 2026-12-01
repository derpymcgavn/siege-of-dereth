extends Node

const Catalog := preload("res://catalog.gd")
const GameRules := preload("res://match_rules.gd")
const Battlefields := preload("res://battlefields.gd")
const PROTOCOL := 22
const DEFAULT_PORT := 27881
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

func solo(deck: Dictionary, opponent := {}, site := Battlefields.DEFAULT, chapter := "") -> void:
	if not Catalog.valid_deck(deck):
		return
	_stop()
	mode = "solo"
	local_seat = 0
	battlefield = site if Battlefields.MAPS.has(site) else Battlefields.DEFAULT
	story_opponent = chapter if Catalog.CARDS.has(chapter) and Catalog.CARDS[chapter][2] == "unit" else ""
	_start(deck, opponent if Catalog.valid_deck(opponent) else Catalog.starter("Gaerlan"), true)

func host(deck: Dictionary, port: int, site := Battlefields.DEFAULT) -> void:
	if not Catalog.valid_deck(deck):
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
	if not Catalog.valid_deck(deck):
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

func leave(text := "Left the duel.") -> void:
	_stop()
	_set_message(text)

func request(action: String, index := -1, zone := "none", lane := -1) -> void:
	if view.is_empty():
		return
	if mode == "guest":
		_receive_action.rpc_id(1, int(view.revision), action, index, zone, lane)
	elif mode == "host" or mode == "solo":
		_act(0, int(view.revision), action, index, zone, lane)

@rpc("any_peer", "call_remote", "reliable")
func _offer_deck(protocol: int, home: String, cards: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode != "host" or sender <= 1 or game != null:
		return
	var proposed := {"home": home, "cards": cards}
	if protocol != PROTOCOL or not Catalog.valid_deck(proposed):
		_receive_message.rpc_id(sender, "The host could not accept this deck or game version.")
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
	message = ""
	updated.emit()

@rpc("authority", "call_remote", "reliable")
func _receive_message(text: String) -> void:
	if mode == "guest":
		_set_message(text)

func _start(first_deck: Dictionary, second_deck: Dictionary, solo_match: bool) -> void:
	game = GameRules.new()
	game.rng.randomize()
	game.start([first_deck, second_deck], solo_match, story_opponent)
	match_id = Crypto.new().generate_random_bytes(16).hex_encode()
	message = ""
	_publish()

func _act(seat: int, expected: int, action: String, index: int, zone: String, lane: int) -> void:
	var error: String = "The board changed. Choose the move again."
	if expected == game.revision:
		error = game.apply(seat, action, index, zone, lane)
	if error != "":
		if seat == 1:
			_receive_message.rpc_id(guest_id, error)
		else:
			_set_message(error)
		return
	message = ""
	_publish()
	if mode == "solo" and game.turn == 1 and game.winner == -1:
		_schedule_computer(generation)

func _schedule_computer(issued_generation: int) -> void:
	get_tree().create_timer(.38).timeout.connect(func() -> void:
		if generation != issued_generation or mode != "solo" or game.turn != 1 or game.winner != -1:
			return
		var move: Array = game.computer_action()
		game.apply(1, move[0], move[1], move[2], move[3])
		_publish()
		if game.turn == 1 and game.winner == -1:
			_schedule_computer(issued_generation)
	)

func _publish() -> void:
	view = _snapshot(0)
	if mode == "host" and guest_id > 1:
		_receive_view.rpc_id(guest_id, _snapshot(1))
	updated.emit()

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
	if mode == "guest" and view.is_empty():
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
	var peer := multiplayer.multiplayer_peer
	if peer != null:
		multiplayer.multiplayer_peer = null
		peer.close()

func _set_message(text: String) -> void:
	message = text
	updated.emit()
