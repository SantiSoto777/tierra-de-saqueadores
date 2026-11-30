extends Control
## Menu principal: fondo con la aldea en movimiento, titulo, botones del pack
## Game-UI con sonidos y animaciones, y panel de opciones; Continuar carga la partida guardada.

const UiKit = preload("res://scripts/ui_kit.gd")
const FIRST_SCENE: String = "res://scenes/Castillo.tscn"

var _bg: TextureRect = null
var _menu: VBoxContainer = null
var _title: Control = null
var _options: Control = null
var _difficulty: Control = null
var _diff_desc: Label = null
var _buttons: Array = []
var _time: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_title()
	_build_buttons()
	_build_footer()
	_options = _center(UiKit.options_panel(_show_main))
	_options.visible = false
	_difficulty = _center(_build_difficulty())
	_difficulty.visible = false
	_intro()


func _process(delta: float) -> void:
	_time += delta
	if _bg != null:
		# Paneo lento del fondo.
		_bg.position = Vector2(sin(_time * 0.05) * 60.0 - 60.0, cos(_time * 0.04) * 30.0 - 30.0)
	if _title != null:
		_title.position.y = 24.0 + sin(_time * 1.6) * 5.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (_options.visible or _difficulty.visible):
		UiKit.sfx(self, "back")
		_show_main()


# ---------------------------------------------------------------- construccion

func _build_background() -> void:
	var clip := Control.new()
	clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	_bg = TextureRect.new()
	_bg.texture = load("res://assets/maps/exterior_mapa.png") as Texture2D
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# Tamano nativo (sin reescalar) y filtro suave: nitido y sin parpadeos.
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.size = Vector2(1376, 768)
	clip.add_child(_bg)
	# Oscurecido degradado para que el texto destaque.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.03, 0.08, 0.55))
	grad.set_color(1, Color(0.02, 0.03, 0.08, 0.80))
	grad.add_point(0.5, Color(0.02, 0.03, 0.08, 0.25))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	# Hojas y luciernagas flotando.
	var fx := Node2D.new()
	add_child(fx)
	for kind in ["leaves", "fireflies"]:
		var p := CPUParticles2D.new()
		p.position = Vector2(576, 324)
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(640, 360)
		p.preprocess = 8.0
		if kind == "leaves":
			p.amount = 22
			p.lifetime = 9.0
			p.direction = Vector2(1, 0.4)
			p.spread = 20.0
			p.initial_velocity_min = 25.0
			p.initial_velocity_max = 50.0
			p.angular_velocity_min = -120.0
			p.angular_velocity_max = 120.0
			p.scale_amount_min = 3.0
			p.scale_amount_max = 5.0
			p.color = Color(0.55, 0.78, 0.3, 0.85)
		else:
			p.amount = 30
			p.lifetime = 6.0
			p.direction = Vector2(0, -1)
			p.spread = 180.0
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 14.0
			p.scale_amount_min = 2.0
			p.scale_amount_max = 3.5
			var ramp := Gradient.new()
			ramp.set_color(0, Color(1, 0.95, 0.5, 0))
			ramp.set_color(1, Color(1, 0.95, 0.5, 0))
			ramp.add_point(0.5, Color(1, 0.95, 0.55, 0.9))
			p.color_ramp = ramp
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			p.material = mat
		fx.add_child(p)
	# Vinyeta.
	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/postfx.gdshader") as Shader
	vm.set_shader_parameter("noise_tex", load("res://shaders/noise_post.png"))
	vm.set_shader_parameter("vignette", 0.55)
	vm.set_shader_parameter("grain", 0.03)
	vig.material = vm
	add_child(vig)


