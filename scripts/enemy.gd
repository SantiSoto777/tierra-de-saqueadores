extends CharacterBody2D
## Enemigo de mazmorra con estadísticas editables por instancia.
## El jugador llama a take_damage() desde su zona de ataque.
## Cuando el enemigo golpea, reproduce una animación de ataque usando los frames AttackA.

signal defeated(enemy_id: StringName, display_name: String)
signal health_changed(current: int, maximum: int)
signal attack_started(enemy_id: StringName, display_name: String, facing: String)
signal detected(enemy_id: StringName, display_name: String)

@export var enemy_id: StringName = &"rat"
@export var display_name: String = "Rata"
@export var max_health: int = 150
@export var damage: int = 7
@export var speed: float = 62.0
@export var regen_delay: float = 10.0
@export var regen_per_second: int = 5
@export var chase_radius: float = 230.0
@export var patrol_distance: float = 80.0
@export var attack_cooldown: float = 1.0
@export var sprite_row_walk_south: int = 256
@export var animation_speed: float = 9.0
## Skin editable por instancia (texture y tinte del spritesheet).
@export var skin_texture: Texture2D = null
@export var skin_tint: Color = Color(1, 1, 1, 1)
## Filas de ataque de los spritesheets Gumdrop (AttackA: sur, este, norte, oeste).
@export var attack_row_south: int = 768
@export var attack_row_east: int = 832
@export var attack_row_north: int = 896
@export var attack_row_west: int = 960
@export var attack_frames: int = 6
@export var attack_animation_duration: float = 0.35
## Botin al morir: {"id_objeto": Vector2i(min, max)} (ids de Partida.ITEMS).
@export var drops: Dictionary = {}
## Segundos hasta reaparecer en su sitio (0 = no reaparece).
@export var respawn_time: float = 0.0
## Skin LPC (assets/lpc/skins/*.png); sustituye al spritesheet Gumdrop.
@export var lpc_skin: Texture2D = null
## Cuánto tiempo permanece el "!" después de perder al jugador.
@export var alert_duration: float = 1.2

@onready var hitbox: Area2D = $Hitbox
@onready var sprite: Sprite2D = $Sprite2D
@onready var name_label: Label = $NameLabel
@onready var hp_bar: ProgressBar = $HPBar as ProgressBar
@onready var alert_label: Label = $AlertMark as Label

var health: int = max_health
var is_dead: bool = false
var is_attacking: bool = false
var _spawn_position: Vector2
var _patrol_target: Vector2
var _anim_time: float = 0.0
var _attack_timer: float = 0.0
var _attack_anim_time: float = 0.0
var _attack_anim_row: int = 768
var _attack_facing: String = "south"
var _patrol_timer: float = 0.0
var _facing_row: int = 256
var _player: CharacterBody2D = null
var _time_since_damage: float = 0.0
var _regen_remainder: float = 0.0
var _is_chasing: bool = false
var _alert_timer: float = 0.0
var _lpc: Sprite2D = null
var _dir_name: String = "south"
## Ataque: "" (persigue), "windup" (se prepara) o "strike" (embiste).
var _state: String = ""
var _state_time: float = 0.0
var _strike_len: float = 0.35
var _hit_done: bool = false
var _lunge_dir: Vector2 = Vector2.DOWN
var _knock: Vector2 = Vector2.ZERO

const Fx = preload("res://scripts/fx.gd")

## Distancia a la que se para y prepara el golpe.
@export var attack_range: float = 42.0
## Segundos de preparacion antes de golpear (el aviso que ve el jugador).
@export var windup_time: float = 0.45
## Velocidad de la embestida.
@export var lunge_speed: float = 230.0
## Monedas al derrotarlo.
@export var coin_reward: int = 1


