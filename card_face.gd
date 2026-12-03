extends Control

const Catalog := preload("res://catalog.gd")
const FRAME_SHADER := preload("res://card_frame.gdshader")
const RATIO := 916.0 / 1280.0
const DARK := Color("#26170d")
const WEAPONS := ["cragstone_axe", "malachite_slasher", "black_cloud_bow", "sword_lost_light",
	"tusked_axe", "iasparailaun", "sword_lost_hope", "elysa_longbow", "atlan_sword", "singularity_axe",
	"oswald_dagger", "oswald_dirk", "ben_ten_tachi", "singularity_staff", "mouryou_katana", "mhoire_sword_virtue",
	"staff_of_aerfalle", "star_of_tukal", "reforged_ashbane"]

static var art_cache := {}
static var title_font: SystemFont

var key: String
var frame_id: String
var detailed := false
var art_material: ShaderMaterial
var pieces: Array[Dictionary] = []
var tabletop_depth := false
var mana_cost_label: Label

static func frame_for(card: String) -> String:
	var data: Array = Catalog.CARDS[card]
	if data[2] == "town":
		return "menhir" if card in Catalog.MENHIR_CARDS else data[1]
	if Catalog.LEGENDS.has(card): return "legend"
	if card in WEAPONS: return "weapon"
	if card in ["heart_of_shadow", "book_of_eibhil"]: return "void"
	if card in ["adjas_intervention", "piercing_protection_other"]: return "life"
	if card == Catalog.Chronicle.HEALTH_DRAUGHT: return "life"
	if card == Catalog.Chronicle.DISPEL_POTION: return "item"
	match data[2]:
		"damage": return "void" if data[1] == "violet" else "war"
		"heal": return "life"
		"enchantment", "sorcery":
			return "gold" if data[1] == "colorless" else data[1]
		"boost", "artifact": return "item"
		"rally": return "creature"
		_: return "violet" if card.begins_with("virindi_") or card.begins_with("shadow_") else "gold"

