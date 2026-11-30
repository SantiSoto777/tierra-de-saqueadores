extends RefCounted
## Efectos especiales reutilizables. Los destellos con patron usan el shader
## de la carpeta GODOT TRANSITIONS (transition.gdshader): un degradado que se
## va rellenando con formas en mosaico, animando su parametro `factor`.

const TRANSITION: String = "res://assets/GODOT TRANSITIONS/SourceCode/shader/transition.gdshader"

static var _white: Texture2D = null
static var _radial: Texture2D = null
static var _dot: Texture2D = null
static var _vertical: Texture2D = null
static var _diamond: Texture2D = null


static func white() -> Texture2D:
	if _white == null:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	return _white


## Degradado radial: 0 en el centro, 1 en el borde.
static func radial() -> Texture2D:
	if _radial == null:
		var g := Gradient.new()
		g.set_color(0, Color.BLACK)
		g.set_color(1, Color.WHITE)
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_radial = t
	return _radial


## Forma del mosaico: punto (blanco en el centro).
static func dot() -> Texture2D:
	if _dot == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color.BLACK)
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_dot = t
	return _dot


## Forma del mosaico: rombo.
static func diamond() -> Texture2D:
	if _diamond == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in range(32):
			for x in range(32):
				var d: float = (absf(x - 15.5) + absf(y - 15.5)) / 16.0
				var v: float = clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(v, v, v, 1))
		_diamond = ImageTexture.create_from_image(img)
	return _diamond


## Degradado vertical: 0 arriba, 1 abajo.
static func vertical() -> Texture2D:
	if _vertical == null:
		var g := Gradient.new()
		g.set_color(0, Color.BLACK)
		g.set_color(1, Color.WHITE)
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill_from = Vector2(0.5, 0.0)
		t.fill_to = Vector2(0.5, 1.0)
		t.width = 16
		t.height = 128
		_vertical = t
	return _vertical