func _ready() -> void:
	add_to_group("enemy")
	_apply_difficulty()
	health = max_health
	_spawn_position = global_position
	_patrol_target = _spawn_position + Vector2(patrol_distance, 0.0)
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	name_label.text = display_name
	if skin_texture != null and sprite != null:
		sprite.texture = skin_texture
		sprite.modulate = skin_tint
	if lpc_skin != null:
		sprite.visible = false
		_lpc = Sprite2D.new()
		_lpc.name = "Skin"
		_lpc.set_script(load("res://scripts/lpc_sprite.gd") as Script)
		add_child(_lpc)
		_lpc.call("setup", lpc_skin)
		_lpc.modulate = skin_tint
		_fit_hitboxes()
		_lpc.call("play", "idle", "south")
	_set_frame(sprite_row_walk_south, 0)
	if alert_label != null:
		alert_label.visible = false
	_init_hp_bar()


func _init_hp_bar() -> void:
	if hp_bar == null:
		return
	if hp_bar.has_method("init_bar"):
		hp_bar.call("init_bar", float(max_health))
	else:
		hp_bar.max_value = max_health
		hp_bar.value = health
	hp_bar.visible = true


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Recupera vida tras 10 segundos sin recibir daño.
	_time_since_damage += delta
	if _time_since_damage >= regen_delay and health < max_health:
		_regen_remainder += float(regen_per_second) * delta
		var healed: int = int(_regen_remainder)
		if healed > 0:
			_regen_remainder -= float(healed)
			health = mini(health + healed, max_health)
			health_changed.emit(health, max_health)
			_update_hp_bar()

	_attack_timer = maxf(_attack_timer - delta, 0.0)

	# Detección del jugador: cada entrada al radio muestra el signo de exclamación.
	var detecting := false
	var to_player := Vector2.ZERO
	if _player != null and is_instance_valid(_player) and not _player.is_in_group("dead"):
		to_player = _player.global_position - global_position
		detecting = to_player.length() <= chase_radius
	_update_alert(detecting, delta)

	# Empujado por un golpe: retrocede y pierde el ataque que preparaba.
	if _knock.length() > 6.0:
		velocity = _knock
		move_and_slide()
		_knock = _knock.move_toward(Vector2.ZERO, 900.0 * delta)
		return
	_knock = Vector2.ZERO

	# Ataque en tres tiempos: preparacion (se ve venir), embestida con tajo
	# y recuperacion.
	if _state != "":
		_update_attack(delta)
		return

	_patrol_timer -= delta

	var direction := Vector2.ZERO
	if detecting:
		direction = to_player.normalized()
		_patrol_target = global_position

	if direction == Vector2.ZERO:
		if _patrol_timer <= 0.0 or global_position.distance_to(_patrol_target) < 8.0:
			_patrol_timer = 2.0
			if _patrol_target.distance_to(_spawn_position) < 4.0:
				_patrol_target = _spawn_position + Vector2(patrol_distance, 0.0)
			else:
				_patrol_target = _spawn_position
		direction = (_patrol_target - global_position).normalized()

	# Cerca del jugador se para y prepara el golpe.
	if detecting and to_player.length() <= attack_range:
		_try_start_attack(to_player)
		if _state != "":
			return
		direction = Vector2.ZERO
		_dir_name = _direction_name(to_player)
	velocity = direction * speed
	move_and_slide()
	_face(direction)
	_animate_walk(delta)


func _update_alert(detecting: bool, delta: float) -> void:
	if detecting:
		if not _is_chasing:
			_alert_timer = alert_duration
			if alert_label != null:
				alert_label.visible = true
			_play_actor_sound("alert")
			detected.emit(enemy_id, display_name)
		_is_chasing = true
		return

	if _is_chasing:
		_is_chasing = false
		_alert_timer = alert_duration

	if _alert_timer > 0.0:
		_alert_timer = maxf(_alert_timer - delta, 0.0)
		if _alert_timer <= 0.0 and alert_label != null:
			alert_label.visible = false


func _play_actor_sound(event: String) -> void:
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_actor_sound", String(enemy_id) + " " + display_name, event)