func configure(card: String, full := false, tabletop := false) -> void:
	key = card
	detailed = full
	tabletop_depth = tabletop
	frame_id = frame_for(key)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var data: Array = Catalog.CARDS[key]
	var native: Texture2D = _texture("card-" + Catalog.visual_key(key))
	var normal := frame_id in ["green", "blue", "red", "gold", "violet"]
	var layout := 0 if normal else (2 if frame_id == "menhir" else 1)
	var tone := Color(Catalog.COLOR_INK[data[1]])
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture = _texture("frame-" + frame_id)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art_material = ShaderMaterial.new()
	art_material.shader = FRAME_SHADER
	art_material.set_shader_parameter("artwork", native)
	art_material.set_shader_parameter("art_size", native.get_size())
	art_material.set_shader_parameter("accent", tone)
	art_material.set_shader_parameter("frame_layout", layout)
	art_material.set_shader_parameter("miniature_art", native.get_width() <= 64)
	art_material.set_shader_parameter("portrait_cutout", data[2] in ["unit", "artifact", "enchantment"] and native.get_size() == Vector2(960, 720))
	if layout == 2:
		art_material.set_shader_parameter("aperture", Vector4(.096, .117, .903, .519))
	elif not normal:
		art_material.set_shader_parameter("aperture", Vector4(.082, .107, .919, .534))
	picture.material = art_material

	var title := _label(data[0], DARK, true)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(title, Rect2(.12, .054, .76, .066) if normal else Rect2(.10, .540, .72, .052), .089 if tabletop else .075, title, true)
	if normal:
		var kind := Catalog.kind_name(key)
		if key in Catalog.DUAL_LANDS: kind = "Dual Land · Water / Void"
		elif data[2] == "town" and not Catalog.is_artifact(key): kind = "Mana Land · " + str(data[1]).capitalize()
		_place(_label(kind, DARK, true), Rect2(.116, .546, .768, .04), .067 if tabletop else .057)

	var text := _summary(data)
	if detailed and Catalog.LEGENDS.has(key):
		var ability: Array = Catalog.LEGENDS[key]
		text = "%s\n%s" % [ability[0], ability[1]]
	var rules := _label(Catalog.display_mechanics(text), DARK, false)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if normal:
		_place(rules, Rect2(.112, .606, .776, .231), .077 if tabletop else .061)
	else:
		var panel := PanelContainer.new()
		panel.mouse_filter = MOUSE_FILTER_IGNORE
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color("#efdbb7eb")
		paper.border_color = Color("#85673b")
		paper.set_border_width_all(1)
		paper.set_corner_radius_all(5)
		paper.set_content_margin_all(3 if tabletop else 5)
		panel.add_theme_stylebox_override("panel", paper)
		panel.add_child(rules)
		_place(panel, Rect2(.125, .610, .75, .19), .069 if tabletop else .054, rules)
	if data[2] == "unit":
		if normal:
			_place(_label("%s ATK" % data[4], DARK, true), Rect2(.087, .914, .266, .047), .062)
			_place(_label("%s HP" % data[5], DARK, true), Rect2(.646, .914, .265, .047), .062)
		else:
			var stats := _label("%s ATK   ·   %s HP" % [data[4], data[5]], Color("#fff3d6"), true)
			stats.add_theme_color_override("font_outline_color", Color("#160d10"))
			stats.add_theme_constant_override("outline_size", 4)
			_place(stats, Rect2(.19, .801, .62, .036), .061)
	elif normal and data[2] == "town":
		var colors := "Water / Void" if key in Catalog.DUAL_LANDS else str(data[1]).capitalize()
		_place(_label(colors, DARK, true), Rect2(.088, .914, .266, .047), .063)
		_place(_label("+1 mana", DARK, true), Rect2(.646, .914, .265, .047), .062)

	var cost := PanelContainer.new()
	cost.name = "ManaCost"
	cost.mouse_filter = MOUSE_FILTER_IGNORE
	var inset := StyleBoxFlat.new()
	inset.bg_color = Color("#141921ed")
	inset.border_color = tone
	inset.set_corner_radius_all(15)
	inset.set_border_width_all(1)
	cost.add_theme_stylebox_override("panel", inset)
	mana_cost_label = _label("+1" if data[2] == "town" else str(data[3]), tone.lightened(.12), true)
	cost.add_child(mana_cost_label)
	_place(cost, Rect2(.747, .15, .105, .065), .078, mana_cost_label)
	resized.connect(_size_labels)
	_size_labels()

func set_discounted_cost(cost: int) -> void:
	if cost < int(Catalog.CARDS[key][3]):
		mana_cost_label.text = str(cost)
		mana_cost_label.add_theme_color_override("font_color", Color("#b9efcb"))

func _draw() -> void:
	if not tabletop_depth: return
	draw_style_box(_edge(Color("#100e0ac8"), Vector2(0, 2.8)), Rect2(Vector2(1.9, 2.6), size))
	draw_style_box(_edge(Color("#403223"), Vector2.ZERO), Rect2(Vector2(1.05, 1.8), size))

func _edge(color: Color, shadow: Vector2) -> StyleBoxFlat:
	var edge := StyleBoxFlat.new()
	edge.bg_color = color
	edge.set_corner_radius_all(maxi(2, int(size.x * .055)))
	edge.shadow_color = Color("#00000080")
	edge.shadow_offset = shadow
	edge.shadow_size = 2 if shadow != Vector2.ZERO else 0
	return edge

func set_animated(active: bool) -> void:
	art_material.set_shader_parameter("animated", active)

func show_live(texture: Texture2D) -> void:
	art_material.set_shader_parameter("live_model", texture)
	art_material.set_shader_parameter("live", texture != null)

func show_land_view(view: String) -> void:
	var texture_name := "card-" + key if view == "exterior" else "card-%s-%s" % [view, key]
	var artwork := _texture(texture_name)
	art_material.set_shader_parameter("artwork", artwork)
	art_material.set_shader_parameter("art_size", artwork.get_size())
	art_material.set_shader_parameter("miniature_art", artwork.get_width() <= 64)

