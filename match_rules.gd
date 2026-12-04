extends RefCounted

const Catalog := preload("res://catalog.gd")
const Chronicle := Catalog.Chronicle
const Forge := Catalog.Forge
const Drudge := Catalog.Drudge
const Grave := Catalog.Grave
const Tactics := Catalog.Tactics
const PHASE_ROUNDS := 2
const STARTING_HEALTH := 20
const POISON_LIMIT := 10
const SPELL_KINDS := ["damage", "heal", "boost", "rally", "sorcery", "enchantment"]
const FOE_SORCERIES := ["portal_recall", "belly_of_lead", "weakening_curse", "destructive_curse", "drain_health", "imperil_other"]
const CHRONICLE_FOE_SPELLS := ["wave", "weaken", "curse"]
const CHRONICLE_GLOBAL_SPELLS := ["wave", "heal_all", "heal_player", "mana", "cleanse", "poison_ward"]
const ARTIFACT_TARGETS := ["nullify_item_magic", "forge_unseat_core", "forge_fracture", "forge_unmake", "forge_unravel"]
const ENCHANTMENT_TARGETS := ["nullify_creature_magic", "forge_unravel"]
const CURSE_TURNS := 2
const QUEEN_OPENING := ["olthoi_worker", "olthoi_warrior", "olthoi_needler", "lin", "holtburg"]
const COLONEL_OPENING := ["farmer_pogget", Catalog.FEED_SACK, "rooster", "mayoi", "tufa"]
const MAYOR_OPENING := ["snowman", "snowman_sentry", "robert_snowman", Catalog.FROST_HAVEN, "glenden"]
const LOST_LIGHT_OPENING := ["mayoi", "cragstone", "halls_granite_golem", "superior_shield", Catalog.LOST_LIGHT_SWORD]
const MUCKER_OPENING := ["lin", "creeper_mosswart", "green_mire_directions", "mosswart_mire_witch", "mayoi"]
const BRAGARA_OPENING := ["shoushi", "tou_tou", "reed_siltwatch", "reed_mirestep", "reed_blade"]
var sides: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var turn := 0
var round_number := 1
var night := false
var phase_rounds := PHASE_ROUNDS
var revision := 0
var winner := -1
var reason := ""
var log: Array[String] = []
var last_event := {}
var tactics_enabled := false
var spell_chain: Array[Dictionary] = []
var priority := -1
var passes := 0
var intercept := {}
var omen := {}

func start(decks: Array, guided_opening: bool, story_opponent := "", use_tactics := false) -> void:
	sides.clear()
	log.clear()
	round_number = 1
	night = false
	phase_rounds = PHASE_ROUNDS
	revision = 0
	winner = -1
	reason = ""
	last_event.clear()
	tactics_enabled = use_tactics
	spell_chain.clear()
	priority = -1
	passes = 0
	intercept.clear()
	omen.clear()
	for seat in 2:
		var deck: Dictionary = decks[seat]
		var name_text := "Elysa" if seat == 0 else "Gaerlan"
		var recipe: Dictionary = Catalog.STARTERS[name_text]
		var guided: bool = guided_opening and deck.home == recipe.home and deck.cards == Catalog.starter(name_text).cards
		var draw_start: int = Catalog.HAND_SIZE + recipe.first.size()
		var shuffled := _shuffle(deck.cards.slice(draw_start) if guided else deck.cards)
		var hand: Array = recipe.opening.duplicate() if guided else shuffled.slice(0, Catalog.HAND_SIZE)
		var stock: Array = recipe.first + shuffled if guided else shuffled.slice(Catalog.HAND_SIZE)
		var boss_opening: Array = {
			Catalog.OLTHOI_QUEEN_CARD: QUEEN_OPENING, Catalog.COLONEL: COLONEL_OPENING, Catalog.FROST_MAYOR: MAYOR_OPENING,
			Catalog.LOST_LIGHT_GUARDIAN: LOST_LIGHT_OPENING,
			Catalog.MUCKER: MUCKER_OPENING, Catalog.BRAGARA: BRAGARA_OPENING,
		}.get(story_opponent, [])
		if seat == 1 and not boss_opening.is_empty() and boss_opening.all(func(key: String) -> bool: return key in deck.cards):
			hand = boss_opening.duplicate()
			stock = shuffled
			for key: String in hand: stock.erase(key)
		var player_name := name_text
		var avatar := name_text.to_lower()
		if not story_opponent.is_empty():
			player_name = "Challenger" if seat == 0 else Catalog.card_name(story_opponent)
			avatar = "rebel" if seat == 0 else story_opponent
		sides.append({
			"name": player_name, "avatar": avatar, "health": STARTING_HEALTH, "poison": 0, "prepared_dispel": false, "mana": _mana_pool(),
			"poison_ward": false,
			"towns": [deck.home], "tapped_towns": [false], "played_town": false, "field": [null, null, null],
			"hand": hand, "deck": stock, "fallen": [], "sealed": [], "night": false,
			"redraw_open": use_tactics and story_opponent.is_empty(),
			"martine_used": false, "enchantments": [], "equipment": [],
		})
	_begin_turn(0, false)

func snapshot(observer: int) -> Dictionary:
	var public_sides := []
	for seat in 2:
		var side := sides[seat]
		var limited := {
			"name": side.name, "avatar": side.avatar, "health": side.health, "poison": side.poison,
			"prepared_dispel": side.prepared_dispel, "poison_ward": side.poison_ward, "mana": side.mana,
			"towns": side.towns, "tapped_towns": side.tapped_towns, "played_town": side.played_town,
			"field": side.field, "enchantments": side.enchantments, "equipment": side.equipment,
			"hand_count": side.hand.size(), "deck_count": side.deck.size(),
			"fallen_count": side.fallen.size(), "graveyard": side.fallen, "sealed": side.sealed, "night": night,
		}
		if seat == observer:
			limited.hand = side.hand
			limited.redraw_open = side.redraw_open
		public_sides.append(limited.duplicate(true))
	var public_chain: Array[Dictionary] = []
	for spell: Dictionary in spell_chain:
		public_chain.append({"id": spell.id, "seat": spell.seat, "card": spell.card})
	var decision := {}
	if not omen.is_empty():
		decision = {"kind": omen.kind, "seat": omen.seat, "remaining": omen.remaining}
		if omen.seat == observer: decision.card = sides[observer].deck[0]
	elif not intercept.is_empty() and priority < 0:
		decision = {"kind": "intercept", "seat": 1 - turn, "lane": intercept.lane,
			"legal": _possible_guards(), "selected": intercept.selected.duplicate()}
	elif priority >= 0:
		decision = {"kind": "reaction", "seat": priority, "combat": not intercept.is_empty()}
	return {"sides": public_sides, "turn": turn, "round": round_number, "revision": revision,
		"actor": decision_owner(), "decision": decision, "chain": public_chain, "tactics": tactics_enabled,
		"night": night, "phase_rounds": phase_rounds,
		"winner": winner, "reason": reason, "log": log.duplicate(), "effect": last_event.duplicate()}

func decision_owner() -> int:
	if not omen.is_empty(): return omen.seat
	if priority >= 0: return priority
	if not intercept.is_empty(): return 1 - turn
	return turn

static func card_reason(side: Dictionary, key: String, foe := {}, cost_override := -1) -> String:
	if key == Catalog.CHICKEN: return "Chicken tokens are created by Hatch."
	var card: Array = Catalog.CARDS[key]
	var kind: String = card[2]
	if kind == "town":
		return "A location has already been established this turn." if side.played_town else ""
	if key == "devour_all_magic_other" and side.get("prepared_dispel", false):
		return "You already have a counter prepared."
	if key == Chronicle.DISPEL_POTION and side.get("poison_ward", false):
		return "You already have a Dispel Potion prepared."
	if key == Forge.REFIT and not side.field.any(_refit_target):
		return "Fit Equipment to a friendly Construct with a printed cost of 2 or less first."
	if key == Tactics.SHIELD and not side.field.any(func(unit: Variant) -> bool: return _can_improve_ward(unit, 2)):
		return "Choose a friendly summon with a weaker Barrier."
	if key == "might_of_the_lugians" and side.field.count(null) == side.field.size():
		return "Summon a friendly unit first."
	if key == "scatter_feed" and _hatch_lane(side) == -1:
		return "Make room for a Chicken flock first."
	if key in Catalog.FIRE_INFUSIONS and not side.field.any(func(unit: Variant) -> bool: return not _infusion_blade(unit, key).is_empty()):
		return "Fit a Sword of Lost Light that still needs this infusion."
	if key == "forge_node_echo" and _reclaim_index(side) < 0:
		return "There is no eligible artifact in your graveyard."
	if key == "forge_temper_line" and not side.field.any(_is_construct_summon):
		return "Summon a friendly Construct first."
	if key == Forge.ARRAY and _side_has_array(side):
		return "You already have a New Singularity Array in play."
	if card[1] in Catalog.COLORS and int(side.mana.get(card[1], 0)) == 0 and not array_active(side, foe):
		return "Tap a source for at least 1 %s mana." % card[1]
	var cost := cost_override if cost_override >= 0 else cast_cost(side, key, foe)
	if _total_mana(side) < cost:
		return "Tap sources until you have %d total mana." % cost
	if kind == "unit":
		if Catalog.LEGENDS.has(key) and _has_summon(side, key):
			return "You already have this legend in play."
		if not side.field.any(func(unit: Variant) -> bool: return _room_for_summon(unit, key)):
			return "All three lanes are occupied."
	if kind == "enchantment" and key in side.get("enchantments", []):
		return "You already have this enchantment in play."
	if not foe.is_empty():
		if (key in FOE_SORCERIES or key in ["flame_wave", "huge_snowball"]) and foe.field == [null, null, null]:
			return "There are no opposing summons."
		if key == "forge_stasis_lattice" and not foe.field.any(_stasis_target):
			return "Choose a small or equipped opposing summon."
		if key in ARTIFACT_TARGETS and artifact_count(foe, side) == 0 and (key != "forge_unravel" or foe.enchantments.is_empty()):
			return "There are no opposing artifacts."
		if key == "nullify_creature_magic" and foe.enchantments.is_empty():
			return "There are no opposing enchantments."
	if Chronicle.SORCERY_EFFECTS.has(key):
		var action: String = Chronicle.SORCERY_EFFECTS[key][0]
		if action in CHRONICLE_FOE_SPELLS and not foe.is_empty() and foe.field.all(func(unit: Variant) -> bool: return unit == null):
			return "There are no opposing summons."
		if action in ["strength", "armor"] and side.field.all(func(unit: Variant) -> bool: return unit == null):
			return "Summon a friendly unit first."
		if action == "ward" and not side.field.any(func(unit: Variant) -> bool: return _can_improve_ward(unit, Chronicle.SORCERY_EFFECTS[key][1])):
			return "Choose a friendly summon with a weaker ward."
		if action == "ready" and not side.field.any(_spent_this_turn):
			return "Choose a summon that tapped this turn."
		if action == "heal_all" and not side.field.any(func(unit: Variant) -> bool: return unit != null and unit.health < unit.max_health):
			return "Choose an injured friendly summon."
	var heals := kind == "heal" or key == "regeneration_other"
	if kind in ["boost", "rally"] or heals or key in ["strength_other", "armor_other"]:
		for unit: Variant in side.field:
			if unit != null and (not heals or unit.health < unit.max_health):
				return ""
		return "Choose an injured friendly summon." if heals else "Summon a friendly unit first."
	return ""

static func plays_without_target(key: String) -> bool:
	if key == Catalog.CONDUIT: return false
	return Catalog.CARDS[key][2] in ["town", "rally", "enchantment", "artifact"] \
		or key in ["flame_wave", "regeneration_other", "mana_renewal", "might_of_the_lugians", "devour_all_magic_other",
			"scatter_feed", "huge_snowball", "snow_pie", "silvery_mysterious_key", "green_mire_directions",
			"forge_node_echo", "forge_temper_line", Forge.SALVAGE, Forge.CONSTRUCTION, Drudge.PLANS, \
			Grave.BONES, Grave.SEAL, Grave.EVENSONG, Grave.MARBLES, Grave.WILD, Tactics.OMENS, Tactics.WHISPERS] \
		or Chronicle.SORCERY_EFFECTS.get(key, [""])[0] in CHRONICLE_GLOBAL_SPELLS

static func _spent_this_turn(unit: Variant) -> bool:
	return unit != null and not unit.ready and unit.get("attacked", false)

static func _can_improve_ward(unit: Variant, amount: int) -> bool:
	return unit != null and int(unit.get("ward", 0)) < amount

static func _refit_target(unit: Variant) -> bool:
	return unit != null and Catalog.is_construct(unit.key) and Catalog.CARDS[unit.key][3] <= 2 \
		and not unit.get("equipment", []).is_empty()

static func target_is_legal(own: Dictionary, foe: Dictionary, key: String, zone: String, lane: int) -> bool:
	var kind: String = Catalog.CARDS[key][2]
	if key == Tactics.DISPEL: return zone == "spell" and lane >= 0
	if key == Catalog.CONDUIT: return zone == "conduit_color" and lane >= 0 and lane < Catalog.COLORS.size()
	if plays_without_target(key): return zone == "none" and lane == -1
	if kind == "damage" and zone == "face": return lane == -1
	if key in ARTIFACT_TARGETS or key in ENCHANTMENT_TARGETS:
		if lane < 0: return false
		if zone == "foe_enchantment" and key in ENCHANTMENT_TARGETS: return lane < foe.enchantments.size()
		return key in ARTIFACT_TARGETS and is_battlefield_artifact(foe, own, zone, lane)
	if lane < 0 or lane > 2: return false
	if key == Tactics.SHIELD: return zone == "own" and _can_improve_ward(own.field[lane], 2)
	if key == Forge.REFIT: return zone == "own" and _refit_target(own.field[lane])
	if key == "forge_stasis_lattice": return zone == "foe" and _stasis_target(foe.field[lane])
	if key in Catalog.FIRE_INFUSIONS: return zone == "own" and not _infusion_blade(own.field[lane], key).is_empty()
	if Chronicle.SORCERY_EFFECTS.has(key):
		var action: String = Chronicle.SORCERY_EFFECTS[key][0]
		if action in CHRONICLE_FOE_SPELLS: return zone == "foe" and foe.field[lane] != null
		if zone != "own": return false
		if action == "ward": return _can_improve_ward(own.field[lane], Chronicle.SORCERY_EFFECTS[key][1])
		return _spent_this_turn(own.field[lane]) if action == "ready" else own.field[lane] != null
	if kind == "damage" or key in FOE_SORCERIES:
		return zone == "foe" and foe.field[lane] != null
	if zone != "own": return false
	var unit: Variant = own.field[lane]
	if kind == "unit": return _room_for_summon(unit, key)
	if kind == "boost" or key in ["strength_other", "armor_other"]: return unit != null
	return kind == "heal" and unit != null and unit.health < unit.max_health

static func _room_for_summon(unit: Variant, key: String) -> bool:
	return unit == null or (key == "grave_rat" and unit.key == key and unit.get("pack_size", 1) < Catalog.PACK_LIMIT)

static func _total_mana(side: Dictionary) -> int:
	var total := 0
	for amount: int in side.mana.values(): total += amount
	return total

static func _side_has_array(side: Dictionary) -> bool:
	return side.get("equipment", []).any(func(item: Dictionary) -> bool: return item.key == Forge.ARRAY)

static func array_active(side: Dictionary, foe: Dictionary) -> bool:
	return _side_has_array(side) or _side_has_array(foe)

