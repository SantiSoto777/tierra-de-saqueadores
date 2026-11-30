extends CanvasLayer
## Mochila (tecla I o Tab): 16 casillas con materiales, objetos de mision y
## accesorios; dos ranuras de equipo (amuleto y anillo) y resumen de
## estadisticas. Clic o Enter sobre un amuleto/anillo para equiparlo o quitarlo.
## Pausa el juego mientras esta abierta.

const UiKit = preload("res://scripts/ui_kit.gd")
const CELLS: int = 16
const CELL: int = 58

var _partida: Node = null
var _panel: NinePatchRect = null
var _cells: Array = []
var _equip: Dictionary = {}
var _desc: Label = null
var _stats: Label = null
var _bar_cells: Array = []
var _off_cell: Button = null
## Casilla con el foco: ["bag", i] o ["bar", i].
var _focus: Array = ["bag", 0]


static func toggle(tree: SceneTree) -> void:
	var cur: Node = tree.root.get_node_or_null("Mochila")
	if cur != null:
		cur.call("_close")
		return
	if tree.paused:
		return
	var m := CanvasLayer.new()
	m.name = "Mochila"
	m.set_script(load("res://scripts/inventory_menu.gd") as Script)
	tree.root.add_child(m)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_partida = get_node_or_null("/root/Partida")
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_panel = UiKit.panel(Vector2(720, 560))
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = Vector2(-360, -262)
	_panel.pivot_offset = Vector2(360, 280)
	add_child(_panel)
	var title: TextureRect = UiKit.title_bar("MOCHILA", Vector2(320, 86), 32, "titles/titleBar3.png")
	title.position = Vector2(200, -42)
	_panel.add_child(title)

	# Equipo.
	var eq_title: Label = UiKit.label("EQUIPO", 18, Color(1, 0.9, 0.5), 5)
	eq_title.position = Vector2(30, 56)
	eq_title.size = Vector2(150, 26)
	_panel.add_child(eq_title)
	var y: int = 90
	for slot in ["amulet", "ring"]:
		var b: Button = _cell_button()
		b.position = Vector2(40, y)
		b.pressed.connect(_on_equip_slot.bind(slot))
		b.focus_entered.connect(_show_desc.bind("", slot))
		_panel.add_child(b)
		var l: Label = UiKit.label(String(_partida.EQUIP_SLOTS[slot]) if _partida != null else slot, 15,
			Color.WHITE, 4)
		l.position = Vector2(108, y + 18)
		l.size = Vector2(90, 22)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_panel.add_child(l)
		_equip[slot] = b
		y += 74
	# Otra mano.
	_off_cell = _cell_button()
	_off_cell.position = Vector2(40, y)
	_off_cell.pressed.connect(_on_off_cell)
	_off_cell.focus_entered.connect(_on_off_focus)
	_panel.add_child(_off_cell)
	var ol: Label = UiKit.label("Otra mano", 15, Color(1, 0.8, 0.55), 4)
	ol.position = Vector2(108, y + 18)
	ol.size = Vector2(110, 22)
	ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_panel.add_child(ol)
	y += 74
	_stats = UiKit.label("", 14, Color(0.9, 0.95, 1), 4)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stats.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_stats.position = Vector2(30, y - 4)
	_stats.size = Vector2(200, 150)
	_panel.add_child(_stats)

	# Casillas.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.position = Vector2(250, 60)
	_panel.add_child(grid)
	for i in range(CELLS):
		var c: Button = _cell_button()
		c.pressed.connect(_on_cell.bind(i))
		c.focus_entered.connect(_on_cell_focus.bind(i))
		grid.add_child(c)
		_cells.append(c)
	# Fila con la barra de objetos (1-6).
	var bar_title: Label = UiKit.label("BARRA (1-6)", 16, Color(1, 0.9, 0.5), 5)
	bar_title.position = Vector2(250, 340)
	bar_title.size = Vector2(200, 24)
	bar_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_panel.add_child(bar_title)
	for j in range(6):
		var bb: Button = _cell_button()
		bb.position = Vector2(250 + j * 68, 368)
		bb.pressed.connect(_on_bar_cell.bind(j))
		bb.focus_entered.connect(_on_bar_focus.bind(j))
		_panel.add_child(bb)
		_bar_cells.append(bb)
	_desc = UiKit.label("", 15, Color.WHITE, 4)
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.position = Vector2(530, 60)
	_desc.size = Vector2(170, 280)
	_panel.add_child(_desc)
	var hint: Label = UiKit.label("Enter: equipar / mover    F: a la otra mano    G: soltar    I / Tab / ESC: cerrar", 13,
		Color(0.85, 0.9, 1), 3)
	hint.position = Vector2(20, 510)
	hint.size = Vector2(680, 22)
	_panel.add_child(hint)

	_refresh()
	_panel.scale = Vector2(0.85, 0.85)
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_panel, "scale", Vector2.ONE, 0.22)
	UiKit.sfx(self, "open")
	(_cells[0] as Control).grab_focus()


