extends Control

const Catalog := preload("res://catalog.gd")
const UI := preload("res://dat_ui.gd")
const Session := preload("res://session.gd")
const Rules := preload("res://match_rules.gd")
const DeckStore := preload("res://deck_store.gd")
const Builder := preload("res://deck_builder.gd")
const Arena := preload("res://arena.gd")
const CardTile := preload("res://card_tile.gd")
const CardInspector := preload("res://card_inspector.gd")
const LandRow := preload("res://land_row.gd")
const BoardCard := preload("res://board_card.gd")
const Graphics := preload("res://graphics_settings.gd")
const GraphicsMenu := preload("res://graphics_menu.gd")
const Battlefields := preload("res://battlefields.gd")
const Progression := preload("res://progression.gd")
const StoryScreen := preload("res://story_screen.gd")
const OnlineLobby := preload("res://online_lobby.gd")
const DuelChat := preload("res://duel_chat.gd")
const LobbyConnection := preload("res://lobby_connection.gd")
const BootUpdate := preload("res://boot_update.gd")
const TABLE_SHADER := preload("res://battle_table.gdshader")
const TABLE_EDGE := Color("#685842")
const TABLE_INK := Color("#20221f")
const SUMMON_SLOT := Vector2(179, 170)
const SUMMON_HEIGHT := 152.0
const HAND_CARD_WIDTH := 114
const BROWSER_ART_PATH := "/tmp/siege-native-art.pck"

var session: Node
var store := DeckStore.new()
var content: VBoxContainer
var desk_status: Label
var show_decks := false
var show_story := false
var battlefield := Battlefields.DEFAULT
var reward_message := ""
var reward_attempt := ""
var pick := {}
var last_revision := -1
var host_address := "127.0.0.1"
var online_mode := true
var relay_address := Session.default_relay()
var invite_text := ""
var list_room := false
var online_lobby: OnlineLobby
var account_settings_button: Button
var battle_sound := true
var duel_chat: DuelChat
var chat_button: Button
var lobby_connection: LobbyConnection
var general_chat: DuelChat
var general_chat_button: Button
var online_count: Label
var solo_preset := "Gaerlan starter"
var solo_trial := ""
var port := Session.DEFAULT_PORT
var arena: Control
var arena_stash: Control
var target_updates: Array[Callable] = []
var hand_scroll: ScrollContainer
var arena_hud: Control
var arena_decisions: Control
var land_rows := {}
var summon_faces := {}
var board_effect := -1
var log_dialog: AcceptDialog
var log_text: RichTextLabel
var action_status: Label
var health_bars := {}
var health_generation := -1
var ray_button: Button
var duel_navigation: Button
var builder_navigation: Button
var story_navigation: Button
var inspector: Control
var graphics := Graphics.new()
var browser_art_button: Button
var browser_art_ready := false
var browser_art_status := ""
var browser_art_callback: JavaScriptObject

func _ready() -> void:
	get_window().min_size = Graphics.MIN_WINDOW
	if graphics.restore() or Graphics.needs_fit(get_window()): graphics.apply_window(get_window())
	theme = UI.theme_skin()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var shade := ColorRect.new()
	shade.color = UI.INK
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop := UI.picture(UI.crop(UI.art("inventory"), Rect2i(0, 27, 300, 320)), 0)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop.modulate = Color("#6ba7a423")

	var margin := MarginContainer.new()
	for edge in ["top", "right", "bottom", "left"]:
		margin.add_theme_constant_override("margin_" + edge, 16)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 11)
	margin.add_child(root)
	var masthead := UI.panel(root, 0)
	masthead.get_parent().size_flags_vertical = SIZE_FILL
	var header := UI.row(masthead, 10)
	var icon := UI.picture(UI.art("icon-world"), 32, false)
	icon.custom_minimum_size.x = 35
	header.add_child(icon)
	var name_text := UI.label("Siege of Dereth", 27, UI.PAPER, true)
	name_text.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(name_text)
	duel_navigation = UI.button("Duel", _open_duel, "icon-solo")
	duel_navigation.name = "DuelNavigation"
	builder_navigation = UI.button("Deck builder", _open_builder, "icon-book")
	builder_navigation.name = "DeckBuilderNavigation"
	story_navigation = UI.button("Story & boosters", _open_story)
	story_navigation.name = "StoryNavigation"
	for button: Button in [duel_navigation, story_navigation, builder_navigation]:
		button.toggle_mode = true
		header.add_child(button)
	var graphics_button := UI.button("Graphics", _open_graphics)
	graphics_button.name = "GraphicsButton"
	header.add_child(graphics_button)
	account_settings_button = UI.button("Account settings", func() -> void: online_lobby.open_preferences())
	account_settings_button.name = "AccountSettingsButton"
	header.add_child(account_settings_button)
	header.add_child(UI.button("Rules", _show_rules))
	content = VBoxContainer.new()
	content.name = "Content"
	content.size_flags_vertical = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	root.add_child(content)
	arena_stash = Control.new()
	arena_stash.hide()
	add_child(arena_stash)
	inspector = CardInspector.new()
	inspector.name = "CardInspector"
	add_child(inspector)
	inspector.apply_graphics(graphics.values)

	store.restore()
	store.collection = Progression.new()
	store.collection.restore(store.decks)
	session = Session.new()
	session.name = "Session"
	add_child(session)
	session.updated.connect(_session_updated)
	online_lobby = OnlineLobby.new()
	add_child(online_lobby)
	duel_chat = DuelChat.new()
	duel_chat.relay = session.relay
	duel_chat.indicator_changed.connect(_refresh_chat_button)
	add_child(duel_chat)
	lobby_connection = LobbyConnection.new()
	add_child(lobby_connection)
	general_chat = DuelChat.new()
	general_chat.relay = lobby_connection
	general_chat.heading_text = "General chat"
	general_chat.input_hint = "Message the lobby"
	general_chat.indicator_changed.connect(_refresh_lobby_services)
	add_child(general_chat)
	lobby_connection.presence_changed.connect(_refresh_lobby_services)
	if not OS.has_feature("web"):
		var updater := BootUpdate.new()
		add_child(updater)
		updater.check.call_deferred()
	online_lobby.account_changed.connect(func(username: String, token: String, admin: bool) -> void:
		session.account_token = token
		session.browser_account = OS.has_feature("web") and not username.is_empty()
		store.admin_collection = admin
		_start_lobby_connection(token)
		_render_screen()
	)
	online_lobby.preferences_changed.connect(func(chat: bool, sound: bool) -> void:
		session.online_chat_enabled = chat
		battle_sound = sound
		if is_instance_valid(arena): arena.set_sound_enabled(sound)
	)
	online_lobby.room_chosen.connect(func(code: String) -> void:
		if session.mode != "idle" or not store.can_play(store.current()): return
		relay_address = Session.default_relay()
		invite_text = code
		reward_message = ""
		session.join_online(store.current(), relay_address, code)
	)
	_render_screen()
	_start_lobby_connection("")
	online_lobby.restore_web_account.call_deferred()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and OS.has_feature("web") and is_instance_valid(online_lobby) and session.mode == "idle":
		online_lobby.restore_web_account.call_deferred()

func _open_graphics() -> void:
	var dialog := GraphicsMenu.new()
	dialog.settings = graphics
	dialog.display = get_window()
	dialog.applied.connect(_apply_graphics)
	add_child(dialog)
	dialog.popup_centered()

func _apply_graphics(options: Dictionary) -> void:
	inspector.apply_graphics(options)
	if is_instance_valid(arena): arena.apply_graphics(options)

func _show_rules() -> void:
	var rules := AcceptDialog.new()
	rules.title = "How to play"
	var tabs := TabContainer.new()
	tabs.name = "RulesTabs"
	var viewport := get_viewport_rect().size
	tabs.custom_minimum_size = Vector2(clampf(viewport.x - 44, 240, 620), clampf(viewport.y - 120, 160, 450))
	rules.add_child(tabs)
	var basics := "\n\n".join([
		"[b]Decks[/b]\nBuild a %d-card deck with up to %d copies of each card. Unlocked basic towns and Grave Rat can appear any number of times. Choose a separate starting location." % [Catalog.DECK_SIZE, Catalog.STANDARD_COPY_LIMIT],
		"[b]Mana[/b]\nEstablish one location per turn. Tap a ready source to channel mana. Spend at least one mana of a card’s color. Unspent mana empties when your turn ends. Your sources and summons ready at the start of your turn.",
		"[b]Combat[/b]\nSummon into an empty friendly lane. The defender can choose up to two upright blockers from any lane, or take the hit. Each can block once per turn. Only Airborne or Skyguard summons can block Airborne attackers. Damage to summons persists between turns.",
		"[b]Timing[/b]\nRedraw once before your first move to take one fewer card. Play a Reaction or pass when prompted. The newest spell in the Spell Chain resolves first. Open Graves to Recast an eligible spell on your turn.",
		"[b]Artifacts and magic[/b]\nArtifacts enter their own row. Pay a piece’s Fit cost to attach it to a friendly summon or move it on your turn. Equipment stays in play when its bearer leaves. War Magic can hit a summon or a player. Enchantments persist. Devour All Magic prepares a counter for the next eligible opposing spell.",
		"[b]End of the duel[/b]\nLose at zero health, at ten poison counters, or when you must draw from an empty deck.",
	])
	var glossary := PackedStringArray()
	var terms := Catalog.KEYWORD_HINTS.keys()
	terms.sort()
	for term: String in terms:
		glossary.append("[b]%s[/b]\n%s" % [term, Catalog.KEYWORD_HINTS[term]])
	for page: Array in [["Duel basics", basics], ["Glossary", "\n\n".join(glossary)]]:
		var text := RichTextLabel.new()
		text.name = page[0]
		text.bbcode_enabled = true
		text.selection_enabled = true
		text.add_theme_font_size_override("normal_font_size", 16)
		text.add_theme_font_size_override("bold_font_size", 16)
		text.text = page[1]
		tabs.add_child(text)
	rules.confirmed.connect(rules.queue_free)
	rules.canceled.connect(rules.queue_free)
	add_child(rules)
	rules.popup_centered()

