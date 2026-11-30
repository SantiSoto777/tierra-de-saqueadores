extends CharacterBody2D
## Jugador de mazmorra: movimiento 8 direcciones, ataques y estadísticas editables.
## Controles: WASD/flechas, Shift correr,
##   Espacio/J/clic izquierdo: usar lo que lleva en la mano (ranura seleccionada)
##   Clic derecho/F: usar la otra mano (mantener con escudo = bloquear)
##   X: intercambiar mano y otra mano, K: ataque especial de la espada.

const Fx = preload("res://scripts/fx.gd")
const Specials = preload("res://scripts/special_attacks.gd")

signal attack_started(direction: String)
signal attack_performed(damage: int, is_special: bool)
signal health_changed(current: int, maximum: int)
signal special_cooldown_changed(remaining: float, total: float)
signal coins_changed(total: int, gained: int)
signal died

@export var speed: float = 130.0
@export var run_speed: float = 210.0
@export var max_health: int = 100
@export var base_damage: int = 10
@export var special_damage: int = 30
@export var special_cooldown: float = 4.0
@export var coins: int = 0
@export var regen_delay: float = 10.0
@export var regen_per_second: int = 8
@export var special_effect_scene: PackedScene = preload("res://scenes/special_effect.tscn")
## Skin LPC del jugador (animaciones de caminar, tajo, herido...).
@export var lpc_skin: Texture2D = preload("res://assets/lpc/skins/aventurero.png")
## Danio sin arma equipada.
@export var unarmed_damage: int = 4

@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var attack_area: Area2D = $AttackArea

## Zona del ataque segun la direccion, medida desde los pies del personaje
## (el torso de las skins LPC queda unos 20 px por encima).
const ATTACK_OFFSETS := {
	"south": Vector2(0, 6),
	"east": Vector2(26, -18),
	"north": Vector2(0, -46),
	"west": Vector2(-26, -18),
}

var facing: String = "south"
var is_attacking: bool = false
var health: int = max_health
var is_dead: bool = false
var is_regenerating: bool = false
var _special_timer: float = 0.0
var _time_since_damage: float = 0.0
var _regen_remainder: float = 0.0
var _lpc: Sprite2D = null
var _partida: Node = null
var _light: PointLight2D = null
var _base_light_scale: float = 0.0
## Objetos dibujados en las manos (held_items.gd).
var _held: Node2D = null
## Con escudo en la otra mano y clic derecho/F mantenido.
var blocking: bool = false
## Mantener el bloqueo sin tecla (mandos, pruebas).
var hold_block: bool = false
var _off_cooldown: float = 0.0
var _skin_path: String = ""
var _gear_levels: Vector2i = Vector2i(-1, -1)
var _knock: Vector2 = Vector2.ZERO


## Empuje al recibir un golpe (con el escudo alzado apenas te mueve).
func knockback(impulse: Vector2) -> void:
	if is_dead:
		return
	_knock = impulse * (0.25 if blocking else 1.0)


func _ready() -> void:
	add_to_group("player")
	attack_area.monitoring = false
	_partida = get_node_or_null("/root/Partida")
	if _partida != null:
		lpc_skin = load(String(_partida.call("hero_skin_path"))) as Texture2D
		coins = int(_partida.coins)
		_partida.coins_changed.connect(_on_partida_coins)
		_partida.gear_changed.connect(_on_gear_changed)
		max_health = _max_health_from_gear()
		health = max_health
		_gear_levels = Vector2i(int(_partida.armor_level), int(_partida.weapon_level))
	if lpc_skin != null:
		_fit_hitboxes()
		for n in ["NinjaP3", "SwordBG", "SwordFG"]:
			var old: CanvasItem = get_node_or_null(n) as CanvasItem
			if old != null:
				old.visible = false
		_lpc = Sprite2D.new()
		_lpc.name = "Skin"
		_lpc.set_script(load("res://scripts/lpc_sprite.gd") as Script)
		add_child(_lpc)
		_lpc.call("setup", lpc_skin)
		_skin_path = lpc_skin.resource_path
		_held = Node2D.new()
		_held.name = "Manos"
		_held.set_script(load("res://scripts/held_items.gd") as Script)
		add_child(_held)
		_held.call("attach", _lpc)
	if _partida != null:
		_partida.selected_changed.connect(_on_selected_slot)
		_partida.inventory_changed.connect(_apply_equipment)
	call_deferred("_apply_equipment")
	_play_animation("idle_" + facing)
	health_changed.emit(health, max_health)
	special_cooldown_changed.emit(0.0, special_cooldown)
	coins_changed.emit(coins, 0)


