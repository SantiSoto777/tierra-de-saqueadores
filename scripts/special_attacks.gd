extends RefCounted
## Habilidades de la espada del heroe. Cada mejora de la espada desbloquea una
## mas (K, L, O, P) y cada una es mas poderosa que la anterior:
##   0 Tajo circular     - giro que golpea alrededor
##   1 Onda cortante     - media luna que atraviesa a todos los enemigos en linea
##   2 Golpe sismico     - salto y onda expansiva que empuja y aturde
##   3 Juicio celestial  - pilares de luz sobre los enemigos cercanos y nova final
## Los destellos usan el shader de GODOT TRANSITIONS (ver fx.gd).

const Fx = preload("res://scripts/fx.gd")

const SPECIALS: Array = [
	{"name": "Tajo circular", "mult": 2.0, "cooldown": 4.0, "color": Color(0.75, 0.9, 1.0)},
	{"name": "Onda cortante", "mult": 2.6, "cooldown": 5.0, "color": Color(0.35, 0.85, 1.0)},
	{"name": "Golpe sismico", "mult": 3.4, "cooldown": 6.5, "color": Color(1.0, 0.6, 0.2)},
	{"name": "Juicio celestial", "mult": 4.5, "cooldown": 8.0, "color": Color(1.0, 0.9, 0.45)},
]

const DIR_VEC: Dictionary = {"south": Vector2.DOWN, "north": Vector2.UP, "east": Vector2.RIGHT,
	"west": Vector2.LEFT}


static func info(level: int) -> Dictionary:
	return SPECIALS[clampi(level, 0, SPECIALS.size() - 1)]


## Lanza el especial del nivel. `base` es el danio del arma.
static func cast(player: Node2D, level: int, base: int) -> void:
	var spec: Dictionary = info(level)
	var dmg: int = int(round(float(base) * float(spec["mult"])))
	var world: Node = player.get_parent()
	(load("res://scripts/float_text.gd") as Script).call("spawn", player, String(spec["name"]) + "!",
		spec["color"])
	match clampi(level, 0, 3):
		0: await _spin(player, world, dmg, spec["color"])
		1: await _wave(player, world, dmg, spec["color"])
		2: await _quake(player, world, dmg, spec["color"])
		3: await _judgement(player, world, dmg, spec["color"])


static func _torso(player: Node2D) -> Vector2:
	return player.global_position + Vector2(0, -16)


# ---------------------------------------------------------------- nivel 0
static func _spin(player: Node2D, world: Node, dmg: int, color: Color) -> void:
	var skin: Node = player.get_node_or_null("Skin")
	var order: Array = ["east", "south", "west", "north"]
	var start: int = order.find(String(player.get("facing")))
	Fx.pattern(world, _torso(player), Vector2(150, 110), Color(color, 0.65), 0.45, null, Fx.dot(), 7.0)
	for i in range(4):
		var d: String = order[(start + i) % 4]
		if skin != null:
			skin.call("play", "slash", d)
		Fx.slash_arc(world, _torso(player), DIR_VEC[d], 38.0, color, 0.18, 7.0)
		await player.get_tree().create_timer(0.07).timeout
		if not is_instance_valid(player):
			return
	Fx.ring(world, player.global_position, 64.0, color, 0.35)
	Fx.hit_area(player, _torso(player), 58.0, dmg, 60.0)
	Fx.sparks(world, _torso(player), color, 18)


# ---------------------------------------------------------------- nivel 1
static func _wave(player: Node2D, world: Node, dmg: int, color: Color) -> void:
	var d: String = String(player.get("facing"))
	var dir: Vector2 = DIR_VEC[d]
	var skin: Node = player.get_node_or_null("Skin")
	if skin != null:
		skin.call("play", "slash", d)
	await player.get_tree().create_timer(0.12).timeout
	if not is_instance_valid(player):
		return
	var holder := Node2D.new()
	holder.z_index = 19
	world.add_child(holder)
	holder.global_position = _torso(player) + dir * 20.0
	# Media luna: arco grueso + destello con patron que viaja con ella.
	var arc := Line2D.new()
	var pts := PackedVector2Array()
	for i in range(15):
		var a: float = dir.angle() - 1.2 + 2.4 * float(i) / 14.0
		pts.append(Vector2(cos(a), sin(a)) * 26.0)
	arc.points = pts
	var wc := Curve.new()
	wc.add_point(Vector2(0, 0.1))
	wc.add_point(Vector2(0.5, 1.0))
	wc.add_point(Vector2(1, 0.1))
	arc.width_curve = wc
	arc.width = 12.0
	arc.default_color = color
	holder.add_child(arc)
	var trail := CPUParticles2D.new()
	trail.amount = 40
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.gravity = Vector2.ZERO
	trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 14.0
	trail.scale_amount_min = 2.0
	trail.scale_amount_max = 4.0
	trail.color = Color(color, 0.8)
	holder.add_child(trail)
	var hit: Array = []
	var travelled: float = 0.0
	var step: float = 14.0
	while travelled < 300.0 and is_instance_valid(holder):
		holder.global_position += dir * step
		travelled += step
		if int(travelled) % 56 == 0:
			Fx.pattern(world, holder.global_position, Vector2(70, 70), Color(color, 0.6), 0.35, null,
				Fx.diamond(), 6.0, 0.7)
		Fx.hit_area(player, holder.global_position, 30.0, dmg, 40.0, hit)
		await player.get_tree().physics_frame
		if not is_instance_valid(player):
			return
	Fx.sparks(world, holder.global_position, color, 16)
	trail.emitting = false
	var tw := holder.create_tween()
	tw.tween_property(holder, "modulate:a", 0.0, 0.25)
	tw.tween_callback(holder.queue_free)