func _open_builder() -> void:
	show_decks = true
	show_story = false
	pick.clear()
	_render_screen()

func _open_duel() -> void:
	show_decks = false
	show_story = false
	_render_screen()

func _open_story() -> void:
	if session.mode != "idle": return
	show_story = true
	show_decks = false
	pick.clear()
	_render_screen()

func _start_chapter(index: int) -> void:
	if not store.collection.available(index) or not store.can_play(store.current()): return
	var chapter: Array = Progression.CHAPTERS[index]
	show_story = false
	show_decks = false
	reward_message = ""
	pick.clear()
	solo_trial = ""
	session.solo(store.current(), Progression.opponent(chapter[0]), chapter[2], chapter[0])

func _leave_match() -> void:
	show_decks = false
	show_story = not session.story_opponent.is_empty() or not reward_message.is_empty()
	session.leave()

func _solo(trial := "") -> void:
	var trying_deck: bool = trial in Catalog.PRACTICE_PRESETS
	var deck := Catalog.recipe(trial) if trying_deck else store.current()
	if not trying_deck and not store.can_play(deck): return
	solo_trial = trial if trying_deck else ""
	show_decks = false
	show_story = false
	reward_message = ""
	pick.clear()
	last_revision = -1
	var preset_fields := {
		Catalog.FROST_DECK: Battlefields.FROST_HAVEN, Catalog.LOST_LIGHT_DECK: Battlefields.LOST_LIGHT,
		Catalog.ICE_TACHI_DECK: Battlefields.GREEN_MIRE, Catalog.REED_MASKS_DECK: Battlefields.GREEN_MIRE,
		Catalog.Drudge.DECK: Battlefields.DRUDGE_FORT,
		Catalog.Grave.GRAVE_DECK: Battlefields.GRAVEYARD, Catalog.Grave.JESTER_DECK: Battlefields.GRAVEYARD,
	}
	var practice_field: String = preset_fields.get(trial, battlefield)
	session.solo(deck, Catalog.recipe(solo_preset), practice_field)

func _session_updated() -> void:
	var player_view: Dictionary = session.view
	var match_key: String = player_view.get("match_id", "")
	var is_multiplayer: bool = session.mode in ["host", "guest"]
	if not match_key.is_empty() and match_key != reward_attempt and player_view.winner == session.local_seat:
		if is_multiplayer or not session.story_opponent.is_empty():
			reward_attempt = match_key
			reward_message = store.collection.reward(match_key, session.story_opponent, is_multiplayer, not session.relay_url.is_empty())
	var revision: int = player_view.get("revision", -1)
	if revision != last_revision:
		pick.clear()
	last_revision = revision
	if not show_decks:
		_render_screen()

func _render_screen() -> void:
	duel_navigation.set_pressed_no_signal(not show_decks and not show_story)
	builder_navigation.set_pressed_no_signal(show_decks)
	story_navigation.set_pressed_no_signal(show_story)
	story_navigation.disabled = session.mode != "idle"
	account_settings_button.visible = not online_lobby.username.is_empty()
	account_settings_button.disabled = session.mode != "idle"
	var scroll_position := hand_scroll.scroll_horizontal if is_instance_valid(hand_scroll) else 0
	hand_scroll = null
	action_status = null
	ray_button = null
	chat_button = null
	general_chat_button = null
	online_count = null
	if show_decks or show_story: duel_chat.hide()
	if show_decks or show_story or not session.view.is_empty(): general_chat.hide()
	target_updates.clear()
	for overlay: Control in [arena_hud, arena_decisions]:
		if is_instance_valid(overlay):
			overlay.get_parent().remove_child(overlay)
			overlay.queue_free()
	arena_hud = null
	arena_decisions = null
	if is_instance_valid(arena) and arena.get_parent() != arena_stash:
		var no_targets: Array[Vector2i] = []
		arena.show_targets(no_targets)
		arena.reparent(arena_stash, false)
	if show_decks or session.view.is_empty() or health_generation != session.generation:
		for card_view: Control in land_rows.values() + summon_faces.values():
			card_view.queue_free()
		land_rows.clear()
		summon_faces.clear()
		board_effect = session.view.get("revision", -1)
	else:
		# Keep the cards and their tweens alive when the surrounding duel UI refreshes.
		for card_view: Control in land_rows.values() + summon_faces.values():
			card_view.reparent(arena_stash, false)
	UI.clear(content)
	if show_decks:
		var editor := Builder.new()
		editor.name = "DeckBuilder"
		content.add_child(editor)
		editor.configure(store, _solo, inspector, _open_account_decks)
	elif show_story:
		var story := StoryScreen.new()
		story.name = "StoryScreen"
		content.add_child(story)
		story.configure(store, inspector, _start_chapter, reward_message)
	elif session.view.is_empty():
		if is_instance_valid(log_dialog):
			log_dialog.queue_free()
		_lobby()
	else:
		_duel()
		hand_scroll.set_deferred("scroll_horizontal", scroll_position)

func _open_account_decks() -> void:
	online_lobby.open_account_decks(store.current(), _load_account_deck)

func _load_account_deck(deck: Dictionary) -> bool:
	if not store.import_account_deck(deck): return false
	_render_screen()
	return true

func _lobby() -> void:
	var columns := UI.row(content, 14)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	var options := UI.panel(columns, 12)
	options.custom_minimum_size.x = 480
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	options.get_parent().size_flags_stretch_ratio = .86
	options.add_child(UI.label("Choose a duel", 34, UI.PAPER, true))
	var deck: Dictionary = store.current()
	var deck_problem := store.play_problem(deck)
	var deck_valid := deck_problem.is_empty()
	var deck_line := UI.row(options, 8)
	var deck_title := UI.label(deck.name, 17, UI.PAPER, true)
	deck_title.size_flags_horizontal = SIZE_EXPAND_FILL
	deck_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	deck_line.add_child(deck_title)
	deck_line.add_child(UI.badge("%d / %d cards" % [deck.cards.size(), Catalog.DECK_SIZE], UI.MINT if deck_valid else UI.GOLD, UI.INK))
	var opponent_row := UI.row(options, 8)
	opponent_row.add_child(UI.label("Solo opponent deck", 14, UI.MUTED))
	var opponent := OptionButton.new()
	opponent.name = "SoloOpponentDeck"
	opponent.fit_to_longest_item = false
	opponent.size_flags_horizontal = SIZE_EXPAND_FILL
	var presets := Catalog.preset_names()
	for title: String in presets: opponent.add_item(title)
	opponent.select(presets.find(solo_preset))
	opponent.item_selected.connect(func(index: int) -> void: solo_preset = presets[index])
	opponent_row.add_child(opponent)
	var location_row := UI.row(options, 8)
	location_row.add_child(UI.label("Battlefield", 14, UI.MUTED))
	var location := OptionButton.new()
	location.name = "BattlefieldSelect"
	location.fit_to_longest_item = false
	location.size_flags_horizontal = SIZE_EXPAND_FILL
	var locations := Battlefields.MAPS.keys()
	for key: String in locations: location.add_item(Battlefields.title(key))
	location.select(locations.find(battlefield))
	location.item_selected.connect(func(index: int) -> void: battlefield = locations[index])
	location_row.add_child(location)
	var start := UI.button("Play practice", _solo, "icon-solo")
	start.name = "PlaySolo"
	start.custom_minimum_size.y = 46
	start.tooltip_text = "Practice against any preset. Earn cards from story and multiplayer victories."
	start.theme_type_variation = &"PrimaryButton"
	start.disabled = not deck_valid
	options.add_child(start)
	UI.separator(options)
	var modes := UI.row(options, 10)
	var multiplayer_title := UI.label("Multiplayer", 23, UI.PAPER, true)
	multiplayer_title.size_flags_horizontal = SIZE_EXPAND_FILL
	modes.add_child(multiplayer_title)
	var connection_mode := OptionButton.new()
	connection_mode.name = "MultiplayerMode"
	connection_mode.add_item("Online")
	if not OS.has_feature("web"): connection_mode.add_item("LAN")
	connection_mode.select(0 if online_mode else 1)
	connection_mode.disabled = session.mode != "idle"
	connection_mode.item_selected.connect(func(index: int) -> void:
		online_mode = index == 0
		_render_screen.call_deferred()
	)
	modes.add_child(connection_mode)
	if online_mode:
		_online_controls(options, deck_valid)
	else:
		_lan_controls(options, deck_valid)
	if session.mode in ["host", "guest"]:
		options.add_child(UI.button("Cancel connection", func() -> void: session.leave("Connection closed.")))
	desk_status = UI.label(session.message if deck_valid else deck_problem, 16, UI.GOLD)
	desk_status.name = "LobbyStatus"
	desk_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	options.add_child(desk_status)

	var field_notes := UI.panel(columns, 10)
	field_notes.get_parent().size_flags_stretch_ratio = 1.14
	var field_header := UI.row(field_notes, 8)
	var field_title := UI.label("Dereth", 25, UI.PAPER, true)
	field_title.size_flags_horizontal = SIZE_EXPAND_FILL
	field_header.add_child(field_title)
	online_count = UI.label("", 14, UI.MINT, true)
	online_count.name = "OnlinePlayerCount"
	online_count.tooltip_text = "Each signed-in account counts once. Guest games count separately."
	field_header.add_child(online_count)
	general_chat_button = UI.button("General chat", _open_general_chat)
	general_chat_button.name = "GeneralChatButton"
	field_header.add_child(general_chat_button)
	_refresh_lobby_services()
	var map := UI.picture(UI.art("world-map"), 300, false)
	map.size_flags_vertical = SIZE_EXPAND_FILL
	map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	field_notes.add_child(map)
	if OS.has_feature("web") and not browser_art_ready:
		browser_art_button = UI.button("Load more 3D models", _load_browser_art)
		browser_art_button.tooltip_text = "Download live models for the rest of the collection. All cards and battlefields are already playable."
		field_notes.add_child(browser_art_button)
		_update_browser_art_button()