static func is_battlefield_artifact(side: Dictionary, foe: Dictionary, zone: String, index: int) -> bool:
	if index < 0: return false
	match zone:
		"foe_equipment": return index < side.equipment.size()
		"foe_enchantment": return index < side.enchantments.size() and array_active(side, foe)
		"foe_land":
			return index < side.towns.size() and (Catalog.is_artifact(side.towns[index]) or array_active(side, foe))
		"foe":
			return index < side.field.size() and side.field[index] != null \
				and (Catalog.is_artifact(side.field[index].key) or array_active(side, foe))
	return false

static func artifact_count(side: Dictionary, foe: Dictionary) -> int:
	var count: int = side.get("equipment", []).size()
	var converted := array_active(side, foe)
	for key: String in side.get("towns", []):
		if converted or Catalog.is_artifact(key): count += 1
	for unit: Variant in side.field:
		if unit != null and (converted or Catalog.is_artifact(unit.key)): count += int(unit.get("pack_size", 1))
	if converted: count += side.get("enchantments", []).size()
	return count

static func cast_cost(side: Dictionary, key: String, foe := {}) -> int:
	var cost: int = Catalog.CARDS[key][3]
	if key in Forge.ASSEMBLY:
		cost = maxi(int(Catalog.CARDS[key][1] in Catalog.COLORS), cost - artifact_count(side, foe))
	return cost

static func _stasis_target(unit: Variant) -> bool:
	return unit != null and (Catalog.CARDS[unit.key][3] <= 2 or not unit.get("equipment", []).is_empty())

static func _is_construct_summon(unit: Variant) -> bool:
	return unit != null and Catalog.is_construct(unit.key)

static func equip_reason(side: Dictionary, index: int, lane := -1) -> String:
	if index < 0 or index >= side.equipment.size(): return "That Equipment is no longer in play."
	var item: Dictionary = side.equipment[index]
	if not Catalog.is_equipment(item.key): return "Only Equipment can be fitted to a summon."
	if lane >= 0:
		if lane >= side.field.size() or side.field[lane] == null: return "Choose a friendly summon."
		if item.lane == lane: return "This Equipment is already fitted there."
	else:
		var can_move := false
		for target in side.field.size():
			if target != item.lane and side.field[target] != null: can_move = true
		if not can_move: return "Choose a different friendly summon."
	var cost := Catalog.equip_cost(item.key)
	return "Fitting costs %d mana of any color." % cost if _total_mana(side) < cost else ""

static func mana_source_color(side: Dictionary, action: String, index: int, color_index := -1) -> String:
	if index < 0: return ""
	if action == "tap_land":
		if index >= side.towns.size() or side.tapped_towns[index]: return ""
		var colors := Catalog.land_colors(side.towns[index])
		if color_index == -1: return colors[0] if colors.size() == 1 else ""
		if color_index < 0 or color_index >= Catalog.COLORS.size(): return ""
		var chosen: String = Catalog.COLORS[color_index]
		return chosen if chosen in colors else ""
	if action in ["tap_stone", "tap_conduit"]:
		if index >= side.equipment.size(): return ""
		var item: Dictionary = side.equipment[index]
		if item.get("tapped", false): return ""
		if action == "tap_stone" and item.key == "focusing_stone": return "green"
		return item.color if action == "tap_conduit" and item.key == Catalog.CONDUIT else ""
	if index >= side.field.size() or side.field[index] == null: return ""
	var unit: Dictionary = side.field[index]
	if action == "tap_shaman" and unit.key in Catalog.GREEN_CHANNELERS and unit.ready: return "green"
	return ""

func _tap_mana(side: Dictionary, action: String, index: int, color: String, event: Dictionary) -> void:
	var amount := 1
	if action == "tap_land":
		side.tapped_towns[index] = true
		event.card = side.towns[index]
	elif action == "tap_shaman":
		_spend_unit(side.field[index])
		event.card = side.field[index].key
	else:
		var item: Dictionary = side.equipment[index]
		item.tapped = true
		event.card = item.key
		if action == "tap_conduit":
			amount = 2
			if not side.get("leyfed", false):
				side.leyfed = true
				event.leyfed_lanes = []
				for lane in side.field.size():
					var unit: Variant = side.field[lane]
					if unit == null or Catalog.creature_type(unit.key) != "K’nath": continue
					unit.leyfed = true
					event.leyfed_lanes.append(lane)
	side.mana[color] += amount
	event.kind = "mana"
	event.zone = "own"
	event.mana_color = color
	event.amount = amount
	event.lane = index if action == "tap_shaman" else (-1 if action == "tap_land" else side.equipment[index].lane)
	_note("%s channeled %s for %d %s mana." % [side.name, Catalog.card_name(event.card), amount, color])

func apply(seat: int, action: String, index: int, zone: String, lane: int) -> String:
	if winner != -1:
		return "The duel has ended."
	if decision_owner() != seat:
		return "Wait for the other player’s move."
	var side := sides[seat]
	var foe := sides[1 - seat]
	var event := {"seat": seat, "lane": lane, "zone": zone}
	if not omen.is_empty() and action not in ["omen_keep", "omen_move"]:
		return "Finish reading the top cards first."
	if priority >= 0 and action not in ["play", "pass", "tap_land", "tap_shaman", "tap_stone", "tap_conduit"] and omen.is_empty():
		return "Pass or play a Reaction."
	if not intercept.is_empty() and priority < 0 and action not in ["guard", "lock_guards"] and omen.is_empty():
		return "Choose your blockers first."
	match action:
		"play", "recast":
			var error := _cast(seat, index, zone, lane, action == "recast", event)
			if not error.is_empty(): return error
		"redraw":
			if not side.redraw_open or not spell_chain.is_empty(): return "The opening redraw is over."
			var count := maxi(0, side.hand.size() - 1)
			side.deck = _shuffle(side.deck + side.hand)
			side.hand = side.deck.slice(0, count)
			side.deck = side.deck.slice(count)
			event.kind = "redraw"
			_note("%s redrew their opening hand." % side.name)
		"pass":
			if priority < 0: return "There is no response to pass."
			event.kind = "priority"
			_pass_priority()
			_advance_chain(event)
		"omen_keep", "omen_move":
			if omen.is_empty(): return "There are no cards to examine."
			event.kind = "omen"
			_finish_omen_card(action == "omen_keep", event)
		"guard":
			if intercept.is_empty() or priority >= 0 or lane not in _possible_guards(): return "Choose an eligible blocker."
			if lane in intercept.selected: intercept.selected.erase(lane)
			elif intercept.selected.size() < 2: intercept.selected.append(lane)
			else: return "Choose up to two blockers."
			event.kind = "guard"
		"lock_guards":
			if intercept.is_empty() or priority >= 0: return "There is no attack to block."
			event.kind = "guard"
			_lock_guards(event)
		"equip":
			if zone != "own" or lane < 0: return "Choose a friendly summon."
			var error := equip_reason(side, index, lane)
			if error != "": return error
			_equip(side, foe, index, lane, event)
		"tap_land", "tap_shaman", "tap_stone", "tap_conduit":
			var color := mana_source_color(side, action, index, lane)
			if color.is_empty(): return "Choose a ready mana source."
			_tap_mana(side, action, index, color, event)
		"attack":
			if lane < 0 or lane >= side.field.size() or not can_attack(side.field[lane]):
				return "Choose a ready summon."
			var unit: Dictionary = side.field[lane]
			event.kind = "attack"
			event.card = unit.key
			if tactics_enabled: _offer_intercept(lane, event)
			else: _attack(side, foe, lane, event)
		"end":
			side.mana = _mana_pool()
			side.erase("leyfed")
			for enemy: Variant in foe.field:
				if enemy != null:
					enemy.erase("imperil")
					enemy.erase("guard_spent")
					if tactics_enabled: enemy.erase("turn_attack")
			for unit: Variant in side.field:
				if unit == null: continue
				unit.erase("turn_attack")
				unit.erase("turn_trample")
				unit.erase("summoning")
				unit.erase("attacked")
				unit.erase("hive_haste_ready")
				unit.erase("leyfed")
			var next := 1 - turn
			if next == 0:
				round_number += 1
				phase_rounds -= 1
				if phase_rounds == 0: _set_night(not night, event)
			_begin_turn(next, true, event)
			event.kind = "turn"
			event.seat = next
		_:
			return "Unknown action."
	_refresh_olthoi_hive(side, event)
	_refresh_olthoi_hive(foe, event)
	_refresh_grave_rats(side)
	_refresh_grave_rats(foe)
	_refresh_flocks(side)
	_refresh_flocks(foe)
	_refresh_snowmen(side)
	_refresh_snowmen(foe)
	_refresh_reed_crew(side)
	_refresh_reed_crew(foe)
	if seat == turn and action in ["play", "recast", "redraw", "equip", "attack", "tap_land", "tap_shaman", "tap_stone", "tap_conduit"]:
		side.redraw_open = false
	if action == "end": side.redraw_open = false
	revision += 1
	event.id = revision
	last_event = event
	return ""