## Destello con patron (shader de transicion). Devuelve el sprite por si se
## quiere mover. `reach` es hasta donde llega el relleno (0-1).
static func pattern(parent: Node, pos: Vector2, size: Vector2, color: Color, time: float = 0.5,
		gradient: Texture2D = null, shape: Texture2D = null, tiling: float = 8.0, reach: float = 0.85) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = white()
	s.scale = size / 8.0
	s.global_position = pos
	s.z_index = 20
	var m := ShaderMaterial.new()
	m.shader = load(TRANSITION) as Shader
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("node_resolution", size)
	m.set_shader_parameter("width", 0.35)
	m.set_shader_parameter("factor", 0.0)
	m.set_shader_parameter("gradient_texture", gradient if gradient != null else radial())
	m.set_shader_parameter("gradient_fixed", false)
	m.set_shader_parameter("shape_texture", shape if shape != null else dot())
	m.set_shader_parameter("shape_tiling", tiling)
	m.set_shader_parameter("shape_feathering", 0.25)
	m.set_shader_parameter("shape_treshold", 1.0)
	s.material = m
	parent.add_child(s)
	s.global_position = pos
	# 1) Se enciende y crece rapido; 2) se deshace en el patron del mosaico
	#    (las formas encogen desde el borde hacia el centro).
	var full: Vector2 = s.scale
	s.scale = full * 0.45
	var set_f := func(v: float) -> void: m.set_shader_parameter("factor", v)
	var tw := s.create_tween()
	tw.tween_method(set_f, 0.0, reach, time * 0.25).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(s, "scale", full, time * 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(set_f, reach, 0.0, time * 0.75).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(s, "modulate:a", 0.0, time * 0.75).set_ease(Tween.EASE_IN)
	tw.tween_callback(s.queue_free)
	return s


static var _beam: Texture2D = null


## Haz de luz vertical suave (aditivo) que cae del cielo sobre `pos` (pie).
static func light_beam(parent: Node, pos: Vector2, width: float, height: float, color: Color,
		time: float = 0.8) -> void:
	if _beam == null:
		var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
		for y in range(64):
			var vy: float = float(y) / 63.0
			var fade_v: float = smoothstep(0.0, 0.35, vy)
			for x in range(32):
				var dx: float = absf(float(x) - 15.5) / 16.0
				var core: float = pow(1.0 - dx, 2.2)
				var a: float = core * fade_v
				var w: float = pow(1.0 - dx, 6.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a).lerp(Color(1, 1, 1, a), w))
		_beam = ImageTexture.create_from_image(img)
	var s := Sprite2D.new()
	s.texture = _beam
	s.centered = false
	s.offset = Vector2(-16, -64)
	s.z_index = 20
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = m
	s.modulate = Color(color.r, color.g, color.b, 0.0)
	var full := Vector2(width / 32.0, height / 64.0)
	s.scale = Vector2(full.x * 0.15, full.y)
	parent.add_child(s)
	s.global_position = pos
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", color.a, time * 0.2)
	tw.parallel().tween_property(s, "scale:x", full.x, time * 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_interval(time * 0.35)
	tw.tween_property(s, "modulate:a", 0.0, time * 0.45)
	tw.parallel().tween_property(s, "scale:x", full.x * 0.1, time * 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(s.queue_free)
	# Motas de luz que bajan por el haz.
	var p := CPUParticles2D.new()
	p.z_index = 21
	p.amount = 16
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 0.3
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(width * 0.25, height * 0.4)
	p.gravity = Vector2(0, 260)
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = Color(color.r, color.g, color.b, 0.9).lightened(0.3)
	parent.add_child(p)
	p.global_position = pos + Vector2(0, -height * 0.5)
	p.emitting = true
	p.get_tree().create_timer(time + 0.8).timeout.connect(p.queue_free)


## Aro que se expande.
static func ring(parent: Node, pos: Vector2, radius: float, color: Color, time: float = 0.4,
		width: float = 5.0) -> void:
	var l := Line2D.new()
	var pts := PackedVector2Array()
	for i in range(41):
		var a: float = TAU * float(i) / 40.0
		pts.append(Vector2(cos(a), sin(a) * 0.6))
	l.points = pts
	l.width = width / maxf(radius, 1.0)
	l.default_color = color
	l.global_position = pos
	l.z_index = 19
	l.scale = Vector2(radius * 0.2, radius * 0.2)
	parent.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector2(radius, radius), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, time).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(l.queue_free)


static func sparks(parent: Node, pos: Vector2, color: Color, amount: int = 14, speed: float = 140.0,
		gravity: float = 200.0) -> void:
	var p := CPUParticles2D.new()
	p.global_position = pos
	p.z_index = 21
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = 0.5
	p.explosiveness = 0.95
	p.spread = 180.0
	p.gravity = Vector2(0, gravity)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.5
	p.color = color
	parent.add_child(p)
	p.get_tree().create_timer(1.2).timeout.connect(p.queue_free)


## Arco de tajo (media luna) delante de `pos` hacia `dir`.
static func slash_arc(parent: Node, pos: Vector2, dir: Vector2, radius: float, color: Color,
		time: float = 0.22, width: float = 6.0) -> void:
	var l := Line2D.new()
	var base: float = dir.angle()
	var pts := PackedVector2Array()
	for i in range(13):
		var a: float = base - 1.1 + 2.2 * float(i) / 12.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	l.points = pts
	var wc := Curve.new()
	wc.add_point(Vector2(0, 0.1))
	wc.add_point(Vector2(0.5, 1.0))
	wc.add_point(Vector2(1, 0.1))
	l.width_curve = wc
	l.width = width
	l.default_color = color
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.global_position = pos
	l.z_index = 19
	parent.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector2(1.25, 1.25), time)
	tw.tween_property(l, "modulate:a", 0.0, time).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(l.queue_free)


static var _coin: Texture2D = null


static func coin_texture() -> Texture2D:
	if _coin == null:
		var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
		for y in range(10):
			for x in range(10):
				var d: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(5, 5))
				if d <= 4.0:
					img.set_pixel(x, y, Color(1, 0.82, 0.2) if d < 3.0 else Color(0.85, 0.55, 0.1))
				elif d <= 5.0:
					img.set_pixel(x, y, Color(0.35, 0.2, 0.05))
		img.set_pixel(4, 3, Color(1, 1, 0.75))
		img.set_pixel(3, 4, Color(1, 1, 0.75))
		_coin = ImageTexture.create_from_image(img)
	return _coin