func _direction_name(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "east" if direction.x > 0.0 else "west"
	return "south" if direction.y > 0.0 else "north"


func _face(direction: Vector2) -> void:
	if _lpc != null:
		if direction.length_squared() > 0.0001:
			_dir_name = _direction_name(direction)
			_lpc.call("play", "walk", _dir_name)
		else:
			_lpc.call("play", "idle", _dir_name)
		return
	if absf(direction.x) > absf(direction.y):
		_facing_row = 320 if direction.x > 0.0 else 448
	elif absf(direction.y) > 0.01:
		_facing_row = 384 if direction.y < 0.0 else 256
	_set_frame(_facing_row, int(_anim_time) % 8)


func _attack_row(facing: String) -> int:
	match facing:
		"east": return attack_row_east
		"north": return attack_row_north
		"west": return attack_row_west
		_: return attack_row_south


func _set_frame(row: int, frame: int) -> void:
	if sprite == null or _lpc != null:
		return
	var rect: Rect2 = sprite.region_rect
	rect.position = Vector2(float(frame * 64), float(row))
	sprite.region_rect = rect


func _animate_walk(delta: float) -> void:
	if _lpc != null:
		return
	_anim_time += delta * animation_speed
	_set_frame(_facing_row, int(_anim_time) % 8)


func _animate_attack() -> void:
	if _lpc != null:
		return
	var progress: float = 1.0 - (_attack_anim_time / maxf(attack_animation_duration, 0.01))
	var frame: int = clampi(int(progress * float(attack_frames)), 0, attack_frames - 1)
	_set_frame(_attack_anim_row, frame)


## Empieza a preparar el golpe si ya puede atacar.
func _try_start_attack(to_player: Vector2) -> void:
	if _attack_timer > 0.0 or _player == null or not is_instance_valid(_player):
		return
	_play_actor_sound("attack")
	_state = "windup"
	_state_time = 0.0
	_hit_done = false
	is_attacking = true
	_lunge_dir = to_player.normalized()
	_attack_facing = _direction_name(to_player)
	_dir_name = _attack_facing
	if _lpc != null:
		_lpc.call("play", "idle", _attack_facing)
	else:
		_facing_row = {"east": 320, "west": 448, "north": 384}.get(_attack_facing, 256)
		_set_frame(_facing_row, 0)
	# Aviso en el suelo: media luna roja hacia donde va a golpear.
	Fx.slash_arc(_fx_parent(), global_position + Vector2(0, -8) + _lunge_dir * 10.0, _lunge_dir,
		attack_range * 0.75, Color(1, 0.15, 0.1, 0.55), windup_time, 5.0)


func _skin_item() -> CanvasItem:
	return _lpc if _lpc != null else sprite


func _update_attack(delta: float) -> void:
	_state_time += delta
	var skin_node: CanvasItem = _skin_item()
	var base: Color = skin_tint if _lpc != null else Color.WHITE
	match _state:
		"windup":
			# Retrocede un poco y parpadea en rojo: se ve venir.
			velocity = -_lunge_dir * 22.0 * (1.0 - _state_time / windup_time)
			move_and_slide()
			var pulse: float = 0.5 + 0.5 * sin(_state_time * 38.0)
			skin_node.modulate = base.lerp(Color(1.9, 0.55, 0.45), 0.35 + 0.5 * pulse)
			if _state_time >= windup_time:
				_start_strike()
		"strike":
			velocity = _lunge_dir * lunge_speed if _state_time < 0.12 else Vector2.ZERO
			move_and_slide()
			if not _hit_done and _state_time >= 0.08:
				_hit_done = true
				_resolve_hit()
			if _lpc == null:
				_attack_anim_time = maxf(_attack_anim_time - delta, 0.0)
				_animate_attack()
			if _state_time >= _strike_len:
				_state = ""
				is_attacking = false
				_attack_timer = attack_cooldown
				if _lpc != null:
					_lpc.call("play", "idle", _attack_facing)


func _start_strike() -> void:
	_state = "strike"
	_state_time = 0.0
	_skin_item().modulate = skin_tint if _lpc != null else Color.WHITE
	# Reapunta al jugador justo antes de lanzarse.
	if _player != null and is_instance_valid(_player):
		_lunge_dir = (_player.global_position - global_position).normalized()
		_attack_facing = _direction_name(_lunge_dir)
	_strike_len = attack_animation_duration
	if _lpc != null:
		_lpc.call("play", "slash", _attack_facing)
		_strike_len = maxf(float(_lpc.call("duration", "slash")), 0.3)
	else:
		_attack_anim_row = _attack_row(_attack_facing)
		_attack_anim_time = attack_animation_duration
	attack_started.emit(enemy_id, display_name, _attack_facing)


## Momento del impacto: si el jugador sigue al alcance recibe el golpe.
func _resolve_hit() -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_in_group("dead"):
		return
	var tip: Vector2 = global_position + Vector2(0, -12) + _lunge_dir * 16.0
	var target: Vector2 = _player.global_position + Vector2(0, -18)
	var world: Node = _fx_parent()
	var color: Color = Color(1, 0.35, 0.25) if bool(_lpc != null and lpc_skin.resource_path.contains("/animales/")) \
		else Color(1, 0.95, 0.85)
	Fx.slash_arc(world, global_position + Vector2(0, -14) + _lunge_dir * 8.0, _lunge_dir, 26.0, color, 0.2, 6.0)
	if tip.distance_to(target) <= attack_range * 0.8 + 8.0:
		if _player.has_method("take_damage"):
			_player.take_damage(damage)
		if _player.has_method("knockback"):
			_player.call("knockback", _lunge_dir * 150.0)
		Fx.sparks(world, target, Color(1, 0.45, 0.35), 12, 130.0)
	else:
		Fx.sparks(world, tip, Color(0.8, 0.75, 0.65, 0.7), 6, 60.0, 120.0)


## Empuje al recibir un golpe del jugador. Interrumpe la preparacion.
func knockback(impulse: Vector2) -> void:
	if is_dead:
		return
	_knock = impulse * 4.0
	if _state == "windup":
		_state = ""
		is_attacking = false
		_attack_timer = attack_cooldown * 0.5
		_skin_item().modulate = skin_tint if _lpc != null else Color.WHITE


func take_damage(amount: int) -> void:
	if is_dead:
		return
	_time_since_damage = 0.0
	_regen_remainder = 0.0
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	_update_hp_bar()
	_flash()
	if health <= 0:
		_play_actor_sound("death")
		_die()
	else:
		_play_actor_sound("hurt")


func _update_hp_bar() -> void:
	if hp_bar == null:
		return
	if hp_bar.has_method("update_bar"):
		hp_bar.call("update_bar", float(health))
	else:
		hp_bar.value = health


func _flash() -> void:
	var target: CanvasItem = _lpc if _lpc != null else sprite
	var base: Color = skin_tint if _lpc != null else Color.WHITE
	var tween := create_tween()
	tween.tween_property(target, "modulate", Color.WHITE * 3.0, 0.06)
	tween.tween_property(target, "modulate", base, 0.12)


func _die() -> void:
	is_dead = true
	is_attacking = false
	_is_chasing = false
	_alert_timer = 0.0
	if alert_label != null:
		alert_label.visible = false
	velocity = Vector2.ZERO
	set_physics_process(false)
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)
	if hitbox != null:
		hitbox.monitoring = false
	_state = ""
	_knock = Vector2.ZERO
	_skin_item().modulate = skin_tint if _lpc != null else Color.WHITE
	defeated.emit(enemy_id, display_name)
	# Cada enemigo derrotado da una moneda.
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null:
		partida.call("add_coins", coin_reward)
	Fx.coin_pop(_fx_parent(), global_position + Vector2(0, -20), coin_reward)
	_drop_loot()
	name_label.text = "Derrotado"
	var tween := create_tween()
	if _lpc != null:
		_lpc.call("play", "hurt")
		tween.tween_interval(0.7)
	tween.tween_property(self, "modulate:a", 0.0, 0.45)
	if respawn_time > 0.0:
		tween.tween_interval(respawn_time)
		tween.tween_callback(_respawn)
	else:
		tween.tween_callback(queue_free)