func computer_action(seat := 1) -> Array:
	if tactics_enabled:
		var special := _computer_tactics(seat)
		if not special.is_empty(): return special
	var foe := sides[1 - seat]
	var actual := sides[seat]
	var side := actual.duplicate()
	side.mana = actual.mana.duplicate()
	var taps := _available_mana_taps(actual)
	var hive_members: int = side.field.filter(func(unit: Variant) -> bool: return unit != null and unit.key in Catalog.OLTHOI_HIVE).size()
	var equipped_constructs := _equipped_construct_lanes(side)
	for tap: Dictionary in taps:
		side.mana[tap.color] += int(tap.get("amount", 1))
	var potential_mana: Dictionary = side.mana
	var best: Array = []
	var weight := -1000
	for index in side.hand.size():
		var key: String = side.hand[index]
		var card: Array = Catalog.CARDS[key]
		side.mana = potential_mana
		if card[1] in Catalog.COLORS and potential_mana[card[1]] == 0:
			for tap: Dictionary in taps:
				if card[1] not in tap.get("colors", []): continue
				side.mana = potential_mana.duplicate()
				side.mana[tap.color] -= 1
				side.mana[card[1]] += 1
				break
		if card_reason(side, key, foe) != "": continue
		if card[2] == "town":
			var same := 0
			for town: String in side.towns:
				if Catalog.CARDS[town][1] == card[1]: same += 1
			if 200 - same > weight:
				best = ["play", index, "none", -1]
				weight = 200 - same
		if card[2] == "damage":
			var damage := _spell_damage(side, key)
			var value: int = 4 - card[3] if foe.prepared_dispel else (500 if damage >= foe.health else 15 + damage)
			if value > weight:
				best = ["play", index, "face", -1]
				weight = value
		if card[2] == "enchantment":
			var family: String = Catalog.ENCHANTMENTS[key][0]
			var supported: int = side.field.filter(func(unit: Variant) -> bool:
				return unit != null and Catalog.creature_type(unit.key) == family
			).size()
			if 20 + supported * 10 > weight:
				best = ["play", index, "none", -1]
				weight = 20 + supported * 10
		if key in ENCHANTMENT_TARGETS or key in ARTIFACT_TARGETS and array_active(side, foe):
			for slot in foe.enchantments.size():
				var family: String = Catalog.ENCHANTMENTS[foe.enchantments[slot]][0]
				var value := 19
				for unit: Variant in foe.field:
					if unit != null and Catalog.creature_type(unit.key) == family: value += 12
				if value > weight:
					best = ["play", index, "foe_enchantment", slot]
					weight = value
		if key in ARTIFACT_TARGETS:
			for lane in foe.field.size():
				if not is_battlefield_artifact(foe, side, "foe", lane): continue
				var enemy: Dictionary = foe.field[lane]
				var value := 19 + unit_attack(enemy) * 4 + int(enemy.health) * 3
				if key == "forge_unseat_core": value -= 8
				if key == "forge_fracture" and foe.health == 1: value += 500
				if value > weight:
					best = ["play", index, "foe", lane]
					weight = value
			for slot in foe.towns.size():
				if not is_battlefield_artifact(foe, side, "foe_land", slot): continue
				var value := 14 + (15 if foe.towns.size() <= 3 else 0)
				if key == "forge_fracture" and foe.health == 1: value += 500
				if value > weight:
					best = ["play", index, "foe_land", slot]
					weight = value
			for slot in foe.equipment.size():
				var item: Dictionary = foe.equipment[slot]
				var card_data: Array = Catalog.CARDS[item.key]
				var bearer: Variant = foe.field[item.lane] if item.lane >= 0 else null
				var value: int = 18 + card_data[3] * 2
				if item.key == Forge.ARRAY: value += 9
				if bearer != null: value += 10 + (20 if card_data[5] >= bearer.health else 0)
				if key == "forge_fracture" and foe.health == 1: value += 500
				if value > weight:
					best = ["play", index, "foe_equipment", slot]
					weight = value
		if card[2] == "artifact":
			var value: int = 17 + card[4] + card[5] - card[3]
			if key == Grave.KEY:
				value = 52 if side.night and side.field.has(null) and _raise_index(side, 2) >= 0 else -1000
			if key == Grave.EYES and side.deck.size() > 1: value += 12
			if key == Grave.HANDS and side.field.has(null) and not side.deck.is_empty(): value += 18
			if key == "focusing_stone": value += 18
			if key == Chronicle.CHORIZITE and foe.prepared_dispel: value += 30
			if key == Catalog.CONDUIT: value += 16
			if key == Forge.ARRAY: value += 12 + side.hand.count(Forge.SALVAGE) * 4
			if key == Catalog.FEED_SACK: value += 10 if _hatch_lane(side) >= 0 else -12
			if key == "forge_menhir_calibrator":
				value = 7 + mini(side.poison, 2) * (30 if side.poison >= 7 else 10) + _life_gain_value(side, 2, 5)
			if value > weight:
				best = ["play", index, "none", -1]
				if key == Catalog.CONDUIT: best = ["play", index, "conduit_color", _preferred_conduit_color(actual)]
				weight = value
		if key == Forge.SALVAGE and not side.deck.is_empty() and weight < 26:
			best = ["play", index, "none", -1]
			weight = 26
		if key == Drudge.PLANS and not side.deck.is_empty() and weight < 23:
			best = ["play", index, "none", -1]
			weight = 23
		if key in [Grave.BONES, Grave.SEAL, Grave.EVENSONG, Grave.MARBLES, Grave.WILD] and not foe.prepared_dispel:
			var value := _grave_spell_value(side, foe, key)
			if value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if key == "forge_node_echo" and weight < 21:
			best = ["play", index, "none", -1]
			weight = 21
		if key == Forge.CONSTRUCTION:
			var value := 26 if _reclaim_index(side, true) >= 0 else (14 if not side.deck.is_empty() else -1000)
			if value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if key in [Tactics.OMENS, Tactics.WHISPERS] and side.deck.size() >= 2 and not foe.prepared_dispel and weight < 22:
			best = ["play", index, "none", -1]
			weight = 22
		if key == "forge_temper_line":
			var value := 10
			for ally: Variant in side.field:
				if _is_construct_summon(ally) and can_attack(ally): value += 15
			if value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if key == "scatter_feed" and 19 > weight:
			best = ["play", index, "none", -1]
			weight = 19
		if key in ["flame_wave", "huge_snowball"]:
			var value := 12
			var damage := _war_magic_damage(side, int(card[4]))
			for enemy: Variant in foe.field:
				if enemy != null: value += 24 if enemy.health <= damage else 7
			if value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if key == "snow_pie":
			var snowmen: Array = side.field.filter(func(unit: Variant) -> bool: return unit != null and _is_snowman(unit))
			var value := _life_gain_value(side, int(card[4]), 5) + snowmen.size() * 7
			if value > 0 and value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if key in ["silvery_mysterious_key", "green_mire_directions"]:
			var searched := Catalog.LOST_LIGHT_SWORD if key == "silvery_mysterious_key" else Catalog.MUCKER
			var value := 19 if searched in side.deck and searched not in side.hand else 9
			if value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if key in Catalog.FIRE_INFUSIONS:
			for lane in side.field.size():
				var blade := _infusion_blade(side.field[lane], key)
				if blade.is_empty(): continue
				var value := 24 + 7 * int(blade.get("fire_infusions", []).size())
				if value > weight:
					best = ["play", index, "own", lane]
					weight = value
		if card[2] == "rally":
			var value: int = 12 + (3 - side.field.count(null)) * 10
			if value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if key == "regeneration_other":
			var value := 10
			for unit: Variant in side.field:
				if unit != null: value += mini(card[4], unit.max_health - unit.health) * 5
			if value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if key == "mana_renewal" and weight < 18:
			best = ["play", index, "none", -1]
			weight = 18
		if key == "devour_all_magic_other" and weight < 22:
			best = ["play", index, "none", -1]
			weight = 22
		if key == "might_of_the_lugians" and not foe.prepared_dispel:
			var ready_count: int = side.field.filter(func(unit: Variant) -> bool: return unit != null and unit.ready).size()
			var value := 12 + 19 * ready_count if ready_count > 0 else -1000
			if value > weight:
				best = ["play", index, "none", -1]
				weight = value
		if Chronicle.SORCERY_EFFECTS.has(key):
			var choice := _chronicle_spell_choice(key, side, foe)
			if choice[0] > weight:
				weight = choice[0]
				best = ["play", index, choice[1], choice[2]]
		for lane in 3:
			var enemy: Variant = foe.field[lane]
			var ally: Variant = side.field[lane]
			var value := -1000
			var zone := "own"
			if card[2] == "unit" and _room_for_summon(ally, key):
				var hasty: bool = card[6] == "Haste" or side.enchantments.any(
					func(aura: String) -> bool: return Catalog.ENCHANTMENTS[aura][0] == Catalog.creature_type(key) and Catalog.ENCHANTMENTS[aura][2] == "Haste")
				value = 28 + card[3] * 3 + (7 + unit_attack(enemy) if enemy != null else (8 if hasty else 0))
				if key in Catalog.OLTHOI_HIVE and not _has_summon(side, key): value += 7 + hive_members * 11
				if key == "small_obsidian_golem" and artifact_count(side, foe) > 0: value += 3
				if key == "grave_rat" and ally != null and ally.ready: value += 5
				if key == "rytherans_apprentice" and side.field.count(null) >= 2 and _raise_index(side) >= 0: value += 21
				if key == "wight_blade_sorcerer" and side.night and side.field.count(null) >= 2 and _raise_index(side, 3) >= 0: value += 20
				if key == Grave.JESTER and enemy != null and not side.deck.is_empty(): value += 6
				if key in ["copper_cog_guardian", "forge_aetherium_warden"]: value += equipped_constructs.size() * 4
				if key == "kierien_watcher":
					for position: int in equipped_constructs:
						if foe.field[position] != null and not foe.field[position].has("skip_ready"): value += 10
				if key == "asheron_legend" and enemy != null and not enemy.has("skip_ready"): value += 10
			if card[2] == "heal" and ally != null and ally.health < ally.max_health:
				value = 12 + mini(card[4], ally.max_health - ally.health) * 5
			if key == Tactics.SHIELD and _can_improve_ward(ally, 2) and enemy != null:
				value = 19 + unit_attack(enemy)
			if key == Forge.REFIT and not foe.prepared_dispel and _refit_target(ally):
				value = 45 - unit_attack(ally) * 4 if "forge_golem_frame" in side.deck else 10 - unit_attack(ally) * 4
			if card[2] == "boost" and ally != null and ally.ready:
				value = 17 + card[4] * 2
			if card[2] == "damage" and enemy != null and not foe.prepared_dispel:
				zone = "foe"
				var damage := _warded_damage(enemy, _spell_damage(side, key))
				value = 36 + unit_attack(enemy) + (unit_attack(ally) * 3 if ally != null and ally.ready else 0) if damage >= enemy.health else 9 + damage
			if key == "portal_recall" and enemy != null:
				zone = "foe"
				value = 17 + Catalog.CARDS[enemy.key][3] * 3 + (12 if not enemy.get("equipment", []).is_empty() else 0)
				if ally != null and ally.ready: value += 10
			if (key == "belly_of_lead" and enemy != null or key == "forge_stasis_lattice" and _stasis_target(enemy)) and not enemy.has("skip_ready"):
				zone = "foe"
				value = 14 + unit_attack(enemy) * 4
			if key == "weakening_curse" and enemy != null and not enemy.has("weakening") and unit_attack(enemy) > 0:
				zone = "foe"
				value = 16 + mini(2, unit_attack(enemy)) * 4
			if key == "destructive_curse" and enemy != null and not enemy.has("destructive_curse"):
				zone = "foe"
				value = 23 + (9 if enemy.health <= card[4] * CURSE_TURNS else 0)
			if key == "drain_health" and enemy != null:
				zone = "foe"
				value = 16 + _life_gain_value(side, int(card[4]), 4) + (16 if enemy.health <= card[4] else 0)
			if key == "imperil_other" and enemy != null and not enemy.has("imperil") and ally != null and ally.ready:
				zone = "foe"
				value = 13 + (25 if unit_attack(ally) < enemy.health and unit_attack(ally) + card[4] >= enemy.health else 0)
			if key == "armor_other" and ally != null:
				value = 21 + (12 if enemy != null and unit_attack(enemy) in range(ally.health, ally.health + card[4]) else 0)
			if key == "strength_other" and ally != null:
				for teammate: Variant in side.field:
					if teammate != null and teammate.ready and Catalog.creature_type(teammate.key) == Catalog.creature_type(ally.key):
						value = 9 if value == -1000 else value + 9
				if value > 0: value += 10
			if value > weight:
				best = ["play", index, zone, lane]
				weight = value
	for index in side.equipment.size():
		var item: Dictionary = side.equipment[index]
		if item.lane >= 0: continue
		for lane in side.field.size():
			var ally: Variant = side.field[lane]
			if equip_reason(side, index, lane) != "": continue
			var card: Array = Catalog.CARDS[item.key]
			var value: int = 28 + card[4] * 2 + card[5] + (5 if ally.ready else 0)
			value += 4 * _equipment_count(ally, Forge.MAUL)
			if item.key == Forge.MAUL: value += 4 * ally.get("equipment", []).size()
			if item.key == "quiddity_orb" and side.deck.size() >= 2: value += 9
			if item.key == "aetherium_power_core" and Catalog.creature_type(ally.key) == "Gear Knight": value += 8
			if item.key == Forge.INFUSED_GEAR and not item.get("primed", false) and _is_construct_summon(ally): value += 8
			if item.key == Forge.ATAMARR_AEGIS and not ally.get("equipment", []).is_empty() and _can_improve_ward(ally, 2): value += 8
			if _is_construct_summon(ally) and (item.key == Forge.LARGE_CORE or _equipment_count(ally, Forge.LARGE_CORE) > 0):
				var equipment_types := _equipment_types(ally)
				if Catalog.card_name(item.key) not in equipment_types and equipment_types.size() < Forge.CORE_EQUIPMENT_TYPES:
					value += 14 if equipment_types.size() + 1 == Forge.CORE_EQUIPMENT_TYPES else 5
			if item.key == Catalog.LOST_LIGHT_SWORD and ally.key == Catalog.LOST_LIGHT_GUARDIAN: value += 10
			if item.key == Catalog.ICE_TACHI and foe.field[lane] != null: value += 9
			if ally.key in Catalog.TEMPERED_GOLEMS: value += 7
			if "Haste" in Catalog.card_feats(item.key) and ally.get("summoning", false) and not ally.ready: value += 8
			if value > weight:
				best = ["equip", index, "own", lane]
				weight = value
	if not best.is_empty():
		if best[0] == "equip":
			if equip_reason(actual, best[1], best[3]) != "" and not taps.is_empty():
				return _tap_choice(taps[0], taps[0].color)
			return best
		var key: String = actual.hand[best[1]]
		var card: Array = Catalog.CARDS[key]
		var pair: String = Catalog.CONFLUENCE.get(key, [""])[0]
		if not pair.is_empty() and actual.mana[pair] == 0:
			for tap: Dictionary in taps:
				if pair in tap.get("colors", [tap.color]): return _tap_choice(tap, pair)
		if key in Forge.PRISMWORK and _mana_colors(actual) < cast_cost(actual, key, foe):
			for tap: Dictionary in taps:
				for color: String in tap.get("colors", [tap.color]):
					if actual.mana[color] == 0: return _tap_choice(tap, color)
		if card[2] != "town" and card_reason(actual, key, foe) != "":
			if card[1] in Catalog.COLORS and actual.mana[card[1]] == 0:
				for tap: Dictionary in taps:
					if card[1] in tap.get("colors", [tap.color]): return _tap_choice(tap, card[1])
			if not taps.is_empty(): return _tap_choice(taps[0], taps[0].color)
		return best
	for lane in 3:
		var unit: Variant = side.field[lane]
		if not can_attack(unit): continue
		var blocker: Variant = lane_blocker(unit, foe.field[lane])
		if blocker == null:
			return ["attack", -1, "none", lane]
		var result := _damage_trade(unit, blocker)
		if result[2] + _extra_attack_damage(unit) >= foe.health:
			return ["attack", -1, "none", lane]
		if result[2] > 0 and not foe.poison_ward and foe.poison + _venom(unit) >= POISON_LIMIT:
			return ["attack", -1, "none", lane]
		var survive: bool = result[3]
		var kill: bool = not result[4]
		if result[2] > 0 or (survive and result[1] > 0) or (kill and Catalog.CARDS[unit.key][3] <= Catalog.CARDS[blocker.key][3]):
			return ["attack", -1, "none", lane]
	return ["end", -1, "none", -1]

func _computer_tactics(seat: int) -> Array:
	var side := sides[seat]
	var foe := sides[1 - seat]
	if not omen.is_empty():
		var card: Array = Catalog.CARDS[side.deck[0]]
		var keep: bool = (card[2] == "town") == (side.towns.size() < 4)
		return ["omen_keep" if keep else "omen_move", -1, "none", -1]
	if priority >= 0:
		var candidate := _computer_reaction(seat, side, foe)
		return candidate if not candidate.is_empty() else ["pass", -1, "none", -1]
	if not intercept.is_empty():
		var attacker: Dictionary = foe.field[intercept.lane]
		var options := _possible_guards()
		for lane: int in options:
			if lane in intercept.selected: continue
			if intercept.selected.is_empty() and unit_attack(attacker) > 0:
				return ["guard", -1, "own", lane]
			if intercept.selected.size() == 1:
				var first: Dictionary = side.field[intercept.selected[0]]
				var other: Dictionary = side.field[lane]
				if unit_attack(first) < attacker.health and unit_attack(first) + unit_attack(other) >= attacker.health:
					return ["guard", -1, "own", lane]
		return ["lock_guards", -1, "none", -1]
	if side.redraw_open and not side.hand.any(Catalog.is_home):
		return ["redraw", -1, "none", -1]
	for index in side.fallen.size():
		var key: String = side.fallen[index]
		if Tactics.RECAST_COSTS.has(key) and side.deck.size() > 3 and _total_mana(side) >= Tactics.RECAST_COSTS[key] \
			and card_reason(side, key, foe).is_empty():
			return ["recast", index, "none", -1]
	return []

func _computer_reaction(seat: int, side: Dictionary, foe: Dictionary) -> Array:
	for index in range(spell_chain.size() - 1, -1, -1):
		var spell := spell_chain[index]
		if spell.seat != seat and spell.card != Tactics.DISPEL and Tactics.DISPEL in side.hand:
			var reply := _mana_then_react(side, foe, Tactics.DISPEL, "spell", spell.id)
			if not reply.is_empty(): return reply
	if not intercept.is_empty() and Tactics.SHIELD in side.hand:
		if turn != seat:
			for guard: Dictionary in intercept.guards:
				if is_same(side.field[guard.lane], guard.unit) and _can_improve_ward(guard.unit, 2):
					var reply := _mana_then_react(side, foe, Tactics.SHIELD, "own", guard.lane)
					if not reply.is_empty(): return reply
		elif _can_improve_ward(side.field[intercept.lane], 2):
			return _mana_then_react(side, foe, Tactics.SHIELD, "own", intercept.lane)
	if Tactics.FLAME in side.hand and foe.health <= 2:
		return _mana_then_react(side, foe, Tactics.FLAME, "face", -1)
	return []

func _mana_then_react(side: Dictionary, foe: Dictionary, key: String, zone: String, target: int) -> Array:
	var taps := _available_mana_taps(side)
	var color: String = Catalog.CARDS[key][1]
	var potential := _total_mana(side)
	for tap: Dictionary in taps: potential += int(tap.get("amount", 1))
	if potential < cast_cost(side, key, foe): return []
	if side.mana[color] == 0 and not array_active(side, foe):
		for tap: Dictionary in taps:
			if color in tap.get("colors", [tap.color]): return _tap_choice(tap, color)
		return []
	if _total_mana(side) < cast_cost(side, key, foe) and not taps.is_empty():
		return _tap_choice(taps[0], taps[0].color)
	return ["play", side.hand.find(key), zone, target]

static func _chronicle_spell_choice(key: String, side: Dictionary, foe: Dictionary) -> Array:
	var action: String = Chronicle.SORCERY_EFFECTS[key][0]
	var amount: int = Chronicle.SORCERY_EFFECTS[key][1]
	match action:
		"wave":
			var value := 12
			for enemy: Variant in foe.field:
				if enemy != null: value += 20 if enemy.health <= amount else 8
			return [value, "none", -1]
		"heal_all":
			var value := 12
			for ally: Variant in side.field:
				if ally != null: value += mini(amount, ally.max_health - ally.health) * 5
			return [value, "none", -1]
		"heal_player": return [9 + _life_gain_value(side, amount, 4), "none", -1]
		"cleanse":
			var value := 9 + _life_gain_value(side, amount, 4) + mini(amount, side.poison) * (15 if side.poison >= 6 else 6)
			return [value, "none", -1]
		"poison_ward":
			var threat := 0
			for enemy: Variant in foe.field:
				if enemy != null: threat = maxi(threat, _venom(enemy))
			return [15 + threat * 5 + side.poison * 2 if threat > 0 else -1000, "none", -1]
		"mana": return [16, "none", -1]
	var zone := "foe" if action in CHRONICLE_FOE_SPELLS else "own"
	var choice := [-1000, zone, -1]
	for lane in 3:
		if not target_is_legal(side, foe, key, zone, lane): continue
		var target: Dictionary = (foe if zone == "foe" else side).field[lane]
		var value := 17
		match action:
			"strength": value = 19 + unit_attack(target) if target.ready else -1000
			"armor": value = 18 + target.attack
			"ward":
				var enemy: Variant = foe.field[lane]
				var ward_gain := amount - int(target.get("ward", 0))
				value = 10 + ward_gain * 3
				if enemy != null:
					var damage := unit_attack(enemy)
					value += 16 if damage >= target.health and damage < target.health + amount else mini(damage, ward_gain)
			"ready": value = 25 + unit_attack(target) * 2
			"weaken": value = 16 + mini(unit_attack(target), amount) * 5 if not target.has("weakening") else -1000
			"curse": value = 28 if not target.has("destructive_curse") else -1000
		if value > choice[0]: choice = [value, zone, lane]
	return choice