func _physics_process(delta: float) -> void:
	_tick_skills(delta)
	_off_cooldown = maxf(_off_cooldown - delta, 0.0)
	_update_block()

	# Regeneración fuera de combate.
	_time_since_damage += delta
	if not is_dead and _time_since_damage >= regen_delay and health < max_health:
		is_regenerating = true
		_regen_remainder += float(regen_per_second) * delta
		var healed: int = int(_regen_remainder)
		if healed > 0:
			_regen_remainder -= float(healed)
			var new_health: int = mini(health + healed, max_health)
			if new_health != health:
				health = new_health
				health_changed.emit(health, max_health)
	else:
		is_regenerating = false

	_update_statuses(delta)
	if is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	# Empujado por un golpe enemigo.
	if _knock.length() > 6.0:
		velocity = _knock
		move_and_slide()
		_knock = _knock.move_toward(Vector2.ZERO, 1000.0 * delta)
		return

	if is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var input_vector := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down")
	)
	if Input.is_key_pressed(KEY_A):
		input_vector.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		input_vector.x += 1.0
	if Input.is_key_pressed(KEY_W):
		input_vector.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		input_vector.y += 1.0
	input_vector = input_vector.limit_length(1.0)

	var moving := input_vector.length_squared() > 0.01
	if moving:
		facing = _direction_name(input_vector)
		var running := Input.is_key_pressed(KEY_SHIFT) and not blocking
		velocity = input_vector * (run_speed if running else speed) * (0.45 if blocking else 1.0) \
			* speed_multiplier()
		_play_animation(("run_" if running else "walk_") + facing)
	else:
		velocity = Vector2.ZERO
		_play_animation("idle_" + facing)

	move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if _partida != null and event.keycode >= KEY_1 and event.keycode <= KEY_6:
			_partida.call("select", int(event.keycode - KEY_1))
			return
		if event.keycode == KEY_Q:
			use_item()
			return
		if event.keycode == KEY_G and _partida != null:
			drop_selected()
			return
		if event.keycode == KEY_V and _partida != null:
			var it: Dictionary = _partida.call("selected_item")
			if not it.is_empty() and _partida.call("store_slot", int(_partida.selected)):
				(load("res://scripts/float_text.gd") as Script).call("spawn", self,
					"%s a la mochila" % it["name"], Color(0.7, 0.9, 1))
			return
		if event.keycode == KEY_I or event.keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
			(load("res://scripts/inventory_menu.gd") as Script).call("toggle", get_tree())
			return
		if event.keycode == KEY_SPACE or event.keycode == KEY_J:
			attack(false)
		elif event.keycode in SKILL_KEYS:
			use_skill(SKILL_KEYS.find(event.keycode))
		elif event.keycode == KEY_F:
			use_offhand()
		elif event.keycode == KEY_X and _partida != null:
			_partida.call("swap_offhand")
	elif event is InputEventMouseButton and event.pressed:
		if _partida != null and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_partida.call("select", (int(_partida.selected) + 5) % 6)
			return
		if _partida != null and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_partida.call("select", (int(_partida.selected) + 1) % 6)
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			attack(false)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			use_offhand()