func _start_lobby_connection(token: String) -> void:
	if DisplayServer.get_name() != "headless": lobby_connection.start(Session.lobby_url(), token)

func _open_general_chat() -> void:
	if lobby_connection.chat_available: general_chat.toggle()
	elif online_lobby.username.is_empty(): online_lobby.sign_in()

func _refresh_lobby_services() -> void:
	if not is_instance_valid(online_count) or not is_instance_valid(general_chat_button): return
	online_count.text = "%d online" % lobby_connection.online if lobby_connection.online >= 0 else "Online count unavailable"
	var enabled := lobby_connection.chat_available
	var signed_in := not online_lobby.username.is_empty()
	general_chat_button.disabled = signed_in and not enabled
	general_chat_button.text = "General chat (%d)" % general_chat.unread if general_chat.unread else "General chat"
	if enabled:
		general_chat_button.tooltip_text = "General chat is visible to signed-in players."
	elif signed_in:
		general_chat_button.tooltip_text = "Chat is unavailable. Reconnect or sign in again."
	else:
		general_chat_button.tooltip_text = "Sign in to join general chat."

func _update_browser_art_button() -> void:
	if not is_instance_valid(browser_art_button): return
	browser_art_button.disabled = browser_art_status == "Downloading 3D models…" or browser_art_ready
	browser_art_button.text = browser_art_status if not browser_art_status.is_empty() else "Load more 3D models"

func _load_browser_art() -> void:
	if not OS.has_feature("web") or browser_art_ready: return
	var browser := JavaScriptBridge.get_interface("window")
	if browser == null or browser.siegeLoadModels == null: return
	browser_art_status = "Downloading 3D models…"
	_update_browser_art_button()
	browser_art_callback = JavaScriptBridge.create_callback(_browser_art_downloaded)
	browser.siegeLoadModels(BROWSER_ART_PATH, browser_art_callback)

func _browser_art_downloaded(result: Array) -> void:
	browser_art_ready = result == [true] and ProjectSettings.load_resource_pack(BROWSER_ART_PATH, false)
	browser_art_status = "3D models loaded" if browser_art_ready else "Retry 3D model download"
	if browser_art_ready:
		print("Native 3D model pack loaded.")
		if session.mode == "idle" and is_instance_valid(arena):
			arena.queue_free()
			arena = null
	_update_browser_art_button()

func _online_controls(options: VBoxContainer, deck_valid: bool) -> void:
	var busy: bool = session.mode != "idle"
	var invite_field := LineEdit.new()
	invite_field.name = "OnlineInvite"
	invite_field.placeholder_text = "Friend code or full invite"
	invite_field.text = invite_text
	invite_field.editable = not busy
	invite_field.max_length = 320
	invite_field.text_changed.connect(func(value: String) -> void: invite_text = value)
	options.add_child(invite_field)
	var services := UI.row(options, 6)
	var public_room := CheckBox.new()
	public_room.text = "List room publicly"
	public_room.button_pressed = list_room
	public_room.disabled = busy
	public_room.toggled.connect(func(value: bool) -> void: list_room = value)
	services.add_child(public_room)
	var browse := UI.button("Browse games", online_lobby.browse)
	browse.disabled = busy or not deck_valid
	services.add_child(browse)
	var signed_in := not online_lobby.username.is_empty()
	var friends := UI.button("Friends", online_lobby.open_friends)
	friends.name = "FriendsButton"
	friends.disabled = busy
	if not signed_in: friends.tooltip_text = "Sign in to manage your friends list."
	services.add_child(friends)
	var account := UI.button("Sign out" if signed_in else "Sign in", online_lobby.sign_out if signed_in else online_lobby.sign_in)
	account.disabled = busy
	if signed_in: account.tooltip_text = "Signed in as " + online_lobby.username + (" · Admin" if online_lobby.admin else "")
	services.add_child(account)
	var buttons := UI.row(options, 8)
	var host_button := UI.button("Host online", func() -> void:
		reward_message = ""
		session.host_online(store.current(), relay_address, battlefield, list_room)
	, "icon-peer")
	host_button.name = "HostOnline"
	var join_button := UI.button("Join online", func() -> void:
		reward_message = ""
		session.join_online(store.current(), relay_address, invite_text)
	, "icon-peer")
	join_button.name = "JoinOnline"
	for button: Button in [host_button, join_button]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = not deck_valid or busy
		buttons.add_child(button)
	if not session.invite.is_empty():
		var share := UI.row(options, 8)
		var copy := UI.button("Copy invite", func() -> void:
			DisplayServer.clipboard_set(session.invite)
			desk_status.text = "Invite copied. Send it to your opponent."
		)
		copy.name = "CopyOnlineInvite"
		share.add_child(copy)
		if session.invite.begins_with(Session.OFFICIAL_RELAY + "#"):
			var code: String = session.invite.get_slice("#", 1)
			share.add_child(UI.button("Copy code", func() -> void:
				DisplayServer.clipboard_set(code)
				desk_status.text = "Friend code copied."
			))

func _lan_controls(options: VBoxContainer, deck_valid: bool) -> void:
	var connection_fields := UI.row(options, 10)
	var host_field := VBoxContainer.new()
	host_field.size_flags_horizontal = SIZE_EXPAND_FILL
	connection_fields.add_child(host_field)
	host_field.add_child(UI.label("Host address", 14, UI.MUTED))
	var address := LineEdit.new()
	address.name = "HostAddress"
	address.text = host_address
	address.placeholder_text = "IP address or hostname"
	address.text_changed.connect(func(value: String) -> void: host_address = value)
	host_field.add_child(address)
	var port_field := VBoxContainer.new()
	port_field.custom_minimum_size.x = 99
	connection_fields.add_child(port_field)
	port_field.add_child(UI.label("UDP port", 14, UI.MUTED))
	var field := SpinBox.new()
	field.name = "Port"
	field.min_value = 1024
	field.max_value = 65535
	field.allow_greater = false
	field.allow_lesser = false
	field.value = port
	field.value_changed.connect(func(value: float) -> void: port = int(value))
	port_field.add_child(field)
	var buttons := UI.row(options, 8)
	var host_button := UI.button("Host duel", func() -> void:
		if not store.can_play(store.current()): return
		field.apply()
		reward_message = ""
		session.host(store.current(), port, battlefield)
	, "icon-peer")
	var join_button := UI.button("Join duel", func() -> void:
		if not store.can_play(store.current()): return
		field.apply()
		reward_message = ""
		session.join(store.current(), host_address, port)
	, "icon-peer")
	host_button.name = "HostDuel"
	join_button.name = "JoinDuel"
	for button: Button in [host_button, join_button]:
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = not deck_valid or session.mode in ["host", "guest"]
		buttons.add_child(button)