static func _life_gain_value(side: Dictionary, amount: int, urgency: int) -> int:
	var below_start := mini(amount, maxi(0, STARTING_HEALTH - int(side.health)))
	return amount + below_start * (urgency - 1)

static func _available_mana_taps(side: Dictionary) -> Array[Dictionary]:
	var taps: Array[Dictionary] = []
	for index in side.towns.size():
		if side.tapped_towns[index]: continue
		var colors := Catalog.land_colors(side.towns[index])
		taps.append({"action": "tap_land", "index": index, "color": colors[0], "colors": colors})
	for lane in side.field.size():
		var color := mana_source_color(side, "tap_shaman", lane)
		if not color.is_empty(): taps.append({"action": "tap_shaman", "index": lane, "color": color})
	for index in side.equipment.size():
		var color := mana_source_color(side, "tap_stone", index)
		if not color.is_empty(): taps.append({"action": "tap_stone", "index": index, "color": color})
		var tuned := mana_source_color(side, "tap_conduit", index)
		if not tuned.is_empty(): taps.append({"action": "tap_conduit", "index": index, "color": tuned, "amount": 2})
	return taps

static func _tap_choice(tap: Dictionary, color: String) -> Array:
	var choice := Catalog.COLORS.find(color) if tap.get("colors", []).size() > 1 else -1
	return [tap.action, tap.index, "none", choice]

static func _preferred_conduit_color(side: Dictionary) -> int:
	var best := 0
	var highest := -INF
	for index in Catalog.COLORS.size():
		var color: String = Catalog.COLORS[index]
		var sources := 0
		for key: String in side.towns:
			if color in Catalog.land_colors(key): sources += 1
		for item: Dictionary in side.equipment:
			if item.get("color", "") == color: sources += 2
		var score := 0.0
		for key: String in side.hand:
			if Catalog.CARDS[key][1] == color and not Catalog.is_home(key): score += 4.0
		for key: String in side.deck:
			if Catalog.CARDS[key][1] == color and not Catalog.is_home(key): score += .15
		score /= 1.0 + sources
		if score > highest:
			best = index
			highest = score
	return best

static func _mana_pool() -> Dictionary:
	var mana := {}
	for color: String in Catalog.COLORS:
		mana[color] = 0
	return mana

static func _spell_damage(side: Dictionary, key: String) -> int:
	var amount: int = Catalog.CARDS[key][4]
	return amount if Catalog.CARDS[key][1] == "violet" else _war_magic_damage(side, amount)

func _begin_turn(seat: int, draw: bool, event := {}) -> void:
	turn = seat
	var side := sides[seat]
	side.mana = _mana_pool()
	side.tapped_towns.resize(side.towns.size())
	side.tapped_towns.fill(false)
	for target: Variant in sides[1 - seat].field:
		if target != null: target.erase("weakening")
	side.played_town = false
	side.martine_used = false
	side.erase("snowflake_used")
	for unit: Variant in side.field:
		if unit == null: continue
		if unit.erase("skip_ready"):
			unit.ready = false
		else:
			_ready_unit(unit)
	for item: Dictionary in side.equipment:
		item.erase("used")
		item.erase("tapped")
	_note("Round %d · %s’s turn" % [round_number, side.name])
	if not draw:
		return
	_tick_curses(sides[1 - seat], event)
	if side.deck.is_empty():
		_finish(1 - seat, "%s could not draw a card." % side.name)
	else:
		side.hand.append(side.deck.pop_front())
		for item: Dictionary in side.equipment:
			match item.key:
				Catalog.FEED_SACK: _hatch_chickens(side, 1, event)
				"cold_shield":
					if item.lane >= 0: _ward_lane(side, item.lane, 2, event)
				"ice_box": _ward_snowmen(side, event)
				"forge_scrap_crucible":
					if side.equipment.any(func(gear: Dictionary) -> bool: return gear.lane >= 0):
						for ally: Variant in side.field:
							if _is_construct_summon(ally):
								ally.health = mini(ally.max_health, ally.health + 1)

func _set_night(value: bool, event: Dictionary) -> void:
	if night == value: return
	night = value
	phase_rounds = PHASE_ROUNDS
	event.phase_shift = "Evensong" if night else "Dawnsong"
	for side: Dictionary in sides:
		side.night = night
		for unit: Variant in side.field:
			if unit != null: unit.night = night
	_note("%s · %s falls over the battlefield." % [event.phase_shift, "Night" if night else "Daylight"])

func _tick_curses(foe: Dictionary, event: Dictionary) -> void:
	var damage: int = Catalog.CARDS.destructive_curse[4]
	for lane in foe.field.size():
		var unit: Variant = foe.field[lane]
		if unit == null or not unit.has("destructive_curse"): continue
		unit.destructive_curse -= 1
		if unit.destructive_curse == 0: unit.erase("destructive_curse")
		var dealt := _deal_unit_damage(unit, damage)
		if not event.has("curse_ticks"): event.curse_ticks = []
		event.curse_ticks.append({"lane": lane, "damage": dealt})
		_note("Destructive Curse dealt %d damage to %s." % [dealt, Catalog.card_name(unit.key)])
		_remove_fallen(foe, lane, event)

func _cast(seat: int, index: int, zone: String, lane: int, recasting: bool, event: Dictionary) -> String:
	var side := sides[seat]
	var foe := sides[1 - seat]
	var source: Array = side.fallen if recasting else side.hand
	if index < 0 or index >= source.size(): return "That card is no longer available."
	var key: String = source[index]
	if priority >= 0 and key not in Tactics.REACTIONS: return "Only Reactions can answer a pending move."
	if recasting and (not tactics_enabled or not Tactics.RECAST_COSTS.has(key)): return "That spell cannot be Recast."
	var cost := 0
	if recasting: cost = Tactics.RECAST_COSTS[key]
	elif not Catalog.is_home(key): cost = cast_cost(side, key, foe)
	var error := card_reason(side, key, foe, cost)
	if not error.is_empty(): return error
	if not target_is_legal(side, foe, key, zone, lane): return "Choose a valid target."
	if key == Tactics.DISPEL and _chain_target(lane, seat) < 0: return "Choose an opposing spell in the Spell Chain."
	if priority >= 0 and spell_chain.size() >= Tactics.MAX_CHAIN: return "The Spell Chain is full. Pass to let it resolve."
	source.remove_at(index)
	event.card = key
	event.kind = Catalog.CARDS[key][2]
	if recasting:
		side.sealed.append(key)
		event.recast = true
	if not Catalog.is_home(key): _pay_cast(side, key, cost, event)
	if tactics_enabled and event.kind in SPELL_KINDS:
		spell_chain.append({"id": revision + 1, "seat": seat, "card": key, "zone": zone, "lane": lane,
			"event": event.duplicate(), "target": _cast_target(side, foe, zone, lane), "recast": recasting})
		event.kind = "chain"
		_note("%s added %s to the Spell Chain." % [side.name, Catalog.card_name(key)])
		_open_responses(1 - seat, event)
	else:
		_resolve_card(side, foe, key, zone, lane, event)
	return ""

func _pay_cast(side: Dictionary, key: String, cost: int, event: Dictionary) -> void:
	var card: Array = Catalog.CARDS[key]
	var remaining := cost
	if card[1] in Catalog.COLORS:
		if side.mana[card[1]] > 0:
			side.mana[card[1]] -= 1
		else:
			_pay_generic(side, 1)
		remaining -= 1
	var pair: String = Catalog.CONFLUENCE.get(key, [""])[0]
	if remaining > 0 and not pair.is_empty() and side.mana[pair] > 0:
		side.mana[pair] -= 1
		remaining -= 1
		event.confluence = true
		_note("%s paid %s mana for %s’s Confluence." % [side.name, pair, card[0]])
	if key in Forge.PRISMWORK: remaining = _pay_prismwork(side, remaining, event)
	_pay_generic(side, remaining)
	if card[2] != "unit":
		for ally: Variant in side.field:
			if ally != null and "Spellfury" in unit_feats(ally):
				ally.turn_attack = int(ally.get("turn_attack", 0)) + 1

func _resolve_card(side: Dictionary, foe: Dictionary, key: String, zone: String, lane: int, event: Dictionary) -> void:
	var card: Array = Catalog.CARDS[key]
	if card[2] == "town":
		side.towns.append(key)
		side.tapped_towns.append(false)
		side.played_town = true
		_note("%s established %s." % [side.name, card[0]])
		return
	if card[2] in ["damage", "heal", "boost"]: event.amount = card[4]
	if foe.get("prepared_dispel", false) and card[2] in SPELL_KINDS:
		foe.prepared_dispel = false
		event.kind = "countered"
		_note("%s’s prepared Devour All Magic countered %s." % [foe.name, card[0]])
		return
	match card[2]:
		"unit":
			if side.field[lane] != null:
				var pack: Dictionary = side.field[lane]
				pack.pack_size = int(pack.get("pack_size", 1)) + 1
				pack.health += 1
				pack.max_health += 1
				event.mustered = true
				_note("%s reinforced a Grave Rat pack to %d rats." % [side.name, pack.pack_size])
			else:
				_put_summon(side, lane, key)
				if event.get("confluence", false): side.field[lane].confluence = true
				_note("%s summoned %s in the %s lane." % [side.name, card[0], Catalog.LANES[lane].to_lower()])
				_on_summon(side, foe, lane, event)
		"damage":
			var damage := int(card[4]) if card[1] == "violet" else _resolve_war_magic(side, int(card[4]), event)
			event.amount = damage
			if zone == "face":
				_note("%s hit %s with %s for %d." % [side.name, foe.name, card[0], damage])
				_hurt(foe, damage)
			else:
				event.amount = _deal_unit_damage(foe.field[lane], damage)
				_note("%s hit %s with %s for %d." % [side.name, Catalog.card_name(foe.field[lane].key), card[0], event.amount])
				if event.amount > 0 and key in Catalog.SNOWBALL_SPELLS:
					_snowflake_draw(side, event)
					if key == "deadly_iceball" and foe.field[lane].health > 0:
						_bind(foe.field[lane], card[0])
						event.iceball_bound = true
				_remove_fallen(foe, lane, event)
		"rally":
			_rally(side)
			_note("%s rallied every friendly unit." % side.name)
		"heal":
			var unit: Dictionary = side.field[lane]
			var restored := mini(card[4], unit.max_health - unit.health)
			unit.health += restored
			event.amount = restored
			_note("%s restored %d health to %s." % [side.name, restored, Catalog.card_name(unit.key)])
		"boost":
			var unit: Dictionary = side.field[lane]
			unit.attack += card[4]
			_note("%s gave %s +%d attack." % [side.name, Catalog.card_name(unit.key), card[4]])
		"artifact":
			event.kind = "equipment_play"
			var item := {"id": revision, "key": key, "lane": -1}
			if event.get("confluence", false): item.confluence = true
			if key == Catalog.CONDUIT:
				item.color = Catalog.COLORS[lane]
				event.mana_color = item.color
				event.lane = -1
				event.zone = "none"
				_note("%s tuned %s to %s." % [side.name, card[0], item.color])
			else:
				_note("%s played %s onto the artifact row." % [side.name, card[0]])
			side.equipment.append(item)
			match key:
				Grave.KEY:
					if night: _raise_latest(side, 2, event)
				Grave.EYES, Grave.HANDS:
					_wager(side, foe, key, -1, event)
				Grave.TOKEN:
					_mill(side, 1)
					_mill(foe, 1)
				Chronicle.CHORIZITE:
					if foe.prepared_dispel:
						foe.prepared_dispel = false
						event.chorizite_dispelled = true
						if not side.deck.is_empty():
							side.hand.append(side.deck.pop_front())
							event.drawn = 1
						_note("Ground Chorizite removed %s’s prepared counter." % foe.name)
				"forge_imprinting_mote": _reclaim_artifact(side, event)
				"forge_aetherium_reservoir":
					for position in side.field.size():
						if _is_construct_summon(side.field[position]):
							_ward_lane(side, position, event.prismwork, event)
				"forge_menhir_calibrator":
					_heal_player(side, event.prismwork)
					var cleansed := mini(side.poison, event.prismwork)
					side.poison -= cleansed
					if cleansed > 0: _note("Menhir Calibrator cleared %d poison from %s." % [cleansed, side.name])
				Forge.ARRAY:
					_note("The New Singularity Array makes both battlefields artifacts and opens all mana colors.")
		"enchantment":
			side.enchantments.append(key)
			event.lanes = []
			for affected_lane in side.field.size():
				var unit: Variant = side.field[affected_lane]
				if unit != null and _apply_enchantment(unit, key): event.lanes.append(affected_lane)
			_note("%s established %s." % [side.name, card[0]])
		"sorcery":
			_play_sorcery(side, foe, key, lane, event)

static func _cast_target(side: Dictionary, foe: Dictionary, zone: String, lane: int) -> Variant:
	if lane < 0: return null
	match zone:
		"own": return side.field[lane]
		"foe": return foe.field[lane]
		"foe_equipment": return foe.equipment[lane]
		"foe_enchantment": return foe.enchantments[lane]
		"foe_land": return foe.towns[lane]
		_: return null

func _chain_target(id: int, seat: int) -> int:
	return spell_chain.find_custom(func(spell: Dictionary) -> bool: return spell.id == id and spell.seat != seat)

func _open_responses(seat: int, event: Dictionary) -> void:
	priority = seat
	passes = 0
	_advance_chain(event)

func _pass_priority() -> void:
	passes += 1
	priority = 1 - priority

func _can_react(seat: int) -> bool:
	if spell_chain.size() >= Tactics.MAX_CHAIN: return false
	var side := sides[seat]
	var foe := sides[1 - seat]
	var taps := _available_mana_taps(side)
	var available := _total_mana(side)
	for tap: Dictionary in taps: available += int(tap.get("amount", 1))
	for key: String in Tactics.REACTIONS:
		if key not in side.hand or available < cast_cost(side, key, foe): continue
		if key == Tactics.DISPEL and not spell_chain.any(func(spell: Dictionary) -> bool: return spell.seat != seat): continue
		if key == Tactics.SHIELD and not side.field.any(func(unit: Variant) -> bool: return _can_improve_ward(unit, 2)): continue
		var color: String = Catalog.CARDS[key][1]
		if array_active(side, foe) or side.mana[color] > 0 or taps.any(
			func(tap: Dictionary) -> bool: return color in tap.get("colors", [tap.color])
		): return true
	return false

func _advance_chain(event: Dictionary) -> void:
	while winner < 0 and priority >= 0 and omen.is_empty():
		if passes >= 2:
			priority = -1
			if spell_chain.is_empty():
				if not intercept.is_empty(): _resolve_intercept(event)
				return
			_resolve_spell(spell_chain.pop_back(), event)
			if not spell_chain.is_empty() or not intercept.is_empty():
				priority = turn
				passes = 0
		elif _can_react(priority):
			return
		else:
			_pass_priority()

func _resolve_spell(spell: Dictionary, event: Dictionary) -> void:
	var side := sides[spell.seat]
	var foe := sides[1 - spell.seat]
	var key: String = spell.card
	event.clear()
	event.merge(spell.event)
	var valid := target_is_legal(side, foe, key, spell.zone, spell.lane)
	if valid and spell.target != null:
		valid = is_same(spell.target, _cast_target(side, foe, spell.zone, spell.lane))
	if not valid:
		event.kind = "fizzled"
		_note("%s lost its target." % Catalog.card_name(key))
	else:
		_resolve_card(side, foe, key, spell.zone, spell.lane, event)
	if not spell.recast and (event.kind != "enchantment" or not valid): side.fallen.append(key)