# ---------------------------------------------------------------- nivel 2
static func _quake(player: Node2D, world: Node, dmg: int, color: Color) -> void:
	var skin: Node2D = player.get_node_or_null("Skin") as Node2D
	if skin != null:
		var up := skin.create_tween()
		up.tween_property(skin, "position:y", -22.0, 0.16).set_ease(Tween.EASE_OUT)
		up.tween_property(skin, "position:y", 0.0, 0.1).set_ease(Tween.EASE_IN)
		skin.call("play", "slash", String(player.get("facing")))
	await player.get_tree().create_timer(0.27).timeout
	if not is_instance_valid(player):
		return
	var c: Vector2 = player.global_position
	Fx.shake(player, 9.0, 0.4)
	Fx.pattern(world, c, Vector2(280, 190), Color(color, 0.65), 0.6, null, Fx.diamond(), 9.0, 0.8)
	Fx.ring(world, c, 120.0, color, 0.45, 8.0)
	Fx.ring(world, c, 80.0, Color(1, 0.9, 0.6), 0.3, 5.0)
	Fx.sparks(world, c, Color(0.6, 0.45, 0.3), 30, 200.0, 300.0)
	Fx.hit_area(player, c, 120.0, dmg, 140.0)


# ---------------------------------------------------------------- nivel 3
static func _judgement(player: Node2D, world: Node, dmg: int, color: Color) -> void:
	var skin: Node2D = player.get_node_or_null("Skin") as Node2D
	if skin != null:
		skin.call("play", "slash", "north")
		var glow := skin.create_tween()
		glow.tween_property(skin, "modulate", Color(2.0, 1.8, 1.0), 0.2)
		glow.tween_property(skin, "modulate", Color.WHITE, 0.6)
	Fx.pattern(world, _torso(player), Vector2(120, 120), Color(1, 0.95, 0.6, 0.6), 0.5, null, Fx.diamond(), 6.0)
	await player.get_tree().create_timer(0.2).timeout
	if not is_instance_valid(player):
		return
	# Hasta 6 objetivos cercanos, del mas proximo al mas lejano.
	var targets: Array = []
	for e in player.get_tree().get_nodes_in_group("enemy") + player.get_tree().get_nodes_in_group("boss"):
		if e is Node2D and not e.get("is_dead") == true and (e as Node2D).global_position.distance_to(player.global_position) < 280.0:
			targets.append(e)
	targets.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	targets = targets.slice(0, 6)
	for t in targets:
		if not is_instance_valid(t):
			continue
		var p: Vector2 = (t as Node2D).global_position
		Fx.light_beam(world, p + Vector2(0, 4), 46.0, 260.0, Color(color, 0.95), 0.55)
		Fx.ring(world, p, 40.0, Color(1, 1, 0.85), 0.3, 5.0)
		Fx.sparks(world, p + Vector2(0, -14), color, 14, 160.0)
		await player.get_tree().create_timer(0.1).timeout
		if not is_instance_valid(player):
			return
		if is_instance_valid(t) and not t.get("is_dead") == true:
			t.call("take_damage", dmg)
	await player.get_tree().create_timer(0.15).timeout
	if not is_instance_valid(player):
		return
	var c: Vector2 = player.global_position
	Fx.shake(player, 6.0, 0.3)
	Fx.pattern(world, c, Vector2(220, 160), Color(color, 0.65), 0.55, null, Fx.dot(), 10.0)
	Fx.ring(world, c, 95.0, color, 0.4, 7.0)
	Fx.hit_area(player, _torso(player), 90.0, int(dmg * 0.5), 90.0, targets.duplicate())


# ---------------------------------------------------------------- Excalibur
const AVALON: Dictionary = {"name": "Juicio de Avalon", "cooldown": 300.0, "color": Color(1.0, 0.85, 0.35)}


