extends "res://scripts/enemy.gd"
## Campeon de la mazmorra: enemigo poderoso, mas grande, con aura y una
## habilidad propia que se ve venir (zona roja en el suelo o destello):
##   slam    - salta sobre el jugador y parte el suelo (Verdugo)
##   nova    - rayos de sombra y explosion alrededor (Nigromante)
##   frenzy  - tres embestidas seguidas (Rey de los saqueadores)
##   blink   - se desvanece y reaparece a tu espalda (Caballero espectral)
## Excalibur los reconoce (grupo "elite").

@export_enum("slam", "nova", "frenzy", "blink") var ability: String = "slam"
@export var ability_cooldown: float = 6.0
@export var elite_scale: float = 1.35
@export var aura_color: Color = Color(1, 0.3, 0.2)

var _ab_timer: float = 3.0
var _casting: bool = false


func _ready() -> void:
	super._ready()
	add_to_group("elite")
	scale = Vector2(elite_scale, elite_scale)
	if name_label != null:
		name_label.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
		name_label.text = "★ " + display_name
	# Aura y luz.
	var aura := CPUParticles2D.new()
	aura.amount = 26
	aura.lifetime = 1.2
	aura.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	aura.emission_sphere_radius = 14.0
	aura.position = Vector2(0, -16)
	aura.gravity = Vector2(0, -30)
	aura.initial_velocity_min = 4.0
	aura.initial_velocity_max = 14.0
	aura.scale_amount_min = 1.5
	aura.scale_amount_max = 3.0
	aura.color = Color(aura_color, 0.7)
	aura.show_behind_parent = true
	add_child(aura)
	var light := PointLight2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	gt.width = 128
	gt.height = 128
	light.texture = gt
	light.color = aura_color
	light.energy = 0.7
	light.texture_scale = 1.6
	add_child(light)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if _casting:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	_ab_timer -= delta
	if _ab_timer <= 0.0 and _state == "" and _knock == Vector2.ZERO and _player_close(chase_radius):
		_ab_timer = ability_cooldown
		_cast()
		return
	super._physics_process(delta)


func _player_close(r: float) -> bool:
	return _player != null and is_instance_valid(_player) and not _player.is_in_group("dead") \
		and _player.global_position.distance_to(global_position) <= r


func _hurt_player_in(center: Vector2, radius: float, dmg: int, push: float) -> void:
	if not _player_close(99999.0):
		return
	if _player.global_position.distance_to(center) <= radius:
		_player.call("take_damage", dmg)
		if _player.has_method("knockback"):
			_player.call("knockback", (_player.global_position - center).normalized() * push)


func _cast() -> void:
	_casting = true
	match ability:
		"slam": await _slam()
		"nova": await _nova()
		"frenzy": await _frenzy()
		"blink": await _blink()
	if is_instance_valid(self):
		_casting = false
		_skin_item().modulate = skin_tint if _lpc != null else Color.WHITE


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