func _cell_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(CELL, CELL)
	b.size = Vector2(CELL, CELL)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 38)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 13)
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for st in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.1, 0.1, 0.28, 0.92) if st == "normal" else Color(0.2, 0.2, 0.45, 0.95)
		s.set_corner_radius_all(10)
		s.set_border_width_all(3 if st == "focus" else 2)
		s.border_color = Color(1, 0.82, 0.2) if st == "focus" else Color(0.35, 0.55, 1.0, 0.8)
		if st == "focus":
			s.bg_color = Color(0, 0, 0, 0)
		b.add_theme_stylebox_override(st, s)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_I or event.keycode == KEY_TAB or event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close()
		elif event.keycode == KEY_G:
			get_viewport().set_input_as_handled()
			_drop_focused()
		elif event.keycode == KEY_F:
			get_viewport().set_input_as_handled()
			_to_offhand_focused()


func _items() -> Array:
	return _partida.call("bag_items") if _partida != null else []


func _refresh() -> void:
	if _partida == null:
		return
	var items: Array = _items()
	for i in range(CELLS):
		var b: Button = _cells[i]
		if i < items.size():
			var id: String = items[i]
			b.icon = _partida.call("icon", id)
			var n: int = int(_partida.call("count_item", id))
			b.text = str(n) if n > 1 else ""
			var on: bool = _partida.equipped.values().has(id)
			b.modulate = Color(1, 1, 1) if not on else Color(1.25, 1.15, 0.7)
		else:
			b.icon = null
			b.text = ""
			b.modulate = Color(1, 1, 1)
	for j in range(_bar_cells.size()):
		var bs: Dictionary = _partida.slots[j]
		var bb: Button = _bar_cells[j]
		bb.icon = null if bs.is_empty() else _partida.call("icon", String(bs["id"]))
		bb.text = "" if bs.is_empty() or int(bs["count"]) <= 1 else str(bs["count"])
	var off: Dictionary = _partida.offhand
	_off_cell.icon = null if off.is_empty() else _partida.call("icon", String(off["id"]))
	_off_cell.text = "" if off.is_empty() or int(off["count"]) <= 1 else str(off["count"])
	for slot in _equip.keys():
		var e: Button = _equip[slot]
		var id2: String = String(_partida.equipped.get(slot, ""))
		e.icon = _partida.call("icon", id2) if id2 != "" else null
	# Resumen de estadisticas.
	var player: Node = get_tree().get_first_node_in_group("player")
	var dmg: int = int(player.call("current_damage")) if player != null else 0
	var armor: Dictionary = _partida.call("armor")
	var defense: float = 1.0 - (1.0 - float(armor["defense"])) * (1.0 - float(_partida.call("stat", "defense")))
	var spd: float = float(player.call("speed_multiplier")) if player != null else 1.0
	_stats.text = "Vida maxima: %d\nDanio: %d\nDefensa: %d%%\nVelocidad: %d%%\nRes. fuego: %d%%\nRes. veneno: %d%%\nRegeneracion: %.0f/s" % [
		int(player.get("max_health")) if player != null else 100, dmg, int(round(defense * 100)), int(round(spd * 100)),
		int(_partida.call("stat", "fire_res") * 100), int(_partida.call("stat", "poison_res") * 100),
		float(_partida.call("stat", "regen"))]


func _show_desc(id: String, slot: String = "") -> void:
	if _partida == null:
		return
	if id == "" and slot != "":
		id = String(_partida.equipped.get(slot, ""))
		if id == "":
			_desc.text = "%s vacio.\nEquipa uno desde las casillas." % _partida.EQUIP_SLOTS[slot]
			return
	if id == "":
		_desc.text = ""
		return
	var info: Dictionary = _partida.call("item_info", id)
	var extra: String = ""
	if _partida.call("is_equippable", id):
		extra = "\n\n[Enter] " + ("quitar" if _partida.equipped.values().has(id) else "equipar")
	elif not _partida.call("_goes_to_bag", id):
		extra = "\n\n[Enter] pasar a la barra\n[F] a la otra mano"
	extra += "\n[G] soltar"
	_desc.text = "%s\n\n%s%s" % [info.get("name", id), info.get("desc", ""), extra]