func _summary(data: Array) -> String:
	if data[2] == "enchantment" and (key in Catalog.Forge.ENCHANTMENTS or key in Catalog.Drudge.ENCHANTMENTS):
		return Catalog.rules_text(key).get_slice("\n", 0)
	if data[2] == "unit" and (key in Catalog.Forge.SPECIAL_TEXT or key in Catalog.Drudge.SPECIAL_TEXT or key in Catalog.Grave.SPECIAL_TEXT):
		var traits := Catalog.card_feats(key)
		if Catalog.Forge.SPECIAL_TEXT.has(key) and Catalog.is_construct(key):
			traits.push_front(Catalog.creature_type(key))
		return (" · ".join(traits) + "\n" + Catalog.SPECIAL_TEXT[key]).strip_edges()
	if key in Catalog.REED_MASKS:
		return " · ".join(Catalog.card_feats(key)) + "\nReed Crew · +1 ATK per other role"
	match key:
		Catalog.Chronicle.DISPEL_POTION: return "The next Venom hit deals damage and adds no poison. Prepare one potion at a time."
		Catalog.Forge.REFIT: return "Retire an equipped Construct costing 2 or less. Replace it with a Colossus from your deck or draw 2."
		Catalog.ICE_TACHI: return "Fit 1 · +2 ATK · Opening Blow\nBind opposing summon on fit, once per turn."
		"green_mire_directions": return "Find a Mosswart Mucker in your deck.\nIf none remain, draw 1."
		Catalog.LOST_LIGHT_SWORD: return "Fit 1 · +2 / +2\nThree Fire Infusions grant Twin Blow."
		"white_fire_infusion": return "Infuse · Ward 2 now and when refitted."
		Catalog.FROST_MAYOR: return "Your other Snowmen gain +1 attack."
		"elijah_snowman": return "Watchful\nWard 2 to adjacent Snowmen on summon."
		"snowman_sentry": return "Skyguard\nBind the opposing summon on entry."
		Catalog.CHICKEN: return "Hatch · Up to 6 per flock. Each adds +1/+1."
		Catalog.COLONEL: return "Watchful · Hatch 1 · Chickens get +1 ATK.\nRed Confluence · Hatch 1 more."
		Catalog.FEED_SACK: return "Hatch 1 at the start of your turn."
		"thunder_chicken": return "Watchful\nBlue Confluence · Twin Blow"
		"rooster": return "Rush · Hatch 1 on player combat damage."
		"mosswart_shaman": return "Channel 1 green mana.\nBlue Confluence · Watchful"
		"ben_ten_tachi": return "Fit %d · +2 / +1 · Opening Blow\nRed Confluence · Twin Blow" % Catalog.equip_cost(key)
	match data[2]:
		"unit":
			if key == "grave_rat": return "Pack up to 4 · +1 HP per extra Rat\nBase ATK = all your Grave Rats"
			if key == "rytherans_apprentice": return "Raise your latest nonlegendary Undead in an open position."
			if key in Catalog.OLTHOI_HIVE:
				var innate := Catalog.card_feats(key)
				var gift: String = Catalog.OLTHOI_HIVE[key][2]
				if gift in innate: innate.erase(gift)
				if innate.is_empty(): return Catalog.hive_text(key, true)
				return " · ".join(innate) + "\n" + Catalog.hive_text(key, true)
			var feats := Catalog.card_feats(key)
			if Catalog.LEGENDS.has(key):
				return "\n".join([Catalog.LEGENDS[key][0], " · ".join(feats)]).strip_edges()
			if Catalog.SPECIAL_TEXT.has(key) and feats.is_empty():
				if Catalog.Chronicle.SUMMON_EFFECTS.has(key):
					return Catalog.creature_type(key) + "\n" + Catalog.SPECIAL_TEXT[key]
				return Catalog.SPECIAL_TEXT[key]
			var family := Catalog.creature_type(key)
			return " · ".join(([family] + feats).filter(func(term: String) -> bool: return not term.is_empty()))
		"town":
			if key in Catalog.DUAL_LANDS: return "Tap for 1 water or 1 void mana."
			return Catalog.SPECIAL_TEXT.get(key, "Tap to add 1 %s mana." % data[1])
		"artifact" when key == Catalog.Forge.ARRAY:
			return "Both sides’ locations, summons and enchantments count as artifacts. Spend any color."
		"damage": return Catalog.SPECIAL_TEXT.get(key, "%d damage to a unit or player." % data[4])
		"heal": return "Restore %d health to an ally." % data[4]
		"boost": return "An ally gains +%d attack." % data[4]
		"enchantment", "sorcery": return Catalog.SPECIAL_TEXT[key]
		"artifact":
			if key == Catalog.CONDUIT: return "Choose a color. Channel for 2 mana of that color. First channel each turn gives your K’nath +1 ATK."
			if not Catalog.is_equipment(key): return Catalog.SPECIAL_TEXT[key]
			var stats := "Fit %d · +%d / +%d" % [Catalog.equip_cost(key), data[4], data[5]]
			if key == Catalog.Forge.MAUL: return stats + " · Opening Blow\nAssembly · +1 ATK per other fitted piece."
			if key == "book_of_eibhil": return stats + "\nCurse a surviving blocker. Mill 2 on player damage."
			var feats := Catalog.card_feats(key)
			if not feats.is_empty(): stats += " · " + " · ".join(feats)
			if Catalog.SPECIAL_TEXT.has(key): stats += "\n" + Catalog.SPECIAL_TEXT[key]
			return stats
		_: return "Your summons gain +1 / +1."

