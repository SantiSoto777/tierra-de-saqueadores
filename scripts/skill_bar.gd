extends Control
## Barra de habilidades (abajo a la derecha): K, L, O, P segun el nivel de la
## espada, con su enfriamiento. Con Excalibur en la mano muestra el Juicio de
## Avalon y el tiempo que falta (5 minutos).

const SLOT: int = 50
const GAP: int = 6

var _slots: Array = []
var _player: Node = null
var _title: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	var w: float = 4 * SLOT + 3 * GAP
	offset_left = -w - 24
	offset_right = -24
	offset_top = -SLOT - 64
	offset_bottom = -64
	_title = _label("HABILIDADES", 12, Color(1, 0.9, 0.55))
	_title.position = Vector2(0, -20)
	_title.size = Vector2(w, 18)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	for i in range(4):
		var p := Panel.new()
		p.position = Vector2(i * (SLOT + GAP), 0)
		p.size = Vector2(SLOT, SLOT)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(p)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.6)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(shade)
		var key := _label("", 18, Color.WHITE)
		key.position = Vector2(0, 6)
		key.size = Vector2(SLOT, 22)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(key)
		var info := _label("", 11, Color(0.85, 0.9, 1))
		info.position = Vector2(0, 28)
		info.size = Vector2(SLOT, 16)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(info)
		_slots.append({"panel": p, "shade": shade, "key": key, "info": info})


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.12))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _style(color: Color, locked: bool, ready: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.08, 0.2, 0.9) if locked else Color(color.r * 0.35, color.g * 0.35, color.b * 0.45, 0.95)
	s.set_corner_radius_all(9)
	s.set_border_width_all(3 if ready and not locked else 2)
	s.border_color = Color(0.3, 0.3, 0.4, 0.8) if locked else (color if ready else Color(color, 0.5))
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	return s


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null or not _player.has_method("skill_state"):
			visible = false
			return
	visible = true
	var st: Array = _player.call("skill_state")
	var excal: bool = not st.is_empty() and bool(st[0].get("excalibur", false))
	_title.text = "EXCALIBUR" if excal else "HABILIDADES"
	for i in range(4):
		var s: Dictionary = _slots[i]
		var p: Panel = s["panel"]
		if i >= st.size():
			p.visible = false
			continue
		p.visible = true
		var d: Dictionary = st[i]
		var cd: float = float(d["cd"])
		var locked: bool = bool(d["locked"])
		var ready: bool = cd <= 0.0
		p.add_theme_stylebox_override("panel", _style(d["color"], locked, ready))
		(s["key"] as Label).text = String(d["key"])
		(s["key"] as Label).modulate = Color(1, 1, 1, 0.35) if locked else Color.WHITE
		var info: Label = s["info"]
		var shade: ColorRect = s["shade"]
		if locked:
			info.text = "bloq."
			shade.visible = false
		elif ready:
			info.text = "listo"
			shade.visible = false
		else:
			info.text = ("%d:%02d" % [int(cd) / 60, int(cd) % 60]) if cd >= 60.0 else "%.1f" % cd
			shade.visible = true
			var k: float = clampf(cd / maxf(float(d["total"]), 0.01), 0.0, 1.0)
			shade.position = Vector2(0, SLOT * (1.0 - k))
			shade.size = Vector2(SLOT, SLOT * k)
		p.tooltip_text = String(d["name"])
