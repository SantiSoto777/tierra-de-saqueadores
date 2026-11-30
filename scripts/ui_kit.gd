extends RefCounted
## Piezas de interfaz con el pack Game-UI (BlueStyle): botones, paneles,
## titulos, deslizadores e interruptores, con animaciones y sonidos.

const UI: String = "res://assets/Game - UI - Assets/BlueStyle_gui/BlueStyle_gui UPDATE/"
const TEXT_COLOR := Color(1, 1, 1)
const OUTLINE := Color(0.08, 0.06, 0.16)

const BUTTONS: Dictionary = {
	"green": "buttons/green.png", "yellow": "buttons/yellow.png", "red": "buttons/red.png",
	"green_small": "buttons/green small.png", "yellow_small": "buttons/yellow small.png",
	"red_small": "buttons/red small.png",
}


static func tex(rel: String) -> Texture2D:
	return load(UI + rel) as Texture2D


static func sfx(node: Node, kind: String) -> void:
	var a: Node = node.get_node_or_null("/root/Ajustes")
	if a != null:
		a.call("play_sfx", kind)


static func label(text: String, size: int, color: Color = TEXT_COLOR, outline: int = 8) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_offset_x", 0)
	return l


## Boton con textura del pack, texto encima, crece al pasar el raton o con el
## foco del teclado y suena al pulsar.
static func button(text: String, style: String, size: Vector2 = Vector2(260, 76),
		font: int = 30) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = tex(String(BUTTONS.get(style, BUTTONS["green"])))
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var l: Label = label(text, font)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_bottom = -6
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	var grow := func(on: bool) -> void:
		var t := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(b, "scale", Vector2(1.08, 1.08) if on else Vector2.ONE, 0.15)
		b.modulate = Color(1.12, 1.12, 1.12) if on else Color(1, 1, 1)
	b.mouse_entered.connect(func() -> void:
		b.grab_focus())
	b.focus_entered.connect(func() -> void:
		grow.call(true)
		sfx(b, "hover"))
	b.focus_exited.connect(func() -> void: grow.call(false))
	b.mouse_exited.connect(func() -> void:
		if not b.has_focus():
			grow.call(false))
	b.button_down.connect(func() -> void:
		var t2 := b.create_tween()
		t2.tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
	b.button_up.connect(func() -> void:
		var t3 := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t3.tween_property(b, "scale", Vector2(1.08, 1.08), 0.15))
	return b


## Panel de ventana azul (sign in window/window.png) estirado como nine-patch.
static func panel(size: Vector2) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = tex("sign in window/window.png")
	p.patch_margin_left = 24
	p.patch_margin_right = 24
	p.patch_margin_top = 24
	p.patch_margin_bottom = 24
	p.custom_minimum_size = size
	p.size = size
	return p


## Cinta de titulo (titles/titleBar2.png) con texto.
static func title_bar(text: String, size: Vector2, font: int, style: String = "titles/titleBar2.png") -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(style)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.custom_minimum_size = size
	r.size = size
	var l: Label = label(text, font)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_top = 4
	r.add_child(l)
	return r


## Deslizador 0..1 con barra del pack (st_back / st_full) y tirador verde.
static func slider(value: float, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(220, 40)
	s.focus_mode = Control.FOCUS_ALL
	var back := StyleBoxTexture.new()
	back.texture = tex("settings/st_back.png")
	back.texture_margin_left = 16
	back.texture_margin_right = 16
	back.content_margin_top = 12
	back.content_margin_bottom = 12
	var full := StyleBoxTexture.new()
	full.texture = tex("settings/st_full.png")
	full.texture_margin_left = 16
	full.texture_margin_right = 16
	full.content_margin_top = 12
	full.content_margin_bottom = 12
	s.add_theme_stylebox_override("slider", back)
	s.add_theme_stylebox_override("grabber_area", full)
	s.add_theme_stylebox_override("grabber_area_highlight", full)
	var grab: Texture2D = _scaled(tex("settings/el_9.png"), Vector2i(30, 30))
	s.add_theme_icon_override("grabber", grab)
	s.add_theme_icon_override("grabber_highlight", grab)
	s.value_changed.connect(func(v: float) -> void:
		on_change.call(v)
		sfx(s, "hover"))
	return s


## Interruptor: pastilla oscura (apagado) / verde (encendido).
static func toggle(on: bool, on_change: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.toggle_mode = true
	b.button_pressed = on
	b.texture_normal = tex("settings/el_12.png")
	b.texture_pressed = tex("settings/el_13.png")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(74, 50)
	b.focus_mode = Control.FOCUS_ALL
	b.toggled.connect(func(p: bool) -> void:
		on_change.call(p)
		sfx(b, "click"))
	return b


static func _scaled(t: Texture2D, size: Vector2i) -> Texture2D:
	if t == null:
		return null
	var img: Image = t.get_image()
	img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


## Panel de opciones (musica, efectos, pantalla completa) con boton volver.
static func options_panel(on_back: Callable) -> NinePatchRect:
	var a: Node = Engine.get_main_loop().root.get_node_or_null("/root/Ajustes")
	var p: NinePatchRect = panel(Vector2(520, 400))
	var title: TextureRect = title_bar("OPCIONES", Vector2(340, 92), 34, "titles/titleBar3.png")
	title.position = Vector2(90, -46)
	p.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 26)
	grid.position = Vector2(46, 90)
	grid.size = Vector2(428, 200)
	p.add_child(grid)
	var music_v: float = float(a.get("music_volume")) if a != null else 0.6
	var sfx_v: float = float(a.get("sfx_volume")) if a != null else 0.8
	var full_v: bool = bool(a.get("fullscreen")) if a != null else false
	grid.add_child(_row_label("Musica"))
	grid.add_child(slider(music_v, func(v: float) -> void:
		if a != null: a.call("set_music_volume", v)))
	grid.add_child(_row_label("Efectos"))
	grid.add_child(slider(sfx_v, func(v: float) -> void:
		if a != null: a.call("set_sfx_volume", v)))
	grid.add_child(_row_label("Pantalla completa"))
	var holder := HBoxContainer.new()
	holder.add_child(toggle(full_v, func(on: bool) -> void:
		if a != null: a.call("set_fullscreen", on)))
	grid.add_child(holder)
	var back: TextureButton = button("VOLVER", "red_small", Vector2(180, 64), 24)
	back.position = Vector2(170, 310)
	back.pressed.connect(func() -> void:
		sfx(back, "back")
		on_back.call())
	p.add_child(back)
	p.set_meta("first_focus", back)
	return p


static func _row_label(text: String) -> Label:
	var l: Label = label(text, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(150, 40)
	return l
