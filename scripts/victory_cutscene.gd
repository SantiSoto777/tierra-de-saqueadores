extends CanvasLayer
## Recapitulacion cinematografica del viaje, justo antes del mensaje de victoria.

const GOLD: Color = Color(1.0, 0.78, 0.28)
const PALE_GOLD: Color = Color(1.0, 0.91, 0.62)
const CASTLE_MAP: Texture2D = preload("res://assets/maps/castillo_mapa.png")
const VILLAGE_MAP: Texture2D = preload("res://assets/maps/exterior_mapa.png")
const DESERT_MAP: Texture2D = preload("res://assets/maps/desierto_mapa.png")
const HERO_SHEET: Texture2D = preload("res://assets/lpc/skins/heroe_a1_w1.png")
const EXCALIBUR_ICON: Texture2D = preload("res://assets/ui/iconos/excalibur.png")
const HERO_ANIMATOR: Script = preload("res://scripts/lpc_sprite.gd")

var _skip_requested: bool = false


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
		_skip_requested = true
		get_viewport().set_input_as_handled()


func play() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	_skip_requested = false
	# La guarida se captura antes de dibujar el montaje para que el ultimo
	# recuerdo use el escenario real donde acaba de caer Hydraxis.
	var arena_snapshot: Texture2D = _capture_arena()
	var size: Vector2 = get_viewport().get_visible_rect().size
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var backdrop := TextureRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)

	var atmosphere := ColorRect.new()
	atmosphere.set_anchors_preset(Control.PRESET_FULL_RECT)
	atmosphere.color = Color(0.06, 0.07, 0.12, 0.43)
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(atmosphere)
	var tint := ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.15, 0.2, 0.35, 0.22)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tint)

	# El protagonista recorre los tres primeros recuerdos sobre los mapas reales.
	var hero_holder := Node2D.new()
	hero_holder.position = Vector2(size.x * 0.81, size.y * 0.69)
	hero_holder.scale = Vector2(1.15, 1.15)
	hero_holder.z_index = 5
	root.add_child(hero_holder)
	var hero := Sprite2D.new()
	hero.set_script(HERO_ANIMATOR)
	hero.call("setup", HERO_SHEET)
	hero.call("play", "walk", "east")
	hero_holder.add_child(hero)

	var sword_glow := ColorRect.new()
	sword_glow.anchor_left = 0.79
	sword_glow.anchor_right = 0.90
	sword_glow.anchor_top = 0.28
	sword_glow.anchor_bottom = 0.47
	sword_glow.color = Color(1.0, 0.78, 0.28, 0.13)
	sword_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sword_glow)
	var sword := TextureRect.new()
	sword.anchor_left = 0.80
	sword.anchor_right = 0.89
	sword.anchor_top = 0.29
	sword.anchor_bottom = 0.46
	sword.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sword.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sword.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sword.texture = EXCALIBUR_ICON
	sword.modulate = PALE_GOLD
	sword.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sword)

	# Marcos cinematograficos y panel de cronica.
	var top_bar := ColorRect.new()
	top_bar.color = Color(0.01, 0.015, 0.025, 0.88)
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 54.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)
	var bottom_bar := ColorRect.new()
	bottom_bar.color = Color(0.01, 0.015, 0.025, 0.94)
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_top = -38.0
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_bar)

	var header := _label("TIERRA DE SAQUEADORES   /   CRÓNICAS DEL VIAJE", 15, PALE_GOLD)
	header.anchor_left = 0.065
	header.anchor_right = 0.72
	header.anchor_top = 0.045
	header.anchor_bottom = 0.10
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.modulate.a = 1.0
	root.add_child(header)
	var skip_hint := _label("ENTER  ·  ESPACIO  ·  ESC  —  OMITIR", 12, Color(0.78, 0.79, 0.83))
	skip_hint.anchor_left = 0.67
	skip_hint.anchor_right = 0.94
	skip_hint.anchor_top = 0.045
	skip_hint.anchor_bottom = 0.10
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_hint.modulate.a = 1.0
	root.add_child(skip_hint)

	var counter := _label("", 13, GOLD)
	counter.anchor_left = 0.065
	counter.anchor_right = 0.6
	counter.anchor_top = 0.12
	counter.anchor_bottom = 0.16
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	root.add_child(counter)
	var progress_segments: Array[ColorRect] = []
	for i in range(5):
		var segment := ColorRect.new()
		var left: float = 0.065 + float(i) * 0.174
		segment.anchor_left = left
		segment.anchor_right = left + 0.158
		segment.anchor_top = 0.175
		segment.anchor_bottom = 0.175
		segment.offset_bottom = 3.0
		segment.color = Color(GOLD, 0.18)
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(segment)
		progress_segments.append(segment)

	var panel := ColorRect.new()
	panel.anchor_left = 0.055
	panel.anchor_right = 0.74
	panel.anchor_top = 0.65
	panel.anchor_bottom = 0.91
	panel.color = Color(0.015, 0.02, 0.035, 0.82)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var accent := ColorRect.new()
	accent.anchor_left = 0.055
	accent.anchor_right = 0.059
	accent.anchor_top = 0.65
	accent.anchor_bottom = 0.91
	accent.color = GOLD
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(accent)
	var title := _label("", 31, GOLD)
	title.anchor_left = 0.085
	title.anchor_right = 0.71
	title.anchor_top = 0.68
	title.anchor_bottom = 0.77
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	root.add_child(title)
	var body := _label("", 19, Color(0.96, 0.94, 0.87))
	body.anchor_left = 0.085
	body.anchor_right = 0.71
	body.anchor_top = 0.77
	body.anchor_bottom = 0.89
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(body)

	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0.005, 0.008, 0.018, 1.0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(black)

	var dungeon_image: Texture2D = arena_snapshot if arena_snapshot != null else CASTLE_MAP
	var memories: Array[Dictionary] = [
		{
			"texture": CASTLE_MAP,
			"tint": Color(0.18, 0.2, 0.31, 0.18),
			"title": "El castillo encadenado",
			"body": "Liberaste a Aldric, Cedric y Bertrand, y devolviste sus cascabeles a Pipo. El viaje empezó abriendo puertas que llevaban demasiado tiempo cerradas.",
			"hero": true, "sword": false,
		},
		{
			"texture": VILLAGE_MAP,
			"tint": Color(0.12, 0.25, 0.15, 0.19),
			"title": "La elección de Excalibur",
			"body": "La Dama del lago te guio hasta el bosque antiguo. Allí, la espada salió de la piedra y te eligió para enfrentar aquello que amenazaba la tierra.",
			"hero": true, "sword": true,
		},
		{
			"texture": DESERT_MAP,
			"tint": Color(0.35, 0.19, 0.07, 0.23),
			"title": "Dunas, ruinas y promesas",
			"body": "Cruzaste el desierto, ayudaste a la ciudad de las cúpulas y resististe a saqueadores, escorpiones y la maldición del faraón.",
			"hero": true, "sword": false,
		},
		{
			"texture": dungeon_image,
			"tint": Color(0.17, 0.1, 0.25, 0.28),
			"title": "La mazmorra de Ysolde",
			"body": _champion_memory(),
			"hero": false, "sword": false,
		},
		{
			"texture": dungeon_image,
			"tint": Color(0.4, 0.2, 0.06, 0.25),
			"title": "La guarida de Hydraxis",
			"body": "El fuego y el veneno llenaron la guarida. Seguiste en pie frente a las dos cabezas, hasta derribar al dragón y poner fin a su amenaza.",
			"hero": false, "sword": false,
		},
	]

	for i in range(memories.size()):
		if _skip_requested:
			break
		var memory: Dictionary = memories[i]
		backdrop.texture = memory["texture"] as Texture2D
		backdrop.pivot_offset = size * 0.5
		backdrop.scale = Vector2.ONE
		tint.color = memory["tint"] as Color
		title.text = String(memory["title"])
		body.text = String(memory["body"])
		counter.text = "RECUERDO  %02d  /  %02d" % [i + 1, memories.size()]
		hero_holder.visible = bool(memory["hero"])
		hero_holder.position.x = size.x * (0.78 if i % 2 == 0 else 0.83)
		hero.call("play", "walk", "east" if i % 2 == 0 else "west")
		sword.visible = bool(memory["sword"])
		sword_glow.visible = bool(memory["sword"])
		for j in range(progress_segments.size()):
			(progress_segments[j] as ColorRect).color = Color(GOLD, 0.92 if j <= i else 0.18)

		var intro := create_tween().set_parallel(true)
		intro.tween_property(black, "color:a", 0.0, 0.48)
		intro.tween_property(backdrop, "scale", Vector2(1.075, 1.075), 2.75)
		intro.tween_property(title, "modulate:a", 1.0, 0.5).set_delay(0.12)
		intro.tween_property(body, "modulate:a", 1.0, 0.58).set_delay(0.3)
		intro.tween_property(counter, "modulate:a", 1.0, 0.42).set_delay(0.15)
		intro.tween_property(panel, "color:a", 0.82, 0.45).set_delay(0.2)
		intro.tween_property(accent, "color:a", 1.0, 0.45).set_delay(0.2)
		if bool(memory["hero"]):
			intro.tween_property(hero_holder, "position:x", size.x * (0.84 if i % 2 == 0 else 0.77), 2.65)
		if bool(memory["sword"]):
			intro.tween_property(sword, "modulate:a", 1.0, 0.55).from(0.0).set_delay(0.35)
			intro.tween_property(sword_glow, "color:a", 0.22, 0.8).from(0.0).set_delay(0.25)
		await intro.finished
		if _skip_requested:
			break
		var outro := create_tween().set_parallel(true)
		outro.tween_property(black, "color:a", 1.0, 0.32)
		outro.tween_property(title, "modulate:a", 0.0, 0.22)
		outro.tween_property(body, "modulate:a", 0.0, 0.22)
		outro.tween_property(counter, "modulate:a", 0.0, 0.22)
		outro.tween_property(panel, "color:a", 0.0, 0.22)
		outro.tween_property(accent, "color:a", 0.0, 0.22)
		outro.tween_property(sword, "modulate:a", 0.0, 0.22)
		outro.tween_property(sword_glow, "color:a", 0.0, 0.22)
		await outro.finished

	# Deja la escena oscura un instante; dragon_boss muestra a continuacion
	# el mismo dialogo de victoria que ya tenia el juego.
	var finish := create_tween()
	finish.tween_property(black, "color:a", 1.0, 0.24)
	await finish.finished


