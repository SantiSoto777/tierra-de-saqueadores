extends CanvasLayer
## Interfaz con el estilo del pack Game-UI (BlueStyle): panel de estado (vida,
## monedas, especial y bolsa), panel de misiones, minimapa enmarcado con el
## nombre de la zona, barra de objetos y ayuda de controles.

const UI: String = "res://assets/Game - UI - Assets/BlueStyle_gui/BlueStyle_gui UPDATE/"
const UiKit = preload("res://scripts/ui_kit.gd")
const ZONES: Dictionary = {
	"Castillo": "Castillo del rey", "Exterior": "Aldea del bosque",
	"Desierto": "Desierto de las cupulas", "Mundo": "Mazmorra", "Dungeon": "Mazmorra",
}

@onready var hp_bar: ProgressBar = $Panel/HPBar
@onready var hp_label: Label = $Panel/HPLabel
@onready var quest_label: Label = $Panel/QuestLabel
@onready var hint_label: Label = $HintLabel
@onready var special_label: Label = $Panel/SpecialLabel
@onready var coins_label: Label = $Panel/CoinsLabel

var _player: Node2D = null
var _quest_manager: Node = null
var _bag_label: Label = null

# Piezas nuevas.
var _status: NinePatchRect = null
var _hp_fill: TextureProgressBar = null
var _hp_lag: TextureProgressBar = null
var _hp_text: Label = null
var _coin_text: Label = null
var _special_text: Label = null
var _quest_panel: NinePatchRect = null
var _quest_text: Label = null
var _lag_tween: Tween = null


func _ready() -> void:
	add_to_group("hud")
	_player = get_tree().get_first_node_in_group("player")
	_quest_manager = get_tree().get_first_node_in_group("quest_manager")
	# El panel antiguo y la barra del addon se sustituyen por el estilo nuevo.
	$Panel.visible = false
	hint_label.visible = false
	_build_status()
	_build_quests()
	_build_hint()
	call_deferred("_style_minimap")

	if _player != null and _player.has_signal("health_changed"):
		_player.health_changed.connect(_on_health_changed)
	if _player != null and _player.has_signal("special_cooldown_changed"):
		_player.special_cooldown_changed.connect(_on_special_cooldown)
	if _player != null and _player.has_signal("coins_changed"):
		_player.coins_changed.connect(_on_coins_changed)
	if _quest_manager != null:
		_quest_manager.quest_started.connect(_on_quest_started)
		_quest_manager.quest_progress.connect(_on_quest_progress)
		_quest_manager.quest_completed.connect(_on_quest_completed)
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null:
		partida.inventory_changed.connect(_refresh_bag)

	_refresh_quests()
	_refresh_bag()
	_on_special_cooldown(0.0, 1.0)
	if _player != null:
		_on_health_changed(_player.health, _player.max_health)
		_on_coins_changed(int(_player.coins), 0)

	var guide := Control.new()
	guide.name = "GuiaMisiones"
	guide.set_script(load("res://scripts/quest_guide.gd") as Script)
	add_child(guide)
	var bar := Control.new()
	bar.name = "Hotbar"
	bar.set_script(load("res://scripts/hotbar.gd") as Script)
	add_child(bar)
	var skills := Control.new()
	skills.name = "Habilidades"
	skills.set_script(load("res://scripts/skill_bar.gd") as Script)
	add_child(skills)


# ---------------------------------------------------------------- construccion