func _direction_name(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "east" if direction.x > 0.0 else "west"
	return "south" if direction.y > 0.0 else "north"


func _play_animation(anim_name: String) -> void:
	if _lpc != null:
		var parts: PackedStringArray = anim_name.split("_")
		_lpc.call("play", parts[0], parts[1])
		return
	if anim_player.current_animation != anim_name or not anim_player.is_playing():
		anim_player.play(anim_name)


## Espacio/clic: usa lo que lleva en la mano. Con `is_special` (K) lanza el
## ataque especial de la espada segun su nivel.
func attack(is_special: bool = false) -> void:
	if is_attacking or is_dead:
		return
	if is_special:
		use_skill(0)
		return
	var it: Dictionary = _partida.call("selected_item") if _partida != null else {"kind": "weapon"}
	var kind: String = "" if it.is_empty() else String(it["kind"])
	match kind:
		"heal":
			use_item()
		"throw":
			if _partida != null and int(_partida.call("count_item", it["id"])) > 0:
				_partida.call("remove_item", String(it["id"]), 1)
				_throw_bomb(int(it["value"]))
		"speed":
			_cast_bolt(false)
		"light":
			_flame_burst(false)
		"shield":
			_melee(maxi(unarmed_damage, 5), false, 90.0)
		_:
			# Arma, herramienta o punos.
			_melee(current_damage(), false)


## Clic derecho / F: usa la otra mano. El escudo bloquea mientras se mantiene.
func use_offhand() -> void:
	if is_dead or is_attacking or _partida == null:
		return
	var off: Dictionary = _partida.call("offhand_item")
	if off.is_empty():
		(load("res://scripts/float_text.gd") as Script).call("spawn", self, "Otra mano vacia (I para equipar)",
			Color(0.8, 0.85, 1))
		return
	match String(off["kind"]):
		"shield":
			pass  # _update_block se encarga mientras se mantiene pulsado.
		"heal":
			var healed: int = int(off["value"])
			_partida.call("consume_offhand")
			_heal(healed)
		"throw":
			_partida.call("consume_offhand")
			_throw_bomb(int(off["value"]))
		"speed":
			_dash()
		"light":
			_flame_burst(true)
		"weapon":
			_melee(int(round(float(off["value"]) * 0.7)), true)
		_:
			_melee(unarmed_damage, true)


## Tajo / golpe cuerpo a cuerpo con lo que haya en la mano.
func _melee(damage: int, offhand: bool, knock: float = 30.0) -> void:
	is_attacking = true
	velocity = Vector2.ZERO
	attack_area.position = ATTACK_OFFSETS[facing]
	attack_area.monitoring = true
	attack_started.emit(facing)
	attack_performed.emit(damage, false)
	if _lpc != null:
		_lpc.call("play", "slash", facing)
	else:
		anim_player.play("attack_" + facing)
	if _held != null:
		_held.call("swing", offhand, 0.3)
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_actor_sound", "player", "attack")
	var dir: Vector2 = Specials.DIR_VEC[facing]
	Fx.slash_arc(get_parent(), global_position + Vector2(0, -16) + dir * 6.0, dir, 26.0,
		Color(1, 1, 1, 0.75), 0.18, 4.0)

	# Pequeña espera para que el área detecte los cuerpos antes de aplicar daño.
	await get_tree().create_timer(0.08).timeout
	var hit_targets: Dictionary = {}
	for area in attack_area.get_overlapping_areas():
		var target: Node = _find_damage_target(area)
		if target != null and not hit_targets.has(target):
			hit_targets[target] = true
			if target.has_method("take_damage"):
				target.take_damage(damage)
				if target.has_method("knockback") and target is Node2D:
					target.call("knockback", ((target as Node2D).global_position - global_position).normalized() * knock)
				Fx.sparks(get_parent(), (target as Node2D).global_position + Vector2(0, -14), Color(1, 0.95, 0.7), 8)

	if _lpc != null:
		await get_tree().create_timer(float(_lpc.call("duration", "slash")) - 0.08).timeout
	else:
		await anim_player.animation_finished
	attack_area.monitoring = false
	is_attacking = false


## Teclas de las habilidades de la espada (una mas por cada mejora).
const SKILL_KEYS: Array = [KEY_K, KEY_L, KEY_O, KEY_P]
const SKILL_KEY_NAMES: Array = ["K", "L", "O", "P"]

## Enfriamiento restante de cada habilidad.
var _skill_cd: Array = [0.0, 0.0, 0.0, 0.0]


## Cuantas habilidades tiene el arma de la mano: la espada propia una por
## nivel (nivel 0 = 1 ... nivel 3 = 4); otras armas, solo la basica.
func skills_unlocked() -> int:
	if _partida == null:
		return 1
	var it: Dictionary = _partida.call("selected_item")
	if it.is_empty() or String(it["kind"]) != "weapon":
		return 0
	if String(it["id"]) == "espada_hierro":
		return int(_partida.weapon_level) + 1
	if String(it["id"]) == "excalibur":
		return 0
	return 1


func holding_excalibur() -> bool:
	return _partida != null and bool(_partida.call("has_selected", "excalibur"))


## Estado de las habilidades para la barra del HUD.
func skill_state() -> Array:
	var out: Array = []
	if holding_excalibur():
		var left: float = float(_partida.call("excalibur_cooldown_left"))
		out.append({"key": "K", "name": Specials.AVALON["name"], "cd": left,
			"total": float(Specials.AVALON["cooldown"]), "locked": false, "color": Specials.AVALON["color"],
			"excalibur": true})
		return out
	var n: int = skills_unlocked()
	for i in range(4):
		var spec: Dictionary = Specials.info(i)
		out.append({"key": SKILL_KEY_NAMES[i], "name": spec["name"], "cd": float(_skill_cd[i]),
			"total": float(spec["cooldown"]), "locked": i >= n, "color": spec["color"], "excalibur": false})
	return out


func _tick_skills(delta: float) -> void:
	for i in range(4):
		if float(_skill_cd[i]) > 0.0:
			_skill_cd[i] = maxf(float(_skill_cd[i]) - delta, 0.0)
	_special_timer = float(_skill_cd[0])
	if _special_timer > 0.0 or special_cooldown > 0.0:
		special_cooldown_changed.emit(_special_timer, special_cooldown)


## Usa la habilidad `index` (0 = K, 1 = L, 2 = O, 3 = P).
func use_skill(index: int) -> void:
	if is_attacking or is_dead:
		return
	var ft: Script = load("res://scripts/float_text.gd") as Script
	if index == 0 and holding_excalibur():
		_cast_avalon()
		return
	var it: Dictionary = _partida.call("selected_item") if _partida != null else {"kind": "weapon", "id": ""}
	if it.is_empty() or String(it["kind"]) != "weapon":
		ft.call("spawn", self, "Necesitas un arma en la mano", Color(1, 0.7, 0.5))
		return
	if index >= skills_unlocked():
		ft.call("spawn", self, "Mejora tu espada con el herrero para desbloquear %s" % Specials.info(index)["name"],
			Color(0.8, 0.8, 1))
		return
	if float(_skill_cd[index]) > 0.0:
		return
	var spec: Dictionary = Specials.info(index)
	_skill_cd[index] = float(spec["cooldown"])
	if index == 0:
		special_cooldown = float(spec["cooldown"])
	is_attacking = true
	velocity = Vector2.ZERO
	var dmg: int = maxi(current_damage(), special_damage / 3)
	attack_performed.emit(int(round(float(dmg) * float(spec["mult"]))), true)
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "start")
	await Specials.cast(self, index, dmg)
	is_attacking = false