## Excalibur solo hiere a los enemigos "de honor": bandidos, campeones de la
## mazmorra (grupo elite) y jefes como el dragon.
static func is_avalon_target(e: Node) -> bool:
	if e.is_in_group("boss") or e.is_in_group("elite"):
		return true
	var id: String = String(e.get("enemy_id")) if e.get("enemy_id") != null else ""
	var nm: String = String(e.get("display_name")) if e.get("display_name") != null else ""
	return id.contains("bandit") or nm.to_lower().contains("bandid")


static func avalon_targets(player: Node2D, radius: float = 340.0) -> Array:
	var out: Array = []
	for e in player.get_tree().get_nodes_in_group("enemy") + player.get_tree().get_nodes_in_group("boss"):
		if not (e is Node2D) or e.get("is_dead") == true or out.has(e):
			continue
		if (e as Node2D).global_position.distance_to(player.global_position) > radius + (80.0 if e.is_in_group("boss") else 0.0):
			continue
		if is_avalon_target(e):
			out.append(e)
	return out


## Danio de Avalon contra un objetivo: enorme y proporcional a su vida.
static func avalon_damage(e: Node, base: int) -> int:
	var mh: int = int(e.get("max_health")) if e.get("max_health") != null else 300
	return maxi(base * 12, int(float(mh) * 0.45))


static func avalon(player: Node2D, base: int) -> void:
	var world: Node = player.get_parent()
	var skin: Node2D = player.get_node_or_null("Skin") as Node2D
	(load("res://scripts/float_text.gd") as Script).call("spawn", player, String(AVALON["name"]) + "!",
		AVALON["color"])
	if skin != null:
		skin.call("play", "slash", "north")
		var glow := skin.create_tween()
		glow.tween_property(skin, "modulate", Color(2.4, 2.1, 1.2), 0.3)
		glow.tween_property(skin, "modulate", Color.WHITE, 1.2)
	# El cielo se abre sobre el heroe.
	Fx.light_beam(world, player.global_position + Vector2(0, 6), 80.0, 420.0, Color(1, 0.92, 0.6, 0.95), 1.1)
	Fx.ring(world, player.global_position, 70.0, AVALON["color"], 0.6, 6.0)
	await player.get_tree().create_timer(0.45).timeout
	if not is_instance_valid(player):
		return
	var blade_tex: Texture2D = load("res://assets/ui/excalibur_grande.png") as Texture2D
	for t in avalon_targets(player):
		if not is_instance_valid(t):
			continue
		var p: Vector2 = (t as Node2D).global_position
		# Una Excalibur gigante de luz cae sobre cada objetivo.
		Fx.light_beam(world, p + Vector2(0, 4), 64.0, 400.0, Color(1, 0.9, 0.55, 0.9), 0.9)
		var blade := Sprite2D.new()
		blade.texture = blade_tex
		blade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		blade.scale = Vector2(2.6, 2.6)
		blade.modulate = Color(1.6, 1.4, 0.9, 0.0)
		blade.z_index = 21
		world.add_child(blade)
		blade.global_position = p + Vector2(0, -320)
		var fall := blade.create_tween()
		fall.tween_property(blade, "modulate:a", 1.0, 0.08)
		fall.parallel().tween_property(blade, "global_position", p + Vector2(0, -40), 0.28).set_ease(Tween.EASE_IN)
		fall.tween_interval(0.25)
		fall.tween_property(blade, "modulate:a", 0.0, 0.35)
		fall.tween_callback(blade.queue_free)
		await player.get_tree().create_timer(0.28).timeout
		if not is_instance_valid(player):
			return
		Fx.shake(player, 10.0, 0.4)
		Fx.pattern(world, p, Vector2(260, 180), Color(1, 0.9, 0.45, 0.8), 0.7, null, Fx.diamond(), 9.0, 0.9)
		Fx.ring(world, p, 130.0, Color(1, 1, 0.85), 0.5, 9.0)
		Fx.sparks(world, p + Vector2(0, -20), AVALON["color"], 30, 240.0)
		if is_instance_valid(t) and not t.get("is_dead") == true:
			t.call("take_damage", avalon_damage(t, base))
		await player.get_tree().create_timer(0.12).timeout
		if not is_instance_valid(player):
			return
	# Los demas enemigos cercanos no sufren dano: Excalibur no los reconoce.
	for e in player.get_tree().get_nodes_in_group("enemy"):
		if e is Node2D and not is_avalon_target(e) and e.get("is_dead") != true \
				and (e as Node2D).global_position.distance_to(player.global_position) < 340.0:
			(load("res://scripts/float_text.gd") as Script).call("spawn", e, "Inmune", Color(0.75, 0.75, 0.8))