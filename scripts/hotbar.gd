extends Control
## Barra de objetos (6 ranuras) abajo en el centro. Teclas 1-6 o rueda del
## raton para equipar, Q para usar consumibles. Lee el estado de Partida.

const UI: String = "res://assets/Game - UI - Assets/BlueStyle_gui/BlueStyle_gui UPDATE/"
const SLOT: int = 58
const GAP: int = 8

var _slots: Array = []
var _icons: Array = []
var _counts: Array = []
var _name_label: Label = null
var _partida: Node = null
var _name_tween: Tween = null
## Ranura de la otra mano (clic derecho / F).
var _off_slot: Panel = null
var _off_icon: TextureRect = null
var _off_count: Label = null
const OFF_GAP: int = 22


func _ready() -> void:
	_partida = get_node_or_null("/root/Partida")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var total: int = 7 * SLOT + 5 * GAP + OFF_GAP
	var w: float = total + 24
	var h: float = SLOT + 24
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -w * 0.5
	offset_right = w * 0.5
	offset_top = -h - 40
	offset_bottom = -40

	var back := NinePatchRect.new()
	back.texture = load(UI + "sign in window/window.png") as Texture2D
	back.patch_margin_left = 20
	back.patch_margin_right = 20
	back.patch_margin_top = 20
	back.patch_margin_bottom = 20
	back.size = size
	back.modulate = Color(1, 1, 1, 0.92)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)

	for i in range(6):
		var slot := Panel.new()
		slot.position = Vector2(12 + i * (SLOT + GAP), 12)
		slot.size = Vector2(SLOT, SLOT)
		slot.pivot_offset = slot.size * 0.5
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(slot)
		_slots.append(slot)
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(9, 9)
		icon.size = Vector2(SLOT - 18, SLOT - 18)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		_icons.append(icon)
		var key := _label(str(i + 1), 13)
		key.position = Vector2(4, 1)
		slot.add_child(key)
		var count := _label("", 14)
		count.position = Vector2(SLOT - 26, SLOT - 22)
		count.size = Vector2(22, 20)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slot.add_child(count)
		_counts.append(count)

	# Otra mano, separada a la derecha.
	_off_slot = Panel.new()
	_off_slot.position = Vector2(12 + 6 * (SLOT + GAP) - GAP + OFF_GAP, 12)
	_off_slot.size = Vector2(SLOT, SLOT)
	_off_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_off_slot)
	_off_icon = TextureRect.new()
	_off_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_off_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_off_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_off_icon.position = Vector2(9, 9)
	_off_icon.size = Vector2(SLOT - 18, SLOT - 18)
	_off_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_off_slot.add_child(_off_icon)
	var fk := _label("F", 13)
	fk.position = Vector2(4, 1)
	_off_slot.add_child(fk)
	_off_count = _label("", 14)
	_off_count.position = Vector2(SLOT - 26, SLOT - 22)
	_off_count.size = Vector2(22, 20)
	_off_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_off_slot.add_child(_off_count)
	var cap := _label("OTRA MANO  (X cambia)", 11)
	cap.position = Vector2(_off_slot.position.x - 30, SLOT + 10)
	cap.size = Vector2(SLOT + 60, 16)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(cap)

	_name_label = _label("", 18)
	_name_label.position = Vector2(0, -30)
	_name_label.size = Vector2(size.x, 26)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.modulate.a = 0.0
	add_child(_name_label)

	if _partida != null:
		_partida.inventory_changed.connect(_refresh)
		_partida.selected_changed.connect(_on_selected)
	_refresh()


func _exit_tree() -> void:
	if _partida != null:
		if _partida.inventory_changed.is_connected(_refresh):
			_partida.inventory_changed.disconnect(_refresh)
		if _partida.selected_changed.is_connected(_on_selected):
			_partida.selected_changed.disconnect(_on_selected)


func _label(text: String, font: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.12))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _style(selected: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.1, 0.1, 0.28, 0.9) if not selected else Color(0.22, 0.2, 0.45, 0.95)
	s.set_corner_radius_all(10)
	s.set_border_width_all(3 if selected else 2)
	s.border_color = Color(1, 0.82, 0.2) if selected else Color(0.35, 0.55, 1.0, 0.8)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	return s


func _refresh() -> void:
	if _partida == null:
		return
	for i in range(6):
		var s: Dictionary = _partida.slots[i]
		var sel: bool = i == int(_partida.selected)
		(_slots[i] as Panel).add_theme_stylebox_override("panel", _style(sel))
		(_slots[i] as Panel).scale = Vector2(1.1, 1.1) if sel else Vector2.ONE
		if s.is_empty():
			_icons[i].texture = null
			_counts[i].text = ""
		else:
			_icons[i].texture = _partida.call("icon", String(s["id"]))
			_icons[i].modulate = _partida.call("item_info", String(s["id"])).get("tint", Color.WHITE)
			_counts[i].text = str(s["count"]) if int(s["count"]) > 1 else ""
	var off: Dictionary = _partida.offhand
	_off_slot.add_theme_stylebox_override("panel", _off_style())
	if off.is_empty():
		_off_icon.texture = null
		_off_count.text = ""
	else:
		_off_icon.texture = _partida.call("icon", String(off["id"]))
		_off_count.text = str(off["count"]) if int(off["count"]) > 1 else ""


func _off_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.2, 0.12, 0.1, 0.92)
	s.set_corner_radius_all(10)
	s.set_border_width_all(2)
	s.border_color = Color(0.95, 0.6, 0.3, 0.9)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	return s


func _on_selected(_index: int) -> void:
	_refresh()
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "hover")
	var it: Dictionary = _partida.call("selected_item")
	_name_label.text = "Manos vacias" if it.is_empty() else "%s  -  %s" % [it["name"], it["desc"]]
	if _name_tween != null:
		_name_tween.kill()
	_name_label.modulate.a = 1.0
	_name_tween = create_tween()
	_name_tween.tween_interval(1.6)
	_name_tween.tween_property(_name_label, "modulate:a", 0.0, 0.5)