## Excalibur: Juicio de Avalon. Solo hiere a bandidos, campeones y al dragon;
## tarda 5 minutos en recargarse (se guarda con la partida).
func _cast_avalon() -> void:
	var ft: Script = load("res://scripts/float_text.gd") as Script
	var left: float = float(_partida.call("excalibur_cooldown_left"))
	if left > 0.0:
		ft.call("spawn", self, "Excalibur se recarga: %d:%02d" % [int(left) / 60, int(left) % 60], Color(1, 0.9, 0.5))
		return
	if Specials.avalon_targets(self).is_empty():
		ft.call("spawn", self, "Excalibur solo responde ante bandidos, campeones y el dragon", Color(1, 0.9, 0.6))
		return
	_partida.call("start_excalibur_cooldown")
	is_attacking = true
	velocity = Vector2.ZERO
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "start")
	await Specials.avalon(self, current_damage())
	is_attacking = false

func _heal(amount: int) -> void:
	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "start")
	(load("res://scripts/float_text.gd") as Script).call("spawn", self, "+%d" % amount, Color(0.5, 1, 0.5))
	if _lpc != null:
		var tw := create_tween()
		tw.tween_property(_lpc, "modulate", Color(0.6, 1.6, 0.6), 0.12)
		tw.tween_property(_lpc, "modulate", Color.WHITE, 0.3)
	Fx.pattern(get_parent(), global_position + Vector2(0, -18), Vector2(60, 70), Color(0.5, 1, 0.55, 0.8),
		0.5, null, Fx.dot(), 6.0, 0.8)


