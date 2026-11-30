extends Node2D
## Escenas animadas del menu principal (pequenos "dioramas" en bucle):
##   izquierda: el heroe peleando con un jabali
##   derecha:   el heroe con armadura dorada contra el dragon de dos cabezas
##   abajo:     el heroe picando mineral
## Usa las mismas skins y animaciones que el juego (lpc_sprite.gd).

const LPC := "res://scripts/lpc_sprite.gd"
const DRAGON_SHEET := "res://assets/animales/dragon/dragon_verde.png"

var _t: float = 0.0
var _boar_scene: Dictionary = {}
var _dragon_scene: Dictionary = {}
var _mine_scene: Dictionary = {}


func _ready() -> void:
	_boar_scene = _build_boar(Vector2(205, 470))
	_dragon_scene = _build_dragon(Vector2(955, 455))
	_mine_scene = _build_mine(Vector2(150, 600))
	_loop_boar()
	_loop_dragon()
	_loop_mine()


func _process(delta: float) -> void:
	_t += delta
	var dr: Node2D = _dragon_scene.get("dragon")
	if dr != null:
		var frames: Array = _dragon_scene["frames"]
		(dr as Sprite2D).texture = frames[int(_t * 9.0) % frames.size()]
		dr.position.y = sin(_t * 2.0) * 4.0


# ---------------------------------------------------------------- piezas