# ---------------------------------------------------------------- slam
func _slam() -> void:
	var target: Vector2 = _player.global_position
	var world: Node = _fx_parent()
	Fx.danger_zone(world, target, 72.0, 0.9)
	if _lpc != null:
		_lpc.call("play", "slash", _direction_name(target - global_position))
	await _wait(0.25)
	if is_dead:
		return
	# Salto en arco hasta el centro de la zona.
	var start: Vector2 = global_position
	var hop := func(k: float) -> void:
		global_position = start.lerp(target, k)
		if _lpc != null:
			_lpc.position.y = -sin(k * PI) * 46.0
	var tw := create_tween()
	tw.tween_method(hop, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	await tw.finished
	if is_dead:
		return
	Fx.shake(self, 9.0, 0.35)
	Fx.ring(world, target, 90.0, Color(1, 0.45, 0.25), 0.45, 8.0)
	Fx.pattern(world, target, Vector2(200, 140), Color(1, 0.4, 0.2, 0.7), 0.5, null, Fx.diamond(), 8.0)
	Fx.sparks(world, target, Color(0.6, 0.45, 0.35), 26, 220.0, 300.0)
	_hurt_player_in(target, 72.0, int(damage * 1.6), 220.0)
	await _wait(0.6)


# ---------------------------------------------------------------- nova
func _nova() -> void:
	var world: Node = _fx_parent()
	# Tres rayos de sombra hacia el jugador.
	if _lpc != null:
		_lpc.call("play", "slash", _direction_name(_player.global_position - global_position))
	for i in range(3):
		if is_dead or not _player_close(99999.0):
			return
		_bolt(world, (_player.global_position + Vector2(0, -18) - (global_position + Vector2(0, -24))).normalized()
			.rotated(randf_range(-0.12, 0.12)))
		await _wait(0.35)
	# Carga y explosion alrededor.
	Fx.danger_zone(world, global_position, 130.0, 1.1, Color(0.7, 0.2, 1.0))
	var glow := create_tween()
	glow.tween_property(_skin_item(), "modulate", Color(1.6, 0.8, 2.2), 1.0)
	await _wait(1.1)
	if is_dead:
		return
	Fx.shake(self, 7.0, 0.3)
	Fx.pattern(world, global_position, Vector2(300, 200), Color(0.65, 0.25, 1.0, 0.75), 0.6, null, Fx.dot(), 10.0)
	Fx.ring(world, global_position, 140.0, Color(0.8, 0.5, 1.0), 0.45, 8.0)
	_hurt_player_in(global_position, 130.0, int(damage * 1.4), 200.0)
	await _wait(0.4)


func _bolt(world: Node, dir: Vector2) -> void:
	var b := CPUParticles2D.new()
	b.amount = 24
	b.lifetime = 0.3
	b.local_coords = false
	b.gravity = Vector2.ZERO
	b.scale_amount_min = 2.5
	b.scale_amount_max = 5.0
	b.color = Color(0.7, 0.3, 1.0)
	b.z_index = 19
	world.add_child(b)
	b.global_position = global_position + Vector2(0, -24)
	var dist: float = 0.0
	while dist < 420.0 and is_instance_valid(b):
		b.global_position += dir * 7.0
		dist += 7.0
		if _player_close(99999.0) and b.global_position.distance_to(_player.global_position + Vector2(0, -18)) < 16.0:
			_player.call("take_damage", int(damage * 0.7))
			Fx.sparks(world, b.global_position, Color(0.8, 0.4, 1.0), 10, 100.0)
			break
		await get_tree().physics_frame
	if is_instance_valid(b):
		b.emitting = false
		get_tree().create_timer(0.4).timeout.connect(b.queue_free)


# ---------------------------------------------------------------- frenzy
func _frenzy() -> void:
	var world: Node = _fx_parent()
	for i in range(3):
		if is_dead or not _player_close(99999.0):
			return
		var dir: Vector2 = (_player.global_position - global_position).normalized()
		Fx.slash_arc(world, global_position + Vector2(0, -8) + dir * 14.0, dir, 40.0, Color(1, 0.2, 0.1, 0.6), 0.25, 6.0)
		var pulse := create_tween()
		pulse.tween_property(_skin_item(), "modulate", Color(2.0, 0.6, 0.5), 0.12)
		pulse.tween_property(_skin_item(), "modulate", skin_tint, 0.12)
		await _wait(0.28)
		if is_dead:
			return
		if _lpc != null:
			_lpc.call("play", "slash", _direction_name(dir))
		var t0: float = 0.0
		var hit: bool = false
		while t0 < 0.18:
			velocity = dir * 420.0
			move_and_slide()
			if not hit and _player_close(34.0 * elite_scale):
				hit = true
				_player.call("take_damage", damage)
				if _player.has_method("knockback"):
					_player.call("knockback", dir * 160.0)
				Fx.sparks(world, _player.global_position + Vector2(0, -18), Color(1, 0.45, 0.3), 10, 130.0)
			await get_tree().physics_frame
			t0 += get_physics_process_delta_time()
		velocity = Vector2.ZERO
		await _wait(0.15)


# ---------------------------------------------------------------- blink
func _blink() -> void:
	var world: Node = _fx_parent()
	Fx.pattern(world, global_position + Vector2(0, -20), Vector2(90, 110), Color(0.55, 0.85, 1.0, 0.7), 0.5,
		null, Fx.diamond(), 6.0)
	var out := create_tween()
	out.tween_property(self, "modulate:a", 0.0, 0.3)
	await out.finished
	if is_dead or not _player_close(99999.0):
		modulate.a = 1.0
		return
	# Reaparece detras del jugador (al lado contrario de donde mira).
	var facing: String = String(_player.get("facing")) if _player.get("facing") != null else "south"
	var back: Vector2 = {"south": Vector2(0, -1), "north": Vector2(0, 1), "east": Vector2(-1, 0),
		"west": Vector2(1, 0)}.get(facing, Vector2(0, -1))
	var spot: Vector2 = _player.global_position + back * 46.0
	if not test_move(Transform2D(0.0, spot), Vector2.ZERO):
		global_position = spot
	Fx.pattern(world, global_position + Vector2(0, -20), Vector2(90, 110), Color(0.55, 0.85, 1.0, 0.7), 0.5,
		null, Fx.diamond(), 6.0)
	var inn := create_tween()
	inn.tween_property(self, "modulate:a", 1.0, 0.2)
	await inn.finished
	# Golpe inmediato con una preparacion mas corta.
	_attack_timer = 0.0
	var to_p: Vector2 = _player.global_position - global_position
	var saved: float = windup_time
	windup_time = 0.25
	_try_start_attack(to_p)
	get_tree().create_timer(windup_time + 0.1).timeout.connect(func() -> void:
		if is_instance_valid(self):
			windup_time = saved)