## Escudo en la otra mano: bloquea mientras se mantiene clic derecho o F.
func _update_block() -> void:
	var want: bool = false
	if not is_dead and not is_attacking and _partida != null:
		var off: Dictionary = _partida.call("offhand_item")
		if not off.is_empty() and String(off["kind"]) == "shield":
			want = hold_block or Input.is_key_pressed(KEY_F) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	set_blocking(want)


func set_blocking(on: bool) -> void:
	if on == blocking:
		return
	blocking = on
	if _held != null:
		_held.set("blocking", on)


## Lanza una bomba hacia donde mira: cae y explota en area.
func _throw_bomb(damage: int) -> void:
	is_attacking = true
	if _lpc != null:
		_lpc.call("play", "slash", facing)
	var world: Node = get_parent()
	var bomb := Sprite2D.new()
	bomb.texture = load("res://assets/ui/iconos/bomba.png") as Texture2D
	bomb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bomb.z_index = 18
	world.add_child(bomb)
	var start: Vector2 = global_position + Vector2(0, -20)
	var target: Vector2 = global_position + Specials.DIR_VEC[facing] * 110.0
	bomb.global_position = start
	var fly := func(k: float) -> void:
		bomb.global_position = start.lerp(target, k) + Vector2(0, -sin(k * PI) * 46.0)
		bomb.rotation = k * TAU
	var tw := bomb.create_tween()
	tw.tween_method(fly, 0.0, 1.0, 0.45)
	await get_tree().create_timer(0.2).timeout
	is_attacking = false
	await tw.finished
	# Mecha.
	var fl := bomb.create_tween().set_loops(4)
	fl.tween_property(bomb, "modulate", Color(2, 1.2, 0.6), 0.08)
	fl.tween_property(bomb, "modulate", Color.WHITE, 0.08)
	await get_tree().create_timer(0.6).timeout
	if not is_instance_valid(bomb):
		return
	var c: Vector2 = bomb.global_position
	bomb.queue_free()
	Fx.pattern(world, c, Vector2(150, 110), Color(1, 0.55, 0.15, 0.95), 0.45, null, Fx.dot(), 8.0)
	Fx.ring(world, c, 70.0, Color(1, 0.8, 0.3), 0.35, 7.0)
	Fx.sparks(world, c, Color(1, 0.6, 0.2), 26, 220.0)
	Fx.shake(self, 6.0, 0.25)
	Fx.hit_area(self, c, 64.0, damage, 110.0)
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "back")


## Baculo en la mano: rayo magico que viaja en linea recta.
func _cast_bolt(offhand: bool) -> void:
	if _off_cooldown > 0.0:
		return
	_off_cooldown = 0.6
	is_attacking = true
	if _lpc != null:
		_lpc.call("play", "slash", facing)
	if _held != null:
		_held.call("swing", offhand, 0.25)
	var world: Node = get_parent()
	var dir: Vector2 = Specials.DIR_VEC[facing]
	var bolt := CPUParticles2D.new()
	bolt.amount = 30
	bolt.lifetime = 0.3
	bolt.local_coords = false
	bolt.gravity = Vector2.ZERO
	bolt.scale_amount_min = 2.0
	bolt.scale_amount_max = 4.5
	bolt.color = Color(0.7, 0.55, 1.0)
	bolt.z_index = 19
	world.add_child(bolt)
	bolt.global_position = global_position + Vector2(0, -18) + dir * 14.0
	await get_tree().create_timer(0.12).timeout
	is_attacking = false
	var dist: float = 0.0
	var hit: Array = []
	while dist < 240.0 and is_instance_valid(bolt):
		bolt.global_position += dir * 12.0
		dist += 12.0
		if Fx.hit_area(self, bolt.global_position, 14.0, 12, 30.0, hit) > 0:
			break
		await get_tree().physics_frame
	if is_instance_valid(bolt):
		Fx.pattern(world, bolt.global_position, Vector2(56, 56), Color(0.75, 0.6, 1, 0.9), 0.3, null,
			Fx.diamond(), 5.0, 0.8)
		bolt.emitting = false
		get_tree().create_timer(0.4).timeout.connect(bolt.queue_free)