## Moneda que salta del enemigo derrotado y sube con "+N".
static func coin_pop(parent: Node, pos: Vector2, amount: int = 1) -> void:
	var c := Sprite2D.new()
	c.texture = coin_texture()
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.scale = Vector2(1.6, 1.6)
	c.z_index = 22
	parent.add_child(c)
	c.global_position = pos
	var start: Vector2 = pos
	var side: float = randf_range(-14, 14)
	var hop := func(k: float) -> void:
		c.global_position = start + Vector2(side * k, -sin(k * PI) * 26.0 - k * 4.0)
		c.scale.x = 1.6 * absf(cos(k * PI * 3.0))
	var tw := c.create_tween()
	tw.tween_method(hop, 0.0, 1.0, 0.45)
	tw.tween_property(c, "global_position:y", start.y - 44.0, 0.4).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(c, "modulate:a", 0.0, 0.4).set_delay(0.1)
	tw.tween_callback(c.queue_free)
	var l := Label.new()
	l.text = "+%d" % amount
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(1, 0.88, 0.3))
	l.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0))
	l.add_theme_constant_override("outline_size", 4)
	l.z_index = 22
	parent.add_child(l)
	l.global_position = pos + Vector2(6, -14)
	var lt := l.create_tween()
	lt.tween_property(l, "global_position:y", pos.y - 50.0, 0.9)
	lt.parallel().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.4)
	lt.tween_callback(l.queue_free)


## Zona de peligro en el suelo (circulo rojo que se llena) durante `time`.
## Avisa de donde va a caer un golpe enemigo.
static func danger_zone(parent: Node, pos: Vector2, radius: float, time: float,
		color: Color = Color(1, 0.15, 0.1)) -> Node2D:
	var n := Node2D.new()
	n.z_index = 1
	var pts := PackedVector2Array()
	for i in range(40):
		var a: float = TAU * float(i) / 40.0
		pts.append(Vector2(cos(a), sin(a) * 0.62) * radius)
	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Color(color, 0.32)
	fill.scale = Vector2(0.1, 0.1)
	n.add_child(fill)
	var edge := Line2D.new()
	var loop := pts.duplicate()
	loop.append(pts[0])
	edge.points = loop
	edge.width = 3.0
	edge.default_color = Color(color, 0.85)
	n.add_child(edge)
	parent.add_child(n)
	n.global_position = pos
	var tw := n.create_tween()
	tw.tween_property(fill, "scale", Vector2.ONE, time)
	tw.parallel().tween_property(edge, "modulate:a", 0.4, time * 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "modulate:a", 0.0, 0.15)
	tw.tween_callback(n.queue_free)
	return n


## Sacude la camara activa.
static func shake(node: Node, strength: float = 6.0, time: float = 0.3) -> void:
	var cam: Camera2D = node.get_viewport().get_camera_2d()
	if cam == null:
		return
	var tw := cam.create_tween()
	var steps: int = int(time / 0.03)
	for i in range(steps):
		var k: float = 1.0 - float(i) / float(steps)
		tw.tween_property(cam, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k, 0.03)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.03)


## Dana a enemigos y jefes dentro del radio. Devuelve cuantos golpeo.
static func hit_area(from: Node2D, center: Vector2, radius: float, damage: int, knock: float = 0.0,
		exclude: Array = []) -> int:
	var n: int = 0
	for e in from.get_tree().get_nodes_in_group("enemy") + from.get_tree().get_nodes_in_group("boss"):
		if e in exclude or not (e is Node2D) or not e.has_method("take_damage"):
			continue
		if e.get("is_dead") == true:
			continue
		var extra: float = 70.0 if e.is_in_group("boss") else 14.0
		var p: Vector2 = (e as Node2D).global_position + Vector2(0, -14)
		if p.distance_to(center) > radius + extra:
			continue
		e.call("take_damage", damage)
		if knock > 0.0 and e.has_method("knockback"):
			e.call("knockback", ((e as Node2D).global_position - center).normalized() * knock)
		exclude.append(e)
		n += 1
	return n