## Reparte el botin (cantidad aleatoria) y lo muestra flotando.
func _drop_loot() -> void:
	var partida: Node = get_node_or_null("/root/Partida")
	if partida == null:
		return
	var FloatText: Script = load("res://scripts/float_text.gd") as Script
	for id in drops.keys():
		var r: Vector2i = drops[id]
		var n: int = randi_range(r.x, r.y)
		if n <= 0:
			continue
		n = maxi(1, int(round(float(n) * float(partida.call("diff")["loot"]))))
		partida.call("add_item", String(id), n)
		var info: Dictionary = partida.call("item_info", String(id))
		FloatText.call("spawn", self, "+%d %s" % [n, info.get("name", id)])
	# A veces sueltan una bomba (para la otra mano).
	if randf() < 0.08 * float(partida.call("diff")["loot"]):
		partida.call("add_item", "bomba", 1)
		FloatText.call("spawn", self, "+1 Bomba", Color(1, 0.7, 0.4))


## Vuelve a aparecer en su punto de origen con la vida completa.
func _respawn() -> void:
	global_position = _spawn_position
	health = max_health
	_update_hp_bar()
	is_dead = false
	name_label.text = display_name
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", false)
	if hitbox != null:
		hitbox.monitoring = true
	set_physics_process(true)
	if _lpc != null:
		_lpc.call("play", "idle", "south")
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.6)