## Antorcha: llamarada corta delante del heroe.
func _flame_burst(offhand: bool) -> void:
	if _off_cooldown > 0.0:
		return
	_off_cooldown = 0.9
	is_attacking = true
	if _lpc != null:
		_lpc.call("play", "slash", facing)
	if _held != null:
		_held.call("swing", offhand, 0.3)
	var dir: Vector2 = Specials.DIR_VEC[facing]
	var c: Vector2 = global_position + Vector2(0, -14) + dir * 34.0
	Fx.pattern(get_parent(), c, Vector2(80, 64), Color(1, 0.5, 0.12, 0.95), 0.4, null, Fx.dot(), 7.0, 0.8)
	Fx.sparks(get_parent(), c, Color(1, 0.7, 0.2), 18, 120.0, -60.0)
	Fx.hit_area(self, c, 30.0, 9, 40.0)
	await get_tree().create_timer(0.3).timeout
	is_attacking = false


## Baculo en la otra mano: esquiva rapida hacia donde mira.
func _dash() -> void:
	if _off_cooldown > 0.0:
		return
	_off_cooldown = 1.1
	var dir: Vector2 = Specials.DIR_VEC[facing]
	Fx.pattern(get_parent(), global_position + Vector2(0, -16), Vector2(50, 60), Color(0.6, 0.8, 1, 0.8), 0.35,
		null, Fx.diamond(), 5.0, 0.8)
	for i in range(8):
		move_and_collide(dir * 9.0)
		await get_tree().physics_frame


func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	if _partida != null:
		_partida.call("add_coins", amount)
		return
	coins += amount
	coins_changed.emit(coins, amount)


func _on_selected_slot(_i: int) -> void:
	_apply_equipment()
	_refresh_skin()


## Con su espada en la mano usa la skin con espada; con otra cosa, sin ella.
func _refresh_skin() -> bool:
	if _lpc == null or _partida == null:
		return false
	var path: String = String(_partida.call("hero_skin_path"))
	if path == _skin_path:
		return false
	_skin_path = path
	var a: String = String(_lpc.get("anim"))
	var d: String = String(_lpc.get("dir"))
	_lpc.call("setup", load(path) as Texture2D)
	_lpc.call("play", a, d)
	return true


func _on_partida_coins(total: int, gained: int) -> void:
	coins = total
	coins_changed.emit(total, gained)


## La armadura o la espada han cambiado: nueva skin, vida maxima y destello.
func _on_gear_changed() -> void:
	if _partida == null:
		return
	var old_max: int = max_health
	max_health = _max_health_from_gear()
	health = mini(health + maxi(max_health - old_max, 0), max_health)
	health_changed.emit(health, max_health)
	var levels: Vector2i = Vector2i(int(_partida.armor_level), int(_partida.weapon_level))
	var changed_levels: bool = levels != _gear_levels
	_gear_levels = levels
	if _refresh_skin() and changed_levels:
		var tw := create_tween()
		tw.tween_property(_lpc, "modulate", Color(1.8, 1.6, 0.8), 0.15)
		tw.tween_property(_lpc, "modulate", Color.WHITE, 0.5)


func _find_damage_target(area: Area2D) -> Node:
	var candidates: Array[Node] = [area.owner, area.get_parent(), area]
	for candidate in candidates:
		if candidate != null and candidate.has_method("take_damage"):
			return candidate
	return null


