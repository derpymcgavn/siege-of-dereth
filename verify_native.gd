extends SceneTree

const Catalog := preload("res://catalog.gd")
const Rules := preload("res://match_rules.gd")
const Session := preload("res://session.gd")
const Main := preload("res://Main.tscn")
const DeckStore := preload("res://deck_store.gd")
const Face := preload("res://card_face.gd")
const Arena := preload("res://arena.gd")
const Graphics := preload("res://graphics_settings.gd")
const Progression := preload("res://progression.gd")
const Battlefields := preload("res://battlefields.gd")

var failed := false
var args := OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	match args[0]:
		"host": await network("host", int(args[1]))
		"guest": await network("guest", int(args[1]))
		"tactics_host", "tactics_guest": await tactical_network(args[0] == "tactics_host", int(args[1]))
		"tactics_relay_host", "tactics_relay_guest": await tactical_network(args[0] == "tactics_relay_host", 0, args[1])
		"relay_host": await network("host", 0, args[1])
		"relay_guest": await network("guest", 0, args[1])
		"ui": await ui()
		"legacy": _test_legacy_deck()
		"arena": await arena_preview()
		"legends": await legend_preview()
		"frames": await frame_preview()
		"roomshots": await room_screenshots()
		"menhirs": await menhir_screenshots()
		"factions": await faction_screenshots()
		"oswald": await oswald_screenshot()
		"void": await void_screenshots()
		"lands": await land_animations()
		"table": await battle_table()
		"frontier": await frontier_preview()
		"chronicle": await chronicle_preview()
		"mechanics": await battle_mechanics_preview()
		"life_gain": await life_gain_preview()
		"alchemy": await alchemy_preview()
		"graphics": await graphics_settings_preview()
		"graphics_restart": await graphics_restart()
		"defeat": await defeat_preview()
		"campaign": await campaign()
		"campaign_shots", "brick_shot": await campaign_shots()
		"hive": await hive_preview()
		"queen": await queen_story_preview()
		"graveyard": await graveyard_preview()
		"constructs": await construct_preview()
		"equipment": await equipment_preview()
		"leyline": await leyline_preview()
		"flock": await flock_preview()
		"winter": await winter_preview()
		"winter_loot": await winter_loot_preview()
		"lost_light": await lost_light_preview()
		"mosswarts": await mosswart_preview()
		_: _test_rules()
	quit(1 if failed else 0)

func check(condition: bool, title: String) -> bool:
	if not condition:
		printerr("FAILED: " + title)
		failed = true
	return condition

func defeat_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	main._start_chapter(0)
	var session = main.session
	var arena = main.arena
	var loser: Node3D = arena.leaders[1]
	var animator := loser.get_node("Model/AnimationPlayer") as AnimationPlayer
	var opening := loser.position
	session.game.sides[0].hand = ["force"]
	session.game.sides[0].mana.blue = 1
	session.game.sides[1].health = 2
	session._publish()
	session.request("play", 0, "face")
	check(session.view.winner == 0 and arena.defeated_seat == 1, "the losing champion gets the defeat sequence")
	if not check(await until(func() -> bool: return animator.current_animation == "defeat/cry"), "Gaerlan plays the native cry emote"): return
	check(animator.get_animation("defeat/cry").get_meta("dat_command") == "M003D_007F", "the emote is the DAT Cry command")
	var native_cries: Dictionary = arena.defeat_cues.get_meta("voices")
	for chapter: Array in Progression.CHAPTERS:
		var key: String = Arena.ACTORS.get(chapter[0], chapter[0])
		check(arena.defeat_cues.has_animation(key + "_gait") and native_cries.get(key) is AudioStreamWAV,
			"native voice and retreat motion for " + key)
	if DisplayServer.get_name() != "headless":
		check(arena.voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.stream == native_cries.gaerlan),
			"Gaerlan’s DAT vocal reaches the battlefield audio player")
	var reaction: Tween = arena.defeat_motion
	session._publish()
	check(arena.defeat_motion == reaction and loser.position.is_equal_approx(opening), "resync does not repeat the cry or start the run early")
	if not check(await until(func() -> bool: return animator.current_animation == "defeat/gait"), "the cry is followed by a running animation"): return
	await create_timer(.40).timeout
	check(loser.position.x > opening.x + .22 and arena.scene_label.text == "Gaerlan flees", "the losing model moves away from the duel")
	if not check(await until(func() -> bool: return not loser.visible), "the loser exits the arena"): return
	check(arena.leaders[0].visible and "wins the duel" in arena.scene_label.text, "the winner stays on the field")
	main._start_chapter(0)
	check(main.arena == arena and loser.visible and loser.position.is_equal_approx(opening) and arena.defeated_seat == -1,
		"a replay resets the same arena and champion")
	session.solo(main.store.current(), Progression.opponent("aerbax_legend"), "obsidian_menhir", "aerbax_legend")
	var virindi = main.arena
	var aerial_loser: Node3D = virindi.leaders[1]
	var aerial_animator := aerial_loser.get_node("Model/AnimationPlayer") as AnimationPlayer
	session.game.sides[1].deck.clear()
	session.request("end")
	if not check(await until(func() -> bool: return aerial_animator.current_animation == "defeat/gait"), "Aerbax reacts and flees on a deck-out win"): return
	check(not aerial_animator.has_animation("defeat/cry"), "Aerbax uses the nonhuman defeat reaction and his native voice")
	session.solo(main.store.current(), Progression.opponent("aerbax_legend"), "obsidian_menhir", "aerbax_legend")
	await create_timer(.30).timeout
	check(aerial_loser.visible and virindi.defeated_seat == -1
		and aerial_loser.position.is_equal_approx(virindi._location(1, -1)), "restarting during a retreat cancels the old animation")
	if not failed: print("PASS native defeat cry, voice, retreat, alternate battlefield and replay reset")

func _grant_test_collection(main: Node) -> void:
	for key: String in Catalog.CARDS:
		main.store.collection.owned[key] = Catalog.DECK_SIZE

func campaign() -> void:
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var collection = main.store.collection
	check(main.store.decks.size() == 1 and main.store.can_play(main.store.current()), "one playable 60-card starter deck")
	check(collection.count("baelzharon_legend") == 0 and not main.store.can_play(Catalog.recipe("Hopeslayer’s Sending")),
		"unowned cards and unearned presets cannot be played")
	for entry: Array in Progression.CHAPTERS:
		var card: String = entry[0]
		var recipe := Progression.opponent(card)
		check(Catalog.valid_deck(recipe) and card in recipe.cards and Battlefields.MAPS.has(entry[2]),
			"story deck and location for " + card)
		var actor: String = Arena.ACTORS.get(card, card)
		check(ResourceLoader.exists("res://assets/arena/%s.res" % actor), "DAT story champion " + actor)
	main.find_child("StoryNavigation", true, false).pressed.emit()
	check(main.find_child("Chapter_elysa_legend", true, false).disabled, "story starts with just the first chapter unlocked")
	main.find_child("ChallengeStory", true, false).pressed.emit()
	var session = main.session
	check(session.story_opponent == "gaerlan_legend" and session.view.sides[1].avatar == "gaerlan_legend",
		"story launches with the opponent’s model and deck")
	session.game.sides[0].hand = ["force"]
	session.game.sides[0].mana.blue = 1
	session.game.sides[1].health = 2
	session._publish()
	session.request("play", 0, "face")
	session._publish()
	check(collection.cleared == ["gaerlan_legend"] and collection.count("gaerlan_legend") == 1
		and collection.packs.size() == 2 and collection.rewarded.size() == 1,
		"first story win grants one signature and two boosters once")
	main._leave_match()
	check(not main.find_child("Chapter_elysa_legend", true, false).disabled
		and main.find_child("Chapter_thorsten_legend", true, false).disabled, "only the next opponent unlocks")
	var previous_total: int = collection.owned.values().reduce(func(total: int, amount: int) -> int: return total + amount, 0)
	main.find_child("OpenBooster", true, false).pressed.emit()
	check(collection.packs.size() == 1 and collection.owned.values().reduce(func(total: int, amount: int) -> int: return total + amount, 0) == previous_total + 5,
		"opening one booster reveals and credits exactly five cards")
	var restored := Progression.new()
	restored.restore([])
	check(restored.owned == collection.owned and restored.packs == collection.packs and restored.cleared == collection.cleared,
		"collection progress round-trips")
	check("1 booster" in collection.reward("second-match", "gaerlan_legend", false)
		and collection.count("gaerlan_legend") == restored.count("gaerlan_legend"), "a replay gives a booster without repeating the first-clear unlock")
	main.find_child("ChallengeStory", true, false).pressed.emit()
	check(session.story_opponent == "elysa_legend" and main.arena.battlefield == "holtburg_menhir",
		"next chapter loads its own playable field")
	for key: String in Battlefields.MAPS:
		session.solo(main.store.current(), Catalog.starter("Gaerlan"), key)
		await process_frame
		var arena = main.arena
		if not check(arena.lit and arena.leaders.size() == 2, "native scenery and champions loaded at " + key): continue
		if key == Battlefields.ROYAL_HIVE:
			check(arena.landscape.get_meta("dat_cell", "") == Battlefields.ROYAL_HIVE_CELL
				and is_equal_approx(arena.leaders[0].position.y, Battlefields.ROYAL_HIVE_FLOOR + .05), "fighters are on the Royal Hive floor")
		elif key == Battlefields.LOST_LIGHT:
			check(arena.landscape.get_meta("dat_cell", "") == Battlefields.LOST_LIGHT_CELL
				and is_equal_approx(arena.leaders[0].position.y, Battlefields.LOST_LIGHT_FLOOR + .05), "fighters are on the Guardian's chamber floor")
		else:
			check(arena.landscape.get_meta("landblocks").size() >= 9
				and arena.leaders[0].position.y > -15 and arena.leaders[1].position.y > -15, "fighters are on native terrain at " + key)
	_test_mosswart_rewards()
	if not failed: print("PASS 24 story lineups, five-card boosters, Reed Masks rewards, saved progress and 11 native battlefields")

func _test_mosswart_rewards() -> void:
	var profile := Progression.new()
	profile.save_path = "user://mosswart-rewards-%d.json" % OS.get_process_id()
	var mucker_index := Progression.CHAPTERS.find(Progression.chapter(Catalog.MUCKER))
	var bragara_index := Progression.CHAPTERS.find(Progression.chapter(Catalog.BRAGARA))
	check(not profile.available(mucker_index) and not profile.available(bragara_index), "both Mosswart battles begin locked")
	profile.cleared.append("elysa_legend")
	check(profile.available(mucker_index) and not profile.available(bragara_index), "Elysa unlocks the Ice Tachi quest")
	check("Ice Tachi" in profile.reward("mucker-win", Catalog.MUCKER, false)
		and profile.count(Catalog.ICE_TACHI) == 1 and profile.available(bragara_index), "the Mucker awards Ice Tachi and unlocks Bragara")
	profile.packs.clear()
	check(not profile.reward("bragara-win", Catalog.BRAGARA, false).is_empty()
		and profile.packs == [Catalog.BRAGARA, Catalog.BRAGARA], "Bragara grants two Reed Masks packs")
	for _pack in 2:
		var cards := profile.open_pack()
		check(cards.size() == 5 and cards.slice(0, 3).all(func(key: String) -> bool: return key in Catalog.REED_MASKS),
			"each Reed Masks pack contains three crew cards")
	check(Catalog.REED_MASKS.all(func(key: String) -> bool: return profile.count(key) > 0), "the two packs collect all four roles")
	DirAccess.remove_absolute(profile.save_path)

func campaign_shots() -> void:
	var bridge_only := args[0] == "brick_shot"
	root.size = Vector2i(1360, 954)
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	if not bridge_only:
		main._open_story()
		await _campaign_shot(frame, "Siege-of-Dereth-Story-2K")
	main._start_chapter(0)
	var session = main.session
	var own: Dictionary = session.game.sides[0]
	var foe: Dictionary = session.game.sides[1]
	own.field = [_test_unit("guard", 2, 4), _test_unit("archer", 2, 3), _test_unit("scout", 3, 2)]
	foe.field = [_test_unit("frost", 3, 4), _test_unit("earth", 5, 4), _test_unit("cinder", 2, 4)]
	own.hand = ["lin", "force", "glenden", "cragstone_axe", "rally"]
	own.mana.blue = 1
	session._publish()
	await create_timer(.5).timeout
	session.request("play", 1, "face")
	await create_timer(.81).timeout
	if bridge_only:
		await _campaign_shot(frame, "Siege-of-Dereth-Brick-and-Obsidian-2K")
		if not failed: print("PASS native 2560 × 1440 bridge and readable cards capture")
		return
	await _campaign_shot(frame, "Siege-of-Dereth-Obsidian-Span-2K")
	session.solo(main.store.current(), Progression.opponent("oswald_legend"), "tufa_menhir", "oswald_legend")
	await _campaign_shot(frame, "Siege-of-Dereth-Tufa-2K")
	session.solo(main.store.current(), Progression.opponent("elysa_legend"), "holtburg_menhir", "elysa_legend")
	await _campaign_shot(frame, "Siege-of-Dereth-Holtburg-2K")
	if not failed: print("PASS four native 2560 × 1440 captures")