func _build_title() -> void:
	# Logo del juego (assets/TITTLE GAME/TIERRA DE SAQUEADORES.png) a su tamano
	# nativo, con sombra y un brillo dorado suave detras.
	_title = Control.new()
	_title.size = Vector2(500, 190)
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.position = Vector2(-250, 30)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	var at := AtlasTexture.new()
	at.atlas = load("res://assets/TITTLE GAME/TIERRA DE SAQUEADORES.png") as Texture2D
	at.region = Rect2(88, 92, 494, 182)
	var glow := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.75, 0.3, 0.45))
	g.set_color(1, Color(1, 0.75, 0.3, 0))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	glow.texture = gt
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.position = Vector2(-60, -40)
	glow.size = Vector2(620, 270)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(glow)
	var shadow := TextureRect.new()
	shadow.texture = at
	shadow.modulate = Color(0, 0, 0, 0.55)
	shadow.position = Vector2(5, 6)
	shadow.size = Vector2(494, 182)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(shadow)
	var logo := TextureRect.new()
	logo.texture = at
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.size = Vector2(494, 182)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(logo)

func _build_buttons() -> void:
	_menu = VBoxContainer.new()
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.add_theme_constant_override("separation", 10)
	_menu.set_anchors_preset(Control.PRESET_CENTER)
	_menu.size = Vector2(280, 330)
	_menu.position = Vector2(-140, -32)
	add_child(_menu)
	var partida: Node = get_node_or_null("/root/Partida")
	var has_save: bool = partida != null and bool(partida.call("has_save"))
	var defs: Array = []
	if has_save:
		defs.append(["CONTINUAR", "green", _on_continue])
		defs.append(["NUEVA PARTIDA", "yellow", _on_play])
	else:
		defs.append(["JUGAR", "green", _on_play])
	defs.append(["OPCIONES", "yellow", _on_options])
	defs.append(["SALIR", "red", _on_quit])
	for d in defs:
		var b: TextureButton = UiKit.button(String(d[0]), String(d[1]), Vector2(280, 68), 28)
		b.pressed.connect(d[2])
		_menu.add_child(b)
		_buttons.append(b)
	# Navegacion circular con flechas.
	for i in range(_buttons.size()):
		var b2: TextureButton = _buttons[i]
		b2.focus_neighbor_top = b2.get_path_to(_buttons[(i - 1 + _buttons.size()) % _buttons.size()])
		b2.focus_neighbor_bottom = b2.get_path_to(_buttons[(i + 1) % _buttons.size()])

func _build_footer() -> void:
	var l: Label = UiKit.label("Flechas / raton para elegir  ·  ENTER para aceptar  ·  ESC para volver",
		15, Color(0.85, 0.9, 1, 0.85), 4)
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.size = Vector2(900, 30)
	l.position = Vector2(-450, -40)
	add_child(l)
	var v: Label = UiKit.label("v0.1", 14, Color(1, 1, 1, 0.6), 3)
	v.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	v.size = Vector2(60, 24)
	v.position = Vector2(-70, -32)
	add_child(v)


func _center(p: Control) -> Control:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = -p.custom_minimum_size * 0.5 + Vector2(0, 30)
	p.pivot_offset = p.custom_minimum_size * 0.5
	holder.add_child(p)
	holder.set_meta("panel", p)
	return holder


# ---------------------------------------------------------------- animaciones

func _intro() -> void:
	_title.modulate.a = 0.0
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_title, "modulate:a", 1.0, 0.5)
	for i in range(_buttons.size()):
		var b: TextureButton = _buttons[i]
		b.modulate.a = 0.0
		var tb := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tb.tween_interval(0.25 + i * 0.09)
		tb.tween_property(b, "modulate:a", 1.0, 0.3)
	await get_tree().create_timer(0.3).timeout
	if is_instance_valid(_buttons[0]):
		(_buttons[0] as Control).grab_focus()