func _duel() -> void:
	var snapshot: Dictionary = session.view
	var own_seat: int = session.local_seat
	var own: Dictionary = snapshot.sides[own_seat]
	var foe: Dictionary = snapshot.sides[1 - own_seat]
	var actionable := _may_play()
	if health_generation != session.generation:
		health_generation = session.generation
		health_bars.clear()
	var board := UI.panel(content, 4)
	var surround := board.get_parent() as PanelContainer
	surround.add_theme_stylebox_override("panel", UI.surface(Color("#272922"), TABLE_EDGE, 10, 9, 8))
	var grain := UI.picture(UI.art("paper"), 0)
	grain.stretch_mode = TextureRect.STRETCH_SCALE
	grain.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var material := ShaderMaterial.new()
	material.shader = TABLE_SHADER
	grain.material = material
	surround.add_child(grain)
	surround.move_child(grain, 0)

	_table_side(board, own, foe, true, actionable)
	var site: String = snapshot.get("battlefield", Battlefields.DEFAULT)
	if not Battlefields.MAPS.has(site): site = Battlefields.DEFAULT
	var leaders: Array[String] = [
		Arena.ACTORS.get(snapshot.sides[0].avatar, snapshot.sides[0].avatar),
		Arena.ACTORS.get(snapshot.sides[1].avatar, snapshot.sides[1].avatar),
	]
	if is_instance_valid(arena) and (arena.battlefield != site or arena.leader_keys != leaders):
		arena.queue_free()
		arena = null
	if not is_instance_valid(arena):
		arena = Arena.new()
		arena.name = "BattleStage"
		arena.battlefield = site
		arena.leader_keys = leaders
		arena.leader_names.assign([snapshot.sides[0].name, snapshot.sides[1].name])
		arena.graphics_options = graphics.values
		arena.sound_enabled = battle_sound
		board.add_child(arena)
		arena.target_clicked.connect(_arena_target_clicked)
		arena.ray_status_changed.connect(_refresh_ray_button)
	else:
		arena.reparent(board, false)
	arena.sync(snapshot, session.generation)
	arena.add_theme_stylebox_override("panel", UI.surface(TABLE_INK, TABLE_EDGE, 7, 3, 3))
	_table_side(board, own, foe, false, actionable)
	board_effect = snapshot.revision
	arena_hud = MarginContainer.new()
	arena_hud.mouse_filter = MOUSE_FILTER_IGNORE
	arena_hud.size_flags_vertical = SIZE_SHRINK_BEGIN
	arena_hud.size_flags_horizontal = SIZE_SHRINK_END
	arena_hud.add_theme_constant_override("margin_top", 6)
	arena_hud.add_theme_constant_override("margin_right", 6)
	arena.add_child(arena_hud)
	var utilities := VBoxContainer.new()
	utilities.mouse_filter = MOUSE_FILTER_IGNORE
	utilities.add_theme_constant_override("separation", 4)
	arena_hud.add_child(utilities)
	_battle_controls(utilities, snapshot, own_seat, snapshot.turn == own_seat)
	if not snapshot.chain.is_empty() or not snapshot.decision.is_empty():
		arena_decisions = PanelContainer.new()
		arena_decisions.mouse_filter = MOUSE_FILTER_IGNORE
		arena_decisions.size_flags_vertical = SIZE_SHRINK_END
		arena_decisions.add_theme_stylebox_override("panel", UI.surface(Color("#0d1618ed"), TABLE_EDGE, 5, 5, 3))
		arena.add_child(arena_decisions)
		_tactical_strip(arena_decisions, snapshot)
	_hand(board, own, foe, actionable)
	_refresh_targeting()
	_update_battle_log()

func _battle_controls(parent: Node, snapshot: Dictionary, own_seat: int, actionable: bool) -> void:
	var status := UI.row(parent, 5)
	var turn_label := "Your turn" if actionable else "%s’s turn" % snapshot.sides[1 - own_seat].name
	if snapshot.winner >= 0:
		turn_label = "Victory" if snapshot.winner == own_seat else "Defeat"
	var turn_ink := UI.GOLD if snapshot.winner >= 0 else (UI.MINT if actionable else UI.PAPER)
	var phase := "Night" if snapshot.get("night", false) else "Day"
	var turn_badge := UI.badge("Round %d · %s · %s" % [snapshot.round, phase, turn_label], turn_ink, TABLE_INK)
	turn_badge.tooltip_text = "%s in %d round(s). Both players share the same phase." % [
		"Dawnsong" if phase == "Night" else "Evensong", snapshot.get("phase_rounds", Rules.PHASE_ROUNDS)]
	turn_badge.size_flags_horizontal = SIZE_EXPAND_FILL
	status.add_child(turn_badge)
	if Rules.array_active(snapshot.sides[0], snapshot.sides[1]):
		var array_badge := UI.badge("Array active", UI.GOLD, TABLE_INK)
		array_badge.tooltip_text = Catalog.rules_text(Catalog.Forge.ARRAY)
		status.add_child(array_badge)
	var log_button := UI.button("Log", _open_battle_log)
	log_button.tooltip_text = "Open the battle log"
	status.add_child(log_button)
	if not session.relay_url.is_empty():
		chat_button = UI.button("Chat", duel_chat.toggle)
		chat_button.name = "DuelChatButton"
		chat_button.tooltip_text = "Talk to your opponent. Messages are cleared when you leave."
		status.add_child(chat_button)
		_refresh_chat_button()
	var grave_button := UI.button("Graves", _open_graveyards)
	grave_button.tooltip_text = "View both graveyards and the cards sealed for this duel"
	status.add_child(grave_button)
	var title := UI.row(parent, 5)
	if snapshot.winner >= 0 and session.official_score:
		title.add_child(UI.button("Duel feedback", func() -> void: OS.shell_open(Session.portal_url() + "/#duel-feedback")))
	var camera_control := UI.button("Camera · Wide" if arena.wide_camera else "Camera · Close", Callable())
	camera_control.name = "CameraMode"
	camera_control.pressed.connect(func() -> void:
		camera_control.text = "Camera · Wide" if arena.toggle_camera() else "Camera · Close"
	)
	camera_control.tooltip_text = "Switch between close and wide 3D views"
	title.add_child(camera_control)
	if arena.live_ray != null:
		ray_button = UI.button("RT", Callable())
		ray_button.tooltip_text = "Toggle hardware ray-traced shadows and reflections when available"
		ray_button.pressed.connect(func() -> void:
			var options := graphics.values.duplicate()
			options.ray_tracing = not options.ray_tracing
			if graphics.save(options) == OK: _apply_graphics(graphics.values)
			else: ray_button.tooltip_text = "Ray tracing preference could not be saved."
		)
		title.add_child(ray_button)
		_refresh_ray_button()
	var audio_button := UI.button("Sound on" if arena.sound_enabled else "Sound off", Callable())
	audio_button.pressed.connect(func() -> void:
		battle_sound = arena.toggle_sound()
		audio_button.text = "Sound on" if battle_sound else "Sound off"
	)
	title.add_child(audio_button)
	for button: Button in title.get_children():
		button.add_theme_font_size_override("font_size", 12)
		button.custom_minimum_size.y = 29
		button.add_theme_stylebox_override("normal", UI.surface(TABLE_INK, TABLE_EDGE, 5, 7, 3))

func _refresh_chat_button() -> void:
	if not is_instance_valid(chat_button): return
	chat_button.visible = session.relay.chat_available
	chat_button.text = "Chat (%d)" % duel_chat.unread if duel_chat.unread else "Chat"

func _table_side(parent: Node, own: Dictionary, foe: Dictionary, enemy: bool, actionable: bool) -> void:
	var side := foe if enemy else own
	var row := UI.row(parent, 10)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = SIZE_EXPAND_FILL
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(identity)
	_status_strip(identity, side, enemy)
	if enemy: _location_list(identity, side, true, false)

	var summons := UI.row(row, 4)
	summons.size_flags_vertical = SIZE_SHRINK_CENTER
	for lane in 3:
		_lane_slot(summons, own, foe, lane, enemy, actionable)

	var dock := VBoxContainer.new()
	dock.size_flags_horizontal = SIZE_EXPAND_FILL
	dock.alignment = BoxContainer.ALIGNMENT_CENTER
	dock.add_theme_constant_override("separation", 5)
	row.add_child(dock)
	_field_support(dock, side, enemy, actionable)