func _begin_omen(side: Dictionary, key: String, event: Dictionary) -> void:
	if not tactics_enabled:
		if not side.deck.is_empty():
			side.hand.append(side.deck.pop_front())
			event.drawn = 1
		return
	if not side.deck.is_empty():
		omen = {"seat": sides.find(side), "kind": "foresee" if key == Tactics.OMENS else "sift",
			"remaining": mini(2, side.deck.size()), "kept": []}
		event.kind = "omen"

func _finish_omen_card(keep: bool, event: Dictionary) -> void:
	var side := sides[omen.seat]
	var key: String = side.deck.pop_front()
	if keep: omen.kept.append(key)
	elif omen.kind == "sift": side.fallen.append(key)
	else: side.deck.append(key)
	omen.remaining -= 1
	if omen.remaining > 0: return
	side.deck = omen.kept + side.deck
	if side.deck.is_empty():
		_finish(1 - int(omen.seat), "%s cannot draw a card." % side.name)
	else:
		side.hand.append(side.deck.pop_front())
		event.drawn = 1
	omen.clear()
	_advance_chain(event)

func _possible_guards() -> Array[int]:
	var result: Array[int] = []
	var attacker: Variant = sides[turn].field[intercept.lane]
	if attacker == null: return result
	var enemy: Array = sides[1 - turn].field
	for position in enemy.size():
		var unit: Variant = enemy[position]
		if unit != null and not unit.get("guard_spent", false) and not unit.get("tapped", false) \
			and lane_blocker(attacker, unit) != null:
			result.append(position)
	return result

func _offer_intercept(lane: int, event: Dictionary) -> void:
	var attacker: Dictionary = sides[turn].field[lane]
	_mark_attacking(attacker, "Watchful" in unit_feats(attacker))
	intercept = {"lane": lane, "attacker": attacker, "selected": [], "guards": []}
	var choices := _possible_guards()
	if lane in choices: intercept.selected.append(lane)
	event.kind = "guard"
	if choices.is_empty(): _lock_guards(event)

func _lock_guards(event: Dictionary) -> void:
	var foe := sides[1 - turn]
	for position: int in intercept.selected:
		var unit: Dictionary = foe.field[position]
		unit.guard_spent = true
		intercept.guards.append({"lane": position, "unit": unit})
	_open_responses(1 - turn, event)

func _resolve_intercept(event: Dictionary) -> void:
	var side := sides[turn]
	var foe := sides[1 - turn]
	var lane: int = intercept.lane
	var attacker: Variant = side.field[lane]
	var guards: Array = intercept.guards.filter(func(guard: Dictionary) -> bool: return is_same(guard.unit, foe.field[guard.lane]))
	var was_blocked: bool = not intercept.guards.is_empty()
	var valid := is_same(attacker, intercept.attacker)
	intercept.clear()
	if not valid: return
	event.clear()
	event.merge({"kind": "attack", "card": attacker.key, "seat": turn, "lane": lane, "zone": "none"})
	_attack(side, foe, lane, event, guards, was_blocked)

func _pay_generic(side: Dictionary, amount: int) -> void:
	for _mana in amount:
		var richest: String = Catalog.COLORS[0]
		for color: String in Catalog.COLORS:
			if side.mana.get(color, 0) > side.mana.get(richest, 0): richest = color
		side.mana[richest] -= 1

static func _mana_colors(side: Dictionary) -> int:
	var count := 0
	for color: String in Catalog.COLORS:
		if int(side.mana[color]) > 0: count += 1
	return count

static func _pay_prismwork(side: Dictionary, cost: int, event: Dictionary) -> int:
	var paid := 0
	for color: String in Catalog.COLORS:
		if paid == cost: break
		if int(side.mana[color]) == 0: continue
		side.mana[color] -= 1
		paid += 1
	event.prismwork = paid
	return cost - paid

func _equip(side: Dictionary, foe: Dictionary, index: int, lane: int, event: Dictionary) -> void:
	var item: Dictionary = side.equipment[index]
	var key: String = item.key
	var card: Array = Catalog.CARDS[key]
	_pay_generic(side, Catalog.equip_cost(key))
	var previous := _detach_equipment(side, item)
	if previous >= 0: _remove_fallen(side, previous, event)
	var unit: Dictionary = side.field[lane]
	item.lane = lane
	if not unit.has("equipment"): unit.equipment = []
	unit.equipment.append(item)
	unit.attack += card[4]
	unit.health += card[5]
	unit.max_health += card[5]
	_grant_haste(unit)
	event.kind = "artifact"
	event.card = key
	_note("%s equipped %s with %s." % [side.name, Catalog.card_name(unit.key), card[0]])
	if key in ["enchanted_mnemosyne", "house_mhoire_shield", "aetherium_power_core", "cold_shield", "superior_shield", "forge_platinum_signet"] \
		or "white_fire_infusion" in item.get("fire_infusions", []) \
		or (key == "mosswart_war_paint" and Catalog.creature_type(unit.key) == "Mosswart") \
		or (key == Forge.ATAMARR_AEGIS and unit.equipment.size() > 1):
		unit.ward = maxi(2, int(unit.get("ward", 0)))
		event.warded = true
	if key == Catalog.ICE_TACHI and foe.field[lane] != null and not item.get("used", false):
		item.used = true
		_bind(foe.field[lane], card[0])
		event.tachi_bound = true
	if item.get("primed", false): return
	if key == "aetherium_power_core" and Catalog.creature_type(unit.key) != "Gear Knight": return
	if key == Forge.INFUSED_GEAR and not _is_construct_summon(unit): return
	item.primed = true
	match key:
		"eibhil_page": _recover_fallen(side)
		"dericost_tome": event.milled = _mill(side, 3)
		"quiddity_orb", "ben_ten_crystal", "aetherium_power_core", Forge.INFUSED_GEAR:
			var drawn := mini(2 if key == "quiddity_orb" else 1, side.deck.size())
			for _draw in drawn: side.hand.append(side.deck.pop_front())
			event.drawn = drawn
			if drawn > 0: _note("%s drew %d." % [side.name, drawn])

static func _detach_equipment(side: Dictionary, item: Dictionary) -> int:
	var lane: int = item.lane
	if lane < 0: return lane
	var unit: Dictionary = side.field[lane]
	var card: Array = Catalog.CARDS[item.key]
	unit.equipment.erase(item)
	item.lane = -1
	unit.attack -= card[4]
	unit.max_health -= card[5]
	unit.health -= card[5]
	if unit.get("summoning", false) and not unit.get("attacked", false) and "Haste" not in unit_feats(unit):
		unit.ready = false
	return lane

static func _leave_field(side: Dictionary, lane: int) -> void:
	# The removed unit keeps its list until all effects from the current attack resolve.
	for item: Dictionary in side.field[lane].get("equipment", []): item.lane = -1
	side.field[lane] = null

func _destroy_equipment(side: Dictionary, index: int, event: Dictionary, check_bearer := true) -> String:
	var item: Dictionary = side.equipment.pop_at(index)
	var lane := _detach_equipment(side, item)
	side.fallen.append(item.key)
	if check_bearer and lane >= 0: _remove_fallen(side, lane, event)
	return item.key

func _put_summon(side: Dictionary, lane: int, key: String) -> void:
	var card: Array = Catalog.CARDS[key]
	var unit := {"key": key, "attack": card[4], "health": card[5], "max_health": card[5], "ready": false, "summoning": true}
	if night: unit.night = true
	if side.get("leyfed", false) and Catalog.creature_type(key) == "K’nath": unit.leyfed = true
	side.field[lane] = unit
	for enchantment: String in side.enchantments:
		_apply_enchantment(unit, enchantment)
	_grant_haste(unit)

static func _hatch_lane(side: Dictionary) -> int:
	for lane in side.field.size():
		var flock: Variant = side.field[lane]
		if flock != null and flock.key == Catalog.CHICKEN and flock.get("pack_size", 1) < Catalog.FLOCK_LIMIT:
			return lane
	return side.field.find(null)

func _hatch_chickens(side: Dictionary, count: int, event: Dictionary) -> void:
	for _egg in count:
		var lane := _hatch_lane(side)
		if lane < 0: return
		if side.field[lane] == null:
			_put_summon(side, lane, Catalog.CHICKEN)
		else:
			var flock: Dictionary = side.field[lane]
			flock.pack_size = int(flock.get("pack_size", 1)) + 1
			flock.attack += 1
			flock.health += 1
			flock.max_health += 1
		var lanes: Array = event.get("flock_lanes", [])
		if lane not in lanes: lanes.append(lane)
		event.flock_lanes = lanes
		event.flock_seat = sides.find(side)
		event.hatched = int(event.get("hatched", 0)) + 1
		_note("%s hatched a Chicken in the %s lane." % [side.name, Catalog.LANES[lane].to_lower()])

static func _refresh_flocks(side: Dictionary) -> void:
	var commander := _has_summon(side, Catalog.COLONEL)
	for unit: Variant in side.field:
		if unit != null and Catalog.creature_type(unit.key) == "Chicken":
			unit.flock_attack = int(commander)

static func _refresh_snowmen(side: Dictionary) -> void:
	var mayor := _has_summon(side, Catalog.FROST_MAYOR)
	for unit: Variant in side.field:
		if unit == null: continue
		if mayor and unit.key != Catalog.FROST_MAYOR and _is_snowman(unit):
			unit.mayor_attack = 1
		else:
			unit.erase("mayor_attack")

static func _is_snowman(unit: Dictionary) -> bool:
	return Catalog.creature_type(unit.key) == "Snowman" or _equipment_count(unit, "honorary_snowman_token") > 0

static func _refresh_reed_crew(side: Dictionary) -> void:
	var roles := {}
	for unit: Variant in side.field:
		if unit != null and unit.key in Catalog.REED_MASKS: roles[unit.key] = true
	for unit: Variant in side.field:
		if unit != null and unit.key in roles: unit.crew_attack = roles.size() - 1

static func _infusion_blade(unit: Variant, key: String) -> Dictionary:
	var selected := {}
	if unit == null: return selected
	for item: Dictionary in unit.get("equipment", []):
		if item.key != Catalog.LOST_LIGHT_SWORD or key in item.get("fire_infusions", []): continue
		if selected.is_empty() or item.get("fire_infusions", []).size() > selected.get("fire_infusions", []).size():
			selected = item
	return selected

static func _take_from_deck(side: Dictionary, key: String) -> bool:
	var index: int = side.deck.find(key)
	if index < 0: return false
	side.hand.append(side.deck.pop_at(index))
	return true

static func _ward_lane(side: Dictionary, lane: int, amount: int, event: Dictionary) -> void:
	var unit: Dictionary = side.field[lane]
	if amount <= int(unit.get("ward", 0)): return
	unit.ward = amount
	var wards: Array = event.get("warded_lanes", [])
	if lane not in wards: wards.append(lane)
	event.warded_lanes = wards

static func _ward_snowmen(side: Dictionary, event: Dictionary) -> void:
	for lane in side.field.size():
		var unit: Variant = side.field[lane]
		if unit != null and _is_snowman(unit): _ward_lane(side, lane, 1, event)

func _snowflake_draw(side: Dictionary, event: Dictionary) -> void:
	if side.get("snowflake_used", false) or side.deck.is_empty(): return
	if not side.equipment.any(func(item: Dictionary) -> bool: return item.key == "snowflake"): return
	side.hand.append(side.deck.pop_front())
	side.snowflake_used = true
	event.snowflake_drawn = true
	_note("Snowflake drew a card for %s." % side.name)

static func _equipped_construct_lanes(side: Dictionary) -> Array[int]:
	var lanes: Array[int] = []
	for position in side.field.size():
		var ally: Variant = side.field[position]
		if ally != null and not ally.get("equipment", []).is_empty() and Catalog.is_construct(ally.key): lanes.append(position)
	return lanes

func _on_summon(side: Dictionary, foe: Dictionary, lane: int, event: Dictionary) -> void:
	var key: String = event.card
	if key in [Catalog.COLONEL, "farmer_pogget"]:
		_hatch_chickens(side, 1 + int(event.get("confluence", false)), event)
	match key:
		"small_obsidian_golem":
			if artifact_count(side, foe) > 1: _ward_lane(side, lane, 1, event)
		Grave.JESTER:
			_wager(side, foe, key, lane, event)
		"pyre_skeleton":
			if not night: _ward_lane(side, lane, 1, event)
		"corrupted_dread":
			if not night: _heal_player(side, 2)
		"wight_blade_sorcerer":
			if night: _raise_latest(side, 3, event)
		"deathtail":
			_mill(side, 2)
			if night:
				for slot in side.field.size():
					var rat: Variant = side.field[slot]
					if rat != null and rat.key == "grave_rat": _ward_lane(side, slot, 2, event)
		Drudge.AVIATOR:
			var stock: int = side.deck.find(Drudge.BALLOON)
			if stock >= 0:
				for adjacent in [lane - 1, lane + 1]:
					if adjacent < 0 or adjacent >= side.field.size() or side.field[adjacent] != null: continue
					_put_summon(side, adjacent, side.deck.pop_at(stock))
					event.balloon_lane = adjacent
					_note("The Drudge Aviator launched a Balloon into the %s lane." % Catalog.LANES[adjacent].to_lower())
					break
		Drudge.BONECRUNCH:
			event.augmented = []
			for position in side.field.size():
				var ally: Variant = side.field[position]
				if position == lane or ally == null or Catalog.creature_type(ally.key) != "Drudge": continue
				ally.attack += 1
				ally.health += 1
				ally.max_health += 1
				event.augmented.append(position)
		"forge_knight_courier":
			_ward_lane(side, lane, event.get("prismwork", 0), event)
		"forge_mote_keeper":
			_reclaim_artifact(side, event)
		Catalog.MUCKER:
			if _take_from_deck(side, Catalog.ICE_TACHI):
				event.loot_found = Catalog.ICE_TACHI
				_note("The Mucker brought an Ice Tachi from the deck into hand.")
		Catalog.BRAGARA:
			for role: String in Catalog.REED_MASKS:
				if not _has_summon(side, role) and _take_from_deck(side, role):
					event.loot_found = role
					_note("Bragara called %s from the deck." % Catalog.card_name(role))
					break
		"mosswart_mire_witch":
			for position in side.field.size():
				var ally: Variant = side.field[position]
				if ally != null and Catalog.creature_type(ally.key) == "Mosswart":
					_ward_lane(side, position, 1, event)
		Catalog.LOST_LIGHT_GUARDIAN:
			for prize in [Catalog.LOST_LIGHT_SWORD, "superior_shield"]:
				if _take_from_deck(side, prize):
					event.loot_found = prize
					_note("The Guardian brought %s into hand." % Catalog.card_name(prize))
					break
		"robert_snowman":
			if _take_from_deck(side, "carrot_dagger"):
				event.carrot_found = true
				_note("Robert brought a Carrot Dagger from the deck into hand.")
		"sam_snowman":
			side.hand.append("poofy_snowball")
			_note("Sam packed a Poofy Snowball.")
		"snowman_sentry":
			if foe.field[lane] != null:
				_bind(foe.field[lane], Catalog.card_name(key))
				event.snowman_bind = true
		"elijah_snowman":
			for adjacent in [lane - 1, lane + 1]:
				if adjacent < 0 or adjacent >= side.field.size(): continue
				var ally: Variant = side.field[adjacent]
				if ally != null and _is_snowman(ally): _ward_lane(side, adjacent, 2, event)
	if key == "knath_mother":
		for item: Dictionary in side.equipment:
			if item.key == Catalog.CONDUIT: item.erase("tapped")
		_note("The K’nath Mother readied your Leyline Conduits.")
	if key in ["copper_cog_guardian", "forge_aetherium_warden"]:
		event.warded_lanes = _equipped_construct_lanes(side)
		for position: int in event.warded_lanes:
			var ally: Dictionary = side.field[position]
			ally.ward = maxi(2, int(ally.get("ward", 0)))
		if not event.warded_lanes.is_empty(): _note("Copper Cog Guardian warded %d equipped Constructs." % event.warded_lanes.size())
	elif key == "kierien_watcher":
		event.bound_lanes = []
		for position: int in _equipped_construct_lanes(side):
			if foe.field[position] == null: continue
			_bind(foe.field[position], "Aetherium Lockdown")
			event.bound_lanes.append(position)
	if key == "rytherans_apprentice":
		_raise_latest(side, -1, event)
	var enemy: Variant = foe.field[lane]
	if enemy != null:
		if key == "asheron_legend":
			_bind(enemy, "Crystal Prison")
			event.crystal_prison = true
		elif Catalog.creature_type(key) == "Virindi" and "edicts_quiddity" in side.enchantments:
			_bind(enemy, Catalog.card_name("edicts_quiddity"))
			event.edicts_bind = true
		elif key == "elysa_legend":
			event.summon_damage = 4 if Catalog.creature_type(enemy.key) == "Olthoi" else 2
			_note("Elysa’s Arrow of Deliverance dealt %d damage to %s." % [event.summon_damage, Catalog.card_name(enemy.key)])
		elif key == "nuhmudira_legend" and side.health > 2:
			side.health -= 2
			event.summon_damage = 3
			_note("Nuhmudira paid 2 health to deal 3 damage to %s." % Catalog.card_name(enemy.key))
		elif key == "ruuk_seer":
			enemy.weakening = 2
			event.seer_weakened = true
			_note("Burun Ruuk Seer weakened %s by 2 attack." % Catalog.card_name(enemy.key))
		elif key == "falatacot_missionary":
			_curse(enemy, Catalog.card_name(key))
			event.cursed_target = true
		if event.has("summon_damage"):
			event.summon_damage = _deal_unit_damage(enemy, event.summon_damage)
			_remove_fallen(foe, lane, event)
	if key == "gaerlan_legend":
		event.readied = []
		for index in side.field.size():
			var unit: Variant = side.field[index]
			if unit != null and Catalog.creature_type(unit.key) == "Elemental" and not unit.ready:
				_ready_unit(unit)
				event.readied.append(index)
		if not event.readied.is_empty(): _note("Gaerlan readied his Elementals.")
	elif key == "aun_shaman":
		_heal_allies(side, 2, event, lane)
		if not event.healed_lanes.is_empty(): _note("Aun Shaman restored health to the other summons.")
	elif key == "aun_drumspeaker":
		event.aun_rally = []
		for index in side.field.size():
			var ally: Variant = side.field[index]
			if index == lane or ally == null or not ally.key.begins_with("aun_"): continue
			ally.turn_attack = int(ally.get("turn_attack", 0)) + 1
			event.aun_rally.append(index)
		if not event.aun_rally.is_empty(): _note("Aun Drumspeaker rallied the other Aun.")
	if Chronicle.SUMMON_EFFECTS.has(key):
		_chronicle_summon(side, foe, lane, key, event)