func _on_cell_focus(i: int) -> void:
	_focus = ["bag", i]
	var items: Array = _items()
	_show_desc(items[i] if i < items.size() else "")


func _on_cell(i: int) -> void:
	var items: Array = _items()
	if i >= items.size():
		return
	var id: String = items[i]
	if not _partida.call("is_equippable", id):
		# Armas, herramientas y consumibles: pasan a la barra.
		if _partida.call("take_to_bar", id):
			UiKit.sfx(self, "click")
		else:
			UiKit.sfx(self, "back")
		_refresh()
		_on_cell_focus(i)
		return
	_partida.call("toggle_equip", id)
	UiKit.sfx(self, "start")
	_refresh()
	_show_desc(id)


func _on_equip_slot(slot: String) -> void:
	var id: String = String(_partida.equipped.get(slot, ""))
	if id == "":
		return
	_partida.call("toggle_equip", id)
	UiKit.sfx(self, "back")
	_refresh()
	_show_desc("", slot)


func _close() -> void:
	UiKit.sfx(self, "back")
	get_tree().paused = false
	queue_free()


func _on_bar_focus(j: int) -> void:
	_focus = ["bar", j]
	var s: Dictionary = _partida.slots[j]
	if s.is_empty():
		_desc.text = "Ranura %d vacia." % (j + 1)
		return
	var info: Dictionary = _partida.call("item_info", String(s["id"]))
	_desc.text = "%s\n\n%s\n\n[Enter] guardar en la mochila\n[F] pasar a la otra mano\n[G] soltar" % [info.get("name", ""), info.get("desc", "")]


func _on_bar_cell(j: int) -> void:
	if _partida.call("store_slot", j):
		UiKit.sfx(self, "click")
	_refresh()
	_on_bar_focus(j)


## G: suelta una unidad de la casilla con el foco junto al jugador.
func _drop_focused() -> void:
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player == null or _focus[0] == "off":
		return
	var id: String = ""
	var ok: bool = false
	if _focus[0] == "bar":
		var s: Dictionary = _partida.slots[int(_focus[1])]
		if s.is_empty():
			return
		id = s["id"]
		ok = _partida.call("drop_one", id, int(_focus[1]))
	else:
		var items: Array = _items()
		if int(_focus[1]) >= items.size():
			return
		id = items[int(_focus[1])]
		ok = _partida.call("drop_one", id, -1)
	if ok:
		_partida.call("spawn_dropped", id, player)
		UiKit.sfx(self, "back")
	_refresh()
	if _focus[0] == "bar":
		_on_bar_focus(int(_focus[1]))
	else:
		_on_cell_focus(int(_focus[1]))

# ---------------------------------------------------------------- otra mano

func _on_off_focus() -> void:
	_focus = ["off", 0]
	var off: Dictionary = _partida.call("offhand_item")
	if off.is_empty():
		_desc.text = "Otra mano vacia.\n\nPon aqui un escudo, pociones, el baculo, la antorcha o bombas con [F] desde la mochila o la barra.\n\nEn el juego: clic derecho o F para usarla, X para cambiarla con la mano."
		return
	_desc.text = "%s\n\n%s\n\n[Enter] guardar en la mochila" % [off.get("name", ""), off.get("desc", "")]


func _on_off_cell() -> void:
	if _partida.call("store_offhand"):
		UiKit.sfx(self, "click")
	_refresh()
	_on_off_focus()


## F: la casilla con el foco pasa a la otra mano.
func _to_offhand_focused() -> void:
	var ok: bool = false
	if _focus[0] == "bar":
		var j: int = int(_focus[1])
		if not _partida.slots[j].is_empty():
			var prev: int = int(_partida.selected)
			_partida.selected = j
			_partida.call("swap_offhand")
			_partida.call("select", prev)
			ok = true
	elif _focus[0] == "bag":
		var items: Array = _items()
		var i: int = int(_focus[1])
		if i < items.size():
			ok = bool(_partida.call("take_to_offhand", String(items[i])))
	UiKit.sfx(self, "click" if ok else "back")
	_refresh()
	if _focus[0] == "bar":
		_on_bar_focus(int(_focus[1]))
	elif _focus[0] == "bag":
		_on_cell_focus(int(_focus[1]))