func _sprite(skin: String, scale_f: float = 2.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.set_script(load(LPC) as Script)
	s.call("setup", load(skin) as Texture2D)
	s.scale = Vector2(scale_f, scale_f)
	return s


func _stage(pos: Vector2, w: float) -> Node2D:
	var n := Node2D.new()
	n.position = pos
	add_child(n)
	var sh := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(24):
		var a: float = TAU * i / 24.0
		pts.append(Vector2(cos(a) * w, sin(a) * w * 0.22))
	sh.polygon = pts
	sh.color = Color(0, 0, 0, 0.45)
	n.add_child(sh)
	return n


func _number(parent: Node2D, pos: Vector2, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos + Vector2(-30, -110)
	l.size = Vector2(60, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	parent.add_child(l)
	var t := create_tween()
	t.tween_property(l, "position:y", l.position.y - 28, 0.8)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	t.tween_callback(l.queue_free)


func _flash(node: CanvasItem) -> void:
	var t := create_tween()
	t.tween_property(node, "modulate", Color(3, 3, 3), 0.05)
	t.tween_property(node, "modulate", Color.WHITE, 0.15)


func _sparks(parent: Node2D, pos: Vector2, color: Color) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.emitting = true
	p.amount = 14
	p.lifetime = 0.5
	p.explosiveness = 0.95
	p.spread = 180.0
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 140.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = color
	parent.add_child(p)
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- heroe vs jabali

func _build_boar(pos: Vector2) -> Dictionary:
	var st := _stage(pos, 150.0)
	var hero := _sprite("res://assets/lpc/skins/heroe_a1_w1.png")
	hero.position = Vector2(-62, 0)
	hero.call("play", "idle", "east")
	st.add_child(hero)
	var boar := _sprite("res://assets/animales/skins/jabali.png")
	boar.position = Vector2(64, 0)
	boar.call("play", "idle", "west")
	st.add_child(boar)
	return {"stage": st, "hero": hero, "boar": boar, "hp": 3}


func _loop_boar() -> void:
	var st: Node2D = _boar_scene["stage"]
	var hero: Sprite2D = _boar_scene["hero"]
	var boar: Sprite2D = _boar_scene["boar"]
	while is_inside_tree():
		# El jabali carga.
		boar.call("play", "slash", "west")
		var t := create_tween()
		t.tween_property(boar, "position:x", 30.0, 0.25)
		t.tween_property(boar, "position:x", 64.0, 0.3)
		await get_tree().create_timer(0.3).timeout
		_flash(hero)
		_number(st, hero.position, "-7", Color(1, 0.4, 0.4))
		await get_tree().create_timer(0.6).timeout
		boar.call("play", "idle", "west")
		# Tajo del heroe.
		hero.call("play", "slash", "east")
		await get_tree().create_timer(0.18).timeout
		_flash(boar)
		_sparks(st, boar.position + Vector2(-10, -40), Color(1, 0.9, 0.6))
		_number(st, boar.position, "-16", Color(1, 0.95, 0.5))
		await get_tree().create_timer(0.4).timeout
		hero.call("play", "idle", "east")
		_boar_scene["hp"] = int(_boar_scene["hp"]) - 1
		if int(_boar_scene["hp"]) <= 0:
			boar.call("play", "hurt")
			_number(st, boar.position, "+2 carne", Color(0.6, 1, 0.6))
			await get_tree().create_timer(1.0).timeout
			var f := create_tween()
			f.tween_property(boar, "modulate:a", 0.0, 0.4)
			await f.finished
			hero.call("play", "walk", "east")
			await get_tree().create_timer(0.8).timeout
			hero.call("play", "idle", "east")
			boar.call("play", "idle", "west")
			var f2 := create_tween()
			f2.tween_property(boar, "modulate:a", 1.0, 0.5)
			_boar_scene["hp"] = 3
		await get_tree().create_timer(0.7).timeout


# ---------------------------------------------------------------- heroe vs dragon

func _build_dragon(pos: Vector2) -> Dictionary:
	var st := _stage(pos, 175.0)
	var img: Image = (load(DRAGON_SHEET) as Texture2D).get_image()
	var frames: Array = []
	for i in range(8):
		frames.append(ImageTexture.create_from_image(img.get_region(Rect2i(i * 128, 0, 128, 128))))
	var dragon := Sprite2D.new()
	dragon.texture = frames[0]
	dragon.rotation = -PI / 2.0
	dragon.scale = Vector2(1.5, 1.5)
	dragon.position = Vector2(70, -60)
	dragon.self_modulate = Color(1.05, 0.95, 1.1)
	var holder := Node2D.new()
	st.add_child(holder)
	holder.add_child(dragon)
	var hero := _sprite("res://assets/lpc/skins/heroe_a3_w3.png")
	hero.position = Vector2(-110, 0)
	hero.call("play", "idle", "east")
	st.add_child(hero)
	return {"stage": st, "hero": hero, "dragon": dragon, "frames": frames}


func _loop_dragon() -> void:
	var st: Node2D = _dragon_scene["stage"]
	var hero: Sprite2D = _dragon_scene["hero"]
	var dragon: Sprite2D = _dragon_scene["dragon"]
	var turn: int = 0
	while is_inside_tree():
		turn += 1
		var fire: bool = turn % 2 == 1
		# El dragon escupe fuego o veneno.
		for i in range(5):
			var ball := CPUParticles2D.new()
			ball.amount = 10
			ball.lifetime = 0.25
			ball.local_coords = false
			ball.gravity = Vector2.ZERO
			ball.scale_amount_min = 3.0
			ball.scale_amount_max = 6.0
			ball.color = Color(1, 0.55, 0.15) if fire else Color(0.6, 1, 0.3)
			ball.position = Vector2(0, -60)
			st.add_child(ball)
			var t := create_tween()
			t.tween_property(ball, "position", hero.position + Vector2(randf_range(-6, 6), -40), 0.45)
			t.tween_callback(ball.queue_free)
			await get_tree().create_timer(0.1).timeout
		await get_tree().create_timer(0.35).timeout
		_flash(hero)
		_number(st, hero.position, "-9", Color(1, 0.5, 0.2) if fire else Color(0.6, 1, 0.3))
		await get_tree().create_timer(0.5).timeout
		# El heroe se lanza y golpea.
		hero.call("play", "walk", "east")
		var go := create_tween()
		go.tween_property(hero, "position:x", -50.0, 0.35)
		await go.finished
		hero.call("play", "slash", "east")
		await get_tree().create_timer(0.18).timeout
		_flash(dragon)
		_sparks(st, Vector2(-5, -60), Color(0.6, 0.85, 1))
		_number(st, Vector2(20, -10), "-36", Color(0.6, 0.85, 1))
		await get_tree().create_timer(0.4).timeout
		hero.call("play", "walk", "west")
		var back := create_tween()
		back.tween_property(hero, "position:x", -110.0, 0.4)
		await back.finished
		hero.call("play", "idle", "east")
		await get_tree().create_timer(0.8).timeout


# ---------------------------------------------------------------- picando mineral

func _build_mine(pos: Vector2) -> Dictionary:
	var st := _stage(pos, 80.0)
	var rock := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = load("res://assets/kenney_rpg/roguelikeSheet_transparent.png") as Texture2D
	at.region = Rect2(54 * 17, 21 * 17, 16, 16)
	rock.texture = at
	rock.scale = Vector2(3, 3)
	rock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rock.position = Vector2(34, -18)
	st.add_child(rock)
	var hero := _sprite("res://assets/lpc/skins/heroe_a0_w0.png", 1.7)
	hero.position = Vector2(-26, 0)
	hero.call("play", "idle", "east")
	st.add_child(hero)
	return {"stage": st, "hero": hero, "rock": rock}


func _loop_mine() -> void:
	var st: Node2D = _mine_scene["stage"]
	var hero: Sprite2D = _mine_scene["hero"]
	var rock: Sprite2D = _mine_scene["rock"]
	while is_inside_tree():
		for i in range(3):
			hero.call("play", "slash", "east")
			await get_tree().create_timer(0.2).timeout
			_sparks(st, rock.position, Color(0.75, 0.7, 0.65))
			var t := create_tween()
			t.tween_property(rock, "position:x", 37.0, 0.04)
			t.tween_property(rock, "position:x", 34.0, 0.06)
			await get_tree().create_timer(0.45).timeout
		_number(st, rock.position + Vector2(0, 60), "+1 mineral", Color(0.85, 0.9, 1))
		hero.call("play", "idle", "east")
		await get_tree().create_timer(1.4).timeout