func _place(node: Control, rect: Rect2, scale_factor: float, caption: Label = null, fit_line := false) -> void:
	add_child(node)
	node.anchor_left = rect.position.x
	node.anchor_top = rect.position.y
	node.anchor_right = rect.end.x
	node.anchor_bottom = rect.end.y
	pieces.append({"node": node, "label": caption if caption != null else node, "scale": scale_factor,
		"rect": rect, "line": fit_line})

func _size_labels() -> void:
	for piece: Dictionary in pieces:
		var label: Label = piece.label
		var font_size := maxi(7, roundi(size.x * piece.scale))
		var longest := 0.0
		var font := label.get_theme_font("font")
		for word: String in [label.text] if piece.line else label.text.split(" "):
			longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		var rect: Rect2 = piece.rect
		var pad := 12.0 if piece.node is PanelContainer else 3.0
		var width := size.x * rect.size.x - pad
		if width > 0.0 and longest > width: font_size = maxi(7, floori(font_size * width / longest))
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF and width > 0.0:
			var height := size.y * rect.size.y - pad
			if height > 0: font_size = _fit_rules(label.text, font, font_size, width, height)
		label.add_theme_font_size_override("font_size", font_size)
		var node: Control = piece.node
		node.offset_left = 0
		node.offset_top = 0
		node.offset_right = 0
		node.offset_bottom = 0

static func _fit_rules(text: String, font: Font, font_size: int, width: float, height: float) -> int:
	var block := TextParagraph.new()
	block.width = width
	block.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	while font_size > 7:
		block.add_string(text, font, font_size)
		if block.get_size().y <= height: break
		block.clear()
		font_size -= 1
	return font_size

static func _label(text: String, color: Color, serif: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("line_spacing", 0)
	label.add_theme_color_override("font_color", color)
	if serif:
		if title_font == null:
			title_font = SystemFont.new()
			title_font.font_names = PackedStringArray(["Georgia", "Liberation Serif", "Times New Roman"])
			title_font.font_weight = 700
		label.add_theme_font_override("font", title_font)
	return label

static func _texture(name_text: String) -> Texture2D:
	if not name_text.begins_with("frame-"):
		var art_path := "res://assets/%s.png" % name_text
		return load(art_path) as Texture2D if ResourceLoader.exists(art_path) else preload("res://assets/icon-book.png")
	if not art_cache.has(name_text):
		var path := "res://assets/%s.jpg" % name_text
		if not ResourceLoader.exists(path): return preload("res://assets/icon-book.png")
		art_cache[name_text] = load(path)
	return art_cache[name_text] as Texture2D