## Ajusta la colision y la zona de dano a la forma de la skin: humanos con el
## torso sobre los pies; animales mas anchos y bajos.
func _fit_hitboxes() -> void:
	var animal: String = ""
	if lpc_skin != null and lpc_skin.resource_path.contains("/animales/"):
		animal = lpc_skin.resource_path.get_file().get_basename()
	var body_size := Vector2(20, 10)
	var hurt_pos := Vector2(0, -20)
	var hurt_r: float = 14.0
	match animal:
		"lobo", "jabali":
			body_size = Vector2(30, 12)
			hurt_pos = Vector2(0, -14)
			hurt_r = 20.0
			attack_range = maxf(attack_range, 48.0)
		"escorpion":
			body_size = Vector2(30, 18)
			hurt_pos = Vector2(0, -18)
			hurt_r = 22.0
			attack_range = maxf(attack_range, 50.0)
		"rata":
			body_size = Vector2(22, 10)
			hurt_pos = Vector2(0, -10)
			hurt_r = 15.0
	var body := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body != null:
		var r := RectangleShape2D.new()
		r.size = body_size
		body.shape = r
		body.position = Vector2(0, -body_size.y * 0.5)
	var hurt := get_node_or_null("Hitbox/CollisionShape2D") as CollisionShape2D
	if hurt != null:
		var c := CircleShape2D.new()
		c.radius = hurt_r
		hurt.shape = c
		hurt.position = hurt_pos
	# Nombre y barra de vida por encima de la cabeza.
	# Humanos: 10 px mas arriba; animales (mas bajos): 14 px mas abajo.
	var shift: float = -10.0 if animal == "" else 14.0
	for n in [name_label, hp_bar, alert_label]:
		if n != null:
			(n as Control).position.y += shift


## Escala vida, dano y agresividad segun la dificultad elegida.
func _apply_difficulty() -> void:
	var partida: Node = get_node_or_null("/root/Partida")
	if partida == null:
		return
	var d: Dictionary = partida.call("diff")
	max_health = maxi(1, int(round(float(max_health) * float(d["enemy_hp"]))))
	damage = maxi(1, int(round(float(damage) * float(d["enemy_dmg"]))))
	var aggro: float = float(d["aggro"])
	chase_radius *= aggro
	attack_cooldown /= aggro
	windup_time /= sqrt(aggro)
	speed *= 1.0 + (aggro - 1.0) * 0.5


## Los efectos van a la raiz de la escena, no dentro de "Enemigos" (otros
## scripts recorren ese nodo esperando solo enemigos).
func _fx_parent() -> Node:
	var s: Node = get_tree().current_scene
	return s if s != null else get_parent()