func _chronicle_summon(side: Dictionary, foe: Dictionary, lane: int, key: String, event: Dictionary) -> void:
	var ability: Array = Chronicle.SUMMON_EFFECTS[key]
	var action: String = ability[0]
	var amount: int = ability[1]
	var enemy: Variant = foe.field[lane]
	var source := Catalog.card_name(key)
	match action:
		"draw":
			for _card in mini(amount, side.deck.size()): side.hand.append(side.deck.pop_front())
		"recover":
			if not _recover_fallen(side) and not side.deck.is_empty():
				side.hand.append(side.deck.pop_front())
		"healing":
			_heal_allies(side, amount, event, lane)
		"ward_self":
			_ward_lane(side, lane, amount, event)
		"augment", "lord_rally":
			var family := Catalog.creature_type(key)
			event.augmented = []
			for index in side.field.size():
				var ally: Variant = side.field[index]
				if index == lane or ally == null: continue
				if action == "lord_rally" and Catalog.creature_type(ally.key) != family: continue
				ally.attack += amount
				ally.health += amount
				ally.max_health += amount
				event.augmented.append(index)
			if not event.augmented.is_empty(): _note("%s reinforced %d friendly summons." % [source, event.augmented.size()])
		_:
			if enemy == null: return
			match action:
				"purge":
					for index in range(foe.equipment.size() - 1, -1, -1):
						if foe.equipment[index].lane != lane: continue
						var removed := _destroy_equipment(foe, index, event, false)
						_note("%s destroyed %s." % [source, Catalog.card_name(removed)])
					_bind(enemy, source)
					event.chronicle_notice = "Bound"
					_remove_fallen(foe, lane, event)
				"bind":
					_bind(enemy, source)
					event.chronicle_notice = "Bound"
				"curse":
					_curse(enemy, source)
					event.chronicle_notice = "Cursed"
				"weaken":
					enemy.weakening = maxi(enemy.get("weakening", 0), amount)
					event.chronicle_notice = "Weakened"
				"ritual", "shock":
					var before: int = enemy.health
					var damage := _deal_unit_damage(enemy, amount)
					if action == "ritual":
						damage = mini(before, damage)
						_heal_player(side, damage)
					event.chronicle_hit = damage
					_note("%s dealt %d damage to %s." % [source, damage, Catalog.card_name(enemy.key)])
					_remove_fallen(foe, lane, event)

func _play_sorcery(side: Dictionary, foe: Dictionary, key: String, lane: int, event: Dictionary) -> void:
	if key in Catalog.FIRE_INFUSIONS:
		var blade := _infusion_blade(side.field[lane], key)
		var infusions: Array = blade.get("fire_infusions", [])
		infusions.append(key)
		blade.fire_infusions = infusions
		event.infusion_count = infusions.size()
		if key == "white_fire_infusion": _ward_lane(side, lane, 2, event)
		_note("%s infused %s with %s." % [side.name, Catalog.card_name(blade.key), Catalog.card_name(key)])
		return
	if Chronicle.SORCERY_EFFECTS.has(key):
		_play_chronicle_spell(side, foe, key, lane, event)
		return
	var card: Array = Catalog.CARDS[key]
	var amount := int(card[4]) if card.size() > 4 else 0
	match key:
		Tactics.OMENS, Tactics.WHISPERS:
			_begin_omen(side, key, event)
		Tactics.SHIELD:
			_ward_lane(side, lane, 2, event)
		Tactics.DISPEL:
			var target := _chain_target(lane, sides.find(side))
			if target < 0:
				event.kind = "fizzled"
				return
			var removed: Dictionary = spell_chain.pop_at(target)
			if not removed.recast: sides[removed.seat].fallen.append(removed.card)
			event.kind = "countered"
			event.card = removed.card
			event.seat = removed.seat
			_note("%s’s Dispel Weave countered %s." % [side.name, Catalog.card_name(removed.card)])
		Forge.REFIT:
			var retired: Dictionary = side.field[lane]
			retired.health = 0
			_remove_fallen(side, lane, event)
			var replacement := "forge_golem_frame"
			var stock: int = side.deck.find(replacement)
			if stock >= 0:
				side.deck.remove_at(stock)
				_put_summon(side, lane, replacement)
				event.refitted = replacement
				_note("Kaytin refitted %s into a Sanctum Colossus." % Catalog.card_name(retired.key))
			else:
				var drawn := mini(2, side.deck.size())
				for _draw in drawn: side.hand.append(side.deck.pop_front())
				event.drawn = drawn
				_note("Kaytin salvaged %s. %s drew %d cards." % [Catalog.card_name(retired.key), side.name, drawn])
		Grave.BONES:
			event.milled = _mill(side, 2)
			if night: _raise_latest(side, 3, event)
		Grave.SEAL:
			_set_night(false, event)
			event.sealed = []
			for _card in 2:
				var index := _raise_index(foe, -1, true)
				if index < 0: break
				var sealed: String = foe.fallen.pop_at(index)
				foe.sealed.append(sealed)
				event.sealed.append(sealed)
			if not event.sealed.is_empty(): _note("Dawnsong Seal closed off %s." % ", ".join(event.sealed.map(Catalog.card_name)))
		Grave.EVENSONG:
			_set_night(true, event)
			event.milled = _mill(side, 2)
		Grave.MARBLES:
			_mill(side, 2)
			if not side.deck.is_empty(): side.hand.append(side.deck.pop_front())
			if night: event.milled = _mill(foe, 2)
		Grave.WILD:
			var wager := _buried_wager(side)
			if wager.is_empty():
				_mill(side, 2)
				event.milled = _mill(foe, 2)
			else:
				_wager(side, foe, wager, -1, event)
		"silvery_mysterious_key", "green_mire_directions", Drudge.PLANS:
			var searched: String = {
				"silvery_mysterious_key": Catalog.LOST_LIGHT_SWORD, "green_mire_directions": Catalog.MUCKER, Drudge.PLANS: Drudge.BALLOON,
			}[key]
			if _take_from_deck(side, searched):
				event.loot_found = searched
				_note("%s led to %s." % [Catalog.card_name(key), Catalog.card_name(searched)])
			elif not side.deck.is_empty():
				side.hand.append(side.deck.pop_front())
				event.drawn = 1
		"scatter_feed":
			_hatch_chickens(side, amount, event)
		"huge_snowball":
			_wave_damage(foe, _resolve_war_magic(side, amount, event), event)
			if event.wave_damage.values().any(func(damage: int) -> bool: return damage > 0):
				_snowflake_draw(side, event)
			_note("%s rolled a Huge Snowball through the opposing summons." % side.name)
		"snow_pie":
			_heal_player(side, amount)
			event.restored = amount
			_ward_snowmen(side, event)
			_note("Snow Pie restored %d health to %s." % [event.restored, side.name])
		"devour_all_magic_other":
			side.prepared_dispel = true
			_note("%s prepared Devour All Magic." % side.name)
		"might_of_the_lugians":
			event.amount = amount
			event.lanes = []
			for index in side.field.size():
				var unit: Variant = side.field[index]
				if unit == null: continue
				unit.turn_attack = int(unit.get("turn_attack", 0)) + amount
				unit.turn_trample = true
				event.lanes.append(index)
			_note("%s gave their summons +%d attack and Trample this turn." % [side.name, amount])
		"nullify_creature_magic", "nullify_item_magic", "forge_unseat_core", "forge_fracture", "forge_unmake", "forge_unravel":
			_disrupt_permanent(side, foe, key, lane, event)
		"forge_node_echo":
			_reclaim_artifact(side, event)
		Forge.CONSTRUCTION:
			if not _reclaim_artifact(side, event, true) and not side.deck.is_empty():
				side.hand.append(side.deck.pop_front())
				event.drawn = 1
				_note("%s drew a card with %s." % [side.name, card[0]])
		Forge.SALVAGE:
			event.drawn = mini(amount, side.deck.size())
			for _card in event.drawn: side.hand.append(side.deck.pop_front())
			_note("%s drew %d cards with %s." % [side.name, event.drawn, card[0]])
		"forge_temper_line":
			event.lanes = []
			for position in side.field.size():
				var ally: Variant = side.field[position]
				if not _is_construct_summon(ally): continue
				ally.turn_attack = int(ally.get("turn_attack", 0)) + amount
				ally.turn_trample = true
				event.lanes.append(position)
		"belly_of_lead", "forge_stasis_lattice":
			_bind(foe.field[lane], card[0])
		"weakening_curse":
			foe.field[lane].weakening = amount
			_note("%s weakened %s by %d attack." % [side.name, Catalog.card_name(foe.field[lane].key), amount])
		"destructive_curse":
			_curse(foe.field[lane], card[0])
		"drain_health":
			var enemy: Dictionary = foe.field[lane]
			var before: int = enemy.health
			amount = mini(before, _deal_unit_damage(enemy, amount))
			_heal_player(side, amount)
			_note("%s drained %d health from %s." % [side.name, amount, Catalog.card_name(enemy.key)])
			_remove_fallen(foe, lane, event)
		"armor_other":
			var ally: Dictionary = side.field[lane]
			ally.max_health += amount
			ally.health += amount
			_note("Armor Other gave %s %d more health." % [Catalog.card_name(ally.key), amount])
		"regeneration_other":
			_heal_allies(side, amount, event)
			_note("Regeneration Other healed %d friendly summons." % event.healed_lanes.size())
		"mana_renewal":
			side.mana.green += amount
			_note("Mana Renewal Other added %d green mana." % amount)
		"imperil_other":
			foe.field[lane].imperil = amount
			_note("Imperil Other weakened %s’s armor this turn." % Catalog.card_name(foe.field[lane].key))
		"portal_recall":
			var target: Dictionary = foe.field[lane]
			_leave_field(foe, lane)
			if target.key == Catalog.CHICKEN:
				_note("%s dispersed a Chicken flock." % side.name)
			else:
				for _copy in int(target.get("pack_size", 1)): foe.hand.append(target.key)
				_note("%s sent %s back to hand." % [side.name, Catalog.card_name(target.key)])
		"flame_wave":
			amount = _resolve_war_magic(side, amount, event)
			_wave_damage(foe, amount, event)
			_note("%s dealt up to %d damage to each opposing summon." % [Catalog.card_name(key), amount])
		"strength_other":
			var family := Catalog.creature_type(side.field[lane].key)
			event.lanes = []
			for index in side.field.size():
				var ally: Variant = side.field[index]
				if ally == null or (index != lane and (family.is_empty() or Catalog.creature_type(ally.key) != family)): continue
				ally.turn_attack = int(ally.get("turn_attack", 0)) + amount
				event.lanes.append(index)
			_note("%s gave %d summons +%d attack this turn." % [Catalog.card_name(key), event.lanes.size(), amount])
	event.amount = amount

func _disrupt_permanent(side: Dictionary, foe: Dictionary, key: String, target: int, event: Dictionary) -> void:
	var bounce := key == "forge_unseat_core"
	var destination: Array = foe.hand if bounce else foe.fallen
	var removed: String
	match event.zone:
		"foe_land":
			removed = foe.towns.pop_at(target)
			foe.tapped_towns.remove_at(target)
			destination.append(removed)
		"foe":
			var unit: Dictionary = foe.field[target]
			removed = unit.key
			if bounce:
				if removed != Catalog.CHICKEN:
					for _copy in int(unit.get("pack_size", 1)): destination.append(removed)
				_leave_field(foe, target)
			else:
				unit.health = 0
				_remove_fallen(foe, target, event)
		"foe_enchantment":
			removed = _remove_enchantment(foe, target, event)
			destination.append(removed)
		"foe_equipment":
			event.equipment_lane = foe.equipment[target].lane
			if bounce:
				var item: Dictionary = foe.equipment.pop_at(target)
				removed = item.key
				var bearer := _detach_equipment(foe, item)
				destination.append(removed)
				if bearer >= 0: _remove_fallen(foe, bearer, event)
			else:
				removed = _destroy_equipment(foe, target, event)
	event.removed = removed
	_note("%s returned %s to hand." % [side.name, Catalog.card_name(removed)] if bounce \
		else "%s destroyed %s." % [side.name, Catalog.card_name(removed)])
	if key == "forge_fracture": _hurt(foe, Catalog.CARDS[key][4])
	if key == "forge_unmake": _heal_player(side, Catalog.CARDS[key][4])