func _hand(board: Node, own: Dictionary, foe: Dictionary, actionable: bool) -> void:
	var hand_heading := UI.row(board)
	var hand_label := UI.label("Your hand · %d" % own.hand_count, 16, UI.GOLD, true)
	hand_heading.add_child(hand_label)
	_mana_pool_strip(hand_heading, own)
	action_status = UI.label("", 14, UI.PAPER)
	action_status.name = "ActionStatus"
	action_status.size_flags_horizontal = SIZE_EXPAND_FILL
	action_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hand_heading.add_child(action_status)
	var cancel := UI.button("Cancel", func() -> void:
		pick.clear()
		_refresh_targeting()
	)
	hand_heading.add_child(cancel)
	target_updates.append(func() -> void: cancel.visible = not pick.is_empty())
	var tuning := UI.row(hand_heading, 4)
	for index in Catalog.COLORS.size():
		var color: String = Catalog.COLORS[index]
		var option := UI.button(color.capitalize(), func() -> void:
			if pick.get("kind") == "land_color":
				_send("tap_land", pick.index, "none", index)
			else:
				_send("play", pick.index, "conduit_color", index)
		, "icon-" + color)
		option.name = "Tune_" + color
		tuning.add_child(option)
		target_updates.append(func() -> void:
			option.visible = pick.get("kind") == "tune" or color in pick.get("colors", [])
			option.text = {"blue": "Water", "violet": "Void"}.get(color, color.capitalize()) \
				if pick.get("kind") == "land_color" else color.capitalize()
		)
	target_updates.append(func() -> void: tuning.visible = pick.get("kind") in ["tune", "land_color"])
	var reacting: bool = session.view.get("decision", {}).get("kind") == "reaction"
	var end_turn := UI.button("Pass" if reacting else "End turn", func() -> void: _send("pass" if reacting else "end"))
	end_turn.name = "EndTurn"
	end_turn.theme_type_variation = &"PrimaryButton"
	end_turn.disabled = not actionable or (not reacting and session.view.get("actor", session.view.turn) != session.view.turn)
	hand_heading.add_child(end_turn)
	if own.get("redraw_open", false) and session.view.get("decision", {}).is_empty() and actionable:
		var redraw := UI.button("Redraw −1", func() -> void: _send("redraw"))
		redraw.name = "OpeningRedraw"
		redraw.tooltip_text = Catalog.KEYWORD_HINTS.Redraw
		hand_heading.add_child(redraw)
	if session.view.winner >= 0 and session.mode == "solo":
		hand_heading.add_child(UI.button("New solo duel", _solo.bind(solo_trial), "icon-solo"))
	hand_heading.add_child(UI.button("Continue" if session.view.winner >= 0 and (not session.story_opponent.is_empty() or not reward_message.is_empty()) else "Leave", _leave_match))
	var bottom := UI.row(board, 12)
	bottom.name = "PlayerManaAndHand"
	var sources := VBoxContainer.new()
	sources.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(sources)
	_location_list(sources, own, false, actionable)
	var cards_scroll := ScrollContainer.new()
	hand_scroll = cards_scroll
	cards_scroll.custom_minimum_size.y = ceilf(HAND_CARD_WIDTH / BoardCard.RATIO) + 15
	cards_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cards_scroll.follow_focus = true
	bottom.add_child(cards_scroll)
	var cards := UI.row(cards_scroll, 8)
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	for index in own.hand.size():
		var key: String = own.hand[index]
		var allowed: bool = actionable and (not reacting or key in Catalog.Tactics.REACTIONS) \
			and (key != Catalog.Tactics.DISPEL or _has_opposing_spell()) and Rules.card_reason(own, key, foe) == ""
		var tile := CardTile.new()
		tile.configure(key, HAND_CARD_WIDTH, false, true)
		if key in Catalog.Forge.ASSEMBLY:
			var cost := Rules.cast_cost(own, key, foe)
			tile.tooltip_text += "\nCosts %d mana with your current artifacts." % cost
			tile.face.set_discounted_cost(cost)
		tile.preview_requested.connect(inspector.preview_on)
		tile.inspect_requested.connect(inspector.inspect)
		tile.pressed.connect(func() -> void: _hand_click(index))
		tile.name = "Hand_%d" % index
		target_updates.append(func() -> void:
			var selected: bool = pick.get("kind") in ["card", "tune"] and pick.get("index", -1) == index
			tile.set_selected(selected)
			UI.fade_control(tile, Color.WHITE if allowed or selected else Color(1, 1, 1, .79))
		)
		tile.disabled = not actionable or (reacting and key not in Catalog.Tactics.REACTIONS)
		cards.add_child(tile)
	if own.hand.is_empty():
		cards.add_child(UI.label("Your hand is empty.", 15, UI.MUTED))

func _open_battle_log() -> void:
	if is_instance_valid(log_dialog):
		log_dialog.popup_centered()
		return
	log_dialog = AcceptDialog.new()
	log_dialog.title = "Battle log"
	log_dialog.min_size = Vector2i(570, 380)
	log_dialog.ok_button_text = "Close"
	log_dialog.confirmed.connect(log_dialog.queue_free)
	log_dialog.canceled.connect(log_dialog.queue_free)
	log_text = RichTextLabel.new()
	log_text.add_theme_constant_override("line_separation", 5)
	log_text.selection_enabled = true
	log_dialog.add_child(log_text)
	add_child(log_dialog)
	_update_battle_log()
	log_dialog.popup_centered()

func _update_battle_log() -> void:
	if is_instance_valid(log_text):
		log_text.text = "\n\n".join(session.view.log)

func _open_graveyards() -> void:
	var revision: int = session.view.revision
	var dialog := AcceptDialog.new()
	dialog.title = "Graveyards"
	dialog.min_size = Vector2i(500, 320)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 310)
	dialog.add_child(scroll)
	var columns := UI.row(scroll, 12)
	columns.size_flags_horizontal = SIZE_EXPAND_FILL
	for seat in session.view.sides.size():
		var side: Dictionary = session.view.sides[seat]
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		columns.add_child(column)
		column.add_child(UI.label(side.name, 17, UI.GOLD, true))
		for zone: String in ["graveyard", "sealed"]:
			var cards: Array = side.get(zone, [])
			column.add_child(UI.label(("Buried" if zone == "graveyard" else "Sealed") + " · %d" % cards.size(), 13, UI.MUTED))
			for index in range(cards.size() - 1, -1, -1):
				var key: String = cards[index]
				var row := UI.row(column, 4)
				row.add_child(UI.button(Catalog.card_name(key), func() -> void:
					dialog.hide()
					dialog.queue_free()
					inspector.inspect(key)
				))
				if zone == "graveyard" and seat == session.local_seat and Catalog.Tactics.RECAST_COSTS.has(key):
					var cost: int = Catalog.Tactics.RECAST_COSTS[key]
					var recast := UI.button("Recast %d" % cost, func() -> void:
						dialog.hide()
						dialog.queue_free()
						if session.view.get("revision", -1) == revision: _send("recast", index)
					)
					recast.name = "Recast_%d" % index
					recast.tooltip_text = Catalog.KEYWORD_HINTS.Recast
					var foe: Dictionary = session.view.sides[1 - seat]
					recast.disabled = not _may_play() or not session.view.decision.is_empty() \
						or Rules.card_reason(side, key, foe, cost).length() > 0
					row.add_child(recast)
	add_child(dialog)
	dialog.popup_centered()

func _refresh_ray_button() -> void:
	if not is_instance_valid(ray_button): return
	ray_button.disabled = not arena.live_ray.supported
	ray_button.text = ("RT on" if arena.live_ray.enabled else "RT off") if arena.live_ray.supported else "RT unavailable"

func _refresh_targeting() -> void:
	if not is_instance_valid(action_status) or session.view.is_empty():
		return
	for update: Callable in target_updates:
		update.call()
	var actionable := _may_play()
	action_status.text = _action_status(session.view, actionable)
	if is_instance_valid(arena):
		var targets: Array[Vector2i] = []
		var seat: int = session.local_seat
		if actionable:
			if _legal_pick("face", -1) or _attack_hits_player(): targets.append(Vector2i(1 - seat, -1))
			for lane in 3:
				if _legal_pick("own", lane): targets.append(Vector2i(seat, lane))
				if _legal_pick("foe", lane) or (pick.get("kind") == "attack" and pick.lane == lane and not _attack_hits_player()):
					targets.append(Vector2i(1 - seat, lane))
		for lane in 3:
			if _can_guard(lane): targets.append(Vector2i(seat, lane))
		arena.show_targets(targets)

func _may_play() -> bool:
	var view: Dictionary = session.view
	return not view.is_empty() and view.winner < 0 and view.get("actor", view.turn) == session.local_seat \
		and view.get("decision", {}).get("kind", "") in ["", "reaction"]

func _has_opposing_spell() -> bool:
	return session.view.get("chain", []).any(func(spell: Dictionary) -> bool: return spell.seat != session.local_seat)

func _can_guard(lane: int) -> bool:
	var decision: Dictionary = session.view.get("decision", {})
	return decision.get("kind") == "intercept" and decision.seat == session.local_seat and lane in decision.legal