func _show_panel(holder: Control) -> void:
	_menu.visible = false
	_title.visible = false
	holder.visible = true
	var p: Control = holder.get_meta("panel")
	p.scale = Vector2(0.7, 0.7)
	p.modulate.a = 0.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(p, "scale", Vector2.ONE, 0.3)
	t.tween_property(p, "modulate:a", 1.0, 0.2)
	var focus: Control = p.get_meta("first_focus", null)
	if focus != null:
		focus.grab_focus()


func _show_main() -> void:
	_options.visible = false
	_difficulty.visible = false
	_menu.visible = true
	_title.visible = true
	(_buttons[0] as Control).grab_focus()


# ---------------------------------------------------------------- acciones

func _on_play() -> void:
	UiKit.sfx(self, "open")
	_show_panel(_difficulty)


func _start_new(diff: int) -> void:
	UiKit.sfx(self, "start")
	for b in _buttons:
		(b as TextureButton).disabled = true
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null:
		partida.call("new_game", diff)
		partida.call("delete_save")
	var a: Node = get_node_or_null("/root/Ajustes")
	if a != null:
		a.call("change_scene", FIRST_SCENE)
	else:
		get_tree().change_scene_to_file(FIRST_SCENE)


func _on_options() -> void:
	UiKit.sfx(self, "open")
	_show_panel(_options)


func _on_continue() -> void:
	UiKit.sfx(self, "start")
	for b in _buttons:
		(b as TextureButton).disabled = true
	var partida: Node = get_node_or_null("/root/Partida")
	var scene: String = FIRST_SCENE
	if partida != null and partida.call("load_game"):
		scene = String(partida.call("respawn_scene"))
		partida.set("spawn_at_bonfire", true)
	var a: Node = get_node_or_null("/root/Ajustes")
	if a != null:
		a.call("change_scene", scene)
	else:
		get_tree().change_scene_to_file(scene)


func _on_quit() -> void:
	UiKit.sfx(self, "back")
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()


## Panel de dificultad para la nueva partida.
func _build_difficulty() -> NinePatchRect:
	var p: NinePatchRect = UiKit.panel(Vector2(600, 440))
	var title: TextureRect = UiKit.title_bar("DIFICULTAD", Vector2(340, 90), 32, "titles/titleBar3.png")
	title.position = Vector2(130, -44)
	p.add_child(title)
	var partida: Node = get_node_or_null("/root/Partida")
	var diffs: Array = partida.DIFFICULTIES if partida != null else []
	var styles: Array = ["green", "yellow", "red", "red"]
	var btns: Array = []
	for i in range(diffs.size()):
		var d: Dictionary = diffs[i]
		var b: TextureButton = UiKit.button(String(d["name"]).to_upper(), styles[i], Vector2(250, 58), 22)
		b.position = Vector2(30, 62 + i * 68)
		if i == 3:
			b.modulate = Color(0.8, 0.55, 1.0)
		b.pressed.connect(func() -> void:
			_start_new(i))
		b.focus_entered.connect(func() -> void:
			_diff_desc.text = String(d["desc"])
			_diff_desc.add_theme_color_override("font_color", d["color"]))
		p.add_child(b)
		btns.append(b)
	_diff_desc = UiKit.label("", 16, Color.WHITE, 5)
	_diff_desc.position = Vector2(300, 70)
	_diff_desc.size = Vector2(280, 250)
	_diff_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_diff_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_diff_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(_diff_desc)
	var back: TextureButton = UiKit.button("VOLVER", "red_small", Vector2(170, 58), 22)
	back.position = Vector2(400, 350)
	back.pressed.connect(func() -> void:
		UiKit.sfx(back, "back")
		_show_main())
	p.add_child(back)
	for i2 in range(btns.size()):
		var b2: TextureButton = btns[i2]
		b2.focus_neighbor_top = b2.get_path_to(btns[(i2 - 1 + btns.size()) % btns.size()])
		b2.focus_neighbor_bottom = b2.get_path_to(btns[(i2 + 1) % btns.size()])
	p.set_meta("first_focus", btns[1] if btns.size() > 1 else back)
	return p