func _remove_enchantment(foe: Dictionary, target: int, event: Dictionary) -> String:
	var removed: String = foe.enchantments.pop_at(target)
	event.lanes = []
	for lane in foe.field.size():
		var unit: Variant = foe.field[lane]
		if unit == null or Catalog.creature_type(unit.key) != Catalog.ENCHANTMENTS[removed][0]: continue
		unit.erase("enchantment_attack")
		unit.erase("enchantment_feat")
		unit.erase("enchantment_feats")
		for enchantment: String in foe.enchantments: _apply_enchantment(unit, enchantment)
		if unit.get("summoning", false) and not unit.get("attacked", false) and "Haste" not in unit_feats(unit):
			unit.ready = false
		event.lanes.append(lane)
	return removed

func _play_chronicle_spell(side: Dictionary, foe: Dictionary, key: String, lane: int, event: Dictionary) -> void:
	var action: String = Chronicle.SORCERY_EFFECTS[key][0]
	var amount: int = Chronicle.SORCERY_EFFECTS[key][1]
	event.chronicle_spell = action
	match action:
		"wave":
			amount = _resolve_war_magic(side, amount, event)
			_wave_damage(foe, amount, event)
		"strength":
			var ally: Dictionary = side.field[lane]
			ally.turn_attack = ally.get("turn_attack", 0) + amount
		"armor":
			side.field[lane].health += amount
			side.field[lane].max_health += amount
		"ward":
			_ward_lane(side, lane, amount, event)
		"ready":
			_ready_unit(side.field[lane])
		"weaken":
			foe.field[lane].weakening = maxi(foe.field[lane].get("weakening", 0), amount)
		"curse":
			_curse(foe.field[lane], Catalog.card_name(key))
		"heal_all":
			_heal_allies(side, amount, event)
		"heal_player":
			_heal_player(side, amount)
		"cleanse":
			_heal_player(side, amount)
			event.cleansed = mini(amount, side.poison)
			side.poison -= event.cleansed
		"poison_ward":
			side.poison_ward = true
		"mana":
			side.mana[Catalog.CARDS[key][1]] += amount
	event.amount = amount
	_note("%s cast %s." % [side.name, Catalog.card_name(key)])

func _wave_damage(foe: Dictionary, amount: int, event: Dictionary) -> void:
	event.lanes = []
	event.wave_damage = {}
	for index in foe.field.size():
		var enemy: Variant = foe.field[index]
		if enemy == null: continue
		event.wave_damage[index] = _deal_unit_damage(enemy, amount)
		event.lanes.append(index)
	for index: int in event.lanes: _remove_fallen(foe, index, event)

func _curse(unit: Dictionary, source: String) -> void:
	unit.destructive_curse = CURSE_TURNS
	_note("%s cursed %s." % [source, Catalog.card_name(unit.key)])

func _heal_allies(side: Dictionary, amount: int, event: Dictionary, skip := -1) -> void:
	event.healed_lanes = []
	for index in side.field.size():
		var ally: Variant = side.field[index]
		if index == skip or ally == null or ally.health == ally.max_health: continue
		ally.health = mini(ally.max_health, ally.health + amount)
		event.healed_lanes.append(index)

static func _heal_player(side: Dictionary, amount: int) -> void:
	side.health += amount

func _mill(side: Dictionary, amount: int) -> int:
	var removed := mini(amount, side.deck.size())
	for _card in removed: side.fallen.append(side.deck.pop_front())
	if removed > 0: _note("%s milled %d into their graveyard." % [side.name, removed])
	return removed

static func _burials(side: Dictionary) -> Array:
	return side.get("fallen", side.get("graveyard", []))

static func _raise_index(side: Dictionary, maximum := -1, allow_legends := false) -> int:
	var fallen := _burials(side)
	for index in range(fallen.size() - 1, -1, -1):
		var key: String = fallen[index]
		var card: Array = Catalog.CARDS[key]
		if card[2] != "unit" or Catalog.creature_type(key) != "Undead": continue
		if not allow_legends and Catalog.LEGENDS.has(key): continue
		if maximum < 0 or card[3] <= maximum: return index
	return -1

func _raise_latest(side: Dictionary, maximum: int, event: Dictionary) -> void:
	var lane: int = side.field.find(null)
	var candidate := _raise_index(side, maximum)
	if lane < 0 or candidate < 0: return
	var raised: String = side.fallen.pop_at(candidate)
	_put_summon(side, lane, raised)
	event.raised_lane = lane
	_note("%s raised %s from the graveyard." % [side.name, Catalog.card_name(raised)])

static func _buried_wager(side: Dictionary) -> String:
	var fallen := _burials(side)
	for index in range(fallen.size() - 1, -1, -1):
		if fallen[index] in [Grave.EYES, Grave.HANDS]: return fallen[index]
	return ""

static func _grave_spell_value(side: Dictionary, foe: Dictionary, key: String) -> int:
	match key:
		Grave.BONES:
			return 47 if side.night and side.field.has(null) and _raise_index(side, 3) >= 0 else (17 if side.deck.size() > 4 else -1000)
		Grave.SEAL:
			return 25 if _raise_index(foe, -1, true) >= 0 else -1000
		Grave.EVENSONG:
			return 38 if not side.night and not side.deck.is_empty() \
				and (Grave.BONES in side.hand or Grave.KEY in side.hand or _has_summon(side, "wight_captain")) else -1000
		Grave.MARBLES:
			return 30 if side.deck.size() > 3 and side.night else (20 if side.deck.size() > 6 else -1000)
		Grave.WILD:
			return 34 if not _buried_wager(side).is_empty() and side.deck.size() > 1 else -1000
	return -1000

func _wager(side: Dictionary, foe: Dictionary, key: String, lane: int, event: Dictionary) -> void:
	if side.deck.is_empty(): return
	var revealed: String = side.deck.pop_front()
	var card: Array = Catalog.CARDS[revealed]
	var summon: bool = card[2] == "unit"
	var open: int = side.field.find(null)
	event.wager = revealed
	_note("%s revealed %s in a wager." % [side.name, card[0]])
	if key == Grave.JESTER and summon:
		side.hand.append(revealed)
		if foe.field[lane] != null:
			_bind(foe.field[lane], Catalog.card_name(key))
			event.bound_lanes = [lane]
	elif key == Grave.EYES and card[2] in SPELL_KINDS:
		side.hand.append(revealed)
		event.milled = _mill(foe, 2)
	elif key == Grave.HANDS and summon and card[3] <= 3 and not Catalog.LEGENDS.has(revealed) and open >= 0:
		_put_summon(side, open, revealed)
		event.wager_lane = open
		_note("Deck of Hands put %s into play." % card[0])
	else:
		side.fallen.append(revealed)
		match key:
			Grave.JESTER:
				_mill(side, 1)
				event.milled = _mill(foe, 1)
			Grave.EYES:
				if not side.deck.is_empty(): side.hand.append(side.deck.pop_front())
			Grave.HANDS: _heal_player(side, 2)

static func _reclaim_index(side: Dictionary, equipment_only := false) -> int:
	var fallen := _burials(side)
	for index in range(fallen.size() - 1, -1, -1):
		var key: String = fallen[index]
		if equipment_only:
			if Catalog.is_equipment(key): return index
			continue
		var card: Array = Catalog.CARDS[key]
		if Catalog.is_artifact(key) and (card[2] == "town" or int(card[3]) <= 2) and key != "forge_imprinting_mote":
			return index
	return -1

func _reclaim_artifact(side: Dictionary, event: Dictionary, equipment_only := false) -> bool:
	var index := _reclaim_index(side, equipment_only)
	if index < 0: return false
	var key: String = side.fallen.pop_at(index)
	side.hand.append(key)
	var reclaimed: Array = event.get("reclaimed", [])
	reclaimed.append(key)
	event.reclaimed = reclaimed
	_note("%s reclaimed %s." % [side.name, Catalog.card_name(key)])
	return true

func _recover_fallen(side: Dictionary) -> bool:
	for index in range(side.fallen.size() - 1, -1, -1):
		var key: String = side.fallen[index]
		if Catalog.CARDS[key][2] != "unit" or Catalog.LEGENDS.has(key): continue
		side.hand.append(side.fallen.pop_at(index))
		_note("%s returned %s to hand." % [side.name, Catalog.card_name(key)])
		return true
	return false

static func _warded_damage(unit: Dictionary, amount: int) -> int:
	return maxi(0, amount - int(unit.get("ward", 0)))

static func _deal_unit_damage(unit: Dictionary, amount: int) -> int:
	if amount <= 0: return 0
	var received := _warded_damage(unit, amount)
	unit.erase("ward")
	unit.health -= received
	return received

func _attack(side: Dictionary, foe: Dictionary, lane: int, event: Dictionary, guards := [], was_blocked := false) -> void:
	var attacker: Dictionary = side.field[lane]
	var blocker: Variant = (guards[0].unit if not guards.is_empty() else null) if tactics_enabled \
		else lane_blocker(attacker, foe.field[lane])
	var blocked := blocker != null or was_blocked
	var block_lane: int = guards[0].lane if not guards.is_empty() else lane
	var attacker_feats := unit_feats(attacker)
	event.zone = "foe" if blocker != null else "face"
	event.block_lane = block_lane
	if not guards.is_empty(): event.block_lanes = guards.map(func(guard: Dictionary) -> int: return guard.lane)
	event.flying = "Flying" in attacker_feats
	event.watchful = "Watchful" in attacker_feats
	if not tactics_enabled: _mark_attacking(attacker, event.watchful)
	var crests := _equipment_count(attacker, "falatacot_crest")
	if crests > 0:
		_heal_player(side, crests)
		event.crest_healed = crests
		_note("Crest of the Falatacot Lords restored %d health to %s." % [crests, side.name])
	if attacker.key == "shadow_lieutenant" or (attacker.key == "forge_shadow_courier" and not attacker.get("equipment", []).is_empty()):
		event.shadow_rally = []
		for index in side.field.size():
			var ally: Variant = side.field[index]
			if index == lane or ally == null or Catalog.creature_type(ally.key) != "Shadow": continue
			ally.turn_attack = int(ally.get("turn_attack", 0)) + 1
			event.shadow_rally.append(index)
		if not event.shadow_rally.is_empty():
			_note("%s rallied the other Shadows for +1 attack this turn." % Catalog.card_name(attacker.key))
	var sending := 1 if attacker.key == "baelzharon_legend" else 0
	var bonus := _extra_attack_damage(attacker)
	var swords := _equipment_count(attacker, "atlan_sword")
	if swords > 0:
		event.atlan_sword = true
		_note("Atlan Sword deals %d damage to %s." % [swords, foe.name])
	if sending > 0:
		event.fourth_sending = sending
		_note("The Fourth Sending deals 1 damage to %s." % foe.name)
	event.amount = 0
	event.counter = 0
	event.trample = 0
	event.strikes = []
	for early: bool in [true, false]:
		var hit := _formation_step(attacker, guards, early) if guards.size() > 1 else _combat_step(attacker, blocker, early)
		if blocker == null and blocked and not hit.is_empty():
			hit.trample = hit.amount if "Trample" in attacker_feats else 0
			hit.amount = 0
		if hit.is_empty(): continue
		event.amount += hit.amount
		event.counter += hit.counter
		event.trample += hit.trample
		_combat_heal(side, attacker, hit.amount + hit.trample, event, "lifelink")
		if guards.size() > 1:
			for counter: Dictionary in hit.get("returns", []):
				_combat_heal(foe, counter.unit, counter.damage, event, "blocker_lifelink")
			hit.erase("returns")
		elif blocker != null: _combat_heal(foe, blocker, hit.counter, event, "blocker_lifelink")
		var damage: int = hit.trample if blocked else hit.amount
		var strike_bonus := bonus if event.strikes.is_empty() else 0
		_combat_face(foe, attacker, damage, strike_bonus, event)
		if not blocked:
			event.amount += strike_bonus
			hit.amount += strike_bonus
		event.strikes.append(hit)
		if winner != -1: break
	if not blocked:
		if attacker.key == "rooster" and event.amount > bonus and winner < 0: _hatch_chickens(side, 1, event)
		_note("%s hit %s for %d." % [Catalog.card_name(attacker.key), foe.name, event.amount])
		return
	if event.strikes.is_empty(): _combat_face(foe, attacker, 0, bonus, event)
	var defender := Catalog.card_name(blocker.key) if blocker != null else "an empty guard line"
	_note("%s attacked %s. %d dealt, %d taken." % [Catalog.card_name(attacker.key), defender, event.amount, event.counter])
	_remove_fallen(side, lane, event)
	var blockers: Array = guards if not guards.is_empty() or blocker == null else [{"lane": block_lane, "unit": blocker}]
	for guard: Dictionary in blockers: _remove_fallen(foe, guard.lane, event)
	if attacker.key == "rooster" and event.trample > 0 and winner < 0: _hatch_chickens(side, 1, event)
	for guard: Dictionary in blockers: _after_equipped_attack(attacker, guard.unit, event)
	var staffs := _equipment_count(attacker, "staff_of_aerfalle")
	if staffs > 0 and attacker.health > 0 and blockers.any(func(guard: Dictionary) -> bool: return guard.unit.health <= 0):
		var restored := 2 * staffs
		_heal_player(side, restored)
		event.staff_healed = restored
		_note("Staff of Aerfalle restored %d health to %s." % [restored, side.name])
	if event.trample > 0:
		_note("Trample dealt %d damage to %s." % [event.trample, foe.name])

static func _formation_step(attacker: Dictionary, guards: Array, early: bool) -> Dictionary:
	if attacker.health <= 0: return {}
	var feats := unit_feats(attacker)
	var strikes := _strikes_in_step(feats, early)
	var tramples := "Trample" in feats
	var living := guards.filter(func(guard: Dictionary) -> bool: return guard.unit.health > 0)
	var returns: Array[Dictionary] = []
	for guard: Dictionary in living:
		if _strikes_in_step(unit_feats(guard.unit), early):
			returns.append({"unit": guard.unit, "damage": unit_attack(guard.unit)})
	if not strikes and returns.is_empty(): return {}
	var dealt := 0
	var remaining := unit_attack(attacker) if strikes else 0
	for index in living.size():
		if not strikes: break
		var defender: Dictionary = living[index].unit
		var extra := int(defender.get("imperil", 0))
		if Catalog.creature_type(defender.key) == "Shadow":
			extra += 2 * _equipment_count(attacker, "star_of_tukal")
		var lethal := 1 if "Deathtouch" in feats else int(defender.health)
		var assigned := remaining if index == living.size() - 1 and not tramples else mini(remaining,
			maxi(0, lethal + int(defender.get("ward", 0)) - extra))
		var damage := _deal_unit_damage(defender, assigned + extra)
		dealt += damage
		remaining -= assigned
		if _deathtouch(attacker, damage): defender.health = mini(0, defender.health)
	var total_return := 0
	for reply: Dictionary in returns:
		reply.damage = _deal_unit_damage(attacker, reply.damage)
		total_return += reply.damage
		if _deathtouch(reply.unit, reply.damage): attacker.health = mini(0, attacker.health)
	return {"amount": dealt, "counter": total_return, "trample": remaining if tramples else 0, "returns": returns}