func take_damage(amount: int) -> void:
	if is_dead:
		return
	_time_since_damage = 0.0
	_regen_remainder = 0.0
	is_regenerating = false
	if _partida != null:
		var mult: float = float(_partida.call("equipped_value", "shield", 1.0)) * \
			(1.0 - float(_partida.call("armor")["defense"])) * (1.0 - float(_partida.call("stat", "defense")))
		if blocking:
			# Bloqueo con escudo: casi todo el golpe se queda en el escudo.
			mult *= 0.15
			Fx.sparks(get_parent(), global_position + Vector2(0, -18) + Specials.DIR_VEC[facing] * 10.0,
				Color(0.85, 0.9, 1), 10, 120.0)
			var ajustes: Node = get_node_or_null("/root/Ajustes")
			if ajustes != null:
				ajustes.call("play_sfx", "hover")
		amount = maxi(0 if blocking else 1, int(round(amount * mult)))
	if amount <= 0:
		(load("res://scripts/float_text.gd") as Script).call("spawn", self, "Bloqueo", Color(0.8, 0.9, 1))
		return
	var audio_manager: Node = get_node_or_null("/root/Ajustes")
	if audio_manager != null:
		audio_manager.call("play_actor_sound", "player", "hurt")
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	if _lpc != null:
		var tw := create_tween()
		tw.tween_property(_lpc, "modulate", Color(1, 0.4, 0.4), 0.06)
		tw.tween_property(_lpc, "modulate", Color.WHITE, 0.15)
	if health <= 0:
		_die()


func _die() -> void:
	is_dead = true
	add_to_group("dead")
	velocity = Vector2.ZERO
	if _lpc != null:
		_lpc.call("play", "hurt")
	else:
		anim_player.play("idle_" + facing)
	died.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(1.0, 0.4, 0.4, 1.0), 0.3)


## Danio del ataque normal segun el arma equipada en la barra.
func current_damage() -> int:
	if _partida == null:
		return base_damage
	var dmg: float = float(_partida.call("equipped_value", "weapon", unarmed_damage))
	return int(round(dmg * (1.0 + float(_partida.call("stat", "damage")))))


## Q: usa el objeto seleccionado (pociones).
func use_item() -> void:
	if _partida == null or is_dead:
		return
	var healed: int = int(_partida.call("use_selected"))
	if healed <= 0:
		# Q con algo que no se bebe: prueba con la otra mano (pociones).
		var off: Dictionary = _partida.call("offhand_item")
		if off.is_empty() or String(off["kind"]) != "heal":
			return
		healed = int(off["value"])
		_partida.call("consume_offhand")
	_heal(healed)


## Aplica el objeto equipado: la antorcha agranda la luz del jugador.
func _apply_equipment() -> void:
	if _partida == null:
		return
	if _light == null:
		_light = get_node_or_null("LuzJugador") as PointLight2D
		if _light != null:
			_base_light_scale = _light.texture_scale
	var torch: float = float(_partida.call("equipped_value", "light", 0.0))
	if torch > 0.0:
		if _light == null:
			_light = PointLight2D.new()
			_light.name = "LuzJugador"
			var grad := Gradient.new()
			grad.set_color(0, Color(1, 1, 1, 1))
			grad.set_color(1, Color(1, 1, 1, 0))
			var gt := GradientTexture2D.new()
			gt.gradient = grad
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1, 0.5)
			gt.width = 256
			gt.height = 256
			_light.texture = gt
			_light.color = Color(1, 0.8, 0.5)
			_light.energy = 0.0
			add_child(_light)
		_light.visible = true
		_light.texture_scale = torch * 1.4
		_light.energy = 1.0
		_light.color = Color(1, 0.75, 0.45)
	elif _light != null:
		if _base_light_scale > 0.0:
			_light.texture_scale = _base_light_scale
			_light.energy = 0.7
			_light.color = Color(1.0, 0.85, 0.65)
		else:
			_light.visible = false