func _tactical_strip(board: Node, snapshot: Dictionary) -> void:
	var chain: Array = snapshot.get("chain", [])
	var decision: Dictionary = snapshot.get("decision", {})
	if chain.is_empty() and decision.is_empty(): return
	var row := UI.row(board, 6)
	row.name = "DuelDecisions"
	if not chain.is_empty():
		row.add_child(UI.label("Spell Chain", 13, UI.GOLD, true))
		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = SIZE_EXPAND_FILL
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		row.add_child(scroll)
		var spells := UI.row(scroll, 4)
		for spell: Dictionary in chain:
			var spell_id: int = spell.id
			var button := UI.button(Catalog.card_name(spell.card), func() -> void:
				if _legal_pick("spell", spell_id):
					_send("play", pick.index, "spell", spell_id)
				else:
					inspector.inspect(spell.card)
			)
			button.name = "ChainSpell_%d" % spell_id
			button.tooltip_text = "Newest spell resolves first. " + Catalog.rules_text(spell.card)
			spells.add_child(button)
			target_updates.append(func() -> void:
				button.theme_type_variation = &"PrimaryButton" if _legal_pick("spell", spell_id) else &""
			)
	elif decision.get("combat", false):
		row.add_child(UI.label("Before combat damage", 13, UI.GOLD, true))
	if decision.get("seat", -1) != session.local_seat: return
	match decision.get("kind"):
		"intercept":
			row.add_child(UI.label("Intercept · %d/2 selected" % decision.selected.size(), 14, UI.GOLD, true))
			var lock := UI.button("Take the hit" if decision.selected.is_empty() else "Confirm blockers",
				func() -> void: _send("lock_guards"))
			lock.name = "ConfirmGuards"
			row.add_child(lock)
		"foresee", "sift":
			var key: String = decision.card
			var name_text := "Foresee" if decision.kind == "foresee" else "Sift"
			row.add_child(UI.label("%s · %d left" % [name_text, decision.remaining], 14, UI.GOLD, true))
			var card := UI.button(Catalog.card_name(key), inspector.inspect.bind(key), "card-" + key)
			card.name = "PrivateOmenCard"
			row.add_child(card)
			row.add_child(UI.button("Keep on top", func() -> void: _send("omen_keep")))
			row.add_child(UI.button("Bury" if decision.kind == "sift" else "Send to bottom",
				func() -> void: _send("omen_move")))

func _arena_target_clicked(seat: int, lane: int) -> void:
	var own_seat: int = session.local_seat
	if lane < 0:
		if seat != own_seat: _pick_opponent()
		return
	_lane_click(session.view.sides[own_seat], session.view.sides[1 - own_seat], lane, seat != own_seat)

func _status_strip(parent: Node, side: Dictionary, enemy: bool) -> void:
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x = 184
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 4)
	parent.add_child(identity)
	var row := UI.row(identity, 6)
	var avatar: String = side.avatar
	var face := UI.button(side.name, func() -> void:
		if enemy: _pick_opponent()
	, ("card-" if Catalog.CARDS.has(avatar) else "icon-") + avatar)
	face.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	face.custom_minimum_size.x = 176 if avatar == Catalog.OLTHOI_QUEEN_CARD else 129
	face.name = "OpponentFace" if enemy else "PlayerFace"
	target_updates.append(func() -> void: face.disabled = not enemy or not (_legal_pick("face", -1) or _attack_hits_player()))
	face.size_flags_horizontal = SIZE_EXPAND_FILL
	face.alignment = HORIZONTAL_ALIGNMENT_LEFT
	face.add_theme_constant_override("icon_max_width", 28)
	face.add_theme_stylebox_override("disabled", UI.surface(TABLE_INK, TABLE_EDGE, 5, 7, 3))
	face.add_theme_stylebox_override("normal", UI.surface(Color("#364a3d"), UI.MINT, 5, 7, 3))
	face.add_theme_color_override("font_disabled_color", UI.PAPER)
	face.tooltip_text = "%s\n%d cards in deck · %d in hand · %d in graveyard" % [side.name, side.deck_count, side.hand_count, side.get("fallen_count", 0)]
	var graveyard: Array = side.get("graveyard", [])
	if not graveyard.is_empty():
		face.tooltip_text += "\nLatest burials · " + ", ".join(graveyard.slice(-4).map(Catalog.card_name))
	row.add_child(face)
	var life := UI.label("%d HP" % side.health, 19, UI.GOLD, true)
	life.name = "OpponentLifeTotal" if enemy else "PlayerLifeTotal"
	life.custom_minimum_size.x = 53
	life.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(life)
	var poison: int = side.get("poison", 0)
	if poison > 0 or side.get("prepared_dispel", false) or side.get("poison_ward", false):
		var effects := UI.row(identity, 4)
		if poison > 0:
			var venom := UI.badge("Poison %d/%d" % [poison, Rules.POISON_LIMIT], UI.MINT, TABLE_INK)
			venom.name = "PoisonStatus"
			venom.tooltip_text = "This player loses at ten poison counters."
			effects.add_child(venom)
		if side.get("prepared_dispel", false):
			var dispel := UI.badge("Dispel ready", Color(Catalog.COLOR_INK.blue), TABLE_INK)
			dispel.name = "DispelStatus"
			dispel.tooltip_text = "Devour All Magic will counter the next spell this player’s opponent casts."
			effects.add_child(dispel)
		if side.get("poison_ward", false):
			var potion := UI.badge("Potion ready", UI.MINT, TABLE_INK)
			potion.name = "PoisonWardStatus"
			potion.tooltip_text = "Strong Dispel Potion prevents the poison counters from the next Venom hit."
			effects.add_child(potion)
	var health := ProgressBar.new()
	health.name = "OpponentHealth" if enemy else "PlayerHealth"
	var meter: Dictionary = health_bars.get(enemy, {"value": side.health, "peak": Rules.STARTING_HEALTH})
	var previous: float = meter.value
	health.max_value = maxf(meter.peak, side.health)
	health.value = previous
	health_bars[enemy] = {"value": side.health, "peak": health.max_value}
	health.show_percentage = false
	health.custom_minimum_size.y = 5
	health.size_flags_vertical = SIZE_SHRINK_CENTER
	health.add_theme_stylebox_override("background", UI.surface(Color("#30262b"), Color("#4e363d"), 4, 0, 0))
	health.add_theme_stylebox_override("fill", UI.surface(Color("#f08f8b"), Color("#f08f8b"), 4, 0, 0))
	identity.add_child(health)
	if previous != float(side.health):
		var transition := health.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		transition.tween_property(health, "value", float(side.health), .44)
		life.modulate = Color("#ffa879") if previous > float(side.health) else Color("#bdf8a5")
		UI.fade_control(life, Color.WHITE, .5)
	if enemy: _mana_pool_strip(identity, side)

func _mana_pool_strip(parent: Node, side: Dictionary) -> void:
	var pool := UI.row(parent, 4)
	pool.name = "ManaPool"
	for color: String in Catalog.COLORS:
		var token := PanelContainer.new()
		token.size_flags_vertical = SIZE_SHRINK_CENTER
		token.size_flags_horizontal = SIZE_EXPAND_FILL
		token.add_theme_stylebox_override("panel", UI.surface(TABLE_INK, Color("#5f5039"), 4, 4, 1))
		token.tooltip_text = "%s mana in the pool" % color.capitalize()
		pool.add_child(token)
		var mana := UI.row(token, 2)
		mana.mouse_filter = MOUSE_FILTER_IGNORE
		var display_icon := UI.picture(UI.art("icon-" + color), 15, false)
		display_icon.custom_minimum_size.x = 15
		mana.add_child(display_icon)
		var amount := UI.label(str(side.mana.get(color, 0)), 14, Color(Catalog.COLOR_INK[color]), true)
		amount.mouse_filter = MOUSE_FILTER_IGNORE
		mana.add_child(amount)

func _lane_slot(parent: Node, own: Dictionary, foe: Dictionary, lane: int, enemy: bool, actionable: bool) -> void:
	var side: Dictionary = foe if enemy else own
	var unit: Variant = side.field[lane]
	var zone := "foe" if enemy else "own"
	var can_pick: bool = actionable and session.view.get("decision", {}).is_empty() and not enemy and Rules.can_attack(unit)
	var can_guard := not enemy and _can_guard(lane)
	var slot := Button.new()
	slot.pressed.connect(func() -> void: _lane_click(own, foe, lane, enemy))
	slot.name = ("FoeLane_" if enemy else "OwnLane_") + str(lane)
	slot.custom_minimum_size = SUMMON_SLOT
	slot.accessibility_name = "%s %s lane" % [side.name, Catalog.LANES[lane]]
	BoardCard.flatten_button(slot)
	parent.add_child(slot)
	var face := _summon_face(slot, unit, enemy, lane)
	var lane_name: String = Catalog.LANES[lane]
	var marker: Label
	if unit == null:
		marker = UI.label(lane_name + " lane", 13, UI.GOLD, true)
		marker.mouse_filter = MOUSE_FILTER_IGNORE
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		marker.add_theme_color_override("font_outline_color", TABLE_INK)
		marker.add_theme_constant_override("outline_size", 4)
		slot.add_child(marker)
		marker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	else:
		_summon_details(slot, unit, face)
	var update := func() -> void:
		var eligible := actionable and _legal_pick(zone, lane)
		var attack_target: bool = actionable and enemy and pick.get("kind") == "attack" and pick.get("lane") == lane
		var selected: bool = (can_pick and pick.get("kind") == "attack" and pick.get("lane") == lane) \
			or (can_guard and lane in session.view.decision.selected)
		slot.disabled = not (eligible or attack_target or can_pick or can_guard)
		slot.mouse_default_cursor_shape = CURSOR_ARROW if slot.disabled else CURSOR_POINTING_HAND
		var focused := not slot.disabled and (slot.is_hovered() or slot.has_focus())
		if marker != null:
			marker.text = "Summon here" if eligible else ("Attack player" if attack_target else lane_name + " lane")
			marker.modulate = Color.WHITE if eligible or attack_target else Color(1, 1, 1, .43)
			marker.add_theme_color_override("font_color", UI.PAPER if focused else (UI.MINT if eligible or attack_target else UI.GOLD))
		elif is_instance_valid(face):
			var ink := UI.GOLD if selected else (UI.MINT if can_guard or eligible or attack_target or focused else Color.TRANSPARENT)
			face.set_outline(ink)
	target_updates.append(update)
	slot.mouse_entered.connect(update)
	slot.mouse_exited.connect(update)
	slot.focus_entered.connect(update)
	slot.focus_exited.connect(update)