func _combat_face(foe: Dictionary, attacker: Dictionary, damage: int, bonus: int, event: Dictionary) -> void:
	var venom := _venom(attacker) if damage > 0 else 0
	if venom > 0 and foe.poison_ward:
		foe.poison_ward = false
		event.poison_prevented = venom
		_note("%s’s Dispel Potion prevented %d poison." % [foe.name, venom])
		venom = 0
	var books := _equipment_count(attacker, "book_of_eibhil")
	if damage > 0 and books > 0: event.milled = int(event.get("milled", 0)) + _mill(foe, 2 * books)
	if venom > 0:
		foe.poison += venom
		event.poison = int(event.get("poison", 0)) + venom
		_note("%s gained %d poison (%d/%d)." % [foe.name, venom, foe.poison, POISON_LIMIT])
	if damage + bonus > 0: _hurt(foe, damage + bonus)
	if winner < 0 and foe.poison >= POISON_LIMIT:
		_finish(turn, "%s fell to poison." % foe.name)

func _combat_heal(side: Dictionary, unit: Dictionary, damage: int, event: Dictionary, cue: String) -> void:
	if damage <= 0 or "Lifelink" not in unit_feats(unit): return
	_heal_player(side, damage)
	event[cue] = int(event.get(cue, 0)) + damage
	_note("%s’s Lifelink restored %d health to %s." % [Catalog.card_name(unit.key), damage, side.name])

static func _venom(unit: Dictionary) -> int:
	var total := 0
	for feat: String in unit_feats(unit):
		if feat.begins_with("Venom "): total += feat.trim_prefix("Venom ").to_int()
	return total

static func lane_blocker(attacker: Dictionary, defender: Variant) -> Variant:
	if defender == null or "Flying" not in unit_feats(attacker): return defender
	var feats := unit_feats(defender)
	return defender if "Flying" in feats or "Reach" in feats else null

func _after_equipped_attack(attacker: Dictionary, blocker: Dictionary, event: Dictionary) -> void:
	if blocker.health > 0:
		if event.amount > 0 and _equipment_count(attacker, "carrot_dagger") > 0:
			_bind(blocker, Catalog.card_name("carrot_dagger"))
			event.carrot_bound = true
		if _equipment_count(attacker, "singularity_staff") > 0:
			_bind(blocker, Catalog.card_name("singularity_staff"))
			event.staff_bound = true
		if _equipment_count(attacker, "book_of_eibhil") > 0:
			_curse(blocker, Catalog.card_name("book_of_eibhil"))
			event.book_curse = true
		return
	if attacker.health <= 0: return
	for item: Dictionary in attacker.get("equipment", []):
		match item.key:
			"singularity_axe":
				if not item.get("used", false) and not event.get("singularity_ready", false):
					item.used = true
					_ready_unit(attacker)
					event.singularity_ready = true
					_note("Singularity Axe readied %s." % Catalog.card_name(attacker.key))
			"hive_queen_carapace":
				attacker.attack += 1
				attacker.health += 1
				attacker.max_health += 1
				event.carapace_growth = true
				_note("Olthoi Hive Queen Carapace gave %s +1/+1." % Catalog.card_name(attacker.key))

func _bind(unit: Dictionary, source: String) -> void:
	unit.skip_ready = true
	unit.ready = false
	_note("%s binds %s for its next ready step." % [source, Catalog.card_name(unit.key)])

static func _apply_enchantment(unit: Dictionary, key: String) -> bool:
	var enchantment: Array = Catalog.ENCHANTMENTS[key]
	if Catalog.creature_type(unit.key) != enchantment[0]: return false
	unit.enchantment_attack = int(unit.get("enchantment_attack", 0)) + int(enchantment[1])
	if not enchantment[2].is_empty():
		var granted: Array = unit.get("enchantment_feats", [])
		if enchantment[2] not in granted: granted.append(enchantment[2])
		unit.enchantment_feats = granted
	_grant_haste(unit)
	return true

static func _grant_haste(unit: Dictionary) -> void:
	if unit.get("summoning", false) and not unit.get("attacked", false) and not unit.has("skip_ready") and "Haste" in unit_feats(unit):
		_ready_unit(unit)

static func _spend_unit(unit: Dictionary) -> void:
	unit.ready = false
	unit.attacked = true
	unit.tapped = true

static func _mark_attacking(unit: Dictionary, watchful: bool) -> void:
	if watchful:
		unit.attacked = true
		unit.watchful_spent = true
	else:
		_spend_unit(unit)

static func _ready_unit(unit: Dictionary) -> void:
	unit.ready = true
	unit.erase("tapped")
	unit.erase("watchful_spent")

static func can_attack(unit: Variant) -> bool:
	return unit != null and unit.ready and not unit.get("watchful_spent", false) and "Bulwark" not in unit_feats(unit)

static func _extra_attack_damage(unit: Dictionary) -> int:
	return int(unit.key == "baelzharon_legend") + _equipment_count(unit, "atlan_sword")

static func _equipment_count(unit: Dictionary, key: String) -> int:
	var total := 0
	for item: Dictionary in unit.get("equipment", []):
		if item.key == key: total += 1
	return total

static func _equipment_types(unit: Dictionary) -> Dictionary:
	var names := {}
	for item: Dictionary in unit.get("equipment", []):
		names[Catalog.card_name(item.key)] = true
	return names

static func unit_attack(unit: Dictionary) -> int:
	var fire_attack := 0
	var held: Array = unit.get("equipment", [])
	for item: Dictionary in held:
		if "red_fire_infusion" in item.get("fire_infusions", []): fire_attack += 1
	var maul_attack := _equipment_count(unit, Forge.MAUL) * maxi(0, held.size() - 1)
	var night_attack: int = Grave.NIGHT_ATTACK.get(unit.key, 0) if unit.get("night", false) else 0
	return maxi(0, int(unit.attack) + int(unit.get("enchantment_attack", 0)) + int(unit.get("turn_attack", 0))
		+ int(unit.get("hive_attack", 0)) + int(unit.get("pack_attack", 0)) + int(_is_tempered(unit))
		+ int(unit.get("leyfed", false)) + int(unit.get("flock_attack", 0))
		+ int(unit.get("mayor_attack", 0)) + int(unit.get("crew_attack", 0)) + fire_attack + maul_attack + night_attack - int(unit.get("weakening", 0)))

static func _is_tempered(unit: Dictionary) -> bool:
	return not unit.get("equipment", []).is_empty() and unit.key in Catalog.TEMPERED_GOLEMS

func _refresh_grave_rats(side: Dictionary) -> void:
	var rats := 0
	for unit: Variant in side.field:
		if unit != null and unit.key == "grave_rat": rats += int(unit.get("pack_size", 1))
	for unit: Variant in side.field:
		if unit != null and unit.key == "grave_rat": unit.pack_attack = rats - 1

func _damage_trade(attacker: Dictionary, blocker: Dictionary) -> Array:
	var attacking := attacker.duplicate()
	var defending := blocker.duplicate()
	var totals := [0, 0, 0, true, true]
	for early: bool in [true, false]:
		var hit := _combat_step(attacking, defending, early)
		if hit.is_empty(): continue
		totals[0] += hit.counter
		totals[1] += hit.amount
		totals[2] += hit.trample
	totals[3] = attacking.health > 0
	totals[4] = defending.health > 0
	return totals

static func _strikes_in_step(feats: Array[String], early: bool) -> bool:
	return "Twin Blow" in feats or ("First Strike" in feats) == early

static func _combat_step(attacker: Dictionary, blocker: Variant, early: bool) -> Dictionary:
	if attacker.health <= 0: return {}
	var feats := unit_feats(attacker)
	var strikes := _strikes_in_step(feats, early)
	if blocker == null:
		return {"amount": unit_attack(attacker), "counter": 0, "trample": 0} if strikes else {}
	if blocker.health <= 0:
		return {"amount": 0, "counter": 0, "trample": unit_attack(attacker)} if strikes and "Trample" in feats else {}
	var retaliates := _strikes_in_step(unit_feats(blocker), early)
	if not strikes and not retaliates: return {}
	var force := unit_attack(attacker) + int(blocker.get("imperil", 0))
	if Catalog.creature_type(blocker.key) == "Shadow":
		force += 2 * _equipment_count(attacker, "star_of_tukal")
	var lethal := 1 if "Deathtouch" in feats else int(blocker.health)
	var spill := maxi(0, _warded_damage(blocker, force) - lethal) if strikes and "Trample" in feats else 0
	var dealt := _deal_unit_damage(blocker, force - spill) if strikes else 0
	var counter := _deal_unit_damage(attacker, unit_attack(blocker)) if retaliates else 0
	if _deathtouch(attacker, dealt): blocker.health = mini(0, blocker.health)
	if _deathtouch(blocker, counter): attacker.health = mini(0, attacker.health)
	return {"amount": dealt, "counter": counter, "trample": spill}

static func _deathtouch(source: Dictionary, damage: int) -> bool:
	return damage > 0 and "Deathtouch" in unit_feats(source)

static func unit_feats(unit: Dictionary, include_hive := true) -> Array[String]:
	var feats := Catalog.card_feats(unit.key)
	if unit.key == "corrupted_pyre_oak" and unit.get("night", false): feats.append("Trample")
	if "Watchful" not in feats and _equipment_count(unit, "ice_badge") > 0 and _is_snowman(unit):
		feats.append("Watchful")
	if unit.get("confluence", false):
		if unit.key == "thunder_chicken": feats.append("Twin Blow")
		if unit.key == "mosswart_shaman": feats.append("Watchful")
	for item: Dictionary in unit.get("equipment", []):
		for grant: String in Catalog.card_feats(item.key):
			if grant not in feats: feats.append(grant)
		if item.key == Grave.BATON and unit.get("night", false) and "First Strike" not in feats: feats.append("First Strike")
		if item.key == "ben_ten_tachi" and item.get("confluence", false) and "Twin Blow" not in feats:
			feats.append("Twin Blow")
		var infusions: Array = item.get("fire_infusions", [])
		if "blue_fire_infusion" in infusions and "Watchful" not in feats: feats.append("Watchful")
		if infusions.size() == Catalog.FIRE_INFUSIONS.size() and "Twin Blow" not in feats: feats.append("Twin Blow")
		if item.key == Forge.LARGE_CORE and "Twin Blow" not in feats and _is_construct_summon(unit) \
			and _equipment_types(unit).size() >= Forge.CORE_EQUIPMENT_TYPES:
			feats.append("Twin Blow")
	var enchantment_feat: String = unit.get("enchantment_feat", "")
	if not enchantment_feat.is_empty() and enchantment_feat not in feats: feats.append(enchantment_feat)
	for feat: String in unit.get("enchantment_feats", []):
		if feat not in feats: feats.append(feat)
	if (unit.get("turn_trample", false) or _is_tempered(unit)) and "Trample" not in feats: feats.append("Trample")
	if include_hive:
		for feat: String in unit.get("hive_feats", []):
			if feat not in feats: feats.append(feat)
		var venom: int = unit.get("hive_venom", 0)
		if venom > 0: feats.append("Venom %d" % venom)
	return feats

func _refresh_olthoi_hive(side: Dictionary, event: Dictionary) -> void:
	while true:
		var members: Array[int] = []
		var sources := {}
		var feats: Array[String] = []
		var extra_attack := 0
		var extra_health := 0
		var venom := 0
		for lane in side.field.size():
			var unit: Variant = side.field[lane]
			if unit == null or unit.key not in Catalog.OLTHOI_HIVE: continue
			members.append(lane)
			if sources.has(unit.key): continue
			sources[unit.key] = true
			var gift: Array = Catalog.OLTHOI_HIVE[unit.key]
			extra_attack += int(gift[0])
			extra_health += int(gift[1])
			var feat: String = gift[2]
			if feat.begins_with("Venom "):
				venom += feat.trim_prefix("Venom ").to_int()
			elif not feat.is_empty() and feat not in feats:
				feats.append(feat)
		var fallen: Array[int] = []
		for lane in members:
			var unit: Dictionary = side.field[lane]
			var health_change := extra_health - int(unit.get("hive_health", 0))
			unit.hive_attack = extra_attack
			unit.hive_health = extra_health
			unit.hive_feats = feats
			unit.hive_venom = venom
			unit.health += health_change
			unit.max_health += health_change
			if unit.health <= 0:
				fallen.append(lane)
			elif unit.get("summoning", false) and not unit.get("attacked", false) and not unit.has("skip_ready"):
				var independent_haste := "Haste" in unit_feats(unit, false)
				if "Haste" in feats and not unit.ready and not independent_haste:
					_ready_unit(unit)
					unit.hive_haste_ready = true
				elif "Haste" not in feats and unit.erase("hive_haste_ready") and not independent_haste:
					unit.ready = false
		if fallen.is_empty():
			if event.kind == "unit" and event.get("card") in Catalog.OLTHOI_HIVE and is_same(side, sides[event.seat]) and members.size() > 1:
				event.hive_lanes = members
				_note("%s’s Olthoi share their Hive bonuses." % side.name)
			return
		# Removing a health source can defeat an injured hive mate after damage resolves.
		for lane in fallen: _remove_fallen(side, lane, event)

func _hurt(target: Dictionary, amount: int) -> void:
	target.health = maxi(0, target.health - amount)
	if target.health == 0:
		_finish(1 - sides.find(target), "%s fell to 0 health." % target.name)

func _remove_fallen(side: Dictionary, lane: int, event: Dictionary) -> void:
	var unit: Dictionary = side.field[lane]
	if unit.health <= 0:
		_note("%s fell in the %s lane." % [Catalog.card_name(unit.key), Catalog.LANES[lane].to_lower()])
		if unit.key != Catalog.CHICKEN:
			for _copy in int(unit.get("pack_size", 1)): side.fallen.append(unit.key)
		_leave_field(side, lane)
		if unit.key == "forge_burial_golem": _reclaim_artifact(side, event)
		if unit.key == "thorsten_legend" and side.field.any(func(ally: Variant) -> bool: return ally != null and ally.health > 0):
			_rally(side)
			var rallied: Array = event.get("last_stands", [])
			rallied.append(sides.find(side))
			event.last_stands = rallied
			_note("Thorsten’s Last Stand gives his remaining allies +1/+1.")

static func _summon_lane(side: Dictionary, key: String) -> int:
	for lane in side.field.size():
		var unit: Variant = side.field[lane]
		if unit != null and unit.key == key: return lane
	return -1

static func _has_summon(side: Dictionary, key: String) -> bool:
	return _summon_lane(side, key) >= 0

static func _war_magic_damage(side: Dictionary, base: int) -> int:
	return base + (1 if not side.martine_used and _has_summon(side, "martine_legend") else 0)

func _resolve_war_magic(side: Dictionary, base: int, event: Dictionary) -> int:
	var damage := _war_magic_damage(side, base)
	if damage > base:
		side.martine_used = true
		event.virindi_resonance = true
		event.martine_lane = _summon_lane(side, "martine_legend")
		_note("Martine’s Virindi Resonance adds 1 War Magic damage.")
	return damage

func _rally(side: Dictionary) -> void:
	for unit: Variant in side.field:
		if unit == null or unit.health <= 0: continue
		unit.attack += 1
		unit.health += 1
		unit.max_health += 1

func _finish(seat: int, text: String) -> void:
	winner = seat
	reason = text
	spell_chain.clear()
	priority = -1
	intercept.clear()
	omen.clear()
	_note(text)

func _note(text: String) -> void:
	log.push_front(Catalog.display_mechanics(text))
	if log.size() > 30:
		log.pop_back()

func _shuffle(source: Array) -> Array:
	var deck := source.duplicate()
	for index in range(deck.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var card: Variant = deck[index]
		deck[index] = deck[other]
		deck[other] = card
	return deck