func _champion_memory() -> String:
	var names: Array = [
		["campeon_elite_verdugo", "el Verdugo del Abismo"],
		["campeon_elite_nigromante", "la Nigromante Sombría"],
		["campeon_bandit_king", "el Rey de los Saqueadores"],
		["campeon_elite_caballero", "el Caballero Espectral"],
	]
	var defeated: Array[String] = []
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null:
		for entry in names:
			if partida.flags.has(String(entry[0])):
				defeated.append(String(entry[1]))
	if defeated.size() == names.size():
		return ("La Capitana Ysolde te señaló el camino. Venciste a los cuatro campeones: " +
			", ".join(defeated) + ". Tras cada sala, la guarida del dragón estaba más cerca.")
	if not defeated.is_empty():
		return ("La Capitana Ysolde te señaló el camino. Ya habías vencido a " +
			", ".join(defeated) + ". Aun así, seguiste adelante hasta la guarida.")
	return "La Capitana Ysolde te habló de cuatro campeones y de una guarida al final de las ruinas. A través de la mazmorra, cada paso te acercó al verdadero desafío."


func _capture_arena() -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return null
	# Recorta el HUD de los bordes y conserva el centro de la batalla.
	var width: int = maxi(1, int(image.get_width() * 0.82))
	var height: int = maxi(1, int(image.get_height() * 0.72))
	var x: int = (image.get_width() - width) / 2
	var y: int = int(image.get_height() * 0.12)
	var crop: Image = image.get_region(Rect2i(x, y, width, height))
	return ImageTexture.create_from_image(crop)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.025, 0.018, 0.035, 0.98))
	label.add_theme_constant_override("outline_size", 6)
	label.modulate.a = 0.0
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