func _summon_details(slot: Button, unit: Dictionary, face: BoardCard) -> void:
	slot.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed) \
			or (event is InputEventKey and event.keycode == KEY_I and event.pressed and not event.echo):
			slot.accept_event()
			inspector.inspect(unit.key)
	)
	var feats := Rules.unit_feats(unit)
	var status := "Ready"
	if unit.has("skip_ready"):
		status = "Bound"
	elif face.tapped:
		status = "Tapped"
	elif not unit.ready:
		status = "Summoning" if unit.has("summoning") else "Spent"
	elif unit.get("watchful_spent", false):
		status = "Attacked · Watchful"
	var attack := Rules.unit_attack(unit)
	var numbers := "%d / %d" % [attack, unit.health]
	if unit.get("pack_size", 1) > 1:
		numbers = "%d× · %s" % [unit.pack_size, numbers]
	if not unit.ready and not face.tapped:
		numbers += "  ·  " + status
	var badge := UI.badge(numbers, UI.PAPER if unit.ready else UI.GOLD, TABLE_INK)
	slot.add_child(badge)
	badge.size = badge.get_combined_minimum_size()
	badge.position = Vector2(SUMMON_SLOT.x - badge.size.x - 5.0, SUMMON_SLOT.y - badge.size.y - 2.0)
	if unit.has("weakening"): feats.append("Weakened")
	if unit.has("imperil"): feats.append("Imperiled")
	if unit.key in Catalog.REED_MASKS: feats.append("Reed Crew +%d ATK" % unit.get("crew_attack", 0))
	if unit.has("destructive_curse"): feats.append("Cursed · %d turns" % unit.destructive_curse)
	if unit.has("ward"): feats.append("Barrier · Absorbs %d damage from the next hit" % unit.ward)
	var stats := "%d ATK   %d HP   ·   %s" % [attack, unit.health, status]
	if unit.key == "grave_rat":
		stats += "\n%d of %d Rats in this pack" % [unit.get("pack_size", 1), Catalog.PACK_LIMIT]
	if unit.key == Catalog.CHICKEN:
		stats += "\n%d of %d Chickens in this flock" % [unit.get("pack_size", 1), Catalog.FLOCK_LIMIT]
	var hive_attack: int = unit.get("hive_attack", 0)
	var hive_health: int = unit.get("hive_health", 0)
	if hive_attack > 0 or hive_health > 0:
		stats += "\nHive bonus  +%d ATK / +%d HP" % [hive_attack, hive_health]
	if not feats.is_empty():
		stats += "\n" + Catalog.display_mechanics(" · ".join(feats))
	slot.tooltip_text = "%s\n%s\n%s\nRight-click to inspect" % [Catalog.card_name(unit.key), stats, Catalog.rules_text(unit.key)]
	var gear: Array = unit.get("equipment", [])
	if not gear.is_empty():
		var artifact := UI.picture(UI.art_for_card(gear.back().key), 25, false)
		artifact.position = Vector2(SUMMON_SLOT.x - 34, 13)
		artifact.size = Vector2(28, 25)
		slot.add_child(artifact)
		var names := gear.map(func(item: Dictionary) -> String: return Catalog.card_name(item.key))
		slot.tooltip_text += "\nEquipment · " + " · ".join(names)
		if gear.size() > 1:
			var count := UI.badge(str(gear.size()), UI.PAPER, TABLE_INK)
			count.position = Vector2(SUMMON_SLOT.x - 32, 39)
			count.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(count)

func _summon_face(slot: Button, unit: Variant, enemy: bool, lane: int) -> BoardCard:
	var id := Vector2i(int(enemy), lane)
	var face: BoardCard = summon_faces.get(id)
	var cue: Dictionary = session.view.effect
	var seat: int = 1 - session.local_seat if enemy else session.local_seat
	var strikes: bool = board_effect != session.view.revision and cue.get("kind") == "attack" \
		and cue.seat == seat and cue.lane == lane
	if unit == null:
		if face == null: return null
		if strikes and not cue.get("watchful", false):
			face.retire_after_strike()
		if face.retiring and face.motion.is_running():
			face.reparent(slot, false)
			face.name = "SummonFace"
		else:
			summon_faces.erase(id)
			face.queue_free()
		return null
	if face != null and (face.key != unit.key or face.retiring):
		face.queue_free()
		face = null
	# Older hosts include an attack marker but no persistent tap marker.
	var was_tapped := face != null and face.tapped
	var tapped: bool = not unit.ready and unit.get("tapped", unit.get("attacked", false) or was_tapped)
	if face == null:
		face = BoardCard.new()
		face.name = "SummonFace"
		slot.add_child(face)
		face.place(unit.key, SUMMON_SLOT / 2.0, SUMMON_HEIGHT, tapped)
		summon_faces[id] = face
	else:
		face.reparent(slot, false)
		face.name = "SummonFace"
		face.set_tapped(tapped)
	if strikes and cue.get("singularity_ready", false) and not cue.get("watchful", false):
		face.strike_and_ready()
	return face

func _location_list(parent: Node, side: Dictionary, enemy: bool, actionable: bool) -> void:
	var caption := UI.label("Locations  ·  %d/%d ready" % [side.tapped_towns.count(false), side.towns.size()], 13, UI.GOLD, true)
	parent.add_child(caption)
	var row: LandRow = land_rows.get(enemy)
	if row == null:
		row = LandRow.new()
		row.compact = enemy
		row.name = "OpponentLands" if enemy else "PlayerLands"
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		if enemy:
			row.can_target = func(index: int) -> bool: return _legal_pick("foe_land", index)
			row.target_requested.connect(func(index: int) -> void: _send("play", pick.index, "foe_land", index))
		else:
			row.tap_requested.connect(_land_click)
		row.inspect_requested.connect(inspector.inspect)
		parent.add_child(row)
		land_rows[enemy] = row
	else:
		row.reparent(parent, false)
	row.sync(side, actionable)
	if enemy: target_updates.append(row.update_targets)

func _land_click(index: int) -> void:
	var own: Dictionary = session.view.sides[session.local_seat]
	var colors := Catalog.land_colors(own.towns[index])
	if colors.size() == 1:
		_send("tap_land", index)
		return
	pick = {} if pick.get("kind") == "land_color" and pick.index == index \
		else {"kind": "land_color", "index": index, "colors": colors, "key": own.towns[index]}
	session.message = ""
	_refresh_targeting()

func _field_support(parent: Node, side: Dictionary, enemy: bool, actionable: bool) -> void:
	_equipment_row(parent, side, enemy, actionable)
	var effects := HBoxContainer.new()
	effects.size_flags_horizontal = SIZE_EXPAND_FILL
	effects.alignment = BoxContainer.ALIGNMENT_END
	effects.add_theme_constant_override("separation", 4)
	if not enemy:
		_field_mana_buttons(effects, side, actionable)
	var enchantments: Array = side.get("enchantments", [])
	if not enchantments.is_empty():
		for index in enchantments.size():
			var key: String = enchantments[index]
			var icon := UI.button(Catalog.card_name(key), func() -> void:
				if enemy and _legal_pick("foe_enchantment", index):
					_send("play", pick.index, "foe_enchantment", index)
				else:
					inspector.inspect(key)
			, "card-" + key)
			icon.add_theme_font_size_override("font_size", 12)
			icon.custom_minimum_size = Vector2(155, 28)
			icon.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			icon.tooltip_text = Catalog.rules_text(key)
			icon.name = ("OpponentActive_" if enemy else "Active_") + key
			effects.add_child(icon)
			if enemy:
				target_updates.append(func() -> void:
					icon.theme_type_variation = &"PrimaryButton" if _legal_pick("foe_enchantment", index) else &""
				)
	if effects.get_child_count() == 0:
		effects.free()
		return
	var effects_scroll := ScrollContainer.new()
	effects_scroll.custom_minimum_size.y = 40
	effects_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	effects_scroll.follow_focus = true
	parent.add_child(effects_scroll)
	effects_scroll.add_child(effects)