func _campaign_shot(frame: SubViewport, name_text: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := frame.get_texture().get_image()
	check(image.get_size() == Vector2i(2560, 1440) and image.save_png(args[1].path_join(name_text + ".png")) == OK,
		"capture native 2560 × 1440 " + name_text)

func queen_story_preview() -> void:
	root.size = Vector2i(1360, 954)
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	var profile = main.store.collection
	var queen := Catalog.OLTHOI_QUEEN_CARD
	var chapter := Progression.chapter(queen)
	var index := Progression.CHAPTERS.find(chapter)
	check(not profile.available(index), "the Royal Hive is locked on a new profile")
	profile.cleared.assign(["gaerlan_legend", "elysa_legend", "thorsten_legend"])
	var oswald := Progression.CHAPTERS.find(Progression.chapter("oswald_legend"))
	check(profile.available(index) and profile.available(oswald), "Cragstone unlocks the Queen and the existing Oswald chapter")
	main.find_child("StoryNavigation", true, false).pressed.emit()
	main.find_child("Chapter_" + queen, true, false).pressed.emit()
	await _campaign_shot(frame, "Siege-of-Dereth-Queen-Story")
	main.find_child("ChallengeStory", true, false).pressed.emit()
	var connection = main.session
	var arena = main.arena
	if not check(connection.story_opponent == queen and arena.lit and arena.battlefield == Battlefields.ROYAL_HIVE,
		"the story opens the Royal Hive with the Queen"): return
	var room: Node3D = arena.landscape
	var leader: Node3D = arena.leaders[1].get_node("Model")
	var motion := leader.get_node("AnimationPlayer") as AnimationPlayer
	check(room.get_meta("dat_cells").has(Battlefields.ROYAL_HIVE_CELL) and room.get_node("Cells").get_child_count() > 2
		and room.get_node("Scenery").get_child_count() > 0 and room.get_node("DATLights").get_child_count() > 0,
		"the live stage uses DAT chamber surfaces, scenery, and original light positions")
	check(arena.leader_keys[1] == queen and motion.has_animation("attack") and motion.current_animation == "idle",
		"the opponent uses the native Queen rig and animation library")
	var game: RefCounted = connection.game
	var foe: Dictionary = game.sides[1]
	var deck := Progression.opponent(queen)
	var contents: Array = foe.hand + foe.deck
	var expected: Array = deck.cards.duplicate()
	contents.sort()
	expected.sort()
	check(contents == expected and expected.count(queen) == 3 and foe.hand == Rules.QUEEN_OPENING,
		"the boss uses her 60-card recipe with the guided brood opening")
	check(deck.cards != Catalog.recipe(Catalog.OLTHOI_DECK).cards, "the Queen plays her own deck")
	for key in ["dryreach", "glenden"]:
		foe.deck.erase(key)
		foe.deck.push_front(key)
	var own: Dictionary = game.sides[0]
	own.hand = ["guard", "force", "lin", "cragstone_axe"]
	own.mana = {"green": 1, "blue": 1, "red": 0, "violet": 0}
	connection._publish()
	connection.request("play", 0, "own", 1)
	connection.request("end")
	if not check(await until(func() -> bool: return connection.view.turn == 0 and connection.view.round == 2),
		"the Queen completes her guided first turn"): return
	check(foe.field.any(func(unit: Variant) -> bool: return unit != null and unit.key in Catalog.OLTHOI_HIVE),
		"the boss AI opens with an Olthoi")
	connection.request("end")
	if not check(await until(func() -> bool: return connection.view.turn == 0 and connection.view.round == 3),
		"the Queen completes her second turn"): return
	check(foe.field.filter(func(unit: Variant) -> bool: return unit != null and unit.key in Catalog.OLTHOI_HIVE).size() >= 2,
		"the boss AI develops a hive across multiple lanes")
	await _campaign_shot(frame, "Siege-of-Dereth-Royal-Hive-2K")
	main.find_child("CameraMode", true, false).pressed.emit()
	await create_timer(.75).timeout
	check(arena.wide_camera and arena._screen_position(arena.leaders[1].position + Vector3.UP).is_finite(),
		"the indoor wide camera settles with a projected Queen")
	await _campaign_shot(frame, "Siege-of-Dereth-Royal-Hive-Wide-2K")
	own.hand = ["force"]
	own.mana.blue = 1
	foe.health = 2
	connection._publish()
	connection.request("play", 0, "face")
	check(connection.view.winner == 0 and queen in profile.cleared and profile.count(queen) == 1
		and profile.packs == [queen, queen], "winning unlocks the Queen and two themed boosters")
	var revealed: Array[String] = profile.open_pack()
	var theme := Progression.counts_for(deck)
	check(revealed.size() == Progression.PACK_SIZE and revealed.slice(0, 3).all(func(key: String) -> bool: return key in theme),
		"the Queen's booster draws from her story deck")
	if not failed: print("PASS Royal Hive story unlock, native chamber, authentic Queen, boss AI, cameras, and themed rewards")

func hive_preview() -> void:
	root.size = Vector2i(1360, 954)
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	var owned: Dictionary = main.store.collection.owned.duplicate()
	var saved: Array = main.store.decks.duplicate(true)
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	main.find_child("PreviewPresets", true, false).pressed.emit()
	var preview := main.find_child("PresetPreview", true, false)
	var choice := preview.find_child("PresetChoice", true, false) as OptionButton
	choice.select(Catalog.preset_names().find(Catalog.OLTHOI_DECK))
	choice.item_selected.emit(choice.selected)
	var try_brood := preview.find_child("TryPresetDeck", true, false) as Button
	check(try_brood.visible and preview.find_child("AddPreviewDeck", true, false).disabled
		and choice.focus_next == try_brood.get_path(), "unowned brood is available for keyboard-accessible practice")
	await _campaign_shot(frame, "Siege-of-Dereth-Olthoi-Deck")
	try_brood.pressed.emit()
	await process_frame
	var session = main.session
	if not check(session.mode == "solo" and session.story_opponent.is_empty(), "try deck starts a practice duel"): return
	var own: Dictionary = session.game.sides[0]
	var played_cards: Array = own.hand + own.deck
	var recipe := Catalog.recipe(Catalog.OLTHOI_DECK)
	var expected: Array = recipe.cards.duplicate()
	played_cards.sort()
	expected.sort()
	check(played_cards == expected and own.towns == [recipe.home] and owned == main.store.collection.owned and saved == main.store.decks,
		"the brood plays without changing the saved collection")
	own.hand = ["olthoi_worker", "olthoi_warrior", "olthoi_needler", "adolescent_olthoi_brood_matron", "young_olthoi_queen"]
	own.mana.green = 6
	session._publish()
	session.request("play", 0, "own", 0)
	session.request("play", 0, "own", 1)
	session.request("play", 0, "own", 2)
	check(session.view.effect.get("hive_lanes", []) == [0, 1, 2], "the public snapshot publishes the hive animation")
	check(session.view.sides[0].field[0].ready and session.view.sides[0].field[0].hive_venom == 1,
		"the practice board shows a ready worker with the shared poison bonus")
	await create_timer(.7).timeout
	await _campaign_shot(frame, "Siege-of-Dereth-Olthoi-Hive-2K")
	if not failed: print("PASS unowned Olthoi deck practice, shared stats and live 2K tabletop")

func graveyard_preview() -> void:
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	main.find_child("PreviewPresets", true, false).pressed.emit()
	var preview := main.find_child("PresetPreview", true, false)
	var menu := preview.find_child("PresetChoice", true, false) as OptionButton
	menu.select(Catalog.preset_names().find(Catalog.GRAVE_RAT_DECK))
	menu.item_selected.emit(menu.selected)
	var try_deck := preview.find_child("TryPresetDeck", true, false) as Button
	check(try_deck.visible and preview.find_child("AddPreviewDeck", true, false).disabled,
		"the rat deck can be tried before unlocking its cards")
	try_deck.pressed.emit()
	var session = main.session
	if not check(session.mode == "solo" and main.solo_trial == Catalog.GRAVE_RAT_DECK, "preset starts the rat practice duel"): return
	var own: Dictionary = session.game.sides[0]
	check(own.hand.count("grave_rat") + own.deck.count("grave_rat") == 18, "practice uses all 18 Rat copies")
	own.mana.violet = 14
	own.hand = ["grave_rat", "grave_rat", "grave_rat", "grave_rat", "dericost_tome", "rytherans_apprentice"]
	own.deck = ["dereth_graveyard", "skeleton_bone_knight", "nether_bolt", "grave_rat"]
	session._publish()
	for _rat in 4: session.request("play", 0, "own", 0)
	session.request("play", 0)
	session.request("equip", 0, "own", 0)
	session.request("play", 0, "own", 1)
	check(session.view.effect.get("raised_lane", -1) == 2 and session.view.sides[0].field[2].key == "skeleton_bone_knight",
		"the Apprentice raises a milled Undead after the last lane resolves")
	var pack: Node3D = main.arena.units[Vector2i(0, 0)].get_node("Pack")
	var body := pack.get_child(0).get_node("AnimationPlayer") as AnimationPlayer
	check(pack.get_child_count() == 3 and body.has_animation("attack") and body.is_playing(),
		"the additional rats are separate live DAT rigs")
	await create_timer(.53).timeout
	await _campaign_shot(frame, "Siege-of-Dereth-Rats-of-the-Graveyard-2K")
	if not failed: print("PASS Rat practice preset, native pack animation, mill and live reanimation")

func construct_preview() -> void:
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	for name_text in [Catalog.FOUNDRY_DECK, Catalog.ARSENAL_DECK]:
		main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
		main.find_child("PreviewPresets", true, false).pressed.emit()
		var preview := main.find_child("PresetPreview", true, false)
		var menu := preview.find_child("PresetChoice", true, false) as OptionButton
		menu.select(Catalog.preset_names().find(name_text))
		menu.item_selected.emit(menu.selected)
		var trial := preview.find_child("TryPresetDeck", true, false) as Button
		check(trial.visible and preview.find_child("AddPreviewDeck", true, false).disabled, "practice ignores collection locks for " + name_text)
		await _campaign_shot(frame, "Siege-of-Dereth-" + name_text.replace(" ", "-"))
		trial.pressed.emit()
		if not check(main.session.mode == "solo" and main.solo_trial == name_text, "starts the matching practice duel"): return
		var own: Dictionary = main.session.game.sides[0]
		var contents: Array = own.hand + own.deck
		contents.sort()
		var expected: Array = Catalog.recipe(name_text).cards
		expected.sort()
		check(contents == expected, "all 60 cards load for " + name_text)
		if name_text == Catalog.FOUNDRY_DECK:
			main._leave_match()
			await process_frame
	var session = main.session
	var own: Dictionary = session.game.sides[0]
	var foe: Dictionary = session.game.sides[1]
	foe.field = [_test_unit("cinder", 2, 3), _test_unit("earth", 3, 4), _test_unit("frost", 3, 4)]
	own.hand = ["iron_blade_trooper", "aetherium_power_core", "copper_cog_guardian", "singularity_staff", "kierien_watcher"]
	own.mana.blue = 17
	session._publish()
	session.request("play", 0, "own", 0)
	session.request("play", 0)
	session.request("equip", 0, "own", 0)
	session.request("play", 0, "own", 1)
	session.request("play", 0)
	session.request("equip", 1, "own", 1)
	session.request("play", 0, "own", 2)
	check(session.view.effect.get("bound_lanes", []) == [0, 1] and session.view.sides[0].field[0].ward == 2, "the live board shows ward and lockdown")
	for lane in 3:
		var knight: Node3D = main.arena.units[Vector2i(0, lane)].get_node("Model")
		var animator := knight.get_node("AnimationPlayer") as AnimationPlayer
		check(knight.get_meta("gear") == ([41244] if lane == 2 else [41240])
			and animator.has_animation("attack"), "Gear Knight has one native blade and its attack clip")
	await create_timer(.26).timeout
	await _campaign_shot(frame, "Siege-of-Dereth-Aetherium-Lockdown-2K")
	if not failed: print("PASS both artifact practice decks, native Gear Knights, ward and Aetherium Lockdown")

func equipment_preview() -> void:
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	main._solo(Catalog.FOUNDRY_DECK)
	var connection = main.session
	var own: Dictionary = connection.game.sides[0]
	own.field[0] = _test_unit("sandstone_golem", 2, 3)
	own.field[1] = _test_unit("obsidian_golem", 4, 4)
	own.hand = ["atlan_sword", "singularity_axe", "quiddity_orb"]
	own.mana = {"green": 0, "blue": 3, "red": 8, "violet": 0}
	connection._publish()
	for _piece in 3:
		main.find_child("Hand_0", true, false).pressed.emit()
		await process_frame
	check(own.equipment.size() == 3 and own.equipment.all(func(item: Dictionary) -> bool: return item.lane == -1),
		"playing from hand sends the gear to the row unattached")
	for index in 2:
		main.find_child("Equip_%d" % index, true, false).pressed.emit()
		main.find_child("OwnLane_1", true, false).pressed.emit()
		await process_frame
	check(own.field[1].equipment.size() == 2 and Rules.unit_attack(own.field[1]) == 8, "the UI stacks sword and axe on one golem")
	main.find_child("Equip_0", true, false).pressed.emit()
	var destination := main.find_child("OwnLane_0", true, false) as Button
	check(not destination.disabled, "the other golem is eligible for a transfer")
	await _campaign_shot(frame, "Siege-of-Dereth-Equipment-2K")
	destination.pressed.emit()
	await process_frame
	check(own.equipment[0].lane == 0 and own.field[0].equipment.size() == 1 and own.field[1].equipment.size() == 1,
		"the tabletop transfers only the selected piece")
	if not failed: print("PASS public Equipment row, attach, stack and move through the normal UI")

func leyline_preview() -> void:
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	main.find_child("PreviewPresets", true, false).pressed.emit()
	var preview := main.find_child("PresetPreview", true, false)
	var choice := preview.find_child("PresetChoice", true, false) as OptionButton
	choice.select(Catalog.preset_names().find(Catalog.KNATH_DECK))
	choice.item_selected.emit(choice.selected)
	var trial := preview.find_child("TryPresetDeck", true, false) as Button
	if not check(trial.visible and trial.text == "Try leyline deck", "K’nath deck practice is available"): return
	trial.pressed.emit()
	await process_frame
	var session = main.session
	var own: Dictionary = session.game.sides[0]
	check(own.hand.count(Catalog.CONDUIT) + own.deck.count(Catalog.CONDUIT) == 4, "the K’nath trial includes four Conduits")
	own.hand = [Catalog.CONDUIT, "knath_shard", "knath_mother"]
	own.mana.red = 3
	session._publish()
	await process_frame
	main.find_child("Hand_0", true, false).pressed.emit()
	var tuning := main.find_child("Tune_blue", true, false) as Button
	check(tuning.is_visible_in_tree() and own.equipment.is_empty(), "casting lets the player choose the color first")
	tuning.pressed.emit()
	await process_frame
	var source := main.find_child("tap_conduit_0", true, false) as Button
	check(own.mana.red == 0 and own.equipment[0].color == "blue" and source.text == "+2 mana", "Conduit spends generic mana and displays its tuned color")
	source.pressed.emit()
	await process_frame
	check(main.find_child("tap_conduit_0", true, false).disabled and own.mana.blue == 2, "the UI channels two blue and exhausts the Conduit")
	main.find_child("Hand_0", true, false).pressed.emit()
	main.find_child("OwnLane_1", true, false).pressed.emit()
	check(Rules.unit_attack(own.field[1]) == 3 and main.find_child("OwnLane_1", true, false).tooltip_text.contains("Airborne"),
		"the later K’nath gets +1 attack and the new keyword")
	await create_timer(.24).timeout
	await _campaign_shot(frame, "Siege-of-Dereth-Knath-Leyline-2K")
	if not failed: print("PASS K’nath preset, color selection, channeling, and renamed card tooltips")

func graphics_settings_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	main.session.solo(Catalog.starter("Elysa"), Catalog.starter("Gaerlan"))
	await process_frame
	await process_frame
	var arena = main.arena
	var native_area: Vector2 = arena.holder.size * root.get_stretch_transform().get_scale().abs()
	check(arena.viewport.size == Graphics.render_size(native_area, Graphics.defaults().render_scale), "the battle starts at the default render scale")
	var target: Vector3 = arena._location(1, -1) + Vector3.UP
	var placement: Vector2 = arena._screen_position(target)
	(main.find_child("GraphicsButton", true, false) as Button).pressed.emit()
	await process_frame
	var dialog := main.get_node("GraphicsSettings") as ConfirmationDialog
	check(dialog.visible, "Graphics opens from the duel")
	var scale_picker := dialog.find_child("RenderScale", true, false) as OptionButton
	var aa_picker := dialog.find_child("MultisampleAA", true, false) as OptionButton
	var reflection_picker := dialog.find_child("WaterReflections", true, false) as OptionButton
	var ray_toggle := dialog.find_child("RayTracing", true, false) as CheckButton
	var mode_picker := dialog.find_child("DisplayMode", true, false) as OptionButton
	var resolution_picker := dialog.find_child("WindowResolution", true, false) as OptionButton
	check(reflection_picker.disabled != Graphics.uses_forward_plus() and ray_toggle.disabled != Graphics.uses_forward_plus(),
		"renderer-specific controls accurately reflect the active renderer")
	if DisplayServer.get_name() != "headless":
		check(resolution_picker.item_count > 1, "the current monitor offers supported window resolutions")
		mode_picker.select(1)
		mode_picker.item_selected.emit(1)
		check(resolution_picker.disabled, "fullscreen uses the display’s native resolution")
		mode_picker.select(0)
		mode_picker.item_selected.emit(0)
		check(not resolution_picker.disabled, "windowed mode offers resolution choices")
	scale_picker.select(scale_picker.get_item_index(150))
	aa_picker.select(aa_picker.get_item_index(Viewport.MSAA_2X))
	reflection_picker.select(reflection_picker.get_item_index(0))
	ray_toggle.button_pressed = false
	await screenshot("Siege-of-Dereth-Graphics-Settings")
	dialog.get_ok_button().pressed.emit()
	await process_frame
	check((not is_instance_valid(dialog) or not dialog.visible) and main.graphics.values.render_scale == 150, "Apply saves and closes the menu")
	check(is_same(main.arena, arena) and arena.viewport.size == Graphics.render_size(native_area, 150)
		and arena.viewport.msaa_3d == Viewport.MSAA_2X, "supersampling and MSAA update in the same live duel")
	check(placement.distance_to(arena._screen_position(target)) < 2.0, "arena target alignment survives a render scale change")
	if arena.reflection != null:
		check(arena.reflection.render_target_update_mode == SubViewport.UPDATE_DISABLED and not arena.live_ray.enabled,
			"live water reflections and hardware rays can be turned off")
	main.inspector.inspect("red_phyntos_wasp")
	check(main.inspector.preview_viewport.size == Vector2i(1440, 1080)
		and main.inspector.preview_viewport.msaa_3d == Viewport.MSAA_2X, "live card previews use the new quality immediately")
	main.inspector.close()
	var reloaded := Graphics.new()
	check(reloaded.restore() and reloaded.values == main.graphics.values, "settings load from the next session’s config")
	var options := reloaded.values.duplicate()
	options.render_scale = 50
	options.reflections = 100
	main._apply_graphics(options)
	root.size = Vector2i(1500, 970)
	await process_frame
	await process_frame
	native_area = arena.holder.size * root.get_stretch_transform().get_scale().abs()
	check(arena.viewport.size == Graphics.render_size(native_area, 50) and main.inspector.preview_viewport.size == Vector2i(480, 360),
		"the performance setting follows physical window resizes")
	if arena.reflection != null:
		check(arena.reflection.size == arena.viewport.size
			and arena.reflection.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "full-resolution live reflections can be restored")
	var clipped := Graphics.render_size(Vector2(10000, 5000), 150)
	check(clipped == Vector2i(5760, 2880), "very large targets stay within the GPU cap without changing aspect")
	check(Graphics.validate({"render_scale": 200, "fullscreen": "true", "window_size": Vector2i(-1, 0)}) == Graphics.defaults(),
		"invalid settings fall back to known-safe defaults")
	if DisplayServer.get_name() != "headless" and not root.is_embedded():
		await process_frame
		main._open_graphics()
		var fullscreen_dialog := main.get_node("GraphicsSettings") as ConfirmationDialog
		(fullscreen_dialog.find_child("DisplayMode", true, false) as OptionButton).select(1)
		(fullscreen_dialog.find_child("RenderScale", true, false) as OptionButton).select(0)
		fullscreen_dialog.get_ok_button().pressed.emit()
		await create_timer(.30).timeout
		check(root.mode == Window.MODE_FULLSCREEN and root.size == DisplayServer.screen_get_size(root.current_screen),
			"fullscreen applies the display’s desktop resolution")
		main._open_graphics()
		var window_dialog := main.get_node("GraphicsSettings") as ConfirmationDialog
		(window_dialog.find_child("DisplayMode", true, false) as OptionButton).select(0)
		var available := window_dialog.find_child("WindowResolution", true, false) as OptionButton
		var expected := Vector2i(1280, 720)
		for index in available.item_count:
			if available.get_item_metadata(index) == expected: available.select(index)
		window_dialog.get_ok_button().pressed.emit()
		await create_timer(.30).timeout
		check(root.mode == Window.MODE_WINDOWED and root.size == expected, "the selected window resolution applies in game")
	if not failed: print("PASS graphics options, persistent settings, physical render targets, previews, MSAA, target alignment, and reflections")

func graphics_restart() -> void:
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var saved: Dictionary = main.graphics.values
	check(saved.window_size == Vector2i(1280, 720) and saved.render_scale == 50
		and saved.msaa == Viewport.MSAA_2X and not saved.ray_tracing, "a fresh game restores the saved graphics choices")
	check(root.size == saved.window_size and root.mode == Window.MODE_WINDOWED, "the saved display mode applies on startup")
	main.session.solo(Catalog.starter("Elysa"), Catalog.starter("Gaerlan"))
	await process_frame
	await process_frame
	check(main.arena.graphics_options == saved, "a new duel receives the restored settings")
	main._open_graphics()
	var dialog := main.get_node("GraphicsSettings") as ConfirmationDialog
	var scale_picker := dialog.find_child("RenderScale", true, false) as OptionButton
	scale_picker.select(scale_picker.get_item_index(150))
	dialog.get_cancel_button().pressed.emit()
	await process_frame
	check(main.graphics.values == saved and main.arena.graphics_options == saved, "Cancel leaves the active and saved settings intact")
	if not failed: print("PASS saved display and graphics options restore after restart, and Cancel leaves them intact")

func _test_rules() -> void:
	check(Catalog.CARDS.size() == 673 and Catalog.preset_names().size() == 48, "673-card catalog and 48 presets")
	for key: String in Catalog.CARDS:
		var visual := Catalog.visual_key(key)
		check(ResourceLoader.exists("res://assets/card-%s.png" % visual), "DAT art for " + key)
		if Catalog.CARDS[key][2] == "unit" and ("_" in key or Catalog.Chronicle.CARDS.has(key)):
			var path := "res://assets/arena/%s.res" % Arena.ACTORS.get(visual, visual)
			if not check(ResourceLoader.exists(path), "native mob scene for " + key): continue
			var packed := load(path) as PackedScene
			var creature := packed.instantiate()
			check((int(creature.get_meta("world_record")) > 0 or creature.has_meta("character_generation"))
				and creature.get_node("AnimationPlayer").has_animation("idle"), "native actor and idle for " + key)
			if Catalog.Chronicle.CARDS.has(key):
				check(creature.get_node("AnimationPlayer").has_animation("attack"), "native attack motion for " + key)
			if key == "oswald_legend":
				var appearance: Dictionary = creature.get_meta("character_generation")
				check(appearance.Heritage == "Aluvian" and appearance.Gender == "Male" and appearance.HairPalette == "04001FB8",
					"Oswald is an Aluvian male with the blond DAT palette")
				check(creature.get_meta("gear") == [6877] and creature.get_node("AnimationPlayer").has_animation("attack"),
					"Oswald holds his own dagger and has a native slash")
				var clothing: Array = creature.get_meta("clothing")
				check(clothing.size() == 7 and clothing.any(func(layer: Dictionary) -> bool: return int(layer.Template) == 17)
					and clothing.any(func(layer: Dictionary) -> bool: return int(layer.Template) == 8), "native green and gold leather")
			creature.free()
	for recipe: String in Catalog.preset_names():
		var preset := Catalog.recipe(recipe)
		check(Catalog.valid_deck(preset), "legal 60-card preset for " + recipe)
		check(preset.cards.filter(Catalog.is_home).size() == 24, "24 draw-pile mana sources for " + recipe)
	for chapter: Array in Progression.CHAPTERS:
		check(Catalog.valid_deck(Progression.opponent(chapter[0])), "legal campaign deck for " + chapter[0])
	_test_deck_copy_limits()
	var short_deck := Catalog.starter("Elysa")
	short_deck.cards.pop_back()
	check(Catalog.valid_deck(short_deck, true) and not Catalog.valid_deck(short_deck), "59 cards only count as a draft")
	var big_deck := Catalog.starter("Gaerlan")
	big_deck.cards.append("tufa")
	check(not Catalog.valid_deck(big_deck, true), "61 cards exceed the deck limit")
	var game := Rules.new()
	game.rng.seed = 14
	game.start([Catalog.starter("Elysa"), Catalog.starter("Gaerlan")], true)
	check(game.snapshot(0).sides[0].hand == Catalog.STARTERS.Elysa.opening, "solo starter stays guided")
	check(game.sides[0].deck.size() == 55 and game.sides[1].deck.size() == 55, "both 60-card decks have 55 left after drawing")
	check(game.sides[0].deck.slice(0, 2) == Catalog.STARTERS.Elysa.first, "guided opening draws stay in order")
	check(not game.snapshot(0).sides[1].has("hand") and not game.snapshot(1).sides[0].has("hand"), "private hands")
	check(not game.snapshot(0).sides[0].has("deck") and not game.snapshot(1).sides[0].has("deck"), "deck order stays server-side")
	check(game.apply(1, "end", -1, "none", -1) != "" and game.revision == 0, "turn validation")
	check(game.apply(0, "play", 3, "face", -1) != "" and game.revision == 0, "mana validation")
	check(game.apply(0, "play", 0, "none", -1) == "", "town play")
	check(game.sides[0].mana.blue == 0 and game.sides[0].mana.green == 0, "establishing a town leaves the mana pool empty")
	check(game.apply(0, "tap_land", 0, "none", -1) == "" and game.apply(0, "tap_land", 1, "none", -1) == "", "both towns can tap")
	check(game.apply(0, "tap_land", 0, "none", -1) != "", "a tapped town cannot be tapped twice")
	check(game.apply(0, "play", 2, "face", -1) == "" and game.sides[1].health == 17, "direct war magic")
	check(game.apply(0, "play", 0, "own", 1) == "" and game.sides[0].field[1].key == "rebel", "summon")
	check(game.apply(0, "attack", -1, "none", 1) != "", "fresh summon cannot attack")
	check(game.apply(0, "end", -1, "none", -1) == "", "pass to computer")
	var ai_steps := 0
	while game.turn == 1 and game.winner < 0 and ai_steps < 30:
		var move := game.computer_action()
		check(game.apply(1, move[0], move[1], move[2], move[3]) == "", "legal AI move")
		ai_steps += 1
	check(game.turn == 0 and game.round_number == 2, "AI completes turn")
	check(game.sides[0].field[1] == null or game.sides[0].field[1].ready, "remaining summons refresh")
	var expansion := Rules.new()
	expansion.start([Catalog.recipe("Holtburg Wilds"), Catalog.recipe("Linvak Waters")], false)
	expansion.sides[0].hand = ["holtburg_menhir", "drudge_skulker", "cragstone_axe", "malachite_slasher"]
	expansion.sides[1].hand = ["gromnie_hatchling"]
	check(expansion.apply(0, "play", 0, "none", -1) == "" and expansion.sides[0].mana.green == 0, "Menhir Ring enters untapped")
	check(expansion.apply(0, "tap_land", 1, "none", -1) == "" and expansion.sides[0].mana.green == 1, "Menhir Ring taps for its location mana")
	check(expansion.apply(0, "play", 0, "own", 1) == "" and expansion.sides[0].field[1].ready, "expansion creature has its innate feat")
	check(expansion.apply(0, "play", 0, "none", -1) != "", "artifact checks mana")
	check(expansion.apply(0, "end", -1, "none", -1) == "", "pass after summoning")
	expansion.apply(1, "tap_land", 0, "none", -1)
	check(expansion.apply(1, "play", 0, "own", 1) == "", "opposing summon for artifact combat")
	check(expansion.apply(1, "end", -1, "none", -1) == "" and expansion.sides[0].tapped_towns == [false, false], "both mana sources untap")
	expansion.apply(0, "tap_land", 0, "none", -1)
	expansion.apply(0, "tap_land", 1, "none", -1)
	expansion.sides[0].mana.green += 1
	check(_play_and_equip(expansion, 0, 0, 1) and expansion.snapshot(1).sides[0].equipment[0].lane == 1, "equip becomes public")
	check(expansion.apply(0, "attack", -1, "none", 1) == "" and expansion.last_event.trample == 1, "artifact grants Trample in combat")
	_test_legends()
	_test_factions()
	_test_void()
	_test_frontier()
	_test_chronicle()
	_test_battle_mechanics()
	_test_named_mechanics()
	_test_airborne_blockers()
	_test_olthoi_hive()
	_test_graveyard()
	_test_construct_decks()
	_test_equipment_rules()
	_test_leyline_rules()
	_test_flock_rules()
	_test_winter_rules()
	_test_winter_loot()
	_test_lost_light()
	_test_mosswart_rules()
	_test_sleepless_forges()
	_test_early_constructs()
	_test_sanctum_equipment_stack()
	_test_atamarr_workshop()
	_test_alchemy_and_refit()
	_test_array_and_dual_lands()
	_test_drudge_horde()
	_test_neftet_swarms()
	_test_green_tanks_and_blackmire()
	_test_uncapped_player_health()
	_test_graveyard_phases()
	_test_jester_wagers()
	_test_tactical_duels()
	if not failed: print("PASS 673 DAT card artworks, 48 decks, and alchemy, Hive, Construct, and campaign combat rules")

func _test_deck_copy_limits() -> void:
	var over_limit := Catalog.starter("Elysa")
	over_limit.cards[over_limit.cards.find("drink")] = "force"
	check(Catalog.is_deck_list(over_limit) and not Catalog.valid_deck(over_limit)
		and "Force Bolt" in Catalog.deck_problem(over_limit), "a fifth Force Bolt can be kept in an editable list but cannot enter play")
	var basic := Catalog.starter("Elysa")
	basic.cards[basic.cards.find("drink")] = "lin"
	check(basic.cards.count("lin") == 5 and Catalog.valid_deck(basic), "a fifth copy of an ordinary town is allowed")
	for key in ["tou_tou", "tufa_menhir", "oolutanga_refuge", Catalog.Forge.RELAY]:
		var nonbasic := Catalog.starter("Elysa")
		for index in 5: nonbasic.cards[index] = key
		check(not Catalog.valid_deck(nonbasic), "fifth nonbasic location rejected: " + key)
		# The selected home is already on the table and stays outside the 60-card draw pile.
		nonbasic.cards[4] = "lin"
		nonbasic.home = key
		check(Catalog.valid_deck(nonbasic), "four copies and a separate home are legal: " + key)
	var profile := Progression.new()
	check(profile.copies_available("lin") == 0 and profile.copies_available("grave_rat") == 0, "unearned copy exceptions stay locked")
	profile.owned = {"lin": 1, "grave_rat": 1, "force": 54, "tou_tou": 2}
	check(profile.copies_available("lin") == Catalog.DECK_SIZE and profile.copies_available("grave_rat") == Catalog.DECK_SIZE
		and profile.copies_available("tou_tou") == 2, "unlocking a basic town or Grave Rat allows as many deck copies as fit")
	var rats := Catalog.recipe(Catalog.GRAVE_RAT_DECK)
	check(rats.cards.count("grave_rat") == 18 and Catalog.valid_deck(rats), "the Rat preset keeps its explicit 18-copy exception")
	var store := DeckStore.new()
	store.collection = profile
	store.admin_collection = true
	check(not store.can_play(over_limit), "admin ownership cannot override duel deck limits")
	store.decks = [Catalog.starter("Elysa")]
	store.current().cards.erase("drink")
	check(not store.can_add_card("force") and store.can_add_card("lin"), "builder blocks the fifth spell even with an open slot and all cards")
	var connection := Session.new()
	root.add_child(connection)
	connection.solo(over_limit)
	check(connection.mode == "idle" and "Force Bolt" in connection.message, "solo entry point rejects the over-limit deck")
	connection.host(over_limit, 0)
	check(connection.mode == "idle" and "Force Bolt" in connection.message, "LAN hosting rejects the over-limit deck")
	connection.host_online(over_limit, "wss://localhost")
	check(connection.mode == "idle" and "Force Bolt" in connection.message, "online hosting rejects the over-limit deck before opening a room")
	connection.free()
	if not failed: print("PASS constructed copy limit, basic towns, Grave Rat, and duel entry points")

func _test_tactical_duels() -> void:
	var decks := [Catalog.starter("Elysa"), Catalog.starter("Gaerlan")]
	var cards := Catalog.Tactics
	var game := Rules.new()
	game.start(decks, false, "", true)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	check(game.apply(0, "redraw", -1, "none", -1).is_empty() and own.hand.size() == 4 and own.deck.size() == 56
		and not game.apply(0, "redraw", -1, "none", -1).is_empty(), "Opening Redraw gives one fewer card and can be used once")
	own.hand = ["force", cards.DISPEL]
	own.mana.blue = 4
	foe.hand = [cards.DISPEL]
	foe.mana.blue = 2
	check(game.apply(0, "play", 0, "face", -1).is_empty() and game.decision_owner() == 1 and foe.health == 20,
		"a regular spell waits for the opponent’s reaction")
	var first: int = game.snapshot(0).chain[0].id
	check(not game.apply(1, "play", 0, "spell", first + 100).is_empty(), "a forged spell target is rejected")
	check(game.apply(1, "play", 0, "spell", first).is_empty() and game.decision_owner() == 0,
		"opponent’s Dispel opens a response to the counterspell")
	var counter: int = game.snapshot(0).chain.back().id
	check(game.apply(0, "play", 0, "spell", counter).is_empty() and game.spell_chain.is_empty()
		and foe.health == 17 and cards.DISPEL in foe.fallen and "force" in own.fallen,
		"the newest Dispel resolves first and the original spell survives")
	foe.hand = [cards.FLAME]
	foe.mana.red = 2
	own.hand = [cards.OMENS]
	own.mana.blue = 1
	own.deck = ["lin", "force", "archer"]
	check(game.apply(0, "play", 0, "none", -1).is_empty() and game.decision_owner() == 1
		and game.apply(1, "pass", -1, "none", -1).is_empty(), "passing lets a queued Foresee resolve")
	check(game.snapshot(0).decision.get("card") == "lin" and not game.snapshot(1).decision.has("card")
		and not game.apply(1, "omen_move", -1, "none", -1).is_empty(), "Foresee hides the top card and accepts only its owner’s choices")
	check(game.apply(0, "omen_move", -1, "none", -1).is_empty() and game.apply(0, "omen_keep", -1, "none", -1).is_empty()
		and own.hand == ["force"] and own.deck == ["archer", "lin"], "Foresee moves a card to the bottom and draws the next kept card")
	foe.hand.clear()
	own.mana.blue = 1
	var buried: int = own.fallen.find(cards.OMENS)
	check(not game.apply(0, "recast", buried, "none", -1).is_empty() and own.fallen[buried] == cards.OMENS,
		"Recast requires its higher cost and rejects an underpayment")
	own.mana.blue = 2
	check(game.apply(0, "recast", buried, "none", -1).is_empty() and cards.OMENS in own.sealed and cards.OMENS not in own.fallen
		and game.apply(0, "omen_keep", -1, "none", -1).is_empty() and game.apply(0, "omen_keep", -1, "none", -1).is_empty(),
		"Recast pays its own cost, seals the card, and resolves Foresee again")
	own.hand = [cards.WHISPERS]
	own.mana.violet = 2
	own.deck = ["flame", "lin", "force"]
	check(game.apply(0, "play", 0, "none", -1).is_empty() and game.apply(0, "omen_move", -1, "none", -1).is_empty()
		and game.apply(0, "omen_keep", -1, "none", -1).is_empty() and "flame" in own.fallen and "lin" in own.hand,
		"Sift buries a card and draws a kept card")
	own.field = [_test_unit("earth", 7, 5), null, null]
	own.field[0].turn_trample = true
	foe.field = [null, _test_unit("guard", 2, 2), _test_unit("scout", 2, 2)]
	check(game.apply(0, "attack", -1, "none", 0).is_empty() and own.field[0].tapped and game.decision_owner() == 1
		and game.snapshot(1).decision.legal == [1, 2], "the defender may intercept from either off-lane summon")
	check(game.apply(1, "guard", -1, "own", 2).is_empty() and game.apply(1, "guard", -1, "own", 1).is_empty()
		and game.apply(1, "lock_guards", -1, "none", -1).is_empty() and game.last_event.block_lanes == [2, 1]
		and own.field[0].health == 1 and not own.field[0].ready and foe.field == [null, null, null]
		and game.last_event.trample == 3 and foe.health == 14, "both blockers hit back and remaining Breakthrough reaches the player")
	own.field[1] = _test_unit("guard", 2, 4)
	own.field[2] = _test_unit("scout", 1, 3)
	foe.field[0] = _test_unit("guard", 1, 4)
	foe.field[0].tapped = true
	foe.field[2] = _test_unit("scout", 1, 3)
	foe.hand = [cards.SHIELD]
	foe.mana.green = 1
	check(game.apply(0, "attack", -1, "none", 1).is_empty() and game.snapshot(1).decision.legal == [2]
		and game.apply(1, "guard", -1, "own", 2).is_empty() and game.apply(1, "lock_guards", -1, "none", -1).is_empty()
		and game.snapshot(1).decision.combat, "tapped summons are ineligible and defenders may react after choosing blockers")
	check(game.apply(1, "play", 0, "own", 2).is_empty() and foe.field[2].health == 3
		and own.field[1].health == 3 and foe.field[2].guard_spent, "a pre-damage Barrier protects a blocking summon")
	check(game.apply(0, "attack", -1, "none", 2).is_empty() and game.intercept.is_empty() and foe.health == 13,
		"a blocker cannot intercept a second attack on the same turn")
	own.hand = ["force"]
	own.health = 2
	own.mana.blue = 2
	foe.hand = [cards.FLAME]
	foe.mana.red = 2
	check(game.apply(0, "play", 0, "face", -1).is_empty() and game.apply(1, "play", 0, "face", -1).is_empty()
		and game.winner == 1 and game.snapshot(1).decision.is_empty(), "a lethal off-turn Reaction awards the defender the win")
	if not failed: print("PASS Opening Redraw, Spell Chain, private Foresee and Sift, Recast, and off-lane double blocks")

func _test_named_mechanics() -> void:
	var localized := Catalog.display_mechanics("Haste, first strike, equipped, Ward 2. Flying Machine Plans. Asheron’s Crystal Ward.")
	check(localized == "Rush, opening blow, fitted, Barrier 2. Flying Machine Plans. Asheron’s Crystal Ward.",
		"Mechanic names use Siege terms and preserve proper card and deck names")
	check(Catalog.hinted_rules("virindi_adjudicator").contains("[u]Spellfury[/u]")
		and Catalog.hinted_rules("bronze_gauntlet_guardian").contains("[u]Bulwark[/u]")
		and Catalog.hinted_rules("cold_shield").contains("[u]Barrier[/u]"),
		"The two new feats and Barrier use the canonical hover definitions")

	var game := Rules.new()
	game.start([Catalog.starter("Elysa"), Catalog.starter("Gaerlan")], false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.field[0] = _test_unit("bronze_gauntlet_guardian", 1, 4)
	own.field[1] = _test_unit("virindi_adjudicator", 4, 5)
	foe.field[0] = _test_unit("scout", 2, 2)
	check(not Rules.can_attack(own.field[0]) and game.apply(0, "attack", -1, "none", 0) != "",
		"Bulwark rejects an attack even while the defender is ready")

	own.hand = ["force", "forge_iron_rivets", "edicts_quiddity", "scout", "lin"]
	own.mana.blue = 10
	own.mana.green = 4
	foe.prepared_dispel = true
	check(game.apply(0, "play", 0, "face", -1) == "" and foe.health == 20
		and own.field[1].turn_attack == 1 and game.last_event.kind == "countered",
		"Spellfury triggers on a spell even when Devour All Magic counters it")
	check(game.apply(0, "play", 0, "none", -1) == "" and own.field[1].turn_attack == 2
		and game.apply(0, "play", 0, "none", -1) == "" and own.field[1].turn_attack == 3,
		"Playing artifacts and enchantments contributes to Spellfury")
	check(game.apply(0, "play", 0, "own", 2) == "" and game.apply(0, "play", 0, "none", -1) == ""
		and own.field[1].turn_attack == 3, "Playing a summon or location leaves Spellfury unchanged")
	check(game.apply(0, "end", -1, "none", -1) == "" and own.field[1].get("turn_attack", 0) == 0,
		"Spellfury expires when the active turn ends")
	check(game.apply(1, "attack", -1, "none", 0) == "" and own.health == 20
		and own.field[0].health == 2 and foe.field[0].health == 1,
		"Bulwark still blocks and deals combat damage back")

func _test_green_tanks_and_blackmire() -> void:
	var wilds := Catalog.recipe("Holtburg Wilds")
	var blackmire := Catalog.recipe("Blackmire Rising")
	for key: String in ["plate_armoredillo", "hoary_mattekar", "dire_champion_monouga",
			"piercing_protection_other", "adjas_intervention", "archer", "elysa_longbow", Catalog.Chronicle.DISPEL_POTION]:
		check(key in wilds.cards, "Holtburg Wilds includes " + key)
	for key: String in ["burun_ruuk_lout", "burun_ruuk_ruffian", "burun_ruuk_shaman"]:
		check(key in blackmire.cards and Catalog.creature_type(key) == "Burun", "Blackmire includes " + key)

	var game := Rules.new()
	game.start([wilds, blackmire], false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.hand = ["plate_armoredillo", "piercing_protection_other", "adjas_gift", "adjas_intervention", "dire_champion_monouga"]
	own.mana.green = 7
	check(game.apply(0, "play", 4, "own", 2) != "", "Dire Champion requires eight green mana")
	check(game.apply(0, "play", 0, "own", 0) == "" and own.mana.green == 2
		and own.field[0].health == 8 and own.field[0].ward == 2, "Plate Armoredillo enters with eight health and Ward 2")
	foe.field[0] = _test_unit("guruk_hulk", 6, 7)
	var protection := "piercing_protection_other"
	check(not Rules.target_is_legal(own, foe, protection, "foe", 0)
		and not Rules.target_is_legal(own, foe, protection, "own", 1), "Protection targets only occupied friendly lanes")
	check(game.apply(0, "play", 0, "own", 0) == "" and own.field[0].ward == 3
		and not Rules.target_is_legal(own, foe, protection, "own", 0), "Protection upgrades an existing ward without stacking it")
	check(game.apply(0, "end", -1, "none", -1) == ""
		and game.apply(1, "attack", -1, "none", 0) == ""
		and own.field[0].health == 5 and not own.field[0].has("ward"), "Ward absorbs three damage and expires after the hit")
	foe.hand = ["burun_ruuk_adherent", "burun_ruuk_shaman"]
	foe.mana.violet = 3
	check(game.apply(1, "play", 1, "own", 0) != "" and foe.mana.violet == 3, "Burun Shaman still needs an open lane")
	foe.field[0] = null
	check(game.apply(1, "play", 1, "own", 0) == "" and own.field[0].weakening == 1
		and game.apply(1, "play", 0, "own", 1) == "" and foe.mana.violet == 0
		and foe.field[1].health == 3 and Rules.unit_attack(foe.field[1]) == 0, "Cheap Burun weaken the opposing lane and provide a blocker")
	check(game.apply(1, "end", -1, "none", -1) == "", "Green gets its next turn")
	own.health = 16
	own.mana.green = 13
	check(game.apply(0, "play", own.hand.find("adjas_gift"), "own", 0) == ""
		and own.field[0].health == 8 and game.last_event.amount == 3,
		"Adja’s Gift caps healing at the summon’s maximum health and reports the actual healing")
	check(game.apply(0, "play", own.hand.find("adjas_intervention"), "none", -1) == ""
		and own.health == 22 and game.last_event.amount == 6, "Adja’s Intervention grants six health even past twenty")
	check(game.apply(0, "play", own.hand.find("dire_champion_monouga"), "own", 2) == ""
		and own.field[2].health == 11, "Dire Champion Monouga enters with eleven health")
	var enemy_health: int = foe.health
	foe.field[2] = _test_unit("guard", 0, 3)
	game.apply(0, "end", -1, "none", -1)
	game.apply(1, "end", -1, "none", -1)
	check(game.apply(0, "attack", -1, "none", 2) == "" and foe.field[2] == null
		and foe.health == enemy_health - 4, "Dire Champion Monouga pushes four Breakthrough damage past a blocker")

func _test_uncapped_player_health() -> void:
	var game := Rules.new()
	game.start([Catalog.recipe("Holtburg Wilds"), Catalog.recipe("Blackmire Venom")], false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	check(own.health == Rules.STARTING_HEALTH and foe.health == Rules.STARTING_HEALTH, "Both players start at twenty health")
	own.hand = ["adjas_intervention", "heal_self", "drain_health"]
	own.mana.green = 4
	own.mana.red = 2
	own.poison = 9
	check(game.apply(0, "play", 0, "none", -1) == "" and own.health == 26
		and game.last_event.amount == 6 and game.snapshot(1).sides[0].health == 26,
		"Adja’s Intervention can be cast at twenty and publishes all 26 health to the opponent")
	check(game.apply(0, "play", 0, "none", -1) == "" and own.health == 29,
		"Heal Self is legal when the caster already has more than twenty health")
	foe.field[0] = _test_unit("guard", 2, 6)
	check(game.apply(0, "play", 0, "foe", 0) == "" and own.health == 31 and foe.field[0].health == 4,
		"Drain Health also raises player health above twenty")
	own.field[1] = _test_unit("aerfalle_legend", 3, 5)
	check(game.apply(0, "attack", -1, "none", 1) == "" and own.health == 34 and game.last_event.lifelink == 3,
		"Life Siphon grants all combat healing above twenty")
	own.field[0] = _test_unit("guard", 5, 7)
	_seed_equipment(own, "staff_of_aerfalle", 0)
	check(game.apply(0, "attack", -1, "none", 0) == "" and foe.field[0] == null
		and own.health == 36 and game.last_event.staff_healed == 2,
		"Staff of Aerfalle still grants health when its bearer survives a kill above twenty health")
	check(own.poison == 9 and game.apply(0, "end", -1, "none", -1) == "", "Life gain leaves poison counters in place")
	foe.field[2] = _test_unit("mire_phyntos_wasp", 2, 3)
	check(game.apply(1, "attack", -1, "none", 2) == "" and game.winner == 1
		and own.health == 34 and own.poison >= Rules.POISON_LIMIT, "Lethal poison still wins against a player with extra health")

func life_gain_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var connection = main.session
	connection.solo(Catalog.recipe("Holtburg Wilds"), Catalog.recipe("Blackmire Rising"))
	var own: Dictionary = connection.game.sides[0]
	own.hand = ["adjas_intervention"]
	own.mana.green = 3
	connection._publish()
	await process_frame
	connection.request("play", 0, "none")
	var bar := main.find_child("PlayerHealth", true, false) as ProgressBar
	var life := main.find_child("PlayerLifeTotal", true, false) as Label
	check(life.text == "26 HP" and bar.max_value == 26, "The tabletop shows 26 HP and expands the meter")
	check(await until(func() -> bool: return is_equal_approx(bar.value, 26.0)), "The meter animates past twenty")
	own.health = 23
	connection._publish()
	bar = main.find_child("PlayerHealth", true, false) as ProgressBar
	life = main.find_child("PlayerLifeTotal", true, false) as Label
	check(life.text == "23 HP" and bar.max_value == 26, "The meter keeps its scale when health falls")
	check(await until(func() -> bool: return is_equal_approx(bar.value, 23.0)), "The meter shows damage above twenty")
	if not failed: print("PASS tabletop life total and animated meter above twenty health")

func _test_early_constructs() -> void:
	var golem := "sparring_golem"
	var squire := "invading_copper_cog_squire"
	var phalanx := "invading_iron_blade_phalanx"
	var sanctum := Catalog.recipe(Catalog.Forge.SANCTUM_DECK)
	var prismwork := Catalog.recipe(Catalog.Forge.PRISM_DECK)
	for key: String in [golem, squire, phalanx]:
		check(Catalog.is_artifact(key) and Catalog.is_construct(key) and sanctum.cards.count(key) == 2,
			"The Sanctum preset includes the colorless artifact summon " + key)
	check(prismwork.cards.count(squire) == 2 and prismwork.cards.count(phalanx) == 3, "Prismwork uses an extra cheap Skyguard Gear Knight")
	var game := Rules.new()
	game.start([sanctum, prismwork], false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.hand = [golem, squire, phalanx]
	check(Rules.cast_cost(own, phalanx, foe) == 2, "Phalanx costs two before the first artifact")
	check(game.apply(0, "play", 0, "own", 0) == "" and Rules.cast_cost(own, phalanx, foe) == 1
		and Rules.unit_attack(own.field[0]) == 0, "Sparring Golem costs zero and counts toward Assembly")
	check(game.apply(0, "tap_land", 0, "none", -1) == "" and game.apply(0, "play", 0, "own", 1) == ""
		and own.mana.red == 0 and Rules.cast_cost(own, phalanx, foe) == 0, "Squire costs one and completes Assembly")
	check(game.apply(0, "play", 0, "own", 2) == "" and Rules.artifact_count(own, foe) == 3, "Phalanx enters without spending mana")
	game.apply(0, "end", -1, "none", -1)
	foe.field[0] = _test_unit("guard", 1, 3)
	foe.field[2] = _test_unit("green_wasp", 1, 3)
	var player_health: int = own.health
	check(game.apply(1, "attack", -1, "none", 0) == "" and own.field[0] == null and own.health == player_health
		and foe.field[0].health == 3, "Sparring Golem absorbs an attack without dealing damage")
	check(game.apply(1, "attack", -1, "none", 2) == "" and foe.field[2].health == 2
		and own.field[2].health == 1 and own.health == player_health, "Phalanx's crossbow intercepts an Airborne summon")

func _test_sanctum_equipment_stack() -> void:
	var deck := Catalog.recipe(Catalog.Forge.SANCTUM_DECK)
	var maul := Catalog.Forge.MAUL
	var wood := "wood_golem"
	var obsidian := "small_obsidian_golem"
	var craftsmaster := "copper_cog_craftsmaster"
	var freebies: Array = deck.cards.filter(func(key: String) -> bool:
		return Catalog.CARDS[key][2] == "unit" and Catalog.CARDS[key][3] == 0 and Catalog.is_artifact(key))
	check(freebies.size() == 6 and deck.cards.count(maul) == 3, "Sanctum has six free artifact summons and three Mauls")
	var mace: PackedScene = load("res://assets/arena/card-item-forge_sanctum_maul.res")
	var model := mace.instantiate()
	check(model.get_meta("dat_setup") == "02000AEE", "Sanctum Maul uses the native Pyreal Mace model")
	model.free()
	for key: String in [wood, obsidian, craftsmaster]:
		check(Catalog.is_construct(key) and Catalog.is_artifact(key) and key in deck.cards,
			"New artifact Construct in Golem Sanctum: " + key)
	var game := Rules.new()
	var decks := [deck, Catalog.starter("Gaerlan")]
	game.start(decks, false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.hand = [obsidian, wood, obsidian, "forge_iron_rivets", maul, maul]
	check(game.apply(0, "play", 0, "own", 0) == "" and not own.field[0].has("ward")
		and game.apply(0, "play", 0, "own", 1) == "" and game.apply(0, "play", 0, "own", 2) == ""
		and own.field[2].ward == 1 and Rules.cast_cost(own, maul, foe) == 2,
		"Free Constructs fuel Assembly and the second Obsidian Golem gains Ward")
	own.mana.green = 10
	check(_play_and_equip(game, 0, 0, 1) and Rules.cast_cost(own, maul, foe) == 1
		and _play_and_equip(game, 0, 0, 1) and Rules.cast_cost(own, maul, foe) == 0
		and Rules.unit_attack(own.field[1]) == 4, "Rivets discount the Maul and feed its attack bonus")
	check(_play_and_equip(game, 0, 0, 1) and Rules.unit_attack(own.field[1]) == 9
		and own.field[1].health == 4, "Both fitted Mauls count all other fitted pieces")
	check(game.apply(0, "equip", 0, "own", 2) == "" and Rules.unit_attack(own.field[1]) == 7
		and own.field[1].health == 3 and own.field[2].health == 2, "Moving the Rivets updates both bearers immediately")
	check(game.apply(0, "equip", 1, "own", 2) == "" and Rules.unit_attack(own.field[1]) == 3
		and Rules.unit_attack(own.field[2]) == 3, "Moving a Maul transfers its stacking bonus")

	game.start(decks, false)
	own = game.sides[0]
	own.hand = [craftsmaster]
	own.mana.green = 2
	check(game.apply(0, "play", 0, "own", 1) == "" and game.apply(0, "tap_shaman", 1, "none", -1) != "",
		"A fresh Craftsmaster cannot channel mana")
	check(game.apply(0, "end", -1, "none", -1) == "" and game.apply(1, "end", -1, "none", -1) == ""
		and game.apply(0, "tap_shaman", 1, "none", -1) == "" and own.mana.green == 1
		and not Rules.can_attack(own.field[1]) and game.apply(0, "tap_shaman", 1, "none", -1) != "",
		"The Craftsmaster channels once while ready and spends its attack")

func _test_atamarr_workshop() -> void:
	var forge := Catalog.Forge
	var deck := Catalog.recipe(forge.WORKSHOP_DECK)
	for key: String in [forge.INFUSED_GEAR, forge.ATAMARR_AEGIS, forge.LARGE_CORE, forge.CONSTRUCTION]:
		check(key in deck.cards, "Workshop includes " + key)
		check(ResourceLoader.exists("res://assets/arena/card-item-%s.res" % Catalog.visual_key(key)),
			"Workshop uses a DAT model for " + key)
	var game := Rules.new()
	game.start([deck, Catalog.starter("Elysa")], false)
	var own := game.sides[0]
	own.mana.blue = 30
	own.mana.green = 1
	own.hand = ["invading_copper_cog_squire", "guard", forge.INFUSED_GEAR, forge.INFUSED_GEAR,
		forge.LARGE_CORE, forge.ATAMARR_AEGIS, forge.CONSTRUCTION, forge.CONSTRUCTION]
	own.deck = ["force", "flame", "mayoi", "tufa"]
	game.apply(0, "play", 0, "own", 0)
	game.apply(0, "play", 0, "own", 1)
	check(_play_and_equip(game, 0, 0, 1) and own.deck.size() == 4, "Infused Gear does not draw for a non-Construct")
	check(game.apply(0, "equip", 0, "own", 0) == "" and own.deck.size() == 3,
		"Infused Gear draws on its first fitting to a Construct")
	check(game.apply(0, "equip", 0, "own", 1) == "" and game.apply(0, "equip", 0, "own", 0) == ""
		and own.deck.size() == 3, "Refitting one Infused Gear cannot draw again")
	check(_play_and_equip(game, 0, 0, 0) and _play_and_equip(game, 0, 0, 0), "Workshop fits a second gear and the Core")
	var bearer: Dictionary = own.field[0]
	check("Twin Blow" not in Rules.unit_feats(bearer), "Duplicate copies do not count as differently named gear")
	check(_play_and_equip(game, 0, 0, 0) and bearer.ward == 2 and "Twin Blow" in Rules.unit_feats(bearer),
		"The Aegis protects the geared bearer and supplies the third name for the Core")
	game.apply(0, "end", -1, "none", -1)
	game.apply(1, "end", -1, "none", -1)
	var health: int = game.sides[1].health
	check(game.apply(0, "attack", -1, "none", 0) == "" and game.sides[1].health == health - 2 * Rules.unit_attack(bearer),
		"The Core delivers two strikes during a real attack")
	own.mana.blue = 20
	check(game.apply(0, "equip", 3, "own", 1) == "" and "Twin Blow" not in Rules.unit_feats(bearer)
		and own.field[1].get("ward", 0) == 0, "Moving the Aegis breaks the set and grants no ward to a bare summon")
	own.fallen = [forge.ATAMARR_AEGIS, forge.LARGE_CORE, "forge_golem_frame"]
	check(game.apply(0, "play", 0, "none", -1) == "" and own.fallen == [forge.ATAMARR_AEGIS, "forge_golem_frame"]
		and game.last_event.reclaimed == [forge.LARGE_CORE], "Construction skips the fallen summon and reclaims the latest Equipment")
	own.fallen = ["forge_golem_frame"]
	own.deck = ["force"]
	check(game.apply(0, "play", 0, "none", -1) == "" and own.deck.is_empty() and game.last_event.drawn == 1,
		"Construction draws if there is no Equipment in the graveyard")

func _test_alchemy_and_refit() -> void:
	var draught := Catalog.Chronicle.HEALTH_DRAUGHT
	var potion := Catalog.Chronicle.DISPEL_POTION
	var chorizite := Catalog.Chronicle.CHORIZITE
	var refit := Catalog.Forge.REFIT
	var game := Rules.new()
	game.start([Catalog.recipe("Holtburg Wilds"), Catalog.recipe("Blackmire Venom")], false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.health = 20
	own.poison = 8
	own.hand = [draught, potion, potion]
	own.mana.green = 6
	check(game.apply(0, "play", 0, "none", -1) == "" and own.health == 22 and own.poison == 6
		and game.last_event.cleansed == 2, "Health Draught heals above twenty and removes two poison counters")
	check(game.apply(0, "play", 0, "none", -1) == "" and game.snapshot(1).sides[0].poison_ward
		and game.apply(0, "play", 0, "none", -1) != "" and own.mana.green == 2,
		"One Dispel Potion can be prepared and both players can see it")
	check(game.apply(0, "end", -1, "none", -1) == "", "Pass to the Venom deck")
	foe.hand = ["acid_stream"]
	foe.mana.green = 2
	foe.field[0] = _test_unit("gold_phyntos_wasp", 4, 5)
	foe.field[1] = _test_unit("mire_phyntos_wasp", 2, 3)
	check(game.apply(1, "play", 0, "face", -1) == "" and own.health == 19 and own.poison_ward,
		"Ordinary spell damage leaves the potion prepared")
	check(game.apply(1, "attack", -1, "none", 0) == "" and own.health == 15 and own.poison == 6
		and not own.poison_ward and game.last_event.poison_prevented == 3, "The potion prevents one entire Venom hit's poison")
	check(game.apply(1, "attack", -1, "none", 1) == "" and own.health == 13 and own.poison == 8,
		"The next Venom attack adds poison normally")

	var decks := [Catalog.recipe(Catalog.Forge.SANCTUM_DECK), Catalog.recipe("Quiddity Countermagic")]
	game.start(decks, false)
	own = game.sides[0]
	foe = game.sides[1]
	own.hand = [chorizite, "wood_golem", "forge_iron_rivets", refit, refit]
	own.deck = ["forge_golem_frame", "tufa", "lin"]
	own.mana.red = 8
	foe.prepared_dispel = true
	check(game.apply(0, "play", 0, "none", -1) == "" and not foe.prepared_dispel and game.last_event.drawn == 1
		and own.equipment[0].key == chorizite and not Catalog.is_equipment(chorizite),
		"Ground Chorizite clears a prepared counter and draws while staying in the artifact row")
	own.deck.push_front("forge_golem_frame")
	check(game.apply(0, "play", 0, "own", 1) == ""
		and not Rules.target_is_legal(own, foe, refit, "own", 1)
		and _play_and_equip(game, 0, 0, 1), "Kaytin needs an equipped starter Construct")
	check(game.apply(0, "play", 0, "own", 1) == "" and own.field[1].key == "forge_golem_frame"
		and own.field[1].health == 5 and not own.field[1].ready and "wood_golem" in own.fallen and own.equipment[1].lane == -1
		and not Rules.target_is_legal(own, foe, refit, "own", 1),
		"Refit retires the old Construct, leaves its Equipment, and places a fresh Colossus")
	own.field[0] = _test_unit("wood_golem", 1, 1)
	check(game.apply(0, "equip", 1, "own", 0) == "" and game.apply(0, "play", 0, "own", 0) == ""
		and own.field[0] == null and "tufa" in own.hand and "lin" in own.hand and game.last_event.drawn == 2,
		"Kaytin draws two cards when the last Colossus is already out")

func alchemy_preview() -> void:
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var connection = main.session
	connection.solo(Catalog.recipe("Holtburg Wilds"), Catalog.recipe("Blackmire Venom"))
	var own: Dictionary = connection.game.sides[0]
	var foe: Dictionary = connection.game.sides[1]
	own.hand = [Catalog.Chronicle.DISPEL_POTION]
	own.mana.green = 2
	own.poison = 8
	connection._publish()
	connection.request("play", 0)
	check(main.find_child("PoisonWardStatus", true, false) != null, "The duel HUD shows a prepared potion")
	connection.game.apply(0, "end", -1, "none", -1)
	foe.field[0] = _test_unit("mire_phyntos_wasp", 2, 3)
	connection.game.apply(1, "attack", -1, "none", 0)
	connection._publish()
	check(main.find_child("PoisonWardStatus", true, false) == null and own.poison == 8
		and own.health == 18 and connection.view.effect.poison_prevented == 2,
		"The duel HUD consumes the potion and retains the existing poison count")
	if not failed: print("PASS potion ready status and Venom prevention cue")

func _test_sleepless_forges() -> void:
	var game := Rules.new()
	game.start([Catalog.recipe(Catalog.Forge.SANCTUM_DECK), Catalog.recipe(Catalog.Forge.PRISM_DECK)], false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.field[0] = _test_unit("forge_timaru_channeler", 1, 2)
	own.hand = ["forge_iron_rivets", "forge_elysari_chisel", "forge_kierien_spear", "forge_sanctum_runner"]
	own.mana.blue = 6
	check(game.apply(0, "play", 0, "none", -1) == "" and Rules.cast_cost(own, "forge_sanctum_runner") == 2,
		"an unfitted colorless artifact discounts Assembly")
	check(game.apply(0, "equip", 0, "own", 0) == ""
		and _play_and_equip(game, 0, 0, 0) and _play_and_equip(game, 0, 0, 0)
		and Rules.cast_cost(own, "forge_sanctum_runner") == 0, "Assembly counts each equipped item once, down to zero")
	check(game.apply(0, "play", 0, "own", 1) == "" and own.mana.blue == 0 and own.field[1].ready,
		"Assembly uses the discounted cost and a colorless summon spends any color")
	check(game.apply(0, "tap_shaman", 0, "none", -1) == "" and own.mana.green == 1
		and game.apply(0, "tap_shaman", 0, "none", -1) != "", "Timaru Keeper channels green once when ready")

	own.mana = {"green": 1, "blue": 1, "red": 4, "violet": 0}
	own.hand = ["forge_knight_courier", "forge_aetherium_reservoir"]
	check(game.apply(0, "play", 0, "own", 2) == "" and game.last_event.prismwork == 3
		and own.field[2].ward == 3 and own.mana == {"green": 0, "blue": 0, "red": 3, "violet": 0},
		"Prismwork prioritizes distinct colors and reports the mana actually paid")
	check(game.apply(0, "play", 0, "none", -1) == "" and game.last_event.prismwork == 1
		and own.field[1].ward == 1 and own.field[2].ward == 3 and not own.field[0].has("ward"),
		"Reservoir wards only Constructs without lowering a stronger ward")
	own.mana.green = 1
	own.mana.blue = 1
	own.poison = 4
	own.health = 15
	own.hand = ["forge_menhir_calibrator"]
	check(game.apply(0, "play", 0, "none", -1) == "" and own.poison == 2 and own.health == 17,
		"two-color Prismwork lets the Calibrator restore health and remove poison")

	own.mana.violet = 2
	own.fallen = ["forge_iron_rivets", "forge_kierien_spear", "forge_imprinting_mote", "forge_sanctum_maul"]
	own.hand = ["forge_node_echo"]
	check(game.apply(0, "play", 0, "none", -1) == "" and own.hand == ["forge_kierien_spear"]
		and own.fallen == ["forge_iron_rivets", "forge_imprinting_mote", "forge_sanctum_maul"],
		"Reclaim returns the most recent eligible artifact and skips the Mote")

	own.field[1] = _test_unit("virindi_servant", 2, 3)
	own.hand = ["edicts_quiddity", "forge_virindi_lattice"]
	own.mana.blue = 8
	check(game.apply(0, "play", 0, "none", -1) == "" and game.apply(0, "play", 0, "none", -1) == ""
		and Rules.unit_attack(own.field[1]) == 3 and "Reach" in Rules.unit_feats(own.field[1]),
		"multiple Virindi enchantments preserve one another's bonuses")
	game.apply(0, "end", -1, "none", -1)
	foe.hand = ["forge_stasis_lattice", "forge_unravel", "forge_unseat_core"]
	foe.mana.blue = 3
	foe.mana.violet = 3
	check(game.apply(1, "play", 0, "foe", 2) != "" and game.apply(1, "play", 0, "foe", 0) == "",
		"stasis rejects a large unfitted summon and binds an equipped summon")
	check(game.apply(1, "play", 0, "foe_enchantment", 0) == ""
		and Rules.unit_attack(own.field[1]) == 2 and "Reach" in Rules.unit_feats(own.field[1]),
		"selective enchantment removal leaves the other grant in place")
	check(game.apply(1, "play", 0, "foe_equipment", 0) == "" and "forge_iron_rivets" in own.hand
		and "forge_iron_rivets" not in own.field[0].equipment.map(func(item: Dictionary) -> String: return item.key),
		"artifact bounce detaches its bonus and returns the card to its owner")

	for preset: String in [Catalog.Forge.SANCTUM_DECK, Catalog.Forge.PRISM_DECK]:
		var duel := Rules.new()
		duel.rng.seed = 402
		duel.start([Catalog.starter("Elysa"), Catalog.recipe(preset)], false)
		for round_number in 16:
			if duel.winner >= 0: break
			duel.apply(0, "end", -1, "none", -1)
			var turns := 0
			while duel.turn == 1 and duel.winner < 0 and turns < 45:
				var move := duel.computer_action()
				if not check(duel.apply(1, move[0], move[1], move[2], move[3]) == "", "legal " + preset + " AI action"): break
				turns += 1
			check(duel.winner >= 0 or duel.turn == 0, preset + " AI ends its turn")

func _test_array_and_dual_lands() -> void:
	var forge := Catalog.Forge
	var game := Rules.new()
	game.start([Catalog.recipe(forge.PRISM_DECK), Catalog.recipe(forge.SANCTUM_DECK)], false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.towns = ["tou_tou", forge.RELAY]
	own.tapped_towns = [false, false]
	var blue := Catalog.COLORS.find("blue")
	var violet := Catalog.COLORS.find("violet")
	check(game.apply(0, "tap_land", 0, "none", -1) != "" and game.apply(0, "tap_land", 0, "none", 2) != "",
		"Tou-Tou requires a valid color choice")
	check(game.apply(0, "tap_land", 0, "none", blue) == "" and own.mana.blue == 1 and own.mana.violet == 0
		and game.apply(0, "tap_land", 0, "none", violet) != "", "dual land produces only the chosen color")
	check(Rules.cast_cost(own, "forge_sanctum_runner", foe) == 2, "artifact land discounts Assembly")
	own.field[1] = _test_unit("forge_copper_observer", 1, 3)
	check(Rules.cast_cost(own, "forge_sanctum_runner", foe) == 1, "an artifact summon discounts Assembly")
	own.hand = [forge.ARRAY]
	own.mana.blue = 0
	own.mana.green = 6
	foe.towns = ["tufa", "lin", "ayan"]
	foe.tapped_towns = [true, false, true]
	foe.field[0] = _test_unit("guard", 2, 4)
	foe.enchantments = ["strength_earth"]
	check(game.apply(0, "play", 0, "none", -1) == "" and Rules.artifact_count(own, foe) == 4
		and Rules.artifact_count(foe, own) == 5, "the Array counts both boards and does not double count native artifacts")
	check(Rules.cast_cost(own, forge.SALVAGE, foe) == 1, "Assembly keeps the colored pip")
	own.hand = [forge.SALVAGE, "nullify_item_magic", "forge_unseat_core", "nullify_item_magic"]
	own.deck = ["lin", "dark_isle", "drink"]
	own.mana.green = 7
	check(game.apply(0, "play", 0, "none", -1) == "" and own.mana.green == 6 and game.last_event.drawn == 2,
		"the Array pays a colored requirement from a different mana pool")
	check(game.apply(0, "play", 0, "foe_land", 1) == "" and foe.towns == ["tufa", "ayan"]
		and foe.tapped_towns == [true, true] and "lin" in foe.fallen, "artifact removal can destroy a converted location")
	check(game.apply(0, "play", 0, "foe_enchantment", 0) == "" and "strength_earth" in foe.hand,
		"artifact bounce can return a converted enchantment")
	check(game.apply(0, "play", 0, "foe", 0) == "" and foe.field[0] == null and "guard" in foe.fallen,
		"artifact removal can destroy a converted summon")
	game.apply(0, "end", -1, "none", -1)
	foe.hand = ["nullify_item_magic", "force"]
	foe.mana.red = 3
	check(game.apply(1, "play", 0, "foe_equipment", 0) == "" and not Rules.array_active(foe, own)
		and not Rules.target_is_legal(foe, own, "nullify_item_magic", "foe_land", 0)
		and Rules.target_is_legal(foe, own, "nullify_item_magic", "foe_land", 1)
		and not Rules.card_reason(foe, "force", own).is_empty(), "destroying the Array restores original types and mana requirements")
	foe.towns = ["dark_isle"]
	foe.tapped_towns = [false]
	foe.mana.red = 0
	foe.hand = ["belly_of_lead"]
	check(game.computer_action() == ["tap_land", 0, "none", blue], "AI selects its spell’s color from a dual land")
	game.apply(1, "end", -1, "none", -1)
	check(game.apply(0, "tap_land", 0, "none", violet) == "" and own.mana.violet == 1,
		"Tou-Tou readies next turn and can choose its other color")

func _test_drudge_horde() -> void:
	var drudge := Catalog.Drudge
	var deck := Catalog.recipe(drudge.DECK)
	check(Catalog.valid_deck(deck) and deck.home == drudge.FORT, "Drudge Horde is a legal 60-card deck")
	var game := Rules.new()
	game.start([deck, deck], false)
	var own := game.sides[0]
	own.mana.blue = 6
	own.mana.green = 10
	own.hand = [drudge.PLANS, drudge.AVIATOR, drudge.BONECRUNCH, drudge.RALLY]
	own.deck = [drudge.BALLOON, "glenden", drudge.BALLOON]
	check(game.apply(0, "play", 0, "none", -1) == "" and own.hand.back() == drudge.BALLOON,
		"plans search for a balloon")
	check(game.apply(0, "play", 0, "own", 1) == "" and game.last_event.get("balloon_lane") == 0
		and own.field[0].key == drudge.BALLOON and drudge.BALLOON not in own.deck, "Aviator launches a balloon from the deck beside it")
	check(Rules.lane_blocker(own.field[0], _test_unit("guard", 2, 4)) == null
		and Rules.lane_blocker(own.field[0], _test_unit("drudge_laborer", 1, 3)) != null
		and Rules.artifact_count(own, game.sides[1]) == 1, "Balloon is airborne, blocks with Skyguard, and counts as an artifact")
	check(game.apply(0, "play", 0, "own", 2) == "" and game.apply(0, "play", 0, "none", -1) == ""
		and Rules.unit_attack(own.field[0]) == 3 and own.field[1].max_health == 4,
		"Bonecrunch and the rally strengthen the air crew")

func _test_neftet_swarms() -> void:
	var deck := Catalog.recipe("Lost City of Neftet")
	var angry := "angry_desert_phyntos_swarm"
	var agitated := "agitated_desert_phyntos_swarm"
	var channeller := "mu_miyah_channeller"
	for key: String in [angry, agitated, channeller]:
		check(deck.cards.count(key) == 2, "Neftet preset includes " + key)
	var game := Rules.new()
	game.start([deck, deck], false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.mana.red = 7
	own.hand = [angry, agitated, channeller]
	foe.field[0] = _test_unit("guard", 1, 3)
	for lane in 3:
		check(game.apply(0, "play", 0, "own", lane) == "" and Rules.can_attack(own.field[lane]),
			"Neftet summon can attack on entry in lane %d" % lane)
	var opposing_health: int = foe.health
	check(game.apply(0, "attack", -1, "none", 0) == "" and foe.health == opposing_health - 2
		and foe.field[0].health == 3, "the Angry swarm rushes past an ordinary ground blocker")
	game.apply(0, "end", -1, "none", -1)
	foe.field[1] = _test_unit("green_wasp", 1, 3)
	foe.field[2] = _test_unit("green_wasp", 1, 3)
	var player_health: int = own.health
	for lane in [1, 2]:
		check(game.apply(1, "attack", -1, "none", lane) == "" and game.last_event.zone == "foe"
			and foe.field[lane].health == 2 and own.health == player_health,
			"Neftet summon blocks an opposing flyer in lane %d" % lane)

func _test_graveyard_phases() -> void:
	var grave := Catalog.Grave
	var deck := Catalog.recipe(grave.GRAVE_DECK)
	check(Catalog.creature_type("corrupted_pyre_oak") == "Golem" and Catalog.is_construct("corrupted_pyre_oak")
		and not Catalog.is_artifact("corrupted_pyre_oak"), "Corrupted Pyre Oak is a Golem and counts as a Construct")
	var game := Rules.new()
	game.start([deck, deck], false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.hand = ["pyre_skeleton", "wight_captain", grave.EVENSONG, grave.BONES, grave.SEAL]
	own.deck = ["lin", "corrupted_dread", "pyre_skeleton", "glenden"]
	own.mana.violet = 16
	own.mana.blue = 2
	check(Catalog.valid_deck(deck) and not game.snapshot(0).night and game.snapshot(0).phase_rounds == 2, "a legal Graveyard deck starts at day")
	check(game.apply(0, "play", 0, "own", 0) == "" and own.field[0].get("ward") == 1, "Pyre Skeleton gains daytime Ward")
	check(game.apply(0, "play", 0, "own", 1) == "" and Rules.unit_attack(own.field[1]) == 2, "daytime Wight attack")
	check(game.apply(0, "play", 0, "none", -1) == "" and game.snapshot(1).night and game.last_event.phase_shift == "Evensong"
		and Rules.unit_attack(own.field[1]) == 4 and own.fallen == ["lin", "corrupted_dread"], "Evensong is immediate and shared")
	check(game.apply(0, "play", 0, "none", -1) == "" and own.field[2].key == "pyre_skeleton" and not own.field[2].has("ward"),
		"nighttime burial raises the latest eligible card without entry abilities")
	foe.fallen = ["wight_captain", "lin", grave.JESTER, "corrupted_dread"]
	check(game.apply(0, "play", 0, "none", -1) == "" and not game.night and Rules.unit_attack(own.field[1]) == 2,
		"Dawnsong immediately ends nighttime attack bonuses")
	check(foe.fallen == ["wight_captain", "lin"] and game.snapshot(0).sides[1].sealed == ["corrupted_dread", grave.JESTER],
		"sealed Undead leave the graveyard and remain public")
	game.start([deck, deck], false)
	for seat in [0, 1, 0]:
		game.apply(seat, "end", -1, "none", -1)
	check(not game.night and game.phase_rounds == 1, "both players share a daylight round")
	game.apply(1, "end", -1, "none", -1)
	check(game.night and game.round_number == 3 and game.last_event.phase_shift == "Evensong", "the third round begins at night")
	for seat in [0, 1, 0, 1]:
		game.apply(seat, "end", -1, "none", -1)
	check(not game.night and game.round_number == 5, "natural Dawnsong returns after two rounds of night")

func _test_jester_wagers() -> void:
	var grave := Catalog.Grave
	var deck := Catalog.recipe(grave.JESTER_DECK)
	check(Catalog.valid_deck(deck), "Jester’s Madness is a legal 60-card deck")
	var game := Rules.new()
	game.start([deck, deck], false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.hand = [grave.EYES, grave.HANDS, grave.JESTER, grave.WILD]
	own.deck = ["force", "pyre_skeleton", "wight_captain", "lin"]
	foe.deck = ["lin", "mayoi", "dark_isle"]
	foe.field[1] = _test_unit("guard", 2, 4)
	own.mana.blue = 12
	own.mana.violet = 5
	check(game.apply(0, "play", 0, "none", -1) == "" and own.hand.back() == "force" and foe.fallen == ["lin", "mayoi"],
		"Deck of Eyes prizes spells and buries two opposing cards")
	check(game.apply(0, "play", 0, "none", -1) == "" and own.field[0].key == "pyre_skeleton" and not own.field[0].has("ward"),
		"Deck of Hands puts its eligible wager into play without triggering a summon ability")
	check(game.apply(0, "play", 0, "own", 1) == "" and own.hand.back() == "wight_captain" and foe.field[1].get("skip_ready"),
		"the Jester prizes a summon and binds the opposing lane")
	own.deck = ["corrupted_dread"]
	own.fallen = [grave.EYES, grave.HANDS]
	check(game.apply(0, "play", 0, "none", -1) == "" and own.field[2].key == "corrupted_dread"
		and own.fallen == [grave.EYES, grave.HANDS], "the Wild Card repeats the latest buried wager")

func _test_mosswart_rules() -> void:
	var mire := Catalog.recipe(Catalog.ICE_TACHI_DECK)
	var masks := Catalog.recipe(Catalog.REED_MASKS_DECK)
	check(Catalog.valid_deck(mire) and Catalog.valid_deck(masks), "both Mosswart presets are legal 60-card decks")
	var game := Rules.new()
	game.start([mire, masks], false, Catalog.BRAGARA)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	check(foe.hand == Rules.BRAGARA_OPENING, "the Reed Masks have a guided opening")
	own.hand = ["green_mire_directions"]
	own.deck = [Catalog.ICE_TACHI, Catalog.MUCKER, "lin"]
	own.mana = {"blue": 6, "green": 8, "violet": 0, "red": 0}
	own.field[1] = _test_unit("mudlurk_mosswart", 2, 2)
	foe.field[0] = _test_unit("guard", 1, 3)
	foe.field[1] = _test_unit("guard", 1, 3)
	check(game.apply(0, "play", 0, "none", -1) == "" and own.hand == [Catalog.MUCKER], "directions find the Mucker")
	check(game.apply(0, "play", 0, "own", 0) == "" and own.hand == [Catalog.ICE_TACHI], "the Mucker finds the blade")
	check(_play_and_equip(game, 0, 0, 0) and foe.field[0].get("skip_ready", false)
		and "First Strike" in Rules.unit_feats(own.field[0]) and Rules.unit_attack(own.field[0]) == 4, "Ice Tachi binds and grants Opening Blow")
	check(game.apply(0, "equip", 0, "own", 1) == "" and not foe.field[1].has("skip_ready"), "moving a blade cannot bind twice in one turn")
	check(game.apply(0, "end", -1, "none", -1) == "" and not foe.field[0].ready
		and game.apply(1, "end", -1, "none", -1) == "", "the bound summon skips its ready step")
	own.mana.blue = 1
	check(game.apply(0, "equip", 0, "own", 0) == "" and game.last_event.get("tachi_bound", false), "the blade can bind again on its owner's next turn")

	game.start([masks, mire], false, Catalog.MUCKER)
	own = game.sides[0]
	foe = game.sides[1]
	check(foe.hand == Rules.MUCKER_OPENING, "the Ice Tachi quest has a guided opening")
	own.hand = ["reed_mirestep", "reed_mirestep", "reed_blade", Catalog.BRAGARA]
	own.deck = ["reed_mirestep", "reed_siltwatch", "lin"]
	own.mana = {"blue": 9, "green": 8, "violet": 6, "red": 0}
	check(game.apply(0, "play", 0, "own", 0) == "" and game.apply(0, "play", 0, "own", 1) == ""
		and own.field[0].get("crew_attack", -1) == 0, "duplicate Reed Masks do not boost one another")
	check(game.apply(0, "play", 0, "own", 2) == "" and own.field[0].get("crew_attack", -1) == 1
		and own.field[2].get("crew_attack", -1) == 1, "two different roles boost each other once")
	foe.field[2] = _test_unit("guard", 5, 5)
	own.field[2].ready = true
	check(game.apply(0, "attack", -1, "none", 2) == "" and own.field[2] == null
		and own.field[0].get("crew_attack", -1) == 0, "the bonus disappears when the other role falls")
	check(game.apply(0, "play", 0, "own", 2) == "" and "reed_siltwatch" in own.hand and "reed_mirestep" in own.deck,
		"Bragara searches for a role you do not control")

func _test_lost_light() -> void:
	var deck := Catalog.recipe(Catalog.LOST_LIGHT_DECK)
	var game := Rules.new()
	game.start([deck, deck], false, Catalog.LOST_LIGHT_GUARDIAN)
	var own := game.sides[0]
	var foe := game.sides[1]
	var sword := Catalog.LOST_LIGHT_SWORD
	var guardian := Catalog.LOST_LIGHT_GUARDIAN
	check(Catalog.valid_deck(deck) and deck.home == "holtburg" and foe.hand == Rules.LOST_LIGHT_OPENING, "the quest deck and its guided opener")
	own.hand = ["silvery_mysterious_key", guardian, "blue_fire_infusion", "red_fire_infusion", "white_fire_infusion", "blue_fire_infusion"]
	own.deck = ["glenden", sword, "superior_shield"]
	own.mana = {"red": 4, "blue": 14, "green": 4, "violet": 0}
	own.field[1] = _test_unit("guard", 1, 3)
	check(Rules.card_reason(own, "blue_fire_infusion", foe) != "", "an infusion needs a fitted blade")
	check(game.apply(0, "play", 0, "none", -1) == "" and sword in own.hand and sword not in own.deck, "the key finds the sword")
	check(game.apply(0, "play", 0, "own", 0) == "" and game.last_event.loot_found == "superior_shield",
		"the Guardian finds the shield when the sword is already drawn")
	check(game.apply(0, "play", own.hand.find(sword), "none", -1) == "" and game.apply(0, "equip", 0, "own", 0) == "",
		"the Sword of Lost Light fits normally")
	for key: String in Catalog.FIRE_INFUSIONS:
		check(game.apply(0, "play", own.hand.find(key), "own", 0) == "", "apply " + Catalog.card_name(key))
	check(game.last_event.infusion_count == 3 and "Twin Blow" in Rules.unit_feats(own.field[0])
		and "Watchful" in Rules.unit_feats(own.field[0]) and Rules.unit_attack(own.field[0]) == 6 and own.field[0].ward == 2,
		"the three fires grant their individual benefits and unlock Twin Blow")
	check(not Rules.target_is_legal(own, foe, "blue_fire_infusion", "own", 0), "each Fire Infusion can be applied once per blade")
	check(game.apply(0, "equip", 0, "own", 1) == "" and game.last_event.warded
		and Rules.unit_attack(own.field[0]) == 3 and Rules.unit_attack(own.field[1]) == 4
		and "Twin Blow" in Rules.unit_feats(own.field[1]) and "Twin Blow" not in Rules.unit_feats(own.field[0]),
		"all upgrades follow the transferred sword")
	check(game.apply(0, "attack", -1, "none", 1) == "" and foe.health == 12 and game.last_event.strikes.size() == 2
		and own.field[1].ready, "fully infused blade strikes twice and keeps its bearer upright")

func _test_winter_loot() -> void:
	var deck := Catalog.recipe(Catalog.FROST_DECK)
	var game := Rules.new()
	game.start([deck, deck], false, Catalog.FROST_MAYOR)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.deck = ["lin", "carrot_dagger", "glenden", "kara", "snowman", "deadly_iceball", "cold_shield"]
	own.hand = ["robert_snowman", "cold_shield", "honorary_snowman_token", "ice_badge", "ice_box", "snowflake",
		"snow_pie", "deadly_iceball", "huge_snowball", "poofy_snowball"]
	own.mana.blue = 30
	own.mana.green = 10
	own.health = 16
	own.field[1] = _test_unit("frost_haven_penguin", 1, 1)
	own.field[2] = _test_unit(Catalog.FROST_MAYOR, 2, 4)
	foe.field[0] = _test_unit("guard", 1, 12)
	foe.field[1] = _test_unit("guard", 1, 8)
	check(game.apply(0, "play", 0, "own", 0) == "" and own.hand.has("carrot_dagger")
		and not own.deck.has("carrot_dagger"), "Robert finds a native Carrot Dagger in the deck")
	for key: String in ["cold_shield", "honorary_snowman_token", "ice_badge", "ice_box", "snowflake", "carrot_dagger"]:
		check(game.apply(0, "play", own.hand.find(key), "none", -1) == "", "play Frost Haven artifact " + key)
	check(game.apply(0, "equip", 0, "own", 1) == "" and own.field[1].ward == 2, "Cold Shield gives Ward 2 on fit")
	check(game.apply(0, "equip", 1, "own", 1) == "" and Rules.unit_attack(own.field[1]) == 2,
		"Honorary Snowman lets a Penguin receive the Mayor's bonus")
	check(game.apply(0, "equip", 2, "own", 1) == "" and "Watchful" in Rules.unit_feats(own.field[1]),
		"the Ice Badge also recognizes an Honorary Snowman")
	check(game.apply(0, "equip", 5, "own", 0) == "", "fit the Carrot Dagger to Robert")
	own.field[0].ready = true
	check(game.apply(0, "attack", -1, "none", 0) == "" and game.last_event.carrot_bound and foe.field[0].skip_ready,
		"Carrot Dagger binds a surviving blocker after dealing damage")
	check(game.apply(0, "play", own.hand.find("snow_pie"), "none", -1) == "" and own.health == 19
		and own.field[0].ward == 1 and own.field[1].ward == 2, "Snow Pie heals and wards without reducing an existing Ward")
	check(game.apply(0, "play", own.hand.find("poofy_snowball"), "face", -1) == "" and not game.last_event.has("snowflake_drawn"),
		"direct player damage does not spend Snowflake")
	check(game.apply(0, "play", own.hand.find("deadly_iceball"), "foe", 1) == "" and foe.field[1].health == 5
		and foe.field[1].skip_ready and own.hand.has("lin") and game.last_event.snowflake_drawn,
		"Deadly Iceball binds a surviving target and Snowflake draws once")
	check(game.apply(0, "play", own.hand.find("huge_snowball"), "none", -1) == "" and foe.field[1].health == 3
		and game.last_event.wave_damage.size() == 2 and not game.last_event.has("snowflake_drawn"), "Huge Snowball rolls through the enemy line")
	own.field[1].erase("ward")
	own.field[0].erase("ward")
	game.apply(0, "end", -1, "none", -1)
	game.apply(1, "end", -1, "none", -1)
	check(own.field[1].ward == 2 and own.field[0].ward == 1 and not own.has("snowflake_used"),
		"Cold Shield and Ice Box renew Ward and Snowflake resets")
	own.mana.blue = 3
	check(game.apply(0, "equip", 1, "own", 0) == "" and Rules.unit_attack(own.field[1]) == 1
		and "Watchful" not in Rules.unit_feats(own.field[1]), "moving Honorary Snowman immediately removes its synergies")
	for key: String in ["carrot_dagger", "cold_shield", "ice_badge", "ice_box", "honorary_snowman_token",
		"snowflake", "deadly_iceball", "huge_snowball", "snow_pie"]:
		check(ResourceLoader.exists("res://assets/arena/card-item-%s.res" % key), "native Frost Haven item " + key)

func _test_winter_rules() -> void:
	var deck := Catalog.recipe(Catalog.FROST_DECK)
	check(Catalog.valid_deck(deck) and deck.home == Catalog.FROST_HAVEN, "60-card Frost Haven deck")
	var game := Rules.new()
	game.start([deck, deck], false, Catalog.FROST_MAYOR)
	var own := game.sides[0]
	var foe := game.sides[1]
	check(foe.hand == Rules.MAYOR_OPENING and foe.avatar == Catalog.FROST_MAYOR, "Mayor uses Frost Haven's opening")
	own.hand = ["snowman_sentry", "sam_snowman", "elijah_snowman", Catalog.FROST_MAYOR]
	own.mana.blue = 13
	foe.field[0] = _test_unit("guard", 2, 3)
	check(game.apply(0, "play", 0, "own", 0) == "" and foe.field[0].skip_ready, "Sentry binds the opposing summon")
	check(game.apply(0, "play", 0, "own", 2) == "" and own.hand.has("poofy_snowball"), "Sam packs a snowball")
	check(game.apply(0, "play", 0, "own", 1) == "" and own.field[0].ward == 2 and own.field[2].ward == 2,
		"Elijah wards adjacent Snowmen")
	check(game.apply(0, "play", own.hand.find("poofy_snowball"), "face", -1) == "" and foe.health == 19,
		"Poofy Snowball can hit the opposing player")
	own.field[1] = null
	check(game.apply(0, "play", own.hand.find(Catalog.FROST_MAYOR), "own", 1) == ""
		and Rules.unit_attack(own.field[0]) == 3 and Rules.unit_attack(own.field[1]) == 2,
		"the Mayor boosts other Snowmen")
	game.apply(0, "end", -1, "none", -1)
	check(not foe.field[0].ready and not foe.field[0].has("skip_ready"), "bound opponent skips its next ready step")
	foe.hand = ["force"]
	foe.mana.blue = 3
	own.field[1].health = 1
	check(game.apply(1, "play", 0, "foe", 1) == "" and own.field[1] == null and Rules.unit_attack(own.field[0]) == 2,
		"losing the Mayor removes the Snowman bonus")
	var profile := Progression.new()
	var chapter := Progression.CHAPTERS.find(Progression.chapter(Catalog.FROST_MAYOR))
	check(not profile.available(chapter), "Frost Haven story side duel starts locked")
	profile.cleared.append("thorsten_legend")
	check(profile.available(chapter), "Cragstone unlocks the Frost Haven story duel")

func _test_flock_rules() -> void:
	var deck := Catalog.recipe(Catalog.FLOCK_DECK)
	check(Catalog.valid_deck(deck) and Catalog.CHICKEN not in deck.cards
		and Catalog.COLONEL in deck.cards and Catalog.FEED_SACK in deck.cards, "playable 60-card flock deck")
	check(Progression.chapter(Catalog.COLONEL)[2] == "holtburg_menhir"
		and Progression.prerequisite(Progression.CHAPTERS.find(Progression.chapter(Catalog.COLONEL))) == "elysa_legend",
		"the colonel is a side challenge after Elysa")
	var game := Rules.new()
	game.start([deck, deck], false, Catalog.COLONEL)
	var own := game.sides[0]
	var foe := game.sides[1]
	check(foe.name == "the colonel" and foe.avatar == Catalog.COLONEL and foe.hand == Rules.COLONEL_OPENING,
		"the colonel uses his existing avatar and themed opener")
	own.hand = ["thunder_chicken", "mosswart_shaman", Catalog.FEED_SACK]
	own.mana = {"green": 4, "blue": 2, "red": 3, "violet": 0}
	check(game.apply(0, "play", 0, "own", 0) == "" and game.last_event.confluence and own.mana.blue == 1,
		"Confluence pays blue mana before generic mana")
	check(game.apply(0, "play", 0, "own", 2) == "" and "Watchful" in Rules.unit_feats(own.field[2]), "green and blue Shaman")
	check(game.apply(0, "play", 0, "none", -1) == "", "standalone Feed Sack")
	game.apply(0, "end", -1, "none", -1)
	game.apply(1, "end", -1, "none", -1)
	check(own.field[1] != null and own.field[1].key == Catalog.CHICKEN and game.last_event.hatched == 1,
		"Feed Sack hatches a Chicken on the next turn")
	check(game.apply(0, "attack", -1, "none", 0) == "" and foe.health == 14 and game.last_event.strikes.size() == 2
		and own.field[0].ready and not own.field[0].get("tapped", false)
		and not Rules.can_attack(own.field[0]), "Twin Blow hits twice and Watchful stays upright without a second attack")
	check(game.apply(0, "attack", -1, "none", 2) == "" and game.apply(0, "tap_shaman", 2, "none", -1) == ""
		and own.mana.green == 1, "Watchful Shaman can channel after attacking")
	own.hand = ["scatter_feed", "scatter_feed", "scatter_feed"]
	own.mana.green = 6
	for _cast in 3:
		check(game.apply(0, "play", 0, "none", -1) == "", "Scatter Feed can hatch into a flank")
	check(own.field[1].pack_size == Catalog.FLOCK_LIMIT and own.field[1].health == 6 and game.last_event.hatched == 1,
		"Chicken tokens stack up to six and use flock stats")
	foe.field[0] = _test_unit("guard", 2, 4)
	game.apply(0, "end", -1, "none", -1)
	foe.hand = ["portal_recall"]
	foe.mana.blue = 3
	check(game.apply(1, "play", 0, "foe", 1) == "" and own.field[1] == null and Catalog.CHICKEN not in own.hand
		and Catalog.CHICKEN not in own.fallen, "recalling Chicken tokens disperses them")
	game.apply(1, "end", -1, "none", -1)
	check(Rules.can_attack(own.field[0]) and game.apply(0, "attack", -1, "none", 0) == ""
		and game.last_event.strikes.size() == 2 and game.last_event.counter == 2 and foe.field[0] == null,
		"Twin Blow strikes before and during ordinary retaliation")
	var hints := Catalog.hinted_rules("thunder_chicken")
	check(hints.contains("[u]Watchful[/u]") and hints.contains("[u]Twin Blow[/u]")
		and hints.contains("[u]Confluence[/u]"), "mechanic words carry inspectable hover hints")

func _test_leyline_rules() -> void:
	var deck := Catalog.recipe(Catalog.KNATH_DECK)
	check(Catalog.valid_deck(deck) and deck.cards.count(Catalog.CONDUIT) == 4
		and deck.cards.filter(func(key: String) -> bool: return Catalog.creature_type(key) == "K’nath").size() == 19,
		"the K’nath preset is a full 60-card deck with its mana engine")
	var game := Rules.new()
	game.start([deck, Catalog.starter("Gaerlan")], false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.hand = [Catalog.CONDUIT, Catalog.CONDUIT, "knath_shard", "knath_mother"]
	own.mana.green = 3
	check(game.apply(0, "play", 0, "none", -1) != "" and game.apply(0, "play", 0, "conduit_color", 4) != ""
		and own.mana.green == 3, "casting validates color before spending mana")
	check(game.apply(0, "play", 0, "conduit_color", 1) == "" and own.mana.green == 0
		and game.snapshot(1).sides[0].equipment[0].color == "blue", "colorless casting spends any colors and publishes the tuned color")
	check(game.apply(0, "tap_conduit", 0, "none", -1) == "" and own.mana.blue == 2
		and game.apply(0, "tap_conduit", 0, "none", -1) != "", "a Conduit channels precisely two mana and exhausts")
	check(game.apply(0, "play", 1, "own", 0) == "" and Rules.unit_attack(own.field[0]) == 3
		and game.apply(0, "equip", 0, "own", 0) != "", "the Leyline helps K’nath that arrive later and stays standalone")
	own.mana.violet = 10
	check(game.apply(0, "play", 0, "conduit_color", 3) == "" and game.apply(0, "tap_conduit", 1, "none", -1) == ""
		and Rules.unit_attack(own.field[0]) == 3, "multiple Conduits do not stack the turn bonus")
	check(game.apply(0, "play", 0, "own", 1) == "" and Rules.mana_source_color(own, "tap_conduit", 0) == "blue"
		and Rules.mana_source_color(own, "tap_conduit", 1) == "violet", "Mother readies both separate copies")
	check(game.apply(0, "tap_conduit", 0, "none", -1) == "" and Rules.unit_attack(own.field[0]) == 3
		and game.apply(0, "end", -1, "none", -1) == "" and Rules.unit_attack(own.field[0]) == 2, "extra channel pays out and the bonus expires")
	foe.hand = ["nullify_item_magic"]
	foe.mana.blue = 2
	check(game.apply(1, "play", 0, "foe_equipment", 1) == "" and own.fallen.has(Catalog.CONDUIT),
		"Nullify can also destroy a standalone mana artifact")

func _test_equipment_rules() -> void:
	var game := Rules.new()
	game.start([Catalog.recipe(Catalog.FOUNDRY_DECK), Catalog.recipe(Catalog.ARSENAL_DECK)], false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.hand = ["atlan_sword", "atlan_sword", "quiddity_orb", "focusing_stone"]
	own.mana = {"green": 3, "blue": 3, "red": 8, "violet": 0}
	check(game.apply(0, "play", 0, "own", 0) != "" and game.revision == 0, "playing Equipment requires no bearer target")
	check(game.apply(0, "play", 0, "none", -1) == ""
		and game.snapshot(1).sides[0].equipment[0].lane == -1, "unattached Equipment enters play with an empty field")
	own.field[0] = _test_unit("sandstone_golem", 2, 3)
	own.field[1] = _test_unit("guard", 2, 2)
	own.field[0].summoning = true
	own.field[0].ready = false
	check(game.apply(0, "equip", 0, "own", 0) == "" and _play_and_equip(game, 0, 0, 0), "two copies stack on a single bearer")
	check(own.field[0].ready and Rules.unit_attack(own.field[0]) == 5
		and own.equipment[0].id != own.equipment[1].id, "multiple copies retain independent identity, stats, and Haste")
	check(game.apply(0, "equip", 1, "own", 1) == "" and own.field[0].equipment[0].id == own.equipment[0].id
		and Rules.unit_attack(own.field[0]) == 4 and Rules.unit_attack(own.field[1]) == 3, "moving one copy leaves the original attached")
	var stock: int = own.deck.size()
	check(_play_and_equip(game, 0, 0, 0) and own.deck.size() == stock - 2, "the Orb draws on first attachment")
	check(game.apply(0, "equip", 2, "own", 1) == "" and own.deck.size() == stock - 2, "a transferred Orb cannot draw again")
	check(game.apply(0, "equip", 2, "own", 1) != "" and game.apply(1, "equip", 0, "own", 0) != "", "a repeated attach and an opponent turn are rejected")
	check(game.apply(0, "play", 0, "none", -1) == "" and game.apply(0, "tap_stone", 3, "none", -1) == ""
		and game.apply(0, "tap_stone", 3, "none", -1) != "", "an unattached Focusing Stone taps independently")
	game.apply(0, "end", -1, "none", -1)
	foe.hand = ["portal_recall", "nullify_item_magic", "lightning_bolt"]
	foe.mana.blue = 20
	check(game.apply(1, "play", 0, "foe", 0) == "" and own.equipment[0].lane == -1, "recall detaches Equipment without removing it")
	check(game.apply(1, "play", 0, "foe_equipment", 0) == "" and own.equipment.size() == 3
		and own.fallen == ["atlan_sword"] and own.equipment[0].lane == 1, "Nullify destroys an exact, unattached copy")
	check(game.apply(1, "play", 0, "foe", 1) == "" and own.field[1] == null
		and own.equipment.all(func(item: Dictionary) -> bool: return item.lane == -1), "all remaining gear survives the bearer's defeat")
	game.apply(1, "end", -1, "none", -1)
	check(game.apply(0, "tap_stone", 2, "none", -1) == "" and own.mana.green == 1, "Equipment readies on its controller's next turn")
	own.field[2] = _test_unit("guard", 2, 3)
	check(game.apply(0, "equip", 1, "own", 2) == "" and own.deck.size() == stock - 3
		and own.field[2].health == 4, "a fallen bearer's Orb can be reused without restoring its draw")

func _test_construct_decks() -> void:
	var decks := [Catalog.recipe(Catalog.FOUNDRY_DECK), Catalog.recipe(Catalog.ARSENAL_DECK)]
	for deck: Dictionary in decks:
		var kinds := {"town": 0, "unit": 0, "artifact": 0}
		for key: String in deck.cards:
			var kind: String = Catalog.CARDS[key][2]
			if not check(kinds.has(kind), "Construct decks run only mana, Constructs and artifacts"): continue
			kinds[kind] += 1
			if kind == "unit": check(Catalog.is_construct(key), "Construct summon " + key)
		check(kinds == {"town": 24, "unit": 20, "artifact": 16}, "60-card Construct deck composition")
	check(ResourceLoader.exists("res://assets/arena/card-item-aetherium_power_core.res"), "DAT model for the Aetherium Power Core")
	var game := Rules.new()
	game.start(decks, false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.mana.red = 5
	own.hand = ["sandstone_golem", "atlan_sword"]
	check(game.apply(0, "play", 0, "own", 0) == "" and _play_and_equip(game, 0, 0, 0),
		"Atlan Sword equips the Sandstone Golem")
	check(own.field[0].ready and Rules.unit_attack(own.field[0]) == 4 and "Trample" in Rules.unit_feats(own.field[0]),
		"Temper and weapon buffs combine with Haste")
	foe.field[0] = _test_unit("guard", 1, 1)
	check(game.apply(0, "attack", -1, "none", 0) == "" and game.last_event.trample == 3 and foe.health == 16,
		"Tempered golem tramples and Atlan Sword hits the opponent")
	game.apply(0, "end", -1, "none", -1)
	foe.hand = ["nullify_item_magic"]
	foe.mana.blue = 2
	check(game.apply(1, "play", 0, "foe_equipment", 0) == "" and Rules.unit_attack(own.field[0]) == 2
		and "Trample" not in Rules.unit_feats(own.field[0]), "removing the equipment ends Temper")

	game.start(decks, false)
	own = game.sides[0]
	foe = game.sides[1]
	own.mana.blue = 16
	own.hand = ["iron_blade_trooper", "aetherium_power_core", "copper_cog_guardian", "asheron_raiment", "kierien_watcher"]
	var initial_stock: int = own.deck.size()
	check(game.apply(0, "play", 0, "own", 0) == "" and _play_and_equip(game, 0, 0, 0),
		"Core equips and powers a Gear Knight")
	check(own.field[0].ward == 2 and own.deck.size() == initial_stock - 1 and game.last_event.drawn == 1,
		"Core wards and draws for a Gear Knight")
	own.field[0].erase("ward")
	check(game.apply(0, "play", 0, "own", 1) == "" and own.field[0].ward == 2 and game.last_event.warded_lanes == [0],
		"Copper Cog Guardian restores the equipped ally's ward")
	check(_play_and_equip(game, 0, 0, 1), "equip second Construct for the lockdown")
	foe.field = [_test_unit("guard", 2, 4), _test_unit("archer", 2, 3), _test_unit("cinder", 2, 3)]
	check(game.apply(0, "play", 0, "own", 2) == "" and game.last_event.bound_lanes == [0, 1]
		and foe.field[0].skip_ready and foe.field[1].skip_ready and foe.field[2].ready,
		"Kierien binds precisely the lanes facing equipped Constructs")

func _test_graveyard() -> void:
	var game := Rules.new()
	var decks := [Catalog.recipe(Catalog.GRAVE_RAT_DECK), Catalog.starter("Gaerlan")]
	var profile := Progression.new()
	profile.save_path = "user://grave-rat-%s.json" % OS.get_process_id()
	var recipe: Dictionary = decks[0]
	profile.owned = Progression.counts_for(recipe)
	profile.owned.erase("grave_rat")
	var chapter := Progression.CHAPTERS.find(Progression.chapter(Progression.GRAVE_RAT_UNLOCK))
	profile.cleared.assign([Progression.prerequisite(chapter), Progression.GRAVE_RAT_UNLOCK])
	check(not profile.supports(recipe), "a locked Rat cannot be added even when the rest of the deck is owned")
	check("Grave Rat" in profile.reward("rat-replay", Progression.GRAVE_RAT_UNLOCK, false)
		and profile.count("grave_rat") == 1 and profile.supports(recipe), "a Rytheran replay unlocks all 18 deck copies with one card")
	game.start(decks, false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.mana.violet = 20
	own.hand = ["grave_rat", "grave_rat", "grave_rat", "grave_rat", "grave_rat", "grave_rat", "grave_rat", "grave_rat", "book_of_eibhil"]
	for lane in [0, 1, 2, 0, 0]:
		check(game.apply(0, "play", 0, "own", lane) == "", "Rats can found or reinforce a pack")
	own.field[0].health -= 1
	check(game.apply(0, "play", 0, "own", 0) == "" and game.apply(0, "play", 0, "own", 1) == "",
		"Rats reinforce an occupied board")
	check(Rules.unit_attack(own.field[0]) == 7 and Rules.unit_attack(own.field[2]) == 7
		and own.field[0].max_health == 7 and own.field[0].health == 6, "shared attack counts all bodies and reinforcement preserves damage")
	check(game.apply(0, "play", 0, "own", 0) != "" and own.hand[0] == "grave_rat", "four-rat pack cap leaves the fifth card in hand")
	check(_play_and_equip(game, 0, 1, 2) and game.apply(0, "end", -1, "none", -1) == "", "equip Book of Eibhil")
	foe.hand = ["portal_recall", "lightning_arc"]
	foe.mana.blue = 8
	check(game.apply(1, "play", 0, "foe", 1) == "" and own.hand.count("grave_rat") == 3
		and Rules.unit_attack(own.field[2]) == 7, "recall returns all copies and removes the reclaimed Rats’ attack bonus")
	check(game.apply(1, "play", 0, "foe", 0) == "" and own.fallen.count("grave_rat") == 4
		and Rules.unit_attack(own.field[2]) == 3, "lethal damage puts every member in the graveyard")
	check(game.apply(1, "end", -1, "none", -1) == "", "Rats ready next turn")
	foe.deck = ["lin"]
	check(game.apply(0, "attack", -1, "none", 2) == "" and foe.deck.is_empty()
		and game.last_event.milled == 1 and foe.fallen == ["lin"] and game.winner == -1, "Book mills remaining cards without a premature loss")
	check(game.apply(0, "end", -1, "none", -1) == "" and game.winner == 0, "an empty deck loses on the next required draw")

	game.start(decks, false)
	own = game.sides[0]
	own.mana.violet = 6
	own.hand = ["dericost_tome", "rytherans_apprentice"]
	own.field[0] = _test_unit("grave_rat", 1, 4)
	own.deck = ["dereth_graveyard", "skeleton_bone_knight", "nether_bolt", "grave_rat"]
	check(_play_and_equip(game, 0, 0, 0) and game.last_event.milled == 3
		and game.snapshot(1).sides[0].graveyard.size() == 3, "Tome mills three public cards into the owner's graveyard")
	check(game.apply(0, "play", 0, "own", 1) == "" and game.last_event.raised_lane == 2
		and own.field[2].key == "skeleton_bone_knight" and not own.field[2].ready, "Apprentice raises the freshest eligible Undead")
	check(own.fallen == ["dereth_graveyard", "nether_bolt"] and not game._recover_fallen(own),
		"neither reanimation nor older summon recovery takes milled lands or spells")

func _test_olthoi_hive() -> void:
	var brood := Catalog.recipe(Catalog.OLTHOI_DECK)
	check(brood.cards.filter(func(key: String) -> bool: return key in Catalog.OLTHOI_HIVE).size() == 30, "30 Olthoi in the brood deck")
	for key: String in Catalog.CARDS:
		check((key in Catalog.OLTHOI_HIVE) == (Catalog.creature_type(key) == "Olthoi"), "Olthoi Hive coverage for " + key)
	var game := Rules.new()
	var decks := [brood, Catalog.recipe("Quiddity Countermagic")]
	game.start(decks, false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.hand = ["olthoi_worker", "olthoi_gardener", "olthoi_warrior"]
	own.mana.green = 7
	check(game.apply(0, "play", 0, "own", 0) == "", "summon Hive Worker")
	check(own.field[0].health == 3 and not own.field[0].ready, "Worker shares health with itself")
	check(game.apply(0, "play", 0, "own", 1) == "", "summon Hive Gardener")
	check(Rules.unit_attack(own.field[0]) == 1 and own.field[1].health == 3, "Worker and Gardener stat bonuses apply to each other")
	check(game.apply(0, "play", 0, "own", 2) == "", "summon Hive Warrior")
	check(own.field.all(func(unit: Dictionary) -> bool: return unit.ready and "Haste" in Rules.unit_feats(unit)),
		"all fresh Olthoi gain Haste when the Warrior arrives")
	foe.field[2] = _test_unit("olthoi_soldier", 5, 6)
	check(game.apply(0, "attack", -1, "none", 2) == "" and own.field[2] == null, "First Strike removes the Hive Warrior")
	check(not own.field[0].ready and not own.field[1].ready and "Haste" not in Rules.unit_feats(own.field[0]),
		"fresh allies lose the Warrior's Haste as soon as it dies")
	check(Rules.unit_attack(foe.field[2]) == 5 and foe.field[2].health == 6, "Hive attack and health do not cross sides")
	own.field[1].health = 1
	check(game.apply(0, "end", -1, "none", -1) == "", "pass the turn")
	foe.hand = ["portal_recall"]
	foe.mana.blue = 4
	check(game.apply(1, "play", 0, "foe", 0) == "" and own.field[0] == null and own.field[1] == null
		and own.hand.has("olthoi_worker") and own.fallen.has("olthoi_gardener"), "removing a health source can defeat an injured ally")

	game.start(decks, false)
	own = game.sides[0]
	foe = game.sides[1]
	own.field[2] = _test_unit("olthoi_worker", 1, 3)
	own.hand = ["olthoi_needler", "olthoi_needler", "young_olthoi_queen"]
	own.mana.green = 10
	for lane in [0, 1]:
		check(game.apply(0, "play", 0, "own", lane) == "", "summon a Hive Needler")
	check(game.apply(0, "attack", -1, "none", 2) == "" and foe.poison == 1, "Duplicate Needlers share one Venom bonus")
	check(game.apply(0, "end", -1, "none", -1) == "", "pass to the opponent")
	foe.hand = ["portal_recall"]
	foe.mana.blue = 4
	check(game.apply(1, "play", 0, "foe", 1) == "" and own.field[1] == null
		and "Venom 1" in Rules.unit_feats(own.field[2]), "The remaining Needler still supplies Venom")
	check(game.apply(1, "end", -1, "none", -1) == "", "round advances")
	own.field[2] = null
	own.field[0].health -= 1
	own.mana.green = 6
	check(game.apply(0, "play", 0, "own", 2) == "" and Rules.unit_attack(own.field[0]) == 3
		and own.field[0].max_health == 4 and own.field[0].health == 3 and "Trample" in Rules.unit_feats(own.field[0]),
		"Queen shares +2/+2 and Trample while existing damage persists")

func _test_battle_mechanics() -> void:
	var game := Rules.new()
	game.start([Catalog.recipe("Blackmire Venom"), Catalog.recipe("Quiddity Countermagic")], false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.field[0] = _test_unit("red_phyntos_wasp", 2, 3)
	foe.field[0] = _test_unit("virindi_servant", 3, 4)
	check(game.apply(0, "attack", -1, "none", 0) == "" and foe.health == 18 and foe.poison == 1
		and foe.field[0].health == 4 and game.last_event.zone == "face" and game.last_event.flying
		and own.field[0].tapped, "a flying Venom attacker bypasses a ground blocker and taps")
	own.field[0] = _test_unit("mire_phyntos_wasp", 2, 3)
	_seed_equipment(foe, "black_cloud_bow", 0)
	check(game.apply(0, "attack", -1, "none", 0) == "" and foe.health == 18 and foe.poison == 1
		and own.field[0] == null and game.last_event.zone == "foe", "an equipped bow grants Reach and First Strike")
	check(Rules.lane_blocker(_test_unit("blue_wasp", 1, 1), _test_unit("green_wasp", 1, 1)) != null,
		"Flying blocks Flying")
	own.field[0] = _test_unit("virulent_grievver", 3, 5)
	own.field[1] = _test_unit("gigas_lugian", 3, 4)
	foe.equipment.clear()
	foe.field[0] = _test_unit("guard", 1, 6)
	foe.field[0].ward = 1
	own.hand = ["might_of_the_lugians"]
	own.mana.green = 4
	check(game.apply(0, "play", 0, "none", -1) == "" and Rules.unit_attack(own.field[1]) == 5
		and "Trample" in Rules.unit_feats(own.field[1]), "Might of the Lugians grants team power and Trample")
	check(game.apply(0, "attack", -1, "none", 0) == "" and foe.field[0] == null
		and foe.health == 15 and foe.poison == 3 and game.last_event.trample == 3,
		"Deathtouch assigns one lethal damage after ward and Trample carries the rest and Venom")
	check(game.apply(0, "end", -1, "none", -1) == "" and Rules.unit_attack(own.field[1]) == 3
		and "Trample" not in Rules.unit_feats(own.field[1]), "the Overrun buff wears off at end of turn")
	foe.hand = ["devour_all_magic_other", "devour_all_magic_other"]
	foe.mana.blue = 4
	check(game.apply(1, "play", 0, "none", -1) == "" and game.snapshot(0).sides[1].prepared_dispel,
		"prepared countermagic is visible from the other seat")
	check(game.apply(1, "play", 0, "none", -1) != "" and foe.mana.blue == 2, "prepared counters cannot stack")
	check(game.apply(1, "end", -1, "none", -1) == "" and own.field[0].ready and not own.field[0].has("tapped"),
		"the attacker untaps on its next turn")
	own.hand = ["rebel", "force", "force"]
	own.mana.green = 1
	own.mana.blue = 4
	check(game.apply(0, "play", 0, "own", 2) == "" and foe.prepared_dispel, "summons bypass the counter")
	check(game.apply(0, "play", 0, "face", -1) == "" and game.last_event.kind == "countered"
		and own.mana.blue == 3 and not foe.prepared_dispel and foe.health == 15, "the counter consumes the spell and its paid mana")
	check(game.apply(0, "play", 0, "face", -1) == "" and foe.health == 12, "a following spell resolves normally")
	own.health = 15
	own.field[2] = _test_unit("aerfalle_legend", 3, 5)
	check(game.apply(0, "attack", -1, "none", 2) == "" and own.health == 18 and game.last_event.lifelink == 3,
		"Lifelink restores health after combat damage")
	foe.poison = 9
	own.field[1] = _test_unit("red_phyntos_wasp", 2, 3)
	check(game.apply(0, "attack", -1, "none", 1) == "" and game.winner == 0
		and foe.health == 7 and foe.poison == Rules.POISON_LIMIT and "poison" in game.reason,
		"ten poison counters win with the opponent still above zero health")

func _test_airborne_blockers() -> void:
	var game := Rules.new()
	game.start([Catalog.recipe("Holtburg Wilds"), Catalog.recipe("Blackmire Venom")], false)
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.field[0] = _test_unit("dire_champion_monouga", 8, 11)
	foe.field[0] = _test_unit("gold_phyntos_wasp", 4, 5)
	foe.field[0].ward = 2
	check(game._damage_trade(own.field[0], foe.field[0]) == [4, 5, 1, true, false],
		"The AI previews both strikes, Ward, and Breakthrough against an Airborne blocker")
	check(game.apply(0, "attack", -1, "none", 0) == "" and game.last_event.zone == "foe"
		and own.field[0].health == 7 and foe.field[0] == null
		and game.last_event.trample == 1 and foe.health == Rules.STARTING_HEALTH - 1,
		"A ground attacker and Airborne blocker trade damage, and excess Breakthrough hits the player")

	own.field[1] = _test_unit("invading_iron_blade_phalanx", 1, 2)
	foe.field[1] = _test_unit("blue_wasp", 1, 2)
	check(game.apply(0, "attack", -1, "none", 1) == ""
		and own.field[1].health == 1 and foe.field[1].health == 1, "Skyguard hits an Airborne blocker")

	own.field[2] = _test_unit("guard", 3, 4)
	foe.field[2] = _test_unit("red_phyntos_wasp", 2, 3)
	own.hand = ["black_cloud_bow"]
	own.mana.blue = 3
	check(_play_and_equip(game, 0, 0, 2) and game.apply(0, "attack", -1, "none", 2) == ""
		and own.field[2].health == 4 and foe.field[2] == null,
		"Opening Blow from an equipped bow can defeat an Airborne blocker before it hits back")

	own.field[2] = _test_unit("blue_wasp", 1, 2)
	foe.field[2] = _test_unit("green_wasp", 1, 2)
	check(game.apply(0, "attack", -1, "none", 2) == ""
		and own.field[2].health == 1 and foe.field[2].health == 1, "Airborne summons can trade combat damage")

	own.hand = ["force"]
	own.mana.blue = 1
	check(game.apply(0, "play", 0, "foe", 2) == "" and foe.field[2] == null,
		"A direct spell can still damage an Airborne summon")

func battle_mechanics_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var connection = main.session
	connection.solo(Catalog.recipe("Blackmire Venom"), Catalog.recipe("Quiddity Countermagic"))
	var own: Dictionary = connection.game.sides[0]
	var foe: Dictionary = connection.game.sides[1]
	own.hand = ["acid_stream", "might_of_the_lugians", "gold_phyntos_wasp", "blackmire_swamp", "armor_other"]
	own.mana.green = 6
	own.field[0] = _test_unit("mire_phyntos_wasp", 2, 3)
	own.field[2] = _test_unit("virulent_grievver", 3, 4)
	foe.field[0] = _test_unit("virindi_servant", 3, 4)
	foe.field[2] = _test_unit("virindi_director", 3, 6)
	foe.prepared_dispel = true
	connection._publish()
	await process_frame
	check(main.find_child("DispelStatus", true, false) != null, "prepared counter appears in the tabletop HUD")
	connection.request("play", 0, "face")
	check(connection.view.effect.kind == "countered" and foe.health == 20, "the tabletop plays the counter cue")
	await create_timer(.82).timeout
	main.find_child("OwnLane_0", true, false).pressed.emit()
	var hero := main.find_child("OpponentFace", true, false) as Button
	if not check(not hero.disabled and main._attack_hits_player(), "the hero is targetable when Flying bypasses a blocker"): return
	hero.pressed.emit()
	check(connection.view.effect.flying and connection.view.effect.zone == "face" and foe.poison == 2
		and main.find_child("PoisonStatus", true, false) != null, "the HUD displays the poison from a flying attack")
	await create_timer(.90).timeout
	await screenshot("Siege-of-Dereth-Flying-and-Poison")
	own.field[0] = _test_unit("guard", 3, 4)
	foe.field[0] = _test_unit("red_phyntos_wasp", 2, 3)
	connection._publish()
	main.find_child("OwnLane_0", true, false).pressed.emit()
	var status := main.find_child("ActionStatus", true, false) as Label
	check(not main._attack_hits_player() and "opposing summon" in status.text,
		"The tabletop targets the Airborne blocker for a ground attack")
	main.find_child("FoeLane_0", true, false).pressed.emit()
	check(connection.view.effect.amount == 3 and connection.view.effect.counter == 2
		and own.field[0].health == 2 and foe.field[0] == null,
		"The tabletop receives combat damage from both the ground attacker and Airborne blocker")
	if not failed: print("PASS flying targets the hero in the live arena, poison HUD, prepared counter, and Airborne blocks")

func _test_legends() -> void:
	var game := Rules.new()
	var decks := [Catalog.recipe("Asheron’s Crystal Ward"), Catalog.recipe("Hopeslayer’s Sending")]
	game.start(decks, false)
	game.sides[0].hand = ["asheron_legend", "asheron_legend"]
	game.sides[0].mana.blue = 10
	game.sides[1].field[1] = _test_unit("shadow_captain", 3, 3)
	check(game.apply(0, "play", 0, "own", 1) == "" and game.last_event.crystal_prison, "Asheron binds the opposing lane")
	check(game.apply(0, "play", 0, "own", 0) != "", "same legend cannot occupy two of your lanes")
	check(game.apply(0, "end", -1, "none", -1) == "" and not game.sides[1].field[1].ready, "Crystal Prison skips the next ready step")
	game.apply(1, "end", -1, "none", -1)
	game.apply(0, "end", -1, "none", -1)
	check(game.sides[1].field[1].ready, "the bound summon readies the following turn")

	game.start(decks, false)
	game.sides[0].field[0] = _test_unit("baelzharon_legend", 6, 5)
	game.sides[1].field[0] = _test_unit("platinum_golem", 3, 6)
	check(game.apply(0, "attack", -1, "none", 0) == "" and game.sides[1].health == 19 and game.last_event.trample == 0, "Fourth Sending damages the opponent through a full block")
	game.apply(0, "end", -1, "none", -1)
	game.apply(1, "end", -1, "none", -1)
	check(game.apply(0, "attack", -1, "none", 0) == "" and game.last_event.amount == 7 and game.sides[1].health == 12, "Fourth Sending also applies in an open lane")

	game.start(decks, false)
	game.sides[0].hand = ["martine_legend", "force", "force", "force"]
	game.sides[0].mana.blue = 8
	game.sides[1].field[0] = _test_unit("platinum_golem", 3, 6)
	check(game.apply(0, "play", 0, "own", 1) == "", "Martine summons")
	check(game.apply(0, "play", 0, "foe", 0) == "" and game.sides[1].field[0].health == 2 and game.last_event.martine_lane == 1, "Martine boosts War Magic aimed at a summon")
	check(game.apply(0, "play", 0, "face", -1) == "" and game.sides[1].health == 17 and not game.last_event.has("virindi_resonance"), "same turn cannot use Virindi Resonance twice")
	game.apply(0, "end", -1, "none", -1)
	game.apply(1, "end", -1, "none", -1)
	game.sides[0].mana.blue = 2
	check(game.apply(0, "play", 0, "face", -1) == "" and game.sides[1].health == 13, "Virindi Resonance refreshes next turn")

	game.start(decks, false)
	game.sides[0].hand = ["shock_wave"]
	game.sides[0].mana.red = 3
	game.sides[1].field[0] = _test_unit("thorsten_legend", 4, 5)
	game.sides[1].field[1] = _test_unit("royal_guardian", 2, 3)
	game.sides[1].field[1].health = 1
	check(game.apply(0, "play", 0, "foe", 0) == "" and game.sides[1].field[0] == null and game.last_event.last_stands == [1], "Thorsten's defeat sends the Last Stand cue")
	var ally: Dictionary = game.sides[1].field[1]
	check(ally.attack == 3 and ally.health == 2 and ally.max_health == 4, "Last Stand grants +1/+1 while preserving existing damage")

func _test_unit(key: String, attack: int, health: int) -> Dictionary:
	return {"key": key, "attack": attack, "health": health, "max_health": health, "ready": true}

func _play_and_equip(game: RefCounted, seat: int, hand_index: int, lane: int) -> bool:
	var gear: Array = game.sides[seat].equipment
	var index := gear.size()
	return game.apply(seat, "play", hand_index, "none", -1) == "" and game.apply(seat, "equip", index, "own", lane) == ""

func _seed_equipment(side: Dictionary, key: String, lane: int) -> void:
	var item := {"key": key, "id": -1 - side.equipment.size(), "lane": lane}
	side.equipment.append(item)
	if lane >= 0:
		var unit: Dictionary = side.field[lane]
		if not unit.has("equipment"): unit.equipment = []
		unit.equipment.append(item)

func _test_legacy_deck() -> void:
	var legacy := DeckStore.new()
	var cards := ["holtburg_menhir", "drudge_skulker", "cragstone_axe", "glenden", "drink", "rally"]
	legacy.decks = [{"name": "My old deck", "home": "holtburg", "cards": cards + cards + cards + cards}]
	var formerly_legal := Catalog.starter("Elysa")
	formerly_legal.cards[formerly_legal.cards.find("drink")] = "force"
	legacy.decks.append(formerly_legal)
	legacy.save()
	var restored := DeckStore.new()
	restored.restore()
	check(restored.decks == legacy.decks, "existing save keeps the same list, starting location, and order")
	check(not restored.can_play(restored.decks[1]) and restored.import_account_deck(formerly_legal),
		"over-limit saved and account lists remain editable")
	restored.selected = 0
	check(Catalog.valid_deck(restored.current(), true) and not Catalog.valid_deck(restored.current()), "old deck loads as a draft")
	var saved_draft: Dictionary = restored.current().duplicate(true)
	restored.add_recipe("Elysa starter")
	check(restored.decks[0] == saved_draft and Catalog.valid_deck(restored.current()), "loading a new preset leaves the original draft intact")
	var profile := Progression.new()
	profile.save_path = "user://old-starter-profile-%s.json" % OS.get_process_id()
	profile.owned = {"royal_guardian": 1, "force": 8}
	profile._save()
	profile.restore([])
	check(profile.supports(Catalog.starter("Elysa")) and profile.count("force") == 8,
		"existing profiles can use the revised starter and retain earned collection copies")
	if not failed: print("PASS legacy drafts, over-limit account decks, and revised starter cards")

func ui() -> void:
	root.min_size = Vector2i(1024, 640)
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	_grant_test_collection(main)
	await screenshot("godot-lobby")
	var navigation := main.find_child("DeckBuilderNavigation", true, false) as Button
	if not check(navigation != null, "builder navigation"): return
	navigation.pressed.emit()
	await process_frame
	if not check(main.find_child("DeckCount", true, false).text == "60 / 60 cards", "starter deck loads"): return
	await screenshot("godot-deck-builder")
	var town := main.find_child("Add_lin", true, false) as Button
	var mana_cost := town.find_child("ManaCost", true, false) as PanelContainer
	check(town.get_global_rect().encloses(mana_cost.get_global_rect()), "mana badge stays inside the card")
	var search := main.find_child("CardSearch", true, false) as LineEdit
	search.text = "Force Bolt"
	search.text_changed.emit(search.text)
	var grid := main.find_child("CollectionGrid", true, false)
	check(grid.get_child_count() == 1 and grid.get_child(0).name == "Add_force", "catalog filter")
	var remove := main.find_child("Remove_force", true, false) as Button
	remove.pressed.emit()
	var play := main.find_child("PlayDeck", true, false) as Button
	check(play.disabled and main.find_child("DeckCount", true, false).text == "59 / 60 cards", "draft cannot start")
	var add := main.find_child("Add_force", true, false) as Button
	add.pressed.emit()
	check(not play.disabled, "complete deck can start")
	add.pressed.emit()
	check(main.store.current().cards.size() == 60 and add.disabled, "deck builder blocks additional copies at 60")
	main.find_child("Remove_drink", true, false).pressed.emit()
	check(add.disabled, "the fifth Force Bolt stays disabled with an open deck slot")
	add.pressed.emit()
	check(main.store.current().cards.size() == 59 and main.store.current().cards.count("force") == 4,
		"the builder also rejects a fifth copy in its add handler")
	search.text = Catalog.card_name("drink")
	search.text_changed.emit(search.text)
	main.find_child("Add_drink", true, false).pressed.emit()
	var reload := DeckStore.new()
	reload.restore()
	check(reload.current().cards == main.store.current().cards, "saved edits survive a reload")
	var builder := main.find_child("DeckBuilder", true, false)
	var recipes := main.find_child("ExpansionDecks", true, false) as OptionButton
	check(recipes.selected == 0, "preset menu starts on its prompt")
	recipes.item_selected.emit(Catalog.preset_names().find("Linvak Waters") + 1)
	check(main.store.current().home == "hebian_to" and Catalog.valid_deck(main.store.current()), "preset adds a complete expansion deck")
	search.text = ""
	builder.kind_filter.select(4)
	builder.kind_filter.item_selected.emit(4)
	check(main.find_child("DeckBuilder", true, false).matching_cards.size() == Catalog.CARDS.keys().filter(Catalog.is_artifact).size(),
		"artifacts have a dedicated collection filter")
	await screenshot("godot-artifacts")
	recipes.item_selected.emit(Catalog.preset_names().find("Cragstone’s Rebellion") + 1)
	check(main.store.current().cards.count("thorsten_legend") == 3, "legend preset loads in the deck builder")
	builder.kind_filter.select(5)
	builder.kind_filter.item_selected.emit(5)
	check(grid.get_child_count() == Catalog.LEGENDS.size(), "legends have a dedicated collection filter")
	await process_frame
	await screenshot("godot-legends")
	var legendary := grid.find_child("Add_asheron_legend", false, false) as Button
	var away := InputEventMouseMotion.new()
	away.position = Vector2(2, 2)
	root.push_input(away, true)
	var hover := InputEventMouseMotion.new()
	hover.position = legendary.get_global_rect().get_center()
	root.push_input(hover, true)
	check(await until(func() -> bool: return main.inspector.active_face == legendary.face),
		"hover animates the card in the collection (%s at %s)" % [root.gui_get_hovered_control(), hover.position])
	var open_card := InputEventMouseButton.new()
	open_card.button_index = MOUSE_BUTTON_RIGHT
	open_card.pressed = true
	open_card.position = legendary.get_global_rect().get_center()
	Input.parse_input_event(open_card)
	await process_frame
	check(is_instance_valid(main.inspector.inspection) and main.inspector.inspection.key == "asheron_legend",
		"right-click inspects a card even when the deck is full")
	if DisplayServer.get_name() != "headless" and is_instance_valid(main.inspector.inspection):
		var stage: SubViewport = main.inspector.preview_viewport
		var animator: AnimationPlayer = main.inspector.animator
		check(stage.size == Graphics.render_size(main.inspector.PREVIEW_SIZE, main.graphics.values.render_scale)
			and stage.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"inspector activates one supersized live 3D viewport")
		var before := animator.current_animation_position
		await create_timer(.20).timeout
		check(not is_equal_approx(before, animator.current_animation_position), "native idle animation advances inside the card")
		await screenshot("godot-inspected-card")
		main.inspector.find_child("PlayCardAttack", true, false).pressed.emit()
		check(animator.current_animation == "attack", "inspect view plays the native attack")
	main.inspector.close()
	if DisplayServer.get_name() != "headless":
		main.inspector.inspect("sword_lost_light")
		await create_timer(.20).timeout
		check(main.inspector.model.get_meta("dat_setup") == "020005D7", "legendary weapon rotates using its real DAT setup")
		await screenshot("godot-inspected-weapon")
		main.inspector.close()
		check(main.inspector.preview_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"closing the inspector pauses the 3D preview")
	main.inspector.inspect("tufa")
	var views := main.inspector.find_child("LandView", true, false) as OptionButton
	if check(views != null and views.item_count == 3, "land inspector offers exterior, interior, and BSP views"):
		for index in [1, 2, 0]:
			views.select(index)
			views.item_selected.emit(index)
			var image: Texture2D = main.inspector.inspection.art_material.get_shader_parameter("artwork")
			var names := ["card-tufa.png", "card-interior-tufa.png", "card-bsp-tufa.png"]
			check(image.resource_path.get_file() == names[index], "land inspector switches to " + names[index])
			if index > 0: await screenshot("godot-land-" + ("bsp" if index == 2 else "interior"))
		check(main.inspector.find_child("PlayCardAttack", true, false) == null, "land inspector never shows the previous creature's attack")
	main.inspector.close()
	builder.kind_filter.select(0)
	builder.kind_filter.item_selected.emit(0)
	builder.deck_menu.item_selected.emit(1)
	check(main.store.selected == 1, "saved deck selection")
	builder.deck_menu.item_selected.emit(0)
	play.pressed.emit()
	await process_frame
	check(main.session.mode == "solo" and main.session.view.sides[0].hand_count == 5, "builder launches duel")
	await screenshot("godot-duel")
	if not failed: print("PASS deck builder search, editing, persistence, and launch")

func frame_preview() -> void:
	root.size = Vector2i(1360, 780)
	root.content_scale_size = root.size
	var background := ColorRect.new()
	background.color = Color("#101b20")
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wrapper := CenterContainer.new()
	background.add_child(wrapper)
	wrapper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var display := VBoxContainer.new()
	wrapper.add_child(display)
	display.add_theme_constant_override("separation", 22)
	var caption := Label.new()
	caption.text = "Mana lands"
	caption.add_theme_font_size_override("font_size", 31)
	display.add_child(caption)
	var lineup := HBoxContainer.new()
	lineup.add_theme_constant_override("separation", 22)
	display.add_child(lineup)
	for key: String in ["lin", "mayoi", "tufa", "holtburg_menhir"]:
		var face := Face.new()
		lineup.add_child(face)
		face.custom_minimum_size = Vector2(296, 296 / Face.RATIO)
		face.configure(key, true)
		check(face.frame_id == ("menhir" if key.ends_with("_menhir") else Catalog.CARDS[key][1]), "mana land frame matches " + key)
	await process_frame
	await screenshot("godot-mana-lands")

func menhir_screenshots() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	await process_frame
	var builder := main.find_child("DeckBuilder", true, false)
	var grid := main.find_child("CollectionGrid", true, false)
	check(builder.home_keys.slice(0, 6) == Catalog.MENHIR_CARDS, "Menhir Rings lead the starting locations")
	for key: String in Catalog.MENHIR_CARDS:
		check(grid.get_child(Catalog.MENHIR_CARDS.find(key)).key == key, "Menhir Ring leads the collection " + key)
	builder.kind_filter.select(1)
	builder.kind_filter.item_selected.emit(1)
	await process_frame
	for key: String in Catalog.MENHIR_CARDS:
		check(grid.get_child(Catalog.MENHIR_CARDS.find(key)).key == key, "Menhir Ring leads the mana filter " + key)
	await screenshot("Siege-of-Dereth-Menhir-Collection")

	var inspector = main.inspector
	var tile := grid.get_child(0) as Button
	var hover := InputEventMouseMotion.new()
	hover.position = tile.get_global_rect().get_center()
	Input.parse_input_event(hover)
	if not check(await until(func() -> bool: return inspector.active_face == tile.face), "hover opens the live Menhir preview"):
		return
	var viewport: SubViewport = inspector.preview_viewport
	var camera: Camera3D = inspector.camera
	check(viewport.size == Graphics.render_size(inspector.PREVIEW_SIZE, main.graphics.values.render_scale)
		and viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "hover uses the configured preview resolution")
	var before := camera.position
	await create_timer(.25).timeout
	check(before.distance_to(camera.position) > .10, "the live camera travels around the native ring")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = hover.position
	Input.parse_input_event(click)
	await process_frame
	if not check(is_instance_valid(inspector.inspection) and inspector.inspection.key == Catalog.MENHIR_CARDS[0],
		"right-click inspects the active Menhir Ring"):
		return
	var original_landblocks := ["A9B3", "9597", "B128", "C02D", "866D", "3346"]
	var emitter_counts := [1, 0, 0, 0, 3, 0]
	for index in Catalog.MENHIR_CARDS.size():
		var key: String = Catalog.MENHIR_CARDS[index]
		if index > 0: inspector.inspect(key)
		var site: Node3D = inspector.model
		check(site.get_meta("landblock") == original_landblocks[index] and site.get_meta("landblocks").size() == 49,
			"the native terrain is centered on the correct atlas landblock for " + key)
		var emitters := site.get_node("Emitters")
		check(emitters.get_child_count() == emitter_counts[index], "native emitter count for " + key)
		if emitters.get_child_count() > 0:
			var oldest := emitters.get_child(0).get_child(0) as MeshInstance3D
			var previous := oldest.scale
			await create_timer(.16).timeout
			check(not previous.is_equal_approx(oldest.scale), "native particles advance for " + key)
			if key == "tufa_menhir":
				var toward_camera := oldest.global_position.direction_to(camera.global_position)
				check(oldest.global_basis.z.normalized().dot(toward_camera) > .99,
					"Tufa mist uses the native camera-facing mode")
		await create_timer(.28).timeout
		var art: Texture2D = inspector.inspection.art_material.get_shader_parameter("artwork")
		check(art.get_size() == Vector2(960, 720), "high-resolution static Menhir art for " + key)
		if index == 0: await screenshot("Siege-of-Dereth-Holtburg-Menhir")
		if key == "tufa_menhir": await screenshot("Siege-of-Dereth-Tufa-Menhir")
	inspector.close()
	check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "closing stops rendering the Menhir camera")
	inspector.inspect("tufa")
	check(inspector.find_child("LandView", true, false) != null, "the usual town interior and BSP views still open")
	inspector.close()
	inspector.inspect("asheron_legend")
	check(inspector.camera.projection == Camera3D.PROJECTION_ORTHOGONAL and inspector.animator.has_animation("idle"),
		"switching from a Menhir to a summon restores its model preview")
	inspector.close()
	if not failed: print("PASS Menhir collection order, native terrain, map effects, and live card previews.")

func faction_screenshots() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	_grant_test_collection(main)
	var opponent := main.find_child("SoloOpponentDeck", true, false) as OptionButton
	var presets := Catalog.preset_names()
	opponent.select(presets.find("Sclavus Warband"))
	opponent.item_selected.emit(opponent.selected)
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	await process_frame
	var builder := main.find_child("DeckBuilder", true, false)
	var initial_decks: int = main.store.decks.size()
	main.find_child("PreviewPresets", true, false).pressed.emit()
	await process_frame
	var preview := main.find_child("PresetPreview", true, false) as ColorRect
	if not check(preview != null and preview.visible, "deck preview opens from the builder"): return
	var choice := preview.find_child("PresetChoice", true, false) as OptionButton
	var rows := preview.find_child("PresetCardList", true, false)
	for name_text: String in ["Nuhmudira’s Blood Magic", "Oswald’s Daggers", "Ben Ten’s Celestial Hand",
		"Asheron’s Crystal Ward", "Martine’s Singularity", "Elysa’s Deliverance", "Gaerlan’s Citadel"]:
		choice.select(presets.find(name_text))
		choice.item_selected.emit(choice.selected)
		await process_frame
		check(rows.get_child_count() > 10 and main.store.decks.size() == initial_decks, "read-only full deck preview for " + name_text)
		if name_text == "Nuhmudira’s Blood Magic": await screenshot("Siege-of-Dereth-Nuhmudira-Deck")
		if name_text == "Ben Ten’s Celestial Hand": await screenshot("Siege-of-Dereth-Ben-Ten-Deck")
	choice.select(presets.find("Ben Ten’s Celestial Hand"))
	choice.item_selected.emit(choice.selected)
	preview.find_child("AddPreviewDeck", true, false).pressed.emit()
	await process_frame
	check(main.store.decks.size() == initial_decks + 1 and main.store.current().name == "Ben Ten’s Celestial Hand",
		"Add this deck saves the selected 60-card preset")
	var grid := builder.find_child("CollectionGrid", true, false)
	builder.kind_filter.select(6)
	builder.kind_filter.item_selected.emit(6)
	await process_frame
	check(grid.get_child_count() == Catalog.CARDS.values().filter(func(card: Array) -> bool: return card[2] == "sorcery").size(), "Sorceries filter")
	builder.kind_filter.select(7)
	builder.kind_filter.item_selected.emit(7)
	await process_frame
	check(grid.get_child_count() == 4 and grid.find_child("Add_edicts_quiddity", true, false) != null, "Enchantments filter")
	await screenshot("Siege-of-Dereth-Enchantments")
	main.find_child("PlayDeck", true, false).pressed.emit()
	await process_frame
	var connection = main.session
	check(connection.view.sides[1].towns == ["tufa"] and main.solo_preset == "Sclavus Warband", "preview-era presets work as solo opponents")
	connection.game.sides[0].mana = {"green": 7, "red": 4, "blue": 0}
	connection.game.sides[0].hand = ["strength_earth", "strength_other", "flame_wave"]
	connection.game.sides[0].field[0] = _test_unit("olthoi_warrior", 2, 3)
	connection.game.sides[0].field[1] = _test_unit("olthoi_eviscerator", 4, 3)
	connection.game.sides[1].field[0] = _test_unit("sclavus_ritualist", 2, 3)
	connection.game.sides[1].field[1] = _test_unit("sclavus_raider", 2, 1)
	connection._publish()
	await process_frame
	main.find_child("Hand_0", true, false).pressed.emit()
	await process_frame
	check(main.find_child("Active_strength_earth", true, false) != null, "active enchantment displays on the battlefield")
	main.find_child("Hand_0", true, false).pressed.emit()
	await process_frame
	var target := main.find_child("OwnLane_0", true, false) as Button
	check(not target.disabled, "tribal Strength Other highlights friendly targets")
	target.pressed.emit()
	await process_frame
	check(connection.view.effect.lanes == [0, 1] and Rules.unit_attack(connection.view.sides[0].field[0]) == 5,
		"clicking a real lane applies the temporary group bonus")
	main.find_child("Hand_0", true, false).pressed.emit()
	await create_timer(.30).timeout
	check(connection.view.sides[1].field[1] == null and main.arena.scene_label.text == "Flame Wave", "Flame Wave resolves in the real arena")
	if not failed: print("PASS preset preview, solo deck selection, spell filters, and faction combat UI")

func oswald_screenshot() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	_grant_test_collection(main)
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	await process_frame
	main.find_child("PreviewPresets", true, false).pressed.emit()
	var preview := main.find_child("PresetPreview", true, false)
	var selector := preview.find_child("PresetChoice", true, false) as OptionButton
	selector.select(Catalog.preset_names().find("Oswald’s Daggers"))
	selector.item_selected.emit(selector.selected)
	await process_frame
	var match_row := preview.find_child("PresetCardList", true, false).get_children().filter(func(row: Button) -> bool: return row.text == "3×  Oswald")
	if not check(match_row.size() == 1, "three copies of Oswald in the preset"): return
	match_row[0].pressed.emit()
	await create_timer(.30).timeout
	check(main.inspector.inspection.key == "oswald_legend", "inspect Oswald from the preset list")
	await screenshot("Siege-of-Dereth-Oswald-Preview")
	main.inspector.find_child("PlayCardAttack", true, false).pressed.emit()
	check(main.inspector.animator.current_animation == "attack", "native Oswald slash plays from his inspector")
	main.inspector.close()
	preview.find_child("AddPreviewDeck", true, false).pressed.emit()
	main.find_child("PlayDeck", true, false).pressed.emit()
	await process_frame
	var connection = main.session
	connection.game.sides[0].hand = ["oswald_legend"]
	connection.game.sides[0].mana.red = 4
	connection._publish()
	connection.request("play", 0, "own", 1)
	await process_frame
	var fighter: Node3D = main.arena.units.get(Vector2i(0, 1))
	check(is_instance_valid(fighter) and fighter.get_node("Model").get_meta("gear") == [6877]
		and "First Strike" in Rules.unit_feats(connection.view.sides[0].field[1]), "the battlefield uses Oswald's dressed and armed rig")
	if not failed: print("PASS Oswald preset, animated inspector, and battlefield summon")

func void_screenshots() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	_grant_test_collection(main)
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	await process_frame
	main.find_child("PreviewPresets", true, false).pressed.emit()
	var preview := main.find_child("PresetPreview", true, false)
	var selector := preview.find_child("PresetChoice", true, false) as OptionButton
	selector.select(Catalog.preset_names().find("Shadows of Tou-Tou"))
	selector.item_selected.emit(selector.selected)
	await screenshot("Siege-of-Dereth-Shadows-of-Tou-Tou")
	preview.find_child("AddPreviewDeck", true, false).pressed.emit()
	main.find_child("PlayDeck", true, false).pressed.emit()
	await process_frame
	var connection = main.session
	var tap := main.find_child("PlayerLands", true, false).find_child("TapLand_0", true, false) as Button
	check(tap != null and not tap.disabled and connection.view.sides[0].mana.violet == 0, "the violet starting land awaits a tap")
	tap.pressed.emit()
	await process_frame
	check(main.find_child("Tune_blue", true, false).is_visible_in_tree() and main.find_child("Tune_violet", true, false).is_visible_in_tree(),
		"Tou-Tou opens the water and void picker")
	main.find_child("Tune_violet", true, false).pressed.emit()
	await process_frame
	check(connection.view.sides[0].mana.violet == 1 and tap.disabled,
		"the land tap updates the violet pool and disables the spent source")
	connection.game.sides[0].hand = ["nullify_creature_magic", "nullify_item_magic"]
	connection.game.sides[0].mana.blue = 4
	connection.game.sides[1].enchantments = ["strength_earth"]
	var foe := _test_unit("olthoi_warrior", 3, 4)
	foe.enchantment_attack = 1
	foe.enchantment_feat = "Trample"
	connection.game.sides[1].field[0] = foe
	_seed_equipment(connection.game.sides[1], "nuhmudira_charm", 0)
	connection._publish()
	await process_frame
	main.find_child("Hand_0", true, false).pressed.emit()
	var enchantment := main.find_child("OpponentActive_strength_earth", true, false) as Button
	check(enchantment.theme_type_variation == &"PrimaryButton", "Nullify highlights the opposing persistent enchantment")
	await screenshot("Siege-of-Dereth-Tapped-Mana")
	enchantment.pressed.emit()
	await process_frame
	check(connection.view.sides[1].enchantments.is_empty() and not foe.has("enchantment_feat"), "selecting the enchantment removes its aura")
	main.find_child("Hand_0", true, false).pressed.emit()
	var equipment := main.find_child("FoeEquipment_0", true, false) as Button
	check(equipment.theme_type_variation == &"PrimaryButton", "Nullify Item Magic highlights the opposing Equipment")
	equipment.pressed.emit()
	check(connection.view.sides[1].equipment.is_empty(), "selecting the Equipment removes that exact item")
	var state: Dictionary = connection.game.sides[0]
	var opposing: Dictionary = connection.game.sides[1]
	state.hand = [Catalog.Forge.ARRAY, "nullify_item_magic"]
	state.mana.green = 8
	opposing.towns = ["tufa", "mayoi", "lin"]
	opposing.tapped_towns = [true, false, true]
	connection._publish()
	main.find_child("Hand_0", true, false).pressed.emit()
	main.find_child("Hand_0", true, false).pressed.emit()
	var lands := main.find_child("OpponentLands", true, false)
	var target := lands.find_child("TapLand_1", true, false) as Button
	check(not target.disabled and target.accessibility_name == "Mayoi", "the Array makes enemy lands clickable for artifact removal")
	target.pressed.emit()
	check(opposing.towns == ["tufa", "lin"] and lands.find_child("TapLand_1", true, false).accessibility_name == "Lin",
		"the opponent’s land stack repacks after a destroyed land")
	if not failed: print("PASS dual-land picker, all Nullify targets, and land stack removal")

func mosswart_preview() -> void:
	root.size = Vector2i(1360, 954)
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	main.solo_preset = Catalog.REED_MASKS_DECK
	main._solo(Catalog.ICE_TACHI_DECK)
	var connection = main.session
	var arena: Control = main.arena
	check(arena.battlefield == Battlefields.GREEN_MIRE and arena.landscape.get_meta("center_landblock", "") == "D85D"
		and arena.landscape.get_meta("landblocks").size() == 49, "the preset opens at the native Mosswart camp")
	var game: RefCounted = connection.game
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.hand = [Catalog.ICE_TACHI, "green_mire_directions", "mosswart_swamp_lord", "mosswart_war_paint", "mosswart_mire_witch"]
	own.mana = {"green": 8, "blue": 9, "red": 0, "violet": 0}
	own.field[0] = _test_unit(Catalog.MUCKER, 2, 3)
	own.field[2] = _test_unit("mosswart_mire_witch", 2, 3)
	foe.field[0] = _test_unit("reed_mirestep", 2, 1)
	foe.field[1] = _test_unit("reed_blade", 2, 3)
	foe.field[2] = _test_unit("reed_siltwatch", 1, 3)
	connection._publish()
	check(_play_and_equip(game, 0, 0, 0), "fit the native Ice Tachi in the arena")
	connection._publish()
	await create_timer(.24).timeout
	if args.size() > 1: await _campaign_shot(frame, "Siege-of-Dereth-Green-Mire-2K")
	for lane in 3:
		var role: String = foe.field[lane].key
		var actor: Node3D = arena.units[Vector2i(1, lane)]
		var model := actor.get_node("Model") as Node3D
		check(actor.get_meta("card") == role and (model.get_node("AnimationPlayer") as AnimationPlayer).is_playing()
			and foe.field[lane].get("crew_attack", 0) == 2, "native animated Reed Mask and crew bonus for " + role)
	main.inspector.inspect(Catalog.ICE_TACHI)
	await create_timer(.22).timeout
	check(main.inspector.preview_viewport != null, "Ice Tachi has a live 3D card preview")
	if args.size() > 1: await _campaign_shot(frame, "Siege-of-Dereth-Ice-Tachi-2K")
	var flip := main.inspector.find_child("FlipInspectedCard", true, false) as Button
	if check(flip != null, "the physical card can be flipped"):
		flip.pressed.emit()
		await create_timer(.5).timeout
		var stand: Node = main.inspector.find_child("InspectedCardStand", true, false)
		check(stand.flipped and stand.mount.rotation_degrees.y > 140.0, "the card turns far enough to show the supplied back")
		if args.size() > 1: await _campaign_shot(frame, "Siege-of-Dereth-Card-Back-2K")
	if not failed: print("PASS native Green Mire camp, animated Mosswarts and Ice Tachi preview")

func lost_light_preview() -> void:
	root.size = Vector2i(1360, 954)
	var frame := SubViewport.new()
	frame.size = Vector2i(2560, 1440)
	frame.size_2d_override = Vector2i(1696, 954)
	frame.size_2d_override_stretch = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(frame)
	var main := Main.instantiate()
	frame.add_child(main)
	await process_frame
	var profile: Progression = main.store.collection
	var key := Catalog.LOST_LIGHT_GUARDIAN
	var index := Progression.CHAPTERS.find(Progression.chapter(key))
	check(not profile.available(index), "the Sword of Lost Light quest starts locked")
	profile.cleared.append("thorsten_legend")
	check(profile.available(index), "Cragstone unlocks the Sword of Lost Light quest")
	main._start_chapter(index)
	var connection = main.session
	var arena: Control = main.arena
	check(connection.story_opponent == key and arena.battlefield == Battlefields.LOST_LIGHT, "the quest opens at the Guardian's arena")
	var chamber: Node3D = arena.landscape
	var model: Node3D = arena.leaders[1].get_node("Model")
	check(chamber.get_meta("dat_cells").has(Battlefields.LOST_LIGHT_CELL)
		and chamber.get_node("Cells").get_child_count() > 0, "the original Guardian cell is rendered")
	check(24598 in model.get_meta("gear") and 1457 in model.get_meta("gear"), "the Guardian holds his original sword and shield")
	var game: RefCounted = connection.game
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.field[0] = _test_unit("guard", 1, 4)
	foe.field[1] = _test_unit("halls_lich", 2, 2)
	foe.field[2] = _test_unit("halls_granite_golem", 2, 5)
	own.hand = [Catalog.LOST_LIGHT_SWORD, "blue_fire_infusion", "red_fire_infusion", "white_fire_infusion", "force"]
	own.mana = {"green": 4, "blue": 12, "red": 4, "violet": 0}
	connection._publish()
	await create_timer(.4).timeout
	if args.size() > 1: await _campaign_shot(frame, "Siege-of-Dereth-Halls-of-Lost-Light-2K")
	check(game.apply(0, "play", 0, "none", -1) == "" and game.apply(0, "equip", 0, "own", 0) == "", "play and fit the sword")
	for infusion: String in Catalog.FIRE_INFUSIONS:
		check(game.apply(0, "play", own.hand.find(infusion), "own", 0) == "", "play infusion in the Halls")
		connection._publish()
	await create_timer(.36).timeout
	if args.size() > 1: await _campaign_shot(frame, "Siege-of-Dereth-Infused-Lost-Light-2K")
	foe.health = 2
	connection._publish()
	connection.request("play", 0, "face")
	check(connection.view.winner == 0 and profile.count(Catalog.LOST_LIGHT_SWORD) == 1
		and profile.count("superior_shield") == 1 and profile.packs == [key, key],
		"the first clear awards Sword of Lost Light, Superior Shield, and two themed boosters")
	if not failed: print("PASS Sword of Lost Light quest, original Guardian and chamber, fire infusions, and weapon rewards")

func winter_loot_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var deck := Catalog.recipe(Catalog.FROST_DECK)
	main.session.solo(deck, deck, Battlefields.FROST_HAVEN, Catalog.FROST_MAYOR)
	var game: RefCounted = main.session.game
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.hand = ["huge_snowball", "carrot_dagger", "cold_shield", "honorary_snowman_token", "deadly_iceball"]
	own.field = [_test_unit("robert_snowman", 1, 3), _test_unit("frost_haven_penguin", 1, 1), null]
	foe.field = [_test_unit("snowman", 1, 5), _test_unit("snowman_sentry", 2, 5), _test_unit("abominable_snowman", 6, 6)]
	own.mana.blue = 8
	main.session._publish()
	await process_frame
	for key: String in ["carrot_dagger", "cold_shield"]:
		main.inspector.inspect(key)
		await create_timer(.35).timeout
		check(main.inspector.current_model == "card-item-" + key, "live DAT model in the " + key + " inspector")
		await screenshot("Siege-of-Dereth-" + key.capitalize().replace(" ", "-"))
	main.inspector.close()
	check(game.apply(0, "play", 0, "none", -1) == "" and game.last_event.lanes == [0, 1, 2], "Huge Snowball hits three occupied lanes")
	main.session._publish()
	await create_timer(.41).timeout
	await screenshot("Siege-of-Dereth-Huge-Snowball")
	check(game.apply(0, "play", own.hand.find("deadly_iceball"), "foe", 2) == "" and game.last_event.iceball_bound,
		"Deadly Iceball binds its surviving target in battle")
	main.session._publish()
	await create_timer(.90).timeout
	main.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw
	if not failed: print("PASS native carrot and shield previews, rolling snowball, and binding iceball")

func winter_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var frame: SubViewport
	if args.has("qhd"):
		frame = SubViewport.new()
		frame.size = Vector2i(2560, 1440)
		frame.size_2d_override = Vector2i(1696, 954)
		frame.size_2d_override_stretch = true
		frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(frame)
	var main := Main.instantiate()
	(frame if frame != null else root).add_child(main)
	await process_frame
	main._solo(Catalog.FROST_DECK)
	check(main.session.view.battlefield == Battlefields.FROST_HAVEN, "snowman preset loads Frost Haven for practice")
	main.session.leave()
	main.store.collection.cleared.append("thorsten_legend")
	main._start_chapter(Progression.CHAPTERS.find(Progression.chapter(Catalog.FROST_MAYOR)))
	await process_frame
	check(main.session.story_opponent == Catalog.FROST_MAYOR and main.session.view.battlefield == Battlefields.FROST_HAVEN,
		"story challenge loads the Mayor and Frost Haven")
	var arena: Control = main.arena
	var landscape: Node3D = arena.landscape
	check(landscape.get_meta("center_landblock") == "9F29" and landscape.get_meta("landblocks").size() == 49,
		"the native Frost Haven village sits inside 49 DAT landblocks")
	var connection = main.session
	var game: RefCounted = connection.game
	var own: Dictionary = game.sides[0]
	var foe: Dictionary = game.sides[1]
	own.towns.append(Catalog.FROST_HAVEN)
	own.tapped_towns.append(false)
	own.hand = ["frost_iceball", "winter_orb", "snowman_snowglobe", "sam_snowman"]
	own.mana.blue = 8
	own.field = [_test_unit("two_headed_snowman", 2, 4), _test_unit("elijah_snowman", 1, 4), _test_unit("frost_haven_penguin", 1, 1)]
	foe.field = [_test_unit("snowman_sentry", 2, 2), _test_unit(Catalog.FROST_MAYOR, 2, 4), _test_unit("abominable_snowman", 6, 6)]
	connection._publish()
	await create_timer(.60).timeout
	check(ResourceLoader.exists("res://assets/card-interior-frost_haven.png")
		and ResourceLoader.exists("res://assets/card-bsp-frost_haven.png"), "Frost Haven includes DAT interior and BSP art")
	if DisplayServer.get_name() != "headless":
		check(arena.stage.has_node("FrostHavenSnowfall") and arena.units.size() == 6, "live snowfall around six native summons")
	if frame == null: await screenshot("Siege-of-Dereth-Frost-Haven")
	else: await _campaign_shot(frame, "Siege-of-Dereth-Frost-Haven-2K")
	check(game.apply(0, "play", 0, "foe", 2) == "", "Iceball hits a summon")
	connection._publish()
	await create_timer(.85).timeout
	if frame == null: await screenshot("Siege-of-Dereth-Frost-Haven-Iceball")
	else: await _campaign_shot(frame, "Siege-of-Dereth-Frost-Haven-Iceball-2K")
	own.hand = ["poofy_snowball"]
	foe.health = 1
	connection._publish()
	connection.request("play", 0, "face")
	var collection: Progression = main.store.collection
	check(connection.view.winner == 0 and collection.count(Catalog.FROST_MAYOR) == 1
		and collection.packs == [Catalog.FROST_MAYOR, Catalog.FROST_MAYOR], "first Frost Haven win grants the Mayor and two themed boosters")
	main.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
	if not failed: print("PASS Frost Haven practice, story, native terrain, snow, interiors, and Iceball")

func flock_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var connection = main.session
	connection.solo(Catalog.recipe(Catalog.FLOCK_DECK), Progression.opponent(Catalog.COLONEL), "holtburg_menhir", Catalog.COLONEL)
	var game: RefCounted = connection.game
	var own: Dictionary = game.sides[0]
	own.towns = ["holtburg", "tufa", "mayoi", "tou_tou"]
	own.tapped_towns = [false, false, false, false]
	own.hand = ["thunder_chicken", Catalog.COLONEL, Catalog.FEED_SACK, "scatter_feed"]
	own.mana = {"green": 12, "red": 6, "blue": 3, "violet": 0}
	for action: Array in [[0, "own", 0], [0, "own", 2], [0, "none", -1], [0, "none", -1]]:
		check(game.apply(0, "play", action[0], action[1], action[2]) == "", "build a live flock")
		connection._publish()
	await create_timer(.65).timeout
	check(own.field[1].pack_size == 4, "four native Chicken actors on the field")
	await screenshot("Siege-of-Dereth-Colonels-Table")
	main.inspector.inspect("thunder_chicken")
	await process_frame
	var rules := main.find_child("CardRules", true, false) as RichTextLabel
	check(rules != null and rules.get_parsed_text() == Catalog.rules_text("thunder_chicken"),
		"hover definitions preserve all visible rules text")
	if DisplayServer.get_name() != "headless":
		var hover := InputEventMouseMotion.new()
		hover.position = rules.get_global_rect().position + Vector2(88, 57)
		hover.global_position = hover.position
		root.warp_mouse(hover.position)
		root.push_input(hover, true)
		await create_timer(.78).timeout
	await screenshot("Siege-of-Dereth-Twin-Blow")
	main.inspector.inspect(Catalog.COLONEL)
	await create_timer(.3).timeout
	await screenshot("Siege-of-Dereth-The-Colonel")
	main.inspector.close()
	if not failed: print("PASS rendered tabletop flock, mechanic hints, and animated colonel inspector")

func land_animations() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var connection = main.session
	connection.solo(Catalog.recipe("Shadows of Tou-Tou"), Catalog.starter("Gaerlan"))
	var own: Dictionary = connection.game.sides[0]
	own.hand.push_front("tou_tou")
	connection._publish()
	main.find_child("Hand_0", true, false).pressed.emit()
	await process_frame
	var row := main.find_child("PlayerLands", true, false)
	var first := row.find_child("TapLand_0", true, false) as Button
	var second := row.find_child("TapLand_1", true, false) as Button
	var first_face := first.get_node("Face") as Control
	var second_face := second.get_node("Face") as Control
	check(not first.disabled and not second.disabled and second_face.rotation_degrees == 0,
		"duplicate lands have separate upright cards when played")
	var menu := row.find_child("LandStack_violet", true, false) as MenuButton
	menu.get_popup().id_pressed.emit(1)
	main.find_child("Tune_violet", true, false).pressed.emit()
	check(second.disabled and not first.disabled and own.tapped_towns == [false, true] and own.mana.violet == 1,
		"only the clicked copy taps for mana")
	var tap_motion: Tween = second_face.motion
	check(second_face.rotation_degrees == 0 and tap_motion.is_running(), "tap starts a tween from upright")
	connection._publish()
	check(main.find_child("PlayerLands", true, false) == row and second_face.motion == tap_motion,
		"an unrelated snapshot keeps the tap animation alive")
	await tap_motion.finished
	check(is_equal_approx(second_face.rotation_degrees, 90.0) and first_face.rotation_degrees == 0,
		"the tapped card settles sideways while its duplicate stays upright")

	check(connection.game.apply(0, "end", -1, "none", -1) == "", "end local turn")
	connection._publish()
	check(first.disabled and is_equal_approx(second_face.rotation_degrees, 90.0), "lands stay sideways on the opposing turn")
	var opponent_row := main.find_child("OpponentLands", true, false)
	var opposing := opponent_row.find_child("TapLand_0", true, false) as Button
	var opposing_face := opposing.get_node("Face") as Control
	check(connection.game.apply(1, "tap_land", 0, "none", -1) == "", "opponent taps a land")
	connection._publish()
	var opposing_motion: Tween = opposing_face.motion
	await opposing_motion.finished
	check(opposing.disabled and is_equal_approx(opposing_face.rotation_degrees, 90.0), "opposing lands animate and remain read-only")
	await screenshot("Siege-of-Dereth-Lands-Tapped")

	check(connection.game.apply(1, "end", -1, "none", -1) == "", "return to local turn")
	connection._publish()
	var ready_motion: Tween = second_face.motion
	check(ready_motion != tap_motion and ready_motion.is_running() and not second.disabled
		and is_equal_approx(second_face.rotation_degrees, 90.0), "the ready animation starts from sideways")
	await ready_motion.finished
	check(is_zero_approx(second_face.rotation_degrees) and is_equal_approx(opposing_face.rotation_degrees, 90.0),
		"only the active side's lands return upright")
	await screenshot("Siege-of-Dereth-Lands-Ready")
	own.towns.append_array(["lin", "glenden", "tufa", "ayan", "mayoi", "nanto"])
	own.tapped_towns.resize(own.towns.size())
	own.tapped_towns.fill(false)
	var foe: Dictionary = connection.game.sides[1]
	foe.towns.append_array(["glenden", "mayoi", "tou_tou"])
	foe.tapped_towns.resize(foe.towns.size())
	foe.tapped_towns.fill(false)
	connection._publish()
	await process_frame
	check(not row is ScrollContainer, "land groups do not scroll")
	for color: String in Catalog.COLORS:
		var pile := row.find_child("LandStack_" + color, true, false) as MenuButton
		check(pile.is_visible_in_tree() and row.get_global_rect().encloses(pile.get_global_rect()), "visible land stack for " + color)
		var rival_pile := opponent_row.find_child("LandStack_" + color, true, false) as MenuButton
		check(rival_pile.is_visible_in_tree() and opponent_row.get_global_rect().encloses(rival_pile.get_global_rect()),
			"visible opposing land stack for " + color)
	check(root.get_visible_rect().encloses(main.find_child("CameraMode", true, false).get_global_rect()),
		"four opposing land stacks leave arena controls in view")
	await screenshot("Siege-of-Dereth-Four-Mana-Stacks")
	if not failed: print("PASS four visible land stacks, individual taps, animated ready, and opposing land state")

func battle_table() -> void:
	root.size = Vector2i(1024, 640) if args.has("compact") else Vector2i(1360, 954)
	root.content_scale_size = Vector2i(1360, 954)
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	var connection = main.session
	connection.solo(Catalog.recipe("Shadows of Tou-Tou"), Catalog.starter("Gaerlan"))
	var own: Dictionary = connection.game.sides[0]
	var foe: Dictionary = connection.game.sides[1]
	own.hand = ["tou_tou", "shadow_lieutenant", "nether_bolt", "shadow_phantom", "weakening_curse", "obsidian_menhir"]
	own.towns.append("obsidian_menhir")
	own.tapped_towns.append(false)
	own.field[0] = _test_unit("shadow_lieutenant", 2, 3)
	own.field[1] = _test_unit("shadow_phantom", 2, 3)
	own.field[1].ready = false
	own.field[1].summoning = true
	_seed_equipment(own, "enchanted_mnemosyne", 1)
	_seed_equipment(own, "focusing_stone", -1)
	_seed_equipment(foe, "atlan_sword", -1)
	foe.field[0] = _test_unit("cinder", 1, 3)
	foe.field[2] = _test_unit("frost", 3, 5)
	foe.enchantments = ["strength_earth"]
	connection._publish()
	await process_frame
	await process_frame
	var arena: Control = main.arena
	var player_lands := main.find_child("PlayerLands", true, false) as Control
	var enemy_lands := main.find_child("OpponentLands", true, false) as Control
	var end_turn := main.find_child("EndTurn", true, false) as Button
	var first_hand := main.find_child("Hand_0", true, false) as Button
	var gear := main.find_child("PlayerEquipment", true, false) as Control
	var right_summon := main.find_child("OwnLane_2", true, false) as Control
	check(enemy_lands.global_position.y < arena.global_position.y and player_lands.global_position.y > arena.get_global_rect().end.y
		and player_lands.get_parent().get_parent().name == "PlayerManaAndHand"
		and gear.global_position.x >= right_summon.get_global_rect().end.x
		and gear.find_child("Equip_0", true, false).find_child("Face", true, false) != null,
		"mana sits along the bottom and the right shelf shows full equipment faces beside the arena")
	var visible_bottom := root.get_visible_rect().end.y
	var land_menu := player_lands.find_child("LandStack_violet", true, false) as Control
	check(end_turn.get_global_rect().end.y < visible_bottom and first_hand.get_global_rect().end.y < visible_bottom
		and land_menu.get_global_rect().end.y < visible_bottom, "the hand, end turn, and land stack controls fit on the table")
	var attacker := main.find_child("OwnLane_0", true, false) as Button
	var attacker_face := attacker.get_node("SummonFace") as Control
	var land_face := player_lands.find_child("TapLand_0", true, false).get_node("Face") as Control
	check(attacker_face.size.y * attacker_face.scale.y >= 152 and land_face.size.y * land_face.scale.y >= 122
		and first_hand.face.size.x >= 113 and arena.size.y >= 263, "the larger hand, summons and locations leave room for the fight")
	check(attacker.get_theme_stylebox("normal") is StyleBoxEmpty and attacker.get_theme_stylebox("hover") is StyleBoxEmpty,
		"summons have no rectangular lane backing")
	var fresh := main.find_child("OwnLane_1", true, false) as Button
	check(fresh.disabled and fresh.tooltip_text.contains("Summoning") and fresh.get_node("SummonFace").rotation_degrees == 0,
		"a new non-Haste summon waits upright")
	player_lands.find_child("TapLand_0", true, false).pressed.emit()
	main.find_child("Tune_violet", true, false).pressed.emit()
	attacker = main.find_child("OwnLane_0", true, false)
	attacker.pressed.emit()
	var blocker := main.find_child("FoeLane_0", true, false) as Button
	check(not blocker.disabled and blocker.get_node("SummonFace").outline_panel.visible,
		"the opposing summon can be selected and its card is highlighted")
	blocker.pressed.emit()
	check(connection.view.decision.kind == "intercept" and connection.view.decision.seat == 1, "the defender is prompted on attack")
	check(connection.game.apply(1, "lock_guards", -1, "none", -1).is_empty(), "the defender confirms the highlighted blocker")
	connection._publish()
	var tap: Tween = attacker_face.motion
	check(connection.view.effect.kind == "attack" and own.field[0].tapped and not own.field[0].ready, "attacking spends the summon")
	check(tap.is_running() and attacker_face.rotation_degrees == 0 and main.arena == arena, "the card turns while the same live scene plays the attack")
	await tap.finished
	check(is_equal_approx(attacker_face.rotation_degrees, 90.0) and is_equal_approx(land_face.rotation_degrees, 90.0),
		"both the attacker and the land are sideways")
	await screenshot("Siege-of-Dereth-Open-Table")
	check(connection.game.apply(0, "end", -1, "none", -1) == "", "end the player turn")
	connection._publish()
	check(attacker_face.tapped and land_face.tapped, "the two cards stay sideways on the opponent's turn")
	check(connection.game.apply(1, "end", -1, "none", -1) == "", "end the opposing turn")
	connection._publish()
	var ready: Tween = attacker_face.motion
	check(ready.is_running() and land_face.motion.is_running() and not own.field[0].has("tapped"),
		"lands and living attackers start to ready together")
	await ready.finished
	await process_frame
	check(is_zero_approx(attacker_face.rotation_degrees) and is_zero_approx(land_face.rotation_degrees),
		"both faces are upright for the next action")
	await screenshot("Siege-of-Dereth-Open-Table-Ready")

	var center := main.find_child("OwnLane_1", true, false) as Button
	center.pressed.emit()
	var open_lane := main.find_child("FoeLane_1", true, false) as Button
	check(not open_lane.disabled and open_lane.get_child(0).text == "Attack player",
		"an empty lane marker stays playable as a direct attack target")
	center.pressed.emit()

	_seed_equipment(own, "singularity_axe", 0)
	foe.field[0].health = 1
	check(connection.game.apply(0, "attack", -1, "none", 0) == "", "attack with Singularity Axe")
	check(connection.game.apply(1, "lock_guards", -1, "none", -1).is_empty(), "confirm the axe’s blocker")
	connection._publish()
	check(connection.view.effect.singularity_ready and own.field[0].ready and attacker_face.motion != ready and attacker_face.motion.is_running(),
		"an instant ready effect still shows a strike and returns upright")
	await attacker_face.motion.finished
	check(is_zero_approx(attacker_face.rotation_degrees), "the immediately readied summon ends upright")
	main._open_battle_log()
	check(main.log_text.text.contains("Singularity Axe"), "the detailed battle log remains accessible")
	main.log_dialog.hide()
	own.fallen.append(Catalog.Tactics.OMENS)
	own.mana.blue = 2
	own.deck = ["force", "tou_tou", "lin"]
	connection._publish()
	main._open_graveyards()
	var recast := main.find_child("Recast_%d" % (own.fallen.size() - 1), true, false) as Button
	if check(recast != null and not recast.disabled, "the local graveyard exposes an affordable Recast"):
		recast.pressed.emit()
		var omen := main.find_child("PrivateOmenCard", true, false) as Button
		check(omen != null and omen.text == "Force Bolt" and main.arena == arena,
			"Recast opens the private Foresee choice over the same arena")
	if not failed: print("PASS battle table, live arena, summon orientation, and synchronized tap and ready animations")

func frontier_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	_grant_test_collection(main)
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	await process_frame
	main.find_child("PreviewPresets", true, false).pressed.emit()
	var preview := main.find_child("PresetPreview", true, false)
	var selector := preview.find_child("PresetChoice", true, false) as OptionButton
	var titles := ["Defenders of Timaru", "Tuskers of Aphus Lassel", "Blackmire Rising"]
	for title: String in titles:
		selector.select(Catalog.preset_names().find(title))
		selector.item_selected.emit(selector.selected)
		var list := preview.find_child("PresetCardList", true, false)
		check(list.get_child_count() >= 15, "the new 60-card preset previews " + title)
		await process_frame
	await screenshot("Siege-of-Dereth-Blackmire-Deck")
	preview.find_child("AddPreviewDeck", true, false).pressed.emit()
	main.find_child("PlayDeck", true, false).pressed.emit()
	await process_frame
	var connection = main.session
	var own: Dictionary = connection.game.sides[0]
	var foe: Dictionary = connection.game.sides[1]
	check(own.towns == ["blackmire_swamp"], "the preview deck starts in Blackmire")
	own.towns.append("blackmire_swamp")
	own.tapped_towns.append(false)
	own.hand = ["destructive_curse", "ruuk_seer", "guruk_hulk", "tusker_wand", "nether_streak", "falatacot_crest"]
	own.field[0] = _test_unit("ruuk_scamp", 1, 2)
	own.field[1] = _test_unit("guruk_hulk", 6, 5)
	foe.field[0] = _test_unit("aun_warrior", 2, 3)
	foe.field[1] = _test_unit("tusker_redeemer", 3, 5)
	connection._publish()
	var lands := main.find_child("PlayerLands", true, false)
	lands.find_child("TapLand_0", true, false).pressed.emit()
	lands.find_child("TapLand_1", true, false).pressed.emit()
	main.find_child("Hand_0", true, false).pressed.emit()
	var target := main.find_child("FoeLane_1", true, false) as Button
	var face := target.get_node_or_null("SummonFace")
	if not check(not target.disabled and face != null and face.outline_panel.visible,
			"Destructive Curse highlights an opposing summon"): return
	target.pressed.emit()
	await create_timer(.36).timeout
	check(foe.field[1].destructive_curse == 2 and main.find_child("FoeLane_1", true, false).tooltip_text.contains("Cursed"),
		"the curse and its remaining turns appear on the tabletop")
	await screenshot("Siege-of-Dereth-Frontier-Duel")
	for key in ["timaru", "blackmire_swamp", "oolutanga_refuge"]:
		main.inspector.inspect(key)
		var views := main.inspector.find_child("LandView", true, false) as OptionButton
		if not check(views != null and views.item_count == 3, "Frontier location has exterior, room, and BSP views"): return
		views.select(2)
		views.item_selected.emit(2)
		var artwork: Texture2D = main.inspector.inspection.art_material.get_shader_parameter("artwork")
		check(artwork.resource_path.ends_with("card-bsp-%s.png" % key), "BSP selector uses the local DAT room")
		if key == "timaru": await screenshot("Siege-of-Dereth-Frontier-Timaru-BSP")
		main.inspector.close()
	if not failed: print("PASS three Frontier presets, native tabletop summons, and targeted curse")

func chronicle_preview() -> void:
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	await process_frame
	_grant_test_collection(main)
	main.find_child("DeckBuilderNavigation", true, false).pressed.emit()
	await process_frame
	var story := main.find_child("StoryFilter", true, false) as OptionButton
	story.select(Catalog.story_names().find("Hoshino Must Die") + 1)
	story.item_selected.emit(story.selected)
	var builder := main.find_child("DeckBuilder", true, false)
	var grid := builder.find_child("CollectionGrid", true, false)
	var next_page := builder.find_child("NextCards", true, false) as Button
	check(grid.get_child_count() == 40 and not next_page.disabled, "Hoshino story uses a paginated collection")
	next_page.pressed.emit()
	check(grid.get_child_count() < 40 and grid.get_child_count() > 0, "the next page shows the rest of the fortress set")
	main.find_child("PreviewPresets", true, false).pressed.emit()
	var preview := main.find_child("PresetPreview", true, false)
	var choice := preview.find_child("PresetChoice", true, false) as OptionButton
	choice.select(Catalog.preset_names().find("Hoshino Must Die"))
	choice.item_selected.emit(choice.selected)
	await screenshot("Siege-of-Dereth-Chronicles-Hoshino")
	preview.find_child("AddPreviewDeck", true, false).pressed.emit()
	main.solo_preset = "Aerbax’s Citadel"
	main.find_child("PlayDeck", true, false).pressed.emit()
	await process_frame
	var connection = main.session
	var own: Dictionary = connection.game.sides[0]
	var foe: Dictionary = connection.game.sides[1]
	check(own.towns == ["hoshino_fortress"] and foe.towns == ["aerbax_citadel"], "both arc presets reach the arena")
	own.hand = ["hoshino_legend", "book_of_eibhil", "enchanted_mnemosyne", "mirror_shard", "mouryou_katana"]
	own.mana.violet = 5
	own.field[0] = _test_unit("spectral_samurai", 3, 4)
	own.field[2] = _test_unit("iron_golem_samurai", 2, 5)
	foe.field[0] = _test_unit("aerbax_legend", 3, 6)
	foe.field[1] = _test_unit("hollow_minion", 1, 4)
	_seed_equipment(foe, "aerbax_mask_shard", 1)
	foe.field[1].attack += 1
	foe.field[1].health += 2
	foe.field[1].max_health += 2
	connection._publish()
	main.find_child("Hand_0", true, false).pressed.emit()
	main.find_child("OwnLane_1", true, false).pressed.emit()
	check(foe.field[1].skip_ready and foe.field[1].equipment.is_empty(), "Hoshino binds and strips the opposing summon through the normal UI")
	await create_timer(.56).timeout
	var actors: Dictionary = main.arena.units
	for id in [Vector2i(0, 1), Vector2i(1, 0)]:
		check(actors.has(id) and actors[id].get_node("Model/AnimationPlayer").has_animation("attack"), "lore boss uses native combat art")
	await screenshot("Siege-of-Dereth-Chronicles-Duel")
	main.inspector.inspect("book_of_eibhil")
	await process_frame
	check(main.inspector.is_relic and is_instance_valid(main.inspector.model), "the Book of Eibhil opens as a native 3D relic")
	await screenshot("Siege-of-Dereth-Chronicles-Book")
	main.inspector.close()
	if not failed: print("PASS Chronicle pagination, Hoshino and Aerbax duel, and native Book of Eibhil preview")

func room_screenshots() -> void:
	root.size = Vector2i(1440, 896)
	root.content_scale_size = root.size
	var panel := ColorRect.new()
	panel.color = Color("#101b20")
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	center.add_child(content)
	var heading := Label.new()
	heading.text = "Mana land interiors"
	heading.add_theme_font_size_override("font_size", 29)
	content.add_child(heading)
	var legend := Label.new()
	legend.text = "Gold outlines DAT collision faces. Cyan outlines room portals."
	legend.add_theme_color_override("font_color", Color("#aec6cb"))
	content.add_child(legend)
	var sources: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	var lineup := HBoxContainer.new()
	lineup.add_theme_constant_override("separation", 18)
	content.add_child(lineup)
	for key in ["lin", "mayoi", "tufa"]:
		var city := VBoxContainer.new()
		city.custom_minimum_size.x = 427
		city.add_theme_constant_override("separation", 8)
		lineup.add_child(city)
		var title := Label.new()
		title.text = "%s · Cell %s" % [Catalog.card_name(key), sources[key].Cell]
		title.add_theme_font_size_override("font_size", 17)
		city.add_child(title)
		for view in ["interior", "bsp"]:
			var picture := TextureRect.new()
			picture.texture = load("res://assets/card-%s-%s.png" % [view, key])
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.custom_minimum_size = Vector2(427, 320)
			city.add_child(picture)
			check(picture.texture != null and picture.texture.get_size() == Vector2(960, 720), "native %s capture for %s" % [view, key])
	await process_frame
	await screenshot("godot-town-interiors")

func screenshot(name_text: String) -> void:
	if DisplayServer.get_name() == "headless" or args.size() < 2:
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and frame.save_png(args[1].path_join(name_text + ".png")) == OK, "capture " + name_text)

func legend_preview() -> void:
	root.min_size = Vector2i(1024, 640)
	root.size = Vector2i(1360, 954)
	root.content_scale_size = root.size
	var main := Main.instantiate()
	root.add_child(main)
	_grant_test_collection(main)
	main.store.decks[0] = Catalog.recipe("Asheron’s Crystal Ward")
	main.store.selected = 0
	main.find_child("PlaySolo", true, false).pressed.emit()
	var connection: Node = main.session
	var stage: Control = main.arena
	var game: RefCounted = connection.game
	game.sides[1].field[1] = _test_unit("baelzharon_legend", 6, 5)
	game.sides[0].field[2] = _test_unit("thorsten_legend", 4, 5)
	game.sides[1].field[0] = _test_unit("martine_legend", 3, 4)
	game.sides[0].mana.blue = 9
	game.sides[0].mana.green = 2
	game.sides[0].mana.red = 2
	game.sides[0].hand = ["asheron_legend", "platinum_golem", "thorsten_armor", "lightning_bolt", "heal"]
	connection._publish()
	await create_timer(.25).timeout
	connection.request("play", 0, "own", 1)
	await create_timer(.34).timeout
	check(stage.scene_label.text == "Crystal Prison" and stage.units.size() == 4, "all four legends animate together and the Crystal Prison cue plays")
	var thorsten: Node3D = stage.units.get(Vector2i(0, 2))
	check(thorsten != null and thorsten.find_child("Equipment_15389", true, false) != null, "Cragstone holds his DAT axe")
	check(main.find_child("FoeLane_1", true, false).tooltip_text.contains("The Fourth Sending"), "legend tooltip explains the effect")
	await screenshot("godot-legend-duel")
	if stage.live_ray != null: stage.live_ray.release()
	if not failed: print("PASS native 3D legend matchup, original axe attachment and Crystal Prison animation")

func arena_preview() -> void:
	root.min_size = Vector2i(1024, 640)
	root.content_scale_size = Vector2i(1360, 954)
	root.size = root.min_size if args.has("compact") else root.content_scale_size
	var main := Main.instantiate()
	root.add_child(main)
	main.store.decks[0] = Catalog.starter("Elysa")
	main.store.selected = 0
	main.find_child("PlaySolo", true, false).pressed.emit()
	await process_frame
	var stage: Control = main.arena
	if not check(stage != null and stage.lit and stage.leaders.size() == 2, "live native arena with two rigs"): return
	check(stage.landscape.get_meta("landblocks").size() == 49, "49 original DAT landblocks at Obsidian Span")
	check(stage.landscape.has_node("River") and stage.camera.far >= 1500, "native river and extended draw distance")
	check(stage.leaders[0].position.y > 61.5 and stage.leaders[1].position.y > 62, "both leaders stand on the span deck above the river")
	var land := stage.landscape.get_node("Landblock_B3AB") as MeshInstance3D
	var native_textures := {
		"06004857": "012259e1b146ae9885fca205eaf59d320716a81a014f7976d0d8049751733317",
		"06004757": "b6f2769c41dc60bb8b13b0e561468c8f36e265c16d391ea149a9f662487ae9fb",
		"060041CA": "2910bdb4647a4eeff4b2a16b439d8f20579331214290b23eba2ea6d89dde2881",
		"06004369": "33557deb41bf365baa47771b4f774cd71a34b87183bdc13364a95c7c23db6e1e",
		"0600436C": "8630fdfa4656e9d3cc1d46b09af3dc99fe7fb69eb4558edfb8348d62cd667db6",
	}
	var brick_surfaces := 0
	var obsidian_surfaces := 0
	for surface_mesh: MeshInstance3D in stage.landscape.find_children("*", "MeshInstance3D", true, false):
		if not surface_mesh.has_meta("span_finish"): continue
		var skin := surface_mesh.get_active_material(0) as StandardMaterial3D
		if not check(skin != null and surface_mesh.material_override == null, "the bridge uses its native UV-mapped material"): continue
		var did: String = surface_mesh.get_meta("span_texture_did", "")
		if surface_mesh.get_meta("span_finish") == "obsidian":
			check(is_equal_approx(skin.roughness, .82) and is_equal_approx(skin.metallic_specular, .16), "rings have a restrained sheen")
			check(did in ["", "06004369", "0600436C"], "rings retain their original materials")
			obsidian_surfaces += 1
		else:
			check(is_equal_approx(skin.roughness, .94) and is_equal_approx(skin.metallic_specular, .10), "masonry has a matte finish")
			check(did in ["06004857", "06004757", "060041CA"], "deck and walls retain their original textures")
			brick_surfaces += 1
		if did.is_empty():
			check(skin.albedo_texture == null, "the original solid-color ring face stays untextured")
		elif check(skin.albedo_texture != null and skin.normal_enabled and native_textures.has(did), "original albedo and subtle bump for " + did):
			if DisplayServer.get_name() != "headless":
				var image := skin.albedo_texture.get_image()
				image.clear_mipmaps()
				var digest := HashingContext.new()
				digest.start(HashingContext.HASH_SHA256)
				digest.update(image.get_data())
				check(digest.finish().hex_encode() == native_textures[did], "original DAT pixels match for " + did)
	check(brick_surfaces == 3 and obsidian_surfaces == 3, "brick and obsidian apply to the intended span surfaces")
	var surface := land.mesh.surface_get_material(0) as ShaderMaterial
	var tiles := surface.get_shader_parameter("native_tiles") as Texture2DArray
	check(tiles != null and tiles.get_width() == 512 and tiles.get_height() == 512 and tiles.get_layers() == 8 and tiles.has_mipmaps(), "arena samples all eight full-size native terrain tiles with mipmaps")
	var native_area: Vector2 = stage.holder.size * root.get_stretch_transform().get_scale().abs()
	check(stage.viewport.size == Graphics.render_size(native_area, main.graphics.values.render_scale),
		"the arena renders at the configured physical resolution")
	check(stage.leaders[0].get_node("Model").get_meta("clothing").size() == 6, "Elysa equips all six native armor layers")
	check(stage.leaders[0].has_node("RayContactShadow"), "Vulkan-baked contact map reaches the arena")
	for card: String in ["rebel", "guard", "archer", "scout", "vanguard"]:
		var model: Node3D = load("res://assets/arena/%s.res" % card).instantiate()
		check(int(model.get_meta("world_record")) > 0 and model.get_meta("clothing").size() > 0, "own DAT outfit for " + card)
		var attacks := model.get_node("AnimationPlayer") as AnimationPlayer
		check(attacks.has_animation("attack") and attacks.get_animation("attack").has_meta("dat_animation_ids"), "native attack clip for " + card)
		if card == "archer":
			check(attacks.get_animation("attack").get_meta("dat_stance") == "8000003F", "archer attacks from the native bow stance")
		for item: int in model.get_meta("gear"):
			var held := model.find_child("Equipment_%d" % item, true, false)
			check(held != null and held.get_parent().name.begins_with("Part_") and held.get_child_count() > 0, "DAT held item has a rig socket and mesh")
		model.free()
	await process_frame
	await process_frame
	var tracing: RefCounted = stage.live_ray
	var starting_shadow := PackedByteArray()
	var current_reflection := PackedByteArray()
	if args.has("hardware"):
		if not check(tracing != null and await until(func() -> bool: return tracing.frames_rendered >= 3), "hardware rays complete on the main Vulkan device"): return
		var initial := tracing.mask_texture.get_image() as Image
		starting_shadow = initial.get_data()
		var has_shadow := false
		for index in range(0, starting_shadow.size(), 4):
			if starting_shadow[index] > 30:
				has_shadow = true
				break
		check(has_shadow, "GPU shadow map contains visible occlusion")
	await screenshot("native-arena-open")
	var connection: Node = main.session
	connection.request("play", 0)
	check(stage.last_effect == 1, "town plays a public arena cue")
	connection.request("tap_land", 0)
	connection.request("tap_land", 1)
	var hand := main.find_child("Hand_0", true, false) as Button
	hand.pressed.emit()
	check(main.find_child("Hand_0", true, false) == hand and stage.target_buttons.has(Vector2i(0, 1)), "targeting preserves the GUI and offers 3D markers")
	await create_timer(.22).timeout
	check(stage.target_buttons[Vector2i(0, 1)].visible, "3D target marker is inside the viewport")
	var west: Button = stage.target_buttons[Vector2i(0, 0)]
	var centre: Button = stage.target_buttons[Vector2i(0, 1)]
	var east: Button = stage.target_buttons[Vector2i(0, 2)]
	check(not west.get_rect().intersects(centre.get_rect()) and not centre.get_rect().intersects(east.get_rect()), "3D targets do not cover each other")
	await screenshot("native-arena-targeting")
	stage.target_buttons[Vector2i(0, 1)].pressed.emit()
	check(stage.units.has(Vector2i(0, 1)) and stage.last_effect == 4, "summon becomes an animated 3D unit")
	connection.request("play", 1, "face")
	check(connection.view.sides[1].health == 17 and stage.last_effect == 5, "confirmed spell advances the arena cue")
	if tracing != null and args.has("hardware"):
		check(stage.reflection_camera != null and stage.reflection.find_world_3d() == stage.viewport.find_world_3d(), "river mirror renders the same live 3D world")
		await create_timer(.48).timeout
		var projectile: Image = tracing.fill_texture.get_image()
		current_reflection = projectile.get_data()
		await screenshot("native-arena-live-bolt")
		await create_timer(.43).timeout
		check(tracing.mask_texture.get_image().get_data() != starting_shadow, "live shadow data changes after summon and cast")
		check(tracing.fill_texture.get_image().get_data() != current_reflection, "traced reflection moves with the spell")
		var frames: int = tracing.frames_rendered
		check(not stage.toggle_ray_tracing() and not tracing.surface.visible, "ray tracing switches to raster fallback")
		check(stage.toggle_ray_tracing() and tracing.surface.visible, "live ray tracing returns")
		print("Vulkan traced %d arena frames through a live summon and spell." % frames)
	else:
		await create_timer(.90).timeout
	var label_present := false
	for child: Node in stage.particles.get_children():
		if child is Label3D and child.text == "−3": label_present = true
	check(label_present, "spell reaches its target and displays damage")
	check(stage.particles.has_node("SpellShockwave"), "spell impact includes a large ground shockwave")
	await screenshot("native-arena-spell")
	var old_count: int = stage.particles.get_child_count()
	main._render_screen()
	check(main.arena == stage and stage.particles.get_child_count() == old_count, "UI refresh preserves the arena without duplicating effects")
	var camera_button := main.find_child("CameraMode", true, false) as Button
	camera_button.pressed.emit()
	check(stage.wide_camera and camera_button.text.contains("Wide"), "wide camera toggle")
	await create_timer(.9).timeout
	await screenshot("span-wide")
	if args.has("hardware"):
		var reflected: Image = stage.reflection.get_texture().get_image()
		check(reflected != null and not reflected.is_empty(), "the live planar reflection has rendered")
		if reflected != null and not reflected.is_empty():
			var pixels := reflected.get_used_rect()
			var sample := reflected.get_pixel(pixels.position.x, pixels.position.y)
			var variation := false
			for y in range(0, reflected.get_height(), 9):
				for x in range(0, reflected.get_width(), 9):
					if not reflected.get_pixel(x, y).is_equal_approx(sample): variation = true
			check(variation, "the river reflection contains lit scene geometry")
			reflected.save_png(args[1].path_join("span-reflection.png"))
	check(stage.particles.get_child_count() == 0, "temporary effects are released")
	camera_button.pressed.emit()
	var game: RefCounted = connection.game
	game.sides[1].hand = ["cinder", "flame"]
	game.sides[1].towns.append("ayan")
	check(game.apply(0, "end", -1, "none", -1) == "", "preview passes to Gaerlan")
	game.apply(1, "tap_land", 0, "none", -1)
	game.apply(1, "tap_land", 1, "none", -1)
	connection._publish()
	check(game.apply(1, "play", 0, "own", 1) == "", "Gaerlan summons the fire elemental")
	connection._publish()
	await create_timer(.56).timeout
	check(game.apply(1, "play", 0, "face", -1) == "", "Gaerlan casts Flame Bolt at Elysa")
	connection._publish()
	await create_timer(.92).timeout
	await screenshot("native-arena-elemental")
	check(stage.units.has(Vector2i(1, 1)), "Inferno rig stays active during the cast")
	var elemental: Node3D = stage.units[Vector2i(1, 1)]
	var native := elemental.get_node("Model/AnimationPlayer") as AnimationPlayer
	check(native.has_animation("attack") and native.get_animation("attack").get_meta("dat_animation_ids").has("0300044A"), "Inferno uses its native DAT attack")
	check(native.has_animation("walk") or native.has_animation("run"), "Inferno charges with native locomotion")
	var rest := elemental.position
	check(game.apply(1, "attack", -1, "none", 1) == "", "haste elemental attacks immediately")
	connection._publish()
	check(elemental.has_meta("lunge"), "accepted melee starts a lunge")
	await create_timer(.32).timeout
	check(elemental.position.distance_to(rest) > .2, "elemental lunges toward the enemy unit")
	await screenshot("native-arena-charge")
	var damage_labels := {}
	var both_hits := await until(func() -> bool:
		for child: Node in stage.particles.get_children():
			if child is Label3D: damage_labels[child.text] = true
		return damage_labels.has("−2") and damage_labels.has("−1")
	)
	check(both_hits, "melee displays the strike and retaliation")
	await screenshot("native-arena-melee")
	if tracing != null: tracing.release()
	if not failed: print("PASS Obsidian Span: 49 DAT landblocks, river, native combat clips, melee charge, spell shockwave, camera and cleanup")

func tactical_network(hosting: bool, port: int, relay_target := "") -> void:
	var connection := Session.new()
	root.add_child(connection)
	var guest_deck := Catalog.recipe("Quiddity Countermagic")
	if hosting:
		if relay_target.is_empty(): connection.host(Catalog.starter("Elysa"), port)
		else:
			connection.host_online(Catalog.starter("Elysa"), relay_target)
			if not check(await until(func() -> bool: return not connection.invite.is_empty()), "relay opened a room"): return
			print("TACTICS_INVITE ", connection.invite)
	else:
		if relay_target.is_empty(): connection.join(guest_deck, "127.0.0.1", port)
		else: connection.join_online(guest_deck, "", relay_target)
		var legal: Dictionary = connection.local_deck.duplicate(true)
		for index in 5: connection.local_deck.cards[index] = "force"
		if not check(await until(func() -> bool: return "4 copies of Force Bolt" in connection.message),
			"the host rejects an over-limit deck received from another player"): return
		check(connection.view.is_empty(), "an invalid remote deck never starts a game")
		connection.local_deck = legal
		if relay_target.is_empty(): connection._offer_deck.rpc_id(1, connection.PROTOCOL, legal.home, legal.cards)
		else: connection._send_relay({"type": "deck", "protocol": connection.PROTOCOL, "deck": legal})
	if not check(await until(func() -> bool: return not connection.view.is_empty()), "tactical peers connected"): return
	var dispel: String = Catalog.Tactics.DISPEL
	if hosting:
		var own: Dictionary = connection.game.sides[0]
		var foe: Dictionary = connection.game.sides[1]
		own.hand = ["force"]
		own.mana.blue = 2
		own.field = [_test_unit("earth", 4, 6), null, null]
		foe.hand = [dispel]
		foe.mana.blue = 2
		foe.field = [null, _test_unit("guard", 1, 2), _test_unit("scout", 1, 2)]
		connection.request("play", 0, "face")
		if not check(await until(func() -> bool: return "force" in own.fallen), "host received guest’s Dispel"): return
		check(foe.health == 20 and dispel in foe.fallen, "host confirmed damage was countered")
		connection.request("attack", -1, "none", 0)
		if not check(await until(func() -> bool: return connection.view.effect.get("kind") == "attack"), "host received the guest’s blockers"): return
		check(connection.view.effect.block_lanes == [1, 2] and own.field[0].health == 4, "host resolved both blockers")
		await create_timer(.4).timeout
	else:
		if not check(await until(func() -> bool: return connection.view.get("decision", {}).get("kind") == "reaction"), "guest sees Spell Chain"): return
		check(not connection.view.sides[0].has("hand") and connection.view.actor == 1, "guest sees priority with private opponent hand")
		connection.request("play", 0, "spell", connection.view.chain[0].id)
		if not check(await until(func() -> bool: return connection.view.get("decision", {}).get("kind") == "intercept"), "guest received the attack"): return
		connection.request("guard", -1, "own", 1)
		if not check(await until(func() -> bool: return connection.view.decision.get("selected") == [1]), "guest selected the first blocker"): return
		connection.request("guard", -1, "own", 2)
		if not check(await until(func() -> bool: return connection.view.decision.get("selected") == [1, 2]), "guest selected the second blocker"): return
		connection.request("lock_guards")
		if not check(await until(func() -> bool: return connection.view.effect.get("kind") == "attack"), "guest received resolved attack"): return
		check(connection.view.effect.block_lanes == [1, 2] and connection.view.sides[0].field[0].health == 4,
			"guest received the same attack outcome")
	if not failed: print("PASS multiplayer Spell Chain and selected blockers")

func network(role: String, port: int, relay_target := "") -> void:
	var main := Main.instantiate()
	root.add_child(main)
	var connection: Node = main.session
	var home := "linvak_menhir" if role == "host" else "tufa_menhir"
	var selected := Catalog.starter("Elysa" if role == "host" else "Gaerlan")
	selected.home = home
	main.store.decks[main.store.selected] = selected
	_grant_test_collection(main)
	main.battlefield = "tufa_menhir"
	main.port = port
	main.online_mode = not relay_target.is_empty()
	if main.online_mode:
		if role == "host":
			main.relay_address = relay_target
		else:
			main.invite_text = relay_target
			main.relay_address = ""
	main._render_screen()
	if role == "host":
		main.find_child("HostOnline" if main.online_mode else "HostDuel", true, false).pressed.emit()
		if main.online_mode:
			if not check(await until(func() -> bool: return not connection.invite.is_empty()), "relay assigned an invite: " + connection.message): return
			check(main.find_child("CopyOnlineInvite", true, false) != null, "host can copy the invite")
		print("HOST_READY ", connection.invite if main.online_mode else port)
	else:
		main.find_child("JoinOnline" if main.online_mode else "JoinDuel", true, false).pressed.emit()
	var joined := await until(func() -> bool: return not connection.view.is_empty())
	if not check(joined, "%s joined: %s" % [role, connection.message]): return
	var mine: int = connection.local_seat
	check(connection.view.sides[mine].hand.size() == 5, "private own opening hand")
	check(connection.view.sides[mine].deck_count == 55 and connection.view.sides[1 - mine].deck_count == 55, "both peers receive 60-card opening counts")
	check(connection.view.sides[mine].towns == [home], "opening Menhir Ring survives multiplayer deck validation")
	check(connection.view.battlefield == "tufa_menhir" and main.arena.battlefield == "tufa_menhir", "both peers load the host’s chosen field")
	check(not connection.view.sides[1 - mine].has("hand"), "remote hand hidden")
	check(not connection.view.sides[mine].has("deck") and not connection.view.sides[1 - mine].has("deck"), "order stays private")
	if role == "host":
		await create_timer(.5).timeout
		check(connection.view.revision == 0, "guest’s out-of-turn request rejected")
		connection.game.sides[0].hand[0] = "force"
		connection.game.sides[0].hand[1] = "force"
		connection.game.sides[1].hand[0] = "flame"
		connection.request("tap_land", 0)
		check(connection.view.sides[0].tapped_towns == [true], "host land tap is public")
		connection.request("play", 0, "face")
		check(connection.view.sides[1].health == 17, "host can cast")
		connection.request("end")
		if not check(await until(func() -> bool: return not connection.view.is_empty() and connection.view.sides[0].health == 18), "guest cast reached host"): return
		check(connection.view.revision == 5, "only accepted moves advanced state")
		check(connection.view.effect.kind == "damage" and connection.view.effect.id == 5, "host cue uses accepted revision")
		connection.game.sides[1].hand = ["sclavus_attacker", "tusked_axe"]
		connection.game.sides[1].mana.red = 5
		connection._publish()
		if not check(await until(func() -> bool: return connection.view.get("revision", 0) == 8), "guest summon, Equipment play and equip reached host"): return
		check(connection.view.sides[1].equipment[0].key == "tusked_axe"
			and connection.view.sides[1].equipment[0].lane == 1, "host confirms equipped artifact")
		connection.game.sides[1].hand = ["martine_legend", "lightning_bolt"]
		connection.game.sides[1].mana.blue = 6
		connection._publish()
		if not check(await until(func() -> bool: return connection.view.get("revision", 0) == 10), "guest Martine and War Magic reached host"): return
		check(connection.view.effect.get("virindi_resonance", false) and connection.view.effect.amount == 5, "host resolves Martine's amplified damage")
		var host_hand_size: int = connection.game.sides[0].hand.size()
		connection.game.sides[0].field[0] = _test_unit("olthoi_warrior", 2, 2)
		connection.game.sides[0].field[2] = _test_unit("olthoi_worker", 0, 2)
		connection.game.sides[1].hand = ["hastening", "portal_recall"]
		connection.game.sides[1].mana = {"green": 0, "red": 4, "blue": 3}
		connection._publish()
		if not check(await until(func() -> bool: return connection.view.get("revision", 0) == 12), "guest enchantment and sorcery reached host"): return
		check(connection.view.sides[1].enchantments == ["hastening"] and Rules.unit_attack(connection.view.sides[1].field[1]) == 6,
			"host publishes the enchantment and its powered summon")
		check(connection.view.sides[0].field[0] == null and connection.view.sides[0].hand.size() == host_hand_size + 1
			and connection.view.sides[0].hand.back() == "olthoi_warrior", "host receives its recalled card")
		check("Haste" not in Rules.unit_feats(connection.view.sides[0].field[2]), "host removes shared Haste following Recall")
		connection.game.sides[0].field[1] = _test_unit("guard", 1, 3)
		connection.game.sides[1].equipment[0].lane = -1
		connection.game.sides[1].field[1] = _test_unit("mire_phyntos_wasp", 2, 3)
		connection.game.sides[1].hand = ["devour_all_magic_other"]
		connection.game.sides[1].mana.blue = 2
		connection._publish()
		if not check(await until(func() -> bool: return connection.view.get("revision", 0) == 15), "guest prepared a counter, attacked, and passed"): return
		check(connection.view.sides[1].prepared_dispel and connection.view.sides[0].poison == 2
			and connection.view.sides[0].field[1].health == 3, "host confirms poison hit past a ground blocker")
		connection.request("tap_land", 0)
		connection.request("play", 0, "face")
		check(connection.view.effect.kind == "countered" and connection.view.sides[1].health == 17, "host’s spell was countered")
		connection.game.sides[0].health = 2
		connection.request("end")
		if not check(await until(func() -> bool: return connection.view.get("winner", -1) == 1), "guest won the duel"): return
		check(main.store.collection.lan_wins == 0 and main.store.collection.packs.is_empty(), "the loss grants no reward")
		check(await until(func() -> bool: return connection.mode == "idle"), "disconnect returns host to lobby")
	else:
		check(connection.game == null, "only host owns rules state")
		connection.request("end")
		if not check(await until(func() -> bool: return connection.view.revision == 3), "host’s turn reached guest"): return
		check(connection.view.sides[1].health == 17 and connection.view.turn == 1, "guest sees authoritative damage and turn")
		connection.request("play", 401, "face")
		if not check(await until(func() -> bool: return "no longer" in connection.message), "illegal guest index rejected"): return
		connection.request("tap_land", 0)
		if not check(await until(func() -> bool: return connection.view.revision == 4), "guest tap reached the host"): return
		connection.request("play", 0, "face")
		if not check(await until(func() -> bool: return connection.view.revision == 5), "guest valid move confirmed"): return
		check(connection.view.sides[0].health == 18, "both peers see the same damage")
		check(connection.view.effect.kind == "damage" and connection.view.effect.id == 5, "guest receives identical public cue")
		if not check(await until(func() -> bool: return connection.view.sides[1].hand == ["sclavus_attacker", "tusked_axe"]), "guest received scenario cards"): return
		connection.request("play", 0, "own", 1)
		if not check(await until(func() -> bool: return connection.view.revision == 6), "expansion creature summons on host"): return
		connection.request("play", 0)
		if not check(await until(func() -> bool: return connection.view.revision == 7), "Equipment enters play"): return
		check(connection.view.sides[1].equipment[0].lane == -1, "Equipment first appears unattached")
		connection.request("equip", 0, "own", 1)
		if not check(await until(func() -> bool: return connection.view.revision == 8), "artifact equips on host"): return
		check(connection.view.sides[1].field[1].attack == 5 and connection.view.effect.kind == "artifact", "guest sees equipped stats and cue")
		if not check(await until(func() -> bool: return connection.view.sides[1].hand == ["martine_legend", "lightning_bolt"]), "guest receives legend scenario cards"): return
		connection.request("play", 0, "own", 2)
		if not check(await until(func() -> bool: return connection.view.revision == 9), "Martine summons on the host"): return
		connection.request("play", 0, "face")
		if not check(await until(func() -> bool: return connection.view.revision == 10), "legend ability confirmed on the host"): return
		check(connection.view.sides[0].health == 13 and connection.view.effect.get("virindi_resonance", false), "guest sees boosted damage and matching legend cue")
		if not check(await until(func() -> bool: return connection.view.sides[1].hand == ["hastening", "portal_recall"]),
			"guest receives faction scenario cards"): return
		connection.request("play", 0, "none")
		if not check(await until(func() -> bool: return connection.view.revision == 11), "persistent enchantment resolved"): return
		check(connection.view.sides[1].enchantments == ["hastening"] and Rules.unit_attack(connection.view.sides[1].field[1]) == 6,
			"guest sees the same aura and summon stats")
		var worker: Dictionary = connection.view.sides[0].field[2]
		check(worker.health == 3 and "Haste" in Rules.unit_feats(worker), "guest receives the hive's authoritative health and Haste")
		connection.request("play", 0, "foe", 0)
		if not check(await until(func() -> bool: return connection.view.revision == 12), "Portal Recall resolved"): return
		check(connection.view.sides[0].field[0] == null and not connection.view.sides[0].has("hand"), "Recall preserves hand privacy")
		check("Haste" not in Rules.unit_feats(connection.view.sides[0].field[2]), "guest sees shared Haste removed following Recall")
		if not check(await until(func() -> bool: return connection.view.sides[1].hand == ["devour_all_magic_other"]), "guest received counter scenario"): return
		connection.request("play", 0)
		if not check(await until(func() -> bool: return connection.view.revision == 13), "guest prepared counter"): return
		connection.request("attack", -1, "none", 1)
		if not check(await until(func() -> bool: return connection.view.revision == 14), "guest’s flyer attacked"): return
		check(connection.view.sides[0].poison == 2 and connection.view.effect.zone == "face"
			and connection.view.effect.flying, "guest receives the authoritative poison and flying cue")
		connection.request("end")
		if not check(await until(func() -> bool: return connection.view.revision >= 17), "countered host spell reached guest"): return
		check(not connection.view.sides[1].prepared_dispel
			and connection.view.sides[1].health == 17, "both seats confirm the counter")
		if not check(await until(func() -> bool: return connection.view.revision == 18), "host passed after the counter"): return
		connection.request("attack", -1, "none", 1)
		if not check(await until(func() -> bool: return connection.view.winner == 1), "guest sees the winning attack"): return
		check(main.arena.defeated_seat == 0, "a multiplayer win plays the defeat sequence on the losing champion")
		check(main.store.collection.lan_wins == 1 and main.store.collection.packs == [""], "a multiplayer win awards one booster to the winner")
		await create_timer(.25).timeout
		connection.leave()
	if not failed: print("PASS multiplayer " + role)

func until(predicate: Callable) -> bool:
	for _attempt in 200:
		if predicate.call(): return true
		await create_timer(.04).timeout
	return false
func _test_factions() -> void:
	var game := Rules.new()
	var decks := [Catalog.recipe("The Virindi Quiddity"), Catalog.recipe("The Olthoi Brood")]
	game.start(decks, false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.mana = {"green": 20, "blue": 20, "red": 20}
	own.hand = ["edicts_quiddity", "edicts_quiddity", "virindi_inquisitor", "portal_recall", "quiddity_orb"]
	foe.field[0] = _test_unit("olthoi_warrior", 2, 3)
	_seed_equipment(foe, "focusing_stone", 0)
	check(game.apply(0, "play", 0, "none", -1) == "" and game.snapshot(1).sides[0].enchantments == ["edicts_quiddity"],
		"persistent enchantment is public")
	check(game.apply(0, "play", 0, "none", -1) != "" and game.revision == 1, "duplicate enchantment spends nothing")
	check(game.apply(0, "play", 1, "own", 0) == "" and Rules.unit_attack(own.field[0]) == 2 and foe.field[0].skip_ready,
		"Virindi enters with the Edicts buff and binds its opposing lane")
	check(game.apply(0, "play", 1, "face", -1) != "" and game.revision == 2, "Recall requires an enemy summon")
	var hand_size: int = foe.hand.size()
	check(game.apply(0, "play", 1, "foe", 0) == "" and foe.field[0] == null and foe.hand.size() == hand_size + 1
		and foe.equipment[0].lane == -1 and foe.hand.back() == "olthoi_warrior" and not game.snapshot(0).sides[1].has("hand"),
		"Recall returns only the summon, leaves Equipment behind, and keeps the hand private")
	check(_play_and_equip(game, 0, 1, 0) and game.last_event.drawn == 2, "Quiddity Orb draws on equip")

	game.start(decks, false)
	own = game.sides[0]
	foe = game.sides[1]
	own.mana = {"green": 20, "blue": 0, "red": 20}
	own.hand = ["sclavus_ritualist", "hastening", "atlan_sword", "singularity_axe", "sclavus_raider", "flame_wave"]
	check(game.apply(0, "play", 0, "own", 0) == "" and not own.field[0].ready, "non-hasty Ritualist arrives spent")
	check(game.apply(0, "play", 0, "none", -1) == "" and own.field[0].ready and Rules.unit_attack(own.field[0]) == 3,
		"Hastening readies a fresh Sclavus and buffs it")
	check(_play_and_equip(game, 0, 0, 0), "equip Atlan Sword")
	foe.field[0] = _test_unit("guard", 1, 6)
	check(game.apply(0, "attack", -1, "none", 0) == "" and foe.health == 19 and foe.field[0].health == 2,
		"Atlan Sword deals face damage through a surviving blocker")
	check(game.apply(0, "play", 1, "own", 1) == "" and Rules.unit_attack(own.field[1]) == 3, "later Sclavus inherits the enchantment")
	check(_play_and_equip(game, 0, 0, 1), "equip Singularity Axe")
	foe.field[1] = _test_unit("rebel", 0, 1)
	check(game.apply(0, "attack", -1, "none", 1) == "" and own.field[1].ready and game.last_event.singularity_ready,
		"Singularity Axe readies the surviving bearer")
	foe.field[1] = _test_unit("rebel", 0, 1)
	check(game.apply(0, "attack", -1, "none", 1) == "" and not own.field[1].ready, "the Axe can only ready once each turn")
	foe.field[1] = _test_unit("thorsten_legend", 4, 2)
	foe.field[2] = _test_unit("rebel", 1, 2)
	check(game.apply(0, "play", 0, "none", -1) == "" and foe.field == [null, null, null],
		"Flame Wave defeats all three simultaneously even with Thorsten’s Last Stand")

	game.start(decks, false)
	own = game.sides[0]
	foe = game.sides[1]
	own.mana.green = 20
	own.towns.append("lin")
	own.hand = ["strength_earth", "olthoi_warrior", "hive_queen_carapace", "focusing_stone", "strength_other"]
	own.field[0] = _test_unit("olthoi_worker", 1, 3)
	own.field[2] = _test_unit("guard", 2, 4)
	check(game.apply(0, "play", 0, "none", -1) == "" and "Trample" in Rules.unit_feats(own.field[0]), "existing Olthoi gain Trample")
	check(game.apply(0, "play", 0, "own", 1) == "" and Rules.unit_attack(own.field[1]) == 3, "future Olthoi gain attack")
	check(_play_and_equip(game, 0, 0, 0) and _play_and_equip(game, 0, 0, 2), "carapace and stone equip")
	check(game.apply(0, "play", 0, "own", 0) == "" and game.last_event.lanes == [0, 1] and Rules.unit_attack(own.field[1]) == 5
		and Rules.unit_attack(own.field[2]) == 2, "Strength Other only buffs the chosen creature type")
	foe.field[0] = _test_unit("rebel", 1, 1)
	check(game.apply(0, "attack", -1, "none", 0) == "" and game.last_event.trample == 3 and game.last_event.carapace_growth,
		"temporary group strength powers Trample and carapace growth")
	check(game.apply(0, "end", -1, "none", -1) == "" and Rules.unit_attack(own.field[0]) == 3
		and game.apply(1, "end", -1, "none", -1) == "" and own.mana.green == 0, "temporary bonuses expire and the new pool is empty")
	var ready: bool = own.field[2].ready
	check(game.apply(0, "tap_stone", 1, "none", -1) == "" and own.mana.green == 1 and own.field[2].ready == ready,
		"Focusing Stone taps for mana without spending the bearer")
	check(game.apply(0, "tap_stone", 1, "none", -1) != "", "Focusing Stone taps once per turn")

	for key in ["elysa_legend", "gaerlan_legend", "nuhmudira_legend"]:
		game.start(decks, false)
		own = game.sides[0]
		foe = game.sides[1]
		own.mana = {"green": 9, "blue": 9, "red": 9}
		own.hand = [key]
		own.field[0] = _test_unit("earth", 3, 4)
		own.field[0].ready = false
		foe.field[1] = _test_unit("olthoi_warrior", 2, 4)
		check(game.apply(0, "play", 0, "own", 1) == "", "summon " + key)
		match key:
			"elysa_legend": check(foe.field[1] == null and game.last_event.summon_damage == 4, "Elysa’s arrow defeats an Olthoi")
			"gaerlan_legend": check(own.field[0].ready, "Gaerlan readies an Elemental")
			"nuhmudira_legend": check(own.health == 18 and foe.field[1].health == 1, "Nuhmudira trades health for damage")

	game.rng.seed = 21
	for preset: String in ["The Virindi Quiddity", "Sclavus Warband", "The Olthoi Brood", "Nuhmudira’s Blood Magic"]:
		game.start([Catalog.starter("Elysa"), Catalog.recipe(preset)], false)
		for _step in 240:
			if game.winner >= 0: break
			var move: Array = game.computer_action() if game.turn == 1 else ["end", -1, "none", -1]
			if not check(game.apply(game.turn, move[0], move[1], move[2], move[3]) == "", "legal solo AI turn for " + preset):
				break
		check(game.winner >= 0, "AI can finish a duel with " + preset)

func _test_void() -> void:
	var game := Rules.new()
	var decks := [Catalog.recipe("Shadows of Tou-Tou"), Catalog.recipe("The Olthoi Brood")]
	game.start(decks, false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.hand = ["dark_isle", "nether_bolt", "weakening_curse", "nullify_item_magic", "nullify_creature_magic", "belly_of_lead"]
	check(own.mana.violet == 0 and game.apply(0, "play", 1, "face", -1) != "", "void needs tapped mana")
	game.apply(0, "play", 0, "none", -1)
	game.apply(0, "tap_land", 0, "none", Catalog.COLORS.find("violet"))
	game.apply(0, "tap_land", 1, "none", Catalog.COLORS.find("violet"))
	own.field[2] = _test_unit("martine_legend", 3, 4)
	check(game.apply(0, "play", 0, "face", -1) == "" and foe.health == 17 and not own.martine_used, "Nether Bolt is Void Magic")
	foe.field[0] = _test_unit("olthoi_warrior", 4, 4)
	foe.field[0].max_health = 6
	_seed_equipment(foe, "sword_lost_light", 0)
	foe.field[0].enchantment_attack = 1
	foe.field[0].enchantment_feat = "Trample"
	foe.field[1] = _test_unit("sclavus_ritualist", 2, 3)
	foe.field[1].enchantment_attack = 1
	foe.field[1].enchantment_feat = "Haste"
	foe.enchantments = ["strength_earth", "hastening"]
	own.mana.blue = 9
	own.mana.violet = 1
	check(game.apply(0, "play", 0, "foe", 0) == "" and Rules.unit_attack(foe.field[0]) == 3, "Weakening Curse reduces attack")
	check(game.apply(0, "play", 0, "foe", 1) != "" and game.apply(0, "play", 0, "foe_equipment", 0) == "", "item removal targets the opposing Equipment row")
	check(foe.field[0].health == 2 and foe.field[0].max_health == 4 and Rules.unit_attack(foe.field[0]) == 1,
		"item removal reverses equipment bonuses and preserves damage, curse, and aura")
	check(game.apply(0, "play", 0, "foe", 0) != "" and game.apply(0, "play", 0, "foe_enchantment", 0) == "", "Nullify targets an enchantment slot")
	check(foe.enchantments == ["hastening"] and not foe.field[0].has("enchantment_feat")
		and "Haste" in Rules.unit_feats(foe.field[1]), "only the chosen enchantment and its bonuses are removed")
	check(game.apply(0, "play", 0, "foe", 0) == "" and foe.field[0].skip_ready, "Belly of Lead binds a summon")
	game.apply(0, "end", -1, "none", -1)
	check(own.mana.blue == 0 and own.mana.violet == 0 and not foe.field[0].ready and foe.field[0].has("weakening"), "mana expires and bind skips one ready step")
	game.apply(1, "end", -1, "none", -1)
	check(not foe.field[0].has("weakening") and own.tapped_towns == [false, false], "curse expires and lands untap")
	foe.field[0].health = 3
	own.field[0] = _test_unit("shadow_lieutenant", 2, 3)
	own.field[1] = _test_unit("shadow_phantom", 2, 3)
	check(game.apply(0, "attack", -1, "none", 0) == "" and Rules.unit_attack(own.field[1]) == 3
		and Rules.unit_attack(own.field[2]) == 3, "Lieutenant rallies the other Shadow and leaves Martine unchanged")
	game.apply(0, "end", -1, "none", -1)
	check(Rules.unit_attack(own.field[1]) == 2 and foe.field[0].ready, "rally lasts one turn and bind has expired")

	game.start([Catalog.recipe("Holtburg Wilds"), decks[0]], false)
	own = game.sides[0]
	own.hand = ["lin", "mosswart_shaman"]
	game.apply(0, "play", 0, "none", -1)
	game.apply(0, "tap_land", 0, "none", -1)
	game.apply(0, "tap_land", 1, "none", -1)
	check(game.apply(0, "play", 0, "own", 0) == "" and game.apply(0, "tap_shaman", 0, "none", -1) != "", "fresh shaman is spent")
	game.apply(0, "end", -1, "none", -1)
	game.apply(1, "end", -1, "none", -1)
	check(game.apply(0, "tap_shaman", 0, "none", -1) == "" and own.mana.green == 1
		and game.apply(0, "attack", -1, "none", 0) != "", "Shaman gives green mana by using its readiness")

func _test_frontier() -> void:
	var decks := [Catalog.recipe("Defenders of Timaru"), Catalog.recipe("Blackmire Rising")]
	var game := Rules.new()
	game.start(decks, false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.mana = {"green": 10, "blue": 3, "red": 3, "violet": 4}
	own.hand = ["aun_shaman", "aun_drumspeaker", "armor_other", "regeneration_other", "mana_renewal",
		"imperil_other", "drain_health", "nether_streak", "destructive_curse"]
	own.field[0] = _test_unit("aun_warrior", 2, 3)
	own.field[0].health = 1
	own.field[1] = _test_unit("hea_windreave", 2, 2)
	own.field[1].health = 1
	foe.field[0] = _test_unit("ruuk_seer", 1, 5)
	foe.field[1] = _test_unit("ruuk_scamp", 1, 1)
	foe.field[2] = _test_unit("guruk_hulk", 6, 5)
	check(game.apply(0, "play", 0, "own", 2) == "" and own.field[0].health == 3 and own.field[1].health == 2,
		"Aun Shaman heals the other summons")
	own.field[2] = null
	check(game.apply(0, "play", 0, "own", 2) == "" and Rules.unit_attack(own.field[0]) == 3
		and Rules.unit_attack(own.field[1]) == 2, "the Drumspeaker rallies Aun allies")
	check(game.apply(0, "play", 0, "own", 0) == "" and own.field[0].max_health == 5 and own.field[0].health == 5,
		"Armor Other adds maximum and current health")
	own.field[0].health = 2
	own.field[1].health = 1
	check(game.apply(0, "play", 0, "none", -1) == "" and own.field[0].health == 4 and own.field[1].health == 2,
		"Regeneration heals every injured summon up to its maximum")
	var green: int = own.mana.green
	check(game.apply(0, "play", 0, "none", -1) == "" and own.mana.green == green + 1,
		"Mana Renewal adds two green after paying one")
	check(game.apply(0, "play", 0, "foe", 0) == "" and game.apply(0, "attack", -1, "none", 0) == "" and foe.field[0] == null,
		"Imperil adds two damage to the next attack against that blocker")
	own.health = 16
	check(game.apply(0, "play", 0, "face", -1) != "" and game.apply(0, "play", 0, "foe", 1) == ""
		and own.health == 17 and foe.field[1] == null, "Drain Health heals for damage dealt and requires a summon target")
	own.field[2] = _test_unit("martine_legend", 3, 4)
	check(game.apply(0, "play", 0, "face", -1) == "" and foe.health == 18 and not own.martine_used,
		"Nether Streak can hit a player and does not consume War Magic resonance")
	check(game.apply(0, "play", 0, "foe", 2) == "" and foe.field[2].destructive_curse == 2,
		"Destructive Curse attaches to a summon for two turns")
	check(game.apply(0, "end", -1, "none", -1) == "" and foe.field[2].health == 5 and own.mana.green == 0,
		"green mana clears and the curse waits for the caster's turn")
	check(game.apply(1, "end", -1, "none", -1) == "" and foe.field[2].health == 3 and game.last_event.curse_ticks.size() == 1,
		"Destructive Curse ticks at the caster's next turn")
	game.apply(0, "end", -1, "none", -1)
	check(game.apply(1, "end", -1, "none", -1) == "" and foe.field[2].health == 1 and not foe.field[2].has("destructive_curse"),
		"the second tick consumes the curse")
	game.apply(0, "end", -1, "none", -1)
	check(game.apply(1, "end", -1, "none", -1) == "" and foe.field[2].health == 1, "an expired curse never ticks again")

	game.start(decks, false)
	own = game.sides[0]
	foe = game.sides[1]
	own.mana = {"green": 0, "blue": 0, "red": 0, "violet": 11}
	own.hand = ["ruuk_seer", "falatacot_missionary", "falatacot_crest"]
	own.health = Rules.STARTING_HEALTH
	foe.field[0] = _test_unit("aun_warrior", 2, 3)
	foe.field[1] = _test_unit("aun_windreave", 3, 3)
	own.field[2] = _test_unit("ruuk_scamp", 1, 2)
	check(game.apply(0, "play", 0, "own", 0) == "" and Rules.unit_attack(foe.field[0]) == 0,
		"the Ruuk Seer weakens its lane")
	check(game.apply(0, "play", 0, "own", 1) == "" and foe.field[1].destructive_curse == 2,
		"the Falatacot Missionary curses its lane")
	check(_play_and_equip(game, 0, 0, 2) and game.apply(0, "attack", -1, "none", 2) == ""
		and own.health == 21 and game.last_event.crest_healed == 1, "the Crest grants health above twenty on attack")

func _test_chronicle() -> void:
	var decks := [Catalog.recipe("Hoshino Must Die"), Catalog.recipe("The Book of Eibhil")]
	var game := Rules.new()
	game.start(decks, false)
	var own := game.sides[0]
	var foe := game.sides[1]
	own.mana = {"green": 4, "blue": 4, "red": 4, "violet": 16}
	own.hand = ["enchanted_mnemosyne", "book_of_eibhil", "hoshino_legend", "eibhil_page", "quickness_other"]
	own.field[0] = _test_unit("spectral_minion", 1, 2)
	own.field[1] = _test_unit("spectral_archer", 1, 4)
	foe.field[0] = _test_unit("skeleton", 6, 6)
	foe.field[1] = _test_unit("skeleton_warrior", 1, 6)
	foe.field[2] = _test_unit("mhoire_soldier", 4, 6)
	_seed_equipment(foe, "house_mhoire_shield", 2)
	check(_play_and_equip(game, 0, 0, 0) and own.field[0].ward == 2,
		"an Enchanted Mnemosyne grants a two-point ward")
	check(game.apply(0, "attack", -1, "none", 0) == "" and game.last_event.counter == 4
		and own.field[0].health == 1 and not own.field[0].has("ward"), "a ward absorbs damage once")
	check(_play_and_equip(game, 0, 0, 1) and game.apply(0, "attack", -1, "none", 1) == ""
		and foe.field[1].destructive_curse == 2, "the equipped Book curses a surviving blocker")
	check(game.apply(0, "play", 0, "own", 2) == "" and foe.equipment.is_empty() and foe.field[2].skip_ready,
		"Hoshino removes opposing equipment and binds")
	check(game.apply(0, "play", 1, "own", 0) == "" and own.field[0].ready and not own.field[0].has("tapped"),
		"Quickness readies a summon and restores its board orientation")
	check(game.apply(0, "attack", -1, "none", 0) == "" and own.fallen == ["spectral_minion"],
		"the next hit deals full damage and records the fallen summon")
	own.field[0] = _test_unit("skeleton", 1, 2)
	check(_play_and_equip(game, 0, 0, 0) and own.hand.has("spectral_minion") and own.fallen.is_empty(),
		"the Page recovers the fallen card exactly once")
	game.apply(0, "end", -1, "none", -1)
	check(game.apply(1, "end", -1, "none", -1) == "" and foe.field[1].health == 1,
		"the Book uses the timed Void damage path")

	game.start([Catalog.recipe("Alliance of Linvak Tukal"), decks[1]], false)
	own = game.sides[0]
	foe = game.sides[1]
	own.mana.green = 12
	own.hand = ["kresovus_legend", "star_of_tukal"]
	own.field[0] = _test_unit("laigus_lugian", 3, 6)
	own.field[1] = _test_unit("guard", 2, 4)
	foe.field[0] = _test_unit("shadow_phantom", 2, 8)
	check(game.apply(0, "play", 0, "own", 2) == "" and own.field[0].attack == 4 and own.field[0].health == 7
		and own.field[1].health == 4, "Lord Kresovus strengthens Lugians")
	check(_play_and_equip(game, 0, 0, 0) and game.apply(0, "attack", -1, "none", 0) == ""
		and game.last_event.amount == 8 and foe.field[0] == null, "Star of Tukal deals bonus damage against Shadows")
	own.hand = ["drain_health"]
	own.mana.red = 2
	own.health = 15
	foe.field[1] = _test_unit("spectral_minion", 1, 1)
	foe.field[1].ward = 1
	check(game.apply(0, "play", 0, "foe", 1) == "" and own.health == 16 and foe.field[1] == null,
		"life drain applies the ward before capping healing to the target's remaining health")