func _window(size: Vector2) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = load(UI + "sign in window/window.png") as Texture2D
	p.patch_margin_left = 20
	p.patch_margin_right = 20
	p.patch_margin_top = 20
	p.patch_margin_bottom = 20
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _text(size: int, color: Color = Color.WHITE, outline: int = 5) -> Label:
	var l: Label = UiKit.label("", size, color, outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _icon(path: String, pos: Vector2, size: Vector2, tint: Color = Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path) as Texture2D
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.position = pos
	r.size = size
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _bar(tint: Color) -> TextureProgressBar:
	var b := TextureProgressBar.new()
	# Fondo oscuro del pack y relleno blanco (el tinte le da el color).
	b.texture_under = load(UI + "settings/el_3.png") as Texture2D
	b.texture_progress = load(UI + "settings/el_4.png") as Texture2D
	b.nine_patch_stretch = true
	b.stretch_margin_left = 10
	b.stretch_margin_right = 10
	b.stretch_margin_top = 6
	b.stretch_margin_bottom = 6
	b.tint_progress = tint
	b.max_value = 100
	b.value = 100
	b.step = 0.1
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _build_status() -> void:
	_status = _window(Vector2(330, 132))
	_status.position = Vector2(12, 12)
	add_child(_status)
	# Vida: corazon + barra con "retraso" amarillo al recibir dano.
	var heart := TextureRect.new()
	heart.texture = _heart_texture()
	heart.position = Vector2(16, 17)
	heart.size = Vector2(30, 27)
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_child(heart)
	var beat := create_tween().set_loops()
	heart.pivot_offset = Vector2(15, 13)
	beat.tween_property(heart, "scale", Vector2(1.12, 1.12), 0.15)
	beat.tween_property(heart, "scale", Vector2.ONE, 0.25)
	beat.tween_interval(0.9)
	_hp_lag = _bar(Color(1, 0.85, 0.35))
	_hp_lag.position = Vector2(52, 19)
	_hp_lag.size = Vector2(260, 24)
	_status.add_child(_hp_lag)
	_hp_lag.texture_progress_offset = Vector2(0, 0)
	_hp_fill = _bar(Color(1, 0.25, 0.3))
	_hp_fill.texture_under = null
	_hp_fill.position = _hp_lag.position
	_hp_fill.size = _hp_lag.size
	# El relleno blanco es mas fino que el fondo: se centra dentro.
	for b in [_hp_lag, _hp_fill]:
		var bar: TextureProgressBar = b
		bar.texture_progress_offset = Vector2(0, 0)
	_status.add_child(_hp_fill)
	_hp_text = _text(15)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.position = _hp_lag.position + Vector2(0, -1)
	_hp_text.size = _hp_lag.size
	_status.add_child(_hp_text)
	# Monedas y ataque especial.
	var coin := TextureRect.new()
	coin.texture = _coin_texture()
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.position = Vector2(18, 54)
	coin.size = Vector2(26, 26)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_child(coin)
	_coin_text = _text(18, Color(1, 0.87, 0.3))
	_coin_text.position = Vector2(52, 54)
	_coin_text.size = Vector2(110, 26)
	_coin_text.pivot_offset = Vector2(20, 13)
	_status.add_child(_coin_text)
	_status.add_child(_icon(UI + "icons/Union-7.png", Vector2(170, 56), Vector2(22, 22), Color(0.5, 0.95, 1)))
	_special_text = _text(14, Color(0.7, 0.95, 1))
	_special_text.position = Vector2(198, 56)
	_special_text.size = Vector2(120, 24)
	_status.add_child(_special_text)
	# Bolsa de materiales.
	_bag_label = _text(13, Color(0.88, 0.92, 1), 4)
	_bag_label.position = Vector2(18, 88)
	_bag_label.size = Vector2(300, 36)
	_bag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_child(_bag_label)


func _build_quests() -> void:
	_quest_panel = _window(Vector2(292, 108))
	_quest_panel.position = Vector2(12, 158)
	# Afecta solo al fondo NinePatch, dejando títulos y letras opacos.
	_quest_panel.self_modulate = Color(1.0, 1.0, 1.0, 0.55)
	add_child(_quest_panel)
	var title: TextureRect = UiKit.title_bar("MISIONES", Vector2(150, 34), 16, "titles/titleBar3.png")
	title.position = Vector2(70, -9)
	_quest_panel.add_child(title)
	_quest_text = _text(12, Color.WHITE, 4)
	_quest_text.position = Vector2(15, 29)
	_quest_text.size = Vector2(262, 70)
	_quest_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_quest_text.clip_text = true
	_quest_panel.add_child(_quest_text)


## Corazon rojo con borde oscuro y brillo.
func _heart_texture() -> Texture2D:
	var w: int = 30
	var h: int = 27
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var px: float = (x + 0.5 - w * 0.5) / (w * 0.5) * 1.2
			var py: float = -((y + 0.5) / h * 2.4 - 1.25)
			var v: float = pow(px * px + py * py - 1.0, 3.0) - px * px * py * py * py
			if v <= 0.0:
				var col := Color(0.92, 0.12, 0.2)
				if v > -0.06:
					col = Color(0.35, 0.02, 0.06)
				elif x < w * 0.45 and y < h * 0.4:
					col = Color(1, 0.55, 0.6)
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


## Moneda dorada dibujada (el pack no trae icono de moneda).
func _coin_texture() -> Texture2D:
	var n: int = 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(11.5, 11.5)
	for y in range(n):
		for x in range(n):
			var d: float = Vector2(x, y).distance_to(c)
			if d > 11.0:
				continue
			var col := Color(1.0, 0.8, 0.2)
			if d > 9.0:
				col = Color(0.75, 0.5, 0.08)
			elif d < 6.5 and d > 5.0:
				col = Color(0.85, 0.6, 0.1)
			if x + y < 14 and d < 9.0:
				col = col.lightened(0.3)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


## Ayuda de controles arriba en el centro; se desvanece tras unos segundos.
func _build_hint() -> void:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.3, 0.75)
	sb.set_corner_radius_all(12)
	sb.border_color = Color(0.4, 0.6, 1, 0.8)
	sb.set_border_width_all(2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	box.add_theme_stylebox_override("panel", sb)
	var l: Label = _text(13, Color(0.9, 0.95, 1), 3)
	l.text = "WASD mover  ·  Shift correr  ·  Espacio/clic usar mano  ·  Clic der./F otra mano  ·  X cambiar  ·  K L O P habilidades  ·  E hablar  ·  1-6 barra  ·  I mochila  ·  H pista  ·  ESC pausa"
	box.add_child(l)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_top = -164
	box.offset_bottom = -136
	box.offset_left = -360
	box.offset_right = 360
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t := create_tween()
	t.tween_interval(9.0)
	t.tween_property(box, "modulate:a", 0.0, 1.5)


## Minimapa: marco de ventana del pack, cinta con el nombre de la zona.
func _style_minimap() -> void:
	var mm: Control = get_node_or_null("MiniMap") as Control
	if mm == null:
		return
	_clamp_minimap(mm)
	for c in mm.get_children():
		if c is NinePatchRect or c is Line2D:
			c.visible = false
	var rect := Rect2(mm.position, mm.size)
	if rect.size.x < 10:
		rect.size = Vector2(256, 160)
	var frame: NinePatchRect = _window(rect.size + Vector2(24, 24))
	frame.anchor_left = 1.0
	frame.anchor_right = 1.0
	frame.offset_left = mm.offset_left - 12
	frame.offset_right = mm.offset_right + 12
	frame.offset_top = mm.offset_top - 12
	frame.offset_bottom = mm.offset_bottom + 12
	add_child(frame)
	move_child(frame, mm.get_index())
	# Borde fino encima del mapa.
	var border := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(0.45, 0.7, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	border.add_theme_stylebox_override("panel", sb)
	border.anchor_left = 1.0
	border.anchor_right = 1.0
	border.offset_left = mm.offset_left
	border.offset_right = mm.offset_right
	border.offset_top = mm.offset_top
	border.offset_bottom = mm.offset_bottom
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(border)
	# Nombre de la zona.
	var zone: String = ""
	if get_parent() != null:
		zone = ZONES.get(String(get_parent().name), String(get_parent().name))
	var tag: TextureRect = UiKit.title_bar(zone, Vector2(230, 40), 16, "titles/titleBar3.png")
	tag.anchor_left = 1.0
	tag.anchor_right = 1.0
	tag.offset_left = (mm.offset_left + mm.offset_right) * 0.5 - 115
	tag.offset_right = tag.offset_left + 230
	tag.offset_top = mm.offset_bottom + 2
	tag.offset_bottom = tag.offset_top + 40
	add_child(tag)


# ---------------------------------------------------------------- datos

func _on_health_changed(current: int, maximum: int) -> void:
	if _hp_fill == null:
		return
	var ratio: float = 100.0 * float(current) / float(maxi(maximum, 1))
	var dropped: bool = ratio < _hp_fill.value
	_hp_fill.value = ratio
	_hp_text.text = "%d / %d" % [current, maximum]
	if _lag_tween != null:
		_lag_tween.kill()
	if dropped:
		_lag_tween = create_tween()
		_lag_tween.tween_interval(0.35)
		_lag_tween.tween_property(_hp_lag, "value", ratio, 0.45)
		var shake := create_tween()
		shake.tween_property(_status, "position:x", 18.0, 0.04)
		shake.tween_property(_status, "position:x", 8.0, 0.05)
		shake.tween_property(_status, "position:x", 12.0, 0.04)
	else:
		_hp_lag.value = ratio
	# La barra se vuelve mas roja e intermitente con poca vida.
	_hp_fill.tint_progress = Color(1, 0.25, 0.3) if ratio > 30.0 else Color(1, 0.1, 0.1)


func _on_special_cooldown(remaining: float, _total: float) -> void:
	if _special_text == null:
		return
	_special_text.text = "HABILIDAD (K)" if remaining <= 0.0 else "%.1f s" % remaining
	_special_text.modulate = Color.WHITE if remaining <= 0.0 else Color(0.6, 0.6, 0.7)


func _on_coins_changed(total: int, gained: int) -> void:
	if _coin_text == null:
		return
	_coin_text.text = str(total)
	if gained <= 0:
		return
	var tween := create_tween()
	tween.tween_property(_coin_text, "scale", Vector2(1.3, 1.3), 0.1)
	tween.tween_property(_coin_text, "scale", Vector2.ONE, 0.18)


## Materiales de la bolsa (mineral, lingotes, carne...).
func _refresh_bag() -> void:
	var partida: Node = get_node_or_null("/root/Partida")
	if partida == null or _bag_label == null:
		return
	var parts: PackedStringArray = []
	for id in ["mineral", "lingote", "carne_cruda", "cascabel"]:
		var n: int = int(partida.call("count_item", id))
		if n > 0:
			parts.append("%s x%d" % [partida.ITEMS[id]["name"], n])
	_bag_label.text = "Bolsa: " + ("vacia" if parts.is_empty() else "   ".join(parts))


func _on_quest_started(_quest_id: StringName) -> void:
	_refresh_quests()


func _on_quest_progress(_quest_id: StringName, _current: int, _total: int) -> void:
	_refresh_quests()


func _on_quest_completed(_quest_id: StringName) -> void:
	_refresh_quests()


func _refresh_quests() -> void:
	if _quest_manager == null:
		_quest_manager = get_tree().get_first_node_in_group("quest_manager")
	var text: String = "Habla con los personajes para conseguir misiones"
	var lines: PackedStringArray = PackedStringArray()
	if _quest_manager != null and _quest_manager.has_method("get_summary_text"):
		lines = String(_quest_manager.get_summary_text()).split("\n", false)
		if not lines.is_empty():
			lines.remove_at(0)
	if not lines.is_empty():
		var active: PackedStringArray = PackedStringArray()
		var completed: PackedStringArray = PackedStringArray()
		for line in lines:
			if line.begins_with("✓"):
				completed.append(line)
			else:
				active.append(line)
		var visible_lines: PackedStringArray = PackedStringArray()
		if active.size() > 0:
			for i in range(mini(active.size(), 2)):
				visible_lines.append(active[i])
			var more_active: int = maxi(active.size() - 2, 0)
			if completed.size() > 0 or more_active > 0:
				var status: String = "✓ %d completadas" % completed.size()
				if more_active > 0:
					status += " · +%d activas" % more_active
				visible_lines.append(status)
		else:
			for i in range(mini(completed.size(), 2)):
				visible_lines.append(completed[i])
			if completed.size() > 2:
				visible_lines.append("✓ %d misiones completadas" % completed.size())
		text = "\n".join(visible_lines)
	if _quest_text == null:
		return
	_quest_text.text = text


## La camara del minimapa no sale del mapa (sin franjas grises fuera de el):
## limites = tamano del mapa y, si hace falta, mas zoom para que la vista
## quepa dentro.
func _clamp_minimap(mm: Control) -> void:
	var cam: Camera2D = mm.get("camera_2d") as Camera2D
	var scene: Node = get_parent()
	if cam == null or scene == null:
		return
	var size := Vector2.ZERO
	if scene.get("map_width_tiles") != null:
		var t: float = float(scene.get("tile_size"))
		size = Vector2(float(scene.get("map_width_tiles")) * t, float(scene.get("map_height_tiles")) * t)
	elif scene.get_script() != null and scene.get_script().get_script_constant_map().has("MAP_W"):
		var c: Dictionary = scene.get_script().get_script_constant_map()
		size = Vector2(float(c["MAP_W"]) * float(c["TILE"]), float(c["MAP_H"]) * float(c["TILE"]))
		# Mazmorra: zoom lejano para ver salas y pasillos, no solo el suelo.
		mm.set("zoom", 0.11)
	if size == Vector2.ZERO:
		return
	var view: Vector2 = Vector2(mm.get("window_size"))
	var need: float = maxf(view.x / size.x, view.y / size.y)
	if float(mm.get("zoom")) < need:
		mm.set("zoom", need)
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(size.x)
	cam.limit_bottom = int(size.y)
	cam.limit_smoothed = false
	cam.position_smoothing_enabled = false