func _field_mana_buttons(rows: Node, side: Dictionary, actionable: bool) -> void:
	for lane in side.field.size():
		var unit: Variant = side.field[lane]
		if unit == null or unit.key not in Catalog.GREEN_CHANNELERS: continue
		var caption := "Tap %s · %s" % [Catalog.card_name(unit.key), Catalog.LANES[lane]]
		var ready := not Rules.mana_source_color(side, "tap_shaman", lane).is_empty()
		var button := _mana_button(caption, "tap_shaman", lane, "green", actionable and ready)
		button.name = "tap_shaman_%d" % lane
		button.tooltip_text = Catalog.rules_text(unit.key)
		rows.add_child(button)

func _equipment_row(parent: Node, side: Dictionary, enemy: bool, actionable: bool) -> void:
	var gear: Array = side.equipment
	if gear.is_empty(): return
	parent.add_child(UI.label("Artifacts & equipment", 12, UI.GOLD, true))
	var scroll := ScrollContainer.new()
	scroll.name = "OpponentEquipment" if enemy else "PlayerEquipment"
	scroll.custom_minimum_size = Vector2(184, 106)
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var row := UI.row(scroll, 5)
	for index in gear.size():
		var item: Dictionary = gear[index]
		var key: String = item.key
		var location: String = Catalog.LANES[item.lane] if item.lane >= 0 else "Unattached"
		var caption := "%s · %s" % [Catalog.card_name(key), location]
		if key == Catalog.CONDUIT: caption = "%s · Leyline Conduit" % str(item.color).capitalize()
		var slot := VBoxContainer.new()
		slot.add_theme_constant_override("separation", 2)
		row.add_child(slot)
		var button := CardTile.new()
		button.configure(key, 48, false, true)
		button.inspect_requested.connect(inspector.inspect)
		button.preview_requested.connect(inspector.preview_on)
		button.pressed.connect(func() -> void:
			if enemy and _legal_pick("foe_equipment", index):
				_send("play", pick.index, "foe_equipment", index)
			elif not enemy and actionable and session.view.get("decision", {}).is_empty() and Catalog.is_equipment(key):
				_pick_equipment(side, index)
			else:
				inspector.inspect(key)
		)
		button.name = ("FoeEquipment_" if enemy else "Equip_") + str(index)
		button.tooltip_text = "%s\n%s\nRight-click to inspect" % [caption, Catalog.rules_text(key)]
		var infusions: Array = item.get("fire_infusions", [])
		if not infusions.is_empty():
			button.tooltip_text += "\n" + " · ".join(infusions.map(Catalog.card_name))
		target_updates.append(func() -> void:
			var selected: bool = pick.get("kind") == "equipment" and pick.get("index") == index
			button.set_selected((enemy and _legal_pick("foe_equipment", index)) or (not enemy and selected))
		)
		slot.add_child(button)
		if key in ["focusing_stone", Catalog.CONDUIT] and not enemy:
			var action := "tap_conduit" if key == Catalog.CONDUIT else "tap_stone"
			var ready := not Rules.mana_source_color(side, action, index).is_empty()
			var amount := 2 if key == Catalog.CONDUIT else 1
			var tap := UI.button("+%d mana" % amount if ready else "Spent", _send.bind(action, index))
			tap.name = "%s_%d" % [action, index]
			tap.disabled = not actionable or not ready
			tap.tooltip_text = Catalog.rules_text(key)
			tap.add_theme_font_size_override("font_size", 11)
			tap.custom_minimum_size.y = 24
			slot.add_child(tap)

func _pick_equipment(side: Dictionary, index: int) -> void:
	if pick.get("kind") == "equipment" and pick.get("index") == index:
		pick.clear()
		session.message = ""
	else:
		session.message = Rules.equip_reason(side, index)
		pick.clear()
		if session.message.is_empty():
			pick = {"kind": "equipment", "key": side.equipment[index].key, "index": index}
	_refresh_targeting()

func _mana_button(caption: String, action: String, index: int, color: String, enabled: bool) -> Button:
	var button := UI.button(caption, _send.bind(action, index), "icon-" + color)
	button.custom_minimum_size = Vector2(164, 28)
	button.add_theme_font_size_override("font_size", 12)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.disabled = not enabled
	return button

func _action_status(snapshot: Dictionary, actionable: bool) -> String:
	if not session.message.is_empty():
		return session.message
	if snapshot.winner >= 0:
		return reward_message if not reward_message.is_empty() else snapshot.reason
	var decision: Dictionary = snapshot.get("decision", {})
	if decision.get("seat", -1) == session.local_seat:
		match decision.kind:
			"intercept": return "Select up to two friendly blockers, then confirm."
			"foresee", "sift": return "Choose where this card goes."
			"reaction":
				if pick.get("kind") == "card": return "Choose a highlighted target for your Reaction."
				return "Tap mana and play a Reaction, or pass."
	if not actionable:
		return "Waiting for the opposing player."
	match pick.get("kind"):
		"attack":
			return "Choose the opposing player or the space across this lane to declare the attack."
		"card":
			if pick.key in Catalog.FIRE_INFUSIONS: return "Choose a highlighted Sword of Lost Light bearer."
			if pick.key == "nullify_creature_magic": return "Choose a highlighted enchantment by the opposing hero."
			if pick.key == "nullify_item_magic": return "Choose a highlighted opposing artifact."
			if pick.key == "grave_rat": return "Choose an open position or reinforce a highlighted Grave Rat pack."
			return "Choose a highlighted target for %s." % Catalog.card_name(pick.key)
		"equipment": return "Choose a summon to fit with %s." % Catalog.card_name(pick.key)
		"tune": return "Tune the Conduit."
		"land_color": return "Choose one mana color for %s." % Catalog.card_name(pick.key)
		_: return "Tap a location for mana, play a card, or attack."

func _hand_click(index: int) -> void:
	if not _may_play(): return
	var own: Dictionary = session.view.sides[session.local_seat]
	var foe: Dictionary = session.view.sides[1 - session.local_seat]
	var key: String = own.hand[index]
	if session.view.get("decision", {}).get("kind") == "reaction" and key not in Catalog.Tactics.REACTIONS: return
	if key == Catalog.Tactics.DISPEL and not _has_opposing_spell(): return
	var error := Rules.card_reason(own, key, foe)
	if error != "":
		session.message = error
		_refresh_targeting()
		return
	session.message = ""
	if pick.get("kind") in ["card", "tune"] and pick.get("index", -1) == index:
		pick.clear()
		_refresh_targeting()
		return
	if key == Catalog.CONDUIT:
		pick = {"kind": "tune", "key": key, "index": index}
		_refresh_targeting()
	elif Rules.plays_without_target(key):
		_send("play", index)
	else:
		pick = {"kind": "card", "key": key, "index": index}
		_refresh_targeting()

func _lane_click(own: Dictionary, _foe: Dictionary, lane: int, enemy: bool) -> void:
	if not enemy and _can_guard(lane):
		_send("guard", -1, "own", lane)
		return
	if not _may_play(): return
	var zone := "foe" if enemy else "own"
	if _legal_pick(zone, lane):
		_send("equip" if pick.get("kind") == "equipment" else "play", pick.index, zone, lane)
	elif enemy and pick.get("kind") == "attack" and pick.get("lane") == lane:
		_send("attack", -1, "none", lane)
	elif not enemy and session.view.get("decision", {}).is_empty() and Rules.can_attack(own.field[lane]):
		if pick.get("kind") == "attack" and pick.get("lane") == lane:
			pick.clear()
		else:
			pick = {"kind": "attack", "lane": lane}
		session.message = ""
		_refresh_targeting()

func _legal_pick(zone: String, lane: int) -> bool:
	if not _may_play(): return false
	if pick.get("kind") == "equipment":
		return session.view.get("decision", {}).is_empty() and zone == "own" and lane >= 0 \
			and Rules.equip_reason(session.view.sides[session.local_seat], pick.index, lane).is_empty()
	if pick.get("kind") != "card":
		return false
	if zone == "spell":
		return pick.key == Catalog.Tactics.DISPEL and session.view.chain.any(func(spell: Dictionary) -> bool:
			return spell.id == lane and spell.seat != session.local_seat)
	return Rules.target_is_legal(session.view.sides[session.local_seat],
		session.view.sides[1 - session.local_seat], pick.key, zone, lane)

func _attack_hits_player() -> bool:
	if pick.get("kind") != "attack": return false
	if session.view.get("tactics", false): return true
	var lane: int = pick.lane
	var attacker: Variant = session.view.sides[session.local_seat].field[lane]
	return attacker != null and Rules.lane_blocker(attacker, session.view.sides[1 - session.local_seat].field[lane]) == null

func _pick_opponent() -> void:
	if _legal_pick("face", -1):
		_send("play", pick.index, "face")
	elif _attack_hits_player():
		_send("attack", -1, "none", pick.lane)

func _send(action: String, index := -1, zone := "none", lane := -1) -> void:
	pick.clear()
	_refresh_targeting()
	session.request(action, index, zone, lane)