## Ajusta colision, zona de dano y zona de ataque a la skin LPC: los pies
## estan en el origen y el torso unos 20 px mas arriba.
func _fit_hitboxes() -> void:
	var body := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body != null:
		var r := RectangleShape2D.new()
		r.size = Vector2(20, 10)
		body.shape = r
		body.position = Vector2(0, -5)
	var hurt := get_node_or_null("Hitbox/CollisionShape2D") as CollisionShape2D
	if hurt != null:
		var c := CircleShape2D.new()
		c.radius = 13.0
		hurt.shape = c
		hurt.position = Vector2(0, -20)
	var atk := get_node_or_null("AttackArea/CollisionShape2D") as CollisionShape2D
	if atk != null:
		var c2 := CircleShape2D.new()
		c2.radius = 20.0
		atk.shape = c2

# ---------------------------------------------------------------- equipo y estados

func _max_health_from_gear() -> int:
	if _partida == null:
		return max_health
	return 100 + int(_partida.call("armor")["hp"]) + int(_partida.call("stat", "hp"))


func speed_multiplier() -> float:
	if _partida == null:
		return 1.0
	return float(_partida.call("equipped_value", "speed", 1.0)) * float(_partida.call("armor")["speed"]) \
		* (1.0 + float(_partida.call("stat", "speed"))) * (0.7 if _statuses.has("poison") else 1.0)


## Estados activos: {"fire": {"dps": x, "time": t}, "poison": {...}}.
var _statuses: Dictionary = {}
var _status_acc: float = 0.0
var _amulet_regen_acc: float = 0.0


## Quemadura o veneno: dano por segundo durante `seconds`. Los amuletos de
## brasas y escamas lo reducen.
func apply_status(kind: String, dps: float, seconds: float) -> void:
	if is_dead:
		return
	var res: float = 0.0
	if _partida != null:
		res = float(_partida.call("stat", "fire_res" if kind == "fire" else "poison_res"))
	var eff: float = dps * (1.0 - clampf(res, 0.0, 0.9))
	var cur: Dictionary = _statuses.get(kind, {})
	_statuses[kind] = {"dps": maxf(eff, float(cur.get("dps", 0.0))),
		"time": maxf(seconds, float(cur.get("time", 0.0)))}


func has_status(kind: String) -> bool:
	return _statuses.has(kind)


func _update_statuses(delta: float) -> void:
	# Regeneracion del amuleto del oasis (siempre activa).
	if _partida != null and not is_dead:
		var regen: float = float(_partida.call("stat", "regen"))
		if regen > 0.0 and health < max_health:
			_amulet_regen_acc += regen * delta
			if _amulet_regen_acc >= 1.0:
				var h: int = int(_amulet_regen_acc)
				_amulet_regen_acc -= h
				health = mini(health + h, max_health)
				health_changed.emit(health, max_health)
	if _statuses.is_empty():
		if _lpc != null and _lpc.self_modulate != Color.WHITE:
			_lpc.self_modulate = Color.WHITE
		return
	var dps: float = 0.0
	for k in _statuses.keys():
		var st: Dictionary = _statuses[k]
		st["time"] = float(st["time"]) - delta
		dps += float(st["dps"])
		if float(st["time"]) <= 0.0:
			_statuses.erase(k)
	_status_acc += dps * delta
	if _status_acc >= 1.0 and not is_dead:
		var d: int = int(_status_acc)
		_status_acc -= d
		_time_since_damage = 0.0
		health = maxi(health - d, 0)
		health_changed.emit(health, max_health)
		if health <= 0:
			_die()
	if _lpc != null:
		var tint := Color.WHITE
		if _statuses.has("fire"):
			tint = Color(1.3, 0.7, 0.5)
		if _statuses.has("poison"):
			tint = Color(0.7, 1.25, 0.55)
		_lpc.self_modulate = tint


## G: suelta una unidad del objeto seleccionado en la barra.
func drop_selected() -> void:
	var it: Dictionary = _partida.call("selected_item")
	if it.is_empty() or is_dead:
		return
	var id: String = it["id"]
	if _partida.call("drop_one", id, int(_partida.selected)):
		_partida.call("spawn_dropped", id, self)
		(load("res://scripts/float_text.gd") as Script).call("spawn", self, "Sueltas: %s" % it["name"],
			Color(1, 0.85, 0.6))
