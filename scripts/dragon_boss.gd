extends Node2D
## Jefe final: Hydraxis, dragon de dos cabezas.
##   Cabeza de fuego  -> aliento de fuego (bolas en abanico, quema).
##   Cabeza de veneno -> escupitajos en parabola que dejan charcos de veneno.
##   Pisoton          -> si estas cerca, onda expansiva (avisa con un anillo).
## Fase 2 (menos de la mitad de vida): ataques mas rapidos y combinados.
## Sprite: "Top down green dragon" (Warlock's Gauntlet, CC-BY 3.0); las dos
## cabezas se recortan del sprite original y el cuerpo se queda sin la suya.

signal defeated

const SHEET: String = "res://assets/animales/dragon/dragon_verde.png"
const FRAME: int = 128

@export var max_health: int = 1400
@export var arena: Rect2 = Rect2()
@export var facing_angle: float = -PI / 2.0
@export var display_name: String = "Hydraxis, el dragon bicefalo"
@export_file("*.tscn") var return_scene: String = "res://scenes/Desierto.tscn"
@export var return_spawn: String = "DesdeMazmorra"

var health: int = 1400
var is_dead: bool = false
var _phase: int = 1
var _active: bool = false
var _player: Node2D = null
var _rig: Node2D = null
var _body: Sprite2D = null
var _heads: Dictionary = {}
var _body_frames: Array = []
var _death_frames: Array = []
var _anim_t: float = 0.0
var _attack_t: float = 2.5
var _busy: bool = false
var _contact_t: float = 0.0
var _hurtboxes: Array = []
var _bar: CanvasLayer = null
var _bar_fill: TextureProgressBar = null
var _bar_label: Label = null
var _home: Vector2 = Vector2.ZERO
var _telegraphs: Array = []
var _dmg_mult: float = 1.0


func _ready() -> void:
	add_to_group("boss")
	var pd: Node = get_node_or_null("/root/Partida")
	if pd != null:
		max_health = int(round(float(max_health) * float(pd.call("diff")["enemy_hp"])))
		_dmg_mult = float(pd.call("diff")["enemy_dmg"])
	health = max_health
	_home = global_position
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null and partida.flags.has("dragon_derrotado"):
		visible = false
		set_physics_process(false)
		call_deferred("_after_victory", true)
		return
	_build_sprites()
	_build_collision()


# ---------------------------------------------------------------- montaje

func _build_sprites() -> void:
	var img: Image = (load(SHEET) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	for i in range(8):
		var f: Image = img.get_region(Rect2i(i * FRAME, 0, FRAME, FRAME))
		for y in range(0, 50):
			for x in range(48, 82):
				f.set_pixel(x, y, Color(0, 0, 0, 0))
		_body_frames.append(ImageTexture.create_from_image(f))
	for r in range(4, 6):
		for i2 in range(8):
			_death_frames.append(ImageTexture.create_from_image(
				img.get_region(Rect2i(i2 * FRAME, r * FRAME, FRAME, FRAME))))
	var head_img: Image = img.get_region(Rect2i(46, 2, 38, 60))
	for y2 in range(60):
		for x2 in range(38):
			if (x2 < 4 or x2 > 34) and y2 > 16:
				head_img.set_pixel(x2, y2, Color(0, 0, 0, 0))
	var head_tex := ImageTexture.create_from_image(head_img)

	_rig = Node2D.new()
	_rig.name = "Rig"
	_rig.rotation = facing_angle
	_rig.scale = Vector2(3, 3)
	add_child(_rig)
	var shadow := Node2D.new()
	shadow.set_script(load("res://scripts/boss_shadow.gd") as Script)
	shadow.z_index = -1
	add_child(shadow)
	_body = Sprite2D.new()
	_body.texture = _body_frames[0]
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rig.add_child(_body)
	for side in [["fire", -1, Color(1.45, 0.75, 0.45)], ["poison", 1, Color(0.85, 0.6, 1.25)]]:
		var head := Sprite2D.new()
		head.name = "Cabeza_" + String(side[0])
		head.texture = head_tex
		head.centered = false
		head.offset = -Vector2(19, 58)
		head.position = Vector2(24 * int(side[1]), -2)
		head.rotation = 0.75 * int(side[1])
		head.self_modulate = side[2]
		head.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		head.set_meta("base_rot", head.rotation)
		_rig.add_child(head)
		_heads[side[0]] = head
	# Ojos brillantes / luz de cada cabeza.
	for k in _heads.keys():
		var l := PointLight2D.new()
		l.texture = _soft_light()
		l.texture_scale = 1.2
		l.energy = 0.8
		l.color = Color(1, 0.5, 0.2) if k == "fire" else Color(0.6, 1, 0.3)
		l.position = Vector2(0, -40)
		(_heads[k] as Node2D).add_child(l)


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 110.0
	cs.shape = c
	body.add_child(cs)
	add_child(body)
	# Zonas donde el jugador puede herirlo: cuerpo y las dos cabezas.
	for i in range(3):
		var a := Area2D.new()
		a.collision_layer = 4
		a.collision_mask = 0
		var s := CollisionShape2D.new()
		var cc := CircleShape2D.new()
		cc.radius = 120.0 if i == 0 else 48.0
		s.shape = cc
		a.add_child(s)
		add_child(a)
		_hurtboxes.append(a)


func _soft_light() -> Texture2D:
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	return gt


# ---------------------------------------------------------------- bucle

func _physics_process(delta: float) -> void:
	if _rig == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		return
	if is_dead:
		_anim_t += delta
		var i: int = mini(int(_anim_t * 9.0), _death_frames.size() - 1)
		_body.texture = _death_frames[i]
		return
	# Aleteo.
	_anim_t += delta
	_body.texture = _body_frames[int(_anim_t * (9.0 if _phase == 1 else 13.0)) % 8]
	_rig.position.y = sin(_anim_t * 2.0) * 6.0
	_update_hurtboxes()
	_aim_heads(delta)
	if not _active:
		if _player.global_position.distance_to(global_position) < 820.0:
			_start_fight()
		return
	if _player.is_in_group("dead"):
		return
	# Se desplaza despacio siguiendo la altura del jugador.
	if arena.size != Vector2.ZERO:
		var ty: float = clampf(_player.global_position.y, arena.position.y + 180.0, arena.end.y - 180.0)
		global_position.y = move_toward(global_position.y, ty, (40.0 if _phase == 1 else 70.0) * delta)
	_contact(delta)
	if _busy:
		return
	_attack_t -= delta
	if _attack_t <= 0.0:
		_choose_attack()


func _update_hurtboxes() -> void:
	(_hurtboxes[0] as Node2D).global_position = global_position
	(_hurtboxes[1] as Node2D).global_position = (_heads["fire"] as Node2D).to_global(Vector2(0, -36))
	(_hurtboxes[2] as Node2D).global_position = (_heads["poison"] as Node2D).to_global(Vector2(0, -36))


func _aim_heads(delta: float) -> void:
	for k in _heads.keys():
		var head: Sprite2D = _heads[k]
		var want: float = (_player.global_position - head.global_position).angle() + PI / 2.0 - _rig.rotation
		var base: float = float(head.get_meta("base_rot"))
		want = base + clampf(wrapf(want - base, -PI, PI), -0.55, 0.55)
		head.rotation = lerp_angle(head.rotation, want, 4.0 * delta)


func _contact(delta: float) -> void:
	_contact_t = maxf(_contact_t - delta, 0.0)
	if _contact_t > 0.0:
		return
	if _player.global_position.distance_to(global_position) < 150.0:
		_player.call("take_damage", int(round(9 * _dmg_mult)))
		_contact_t = 1.0


# ---------------------------------------------------------------- combate

func _start_fight() -> void:
	_active = true
	_attack_t = 2.0
	_build_bar()
	var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
	if dialog != null:
		dialog.call("show_dialog", display_name, "GRRAAAH! Dos cabezas, dos muertes: fuego... y veneno.")
	var audio: Node = get_node_or_null("/root/Ajustes")
	if audio != null:
		audio.call("play_actor_sound", "hydraxis", "roar")
	# Mas luz en la guarida para ver el combate.
	var shade: Node = _player.get_node_or_null("LanternShade")
	if shade != null and shade.get("radius") != null:
		var t := create_tween()
		t.tween_property(shade, "radius", 560.0, 1.5)
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("transition_pulse", Color(0.5, 0.1, 0.05), 0.35)
		ajustes.call("play_boss_music")


var _last_attack: String = ""


## Alterna fuego y veneno (nunca el mismo dos veces seguidas); si estas cerca
## puede pisotear; en fase 2 a veces ataca con las dos cabezas a la vez.
func _choose_attack() -> void:
	var near: bool = _player.global_position.distance_to(global_position) < 260.0
	if near and _last_attack != "stomp" and randf() < 0.6:
		_last_attack = "stomp"
		_stomp()
	elif _phase == 2 and _last_attack != "both" and randf() < 0.35:
		_last_attack = "both"
		_fire_breath()
		_poison_volley()
	elif _last_attack != "fire":
		_last_attack = "fire"
		_fire_breath()
	else:
		_last_attack = "poison"
		_poison_volley()


func _end_attack(pause: float) -> void:
	_busy = false
	_attack_t = pause * (0.6 if _phase == 2 else 1.0)


func _fire_breath() -> void:
	_busy = true
	var audio: Node = get_node_or_null("/root/Ajustes")
	if audio != null:
		audio.call("play_actor_sound", "hydraxis", "breath")
	var head: Sprite2D = _heads["fire"]
	var t := create_tween()
	t.tween_property(head, "scale", Vector2(1.15, 1.15), 0.35)
	await t.finished
	var shots: int = 16 if _phase == 1 else 24
	for i in range(shots):
		if is_dead or not is_inside_tree():
			return
		var mouth: Vector2 = head.to_global(Vector2(0, -56))
		var dir: Vector2 = (_player.global_position + Vector2(0, -18) - mouth).normalized()
		dir = dir.rotated(randf_range(-0.28, 0.28))
		_spawn_projectile("fire", mouth, dir * randf_range(330.0, 420.0), Vector2.ZERO)
		await get_tree().create_timer(0.07).timeout
	head.scale = Vector2.ONE
	_end_attack(2.6)


func _poison_volley() -> void:
	_busy = true
	var head: Sprite2D = _heads["poison"]
	var count: int = 3 if _phase == 1 else 5
	for i in range(count):
		if is_dead or not is_inside_tree():
			return
		var tgt: Vector2 = _player.global_position + Vector2(randf_range(-110, 110), randf_range(-80, 80))
		if i == 0:
			tgt = _player.global_position
		if arena.size != Vector2.ZERO:
			tgt = tgt.clamp(arena.position + Vector2(40, 40), arena.end - Vector2(40, 40))
		_telegraph(tgt, 62.0, Color(0.5, 1, 0.2), 0.8)
		var t := create_tween()
		t.tween_property(head, "scale", Vector2(1.2, 0.85), 0.12)
		t.tween_property(head, "scale", Vector2.ONE, 0.18)
		_spawn_projectile("poison", head.to_global(Vector2(0, -56)), Vector2.ZERO, tgt)
		await get_tree().create_timer(0.35).timeout
	_end_attack(2.8)


func _stomp() -> void:
	_busy = true
	var audio: Node = get_node_or_null("/root/Ajustes")
	if audio != null:
		audio.call("play_actor_sound", "hydraxis", "roar")
	var radius: float = 250.0
	_telegraph(global_position, radius, Color(1, 0.3, 0.2), 0.9)
	var t := create_tween()
	t.tween_property(_rig, "scale", Vector2(3.25, 3.25), 0.85)
	await t.finished
	_rig.scale = Vector2(3, 3)
	if is_dead:
		return
	_shockwave(radius)
	if _player.global_position.distance_to(global_position) < radius:
		_player.call("take_damage", int(round(22 * _dmg_mult)))
	var cam: Camera2D = _player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		var sh := create_tween()
		for i in range(6):
			sh.tween_property(cam, "offset", Vector2(randf_range(-10, 10), randf_range(-10, 10)), 0.04)
		sh.tween_property(cam, "offset", Vector2.ZERO, 0.05)
	_end_attack(2.2)


func _spawn_projectile(kind: String, from: Vector2, vel: Vector2, tgt: Vector2) -> void:
	var p := Area2D.new()
	p.set_script(load("res://scripts/boss_projectile.gd") as Script)
	p.set("kind", kind)
	p.set("velocity", vel)
	p.set("target", tgt)
	p.set("damage", int(round((9 if _phase == 1 else 12) * _dmg_mult)))
	get_parent().add_child(p)
	p.global_position = from


## Aviso en el suelo: anillo que se llena antes de que llegue el golpe.
func _telegraph(pos: Vector2, radius: float, color: Color, seconds: float) -> void:
	var tg := Node2D.new()
	tg.set_script(load("res://scripts/telegraph.gd") as Script)
	tg.set("radius", radius)
	tg.set("color", color)
	tg.set("duration", seconds)
	get_parent().add_child(tg)
	tg.global_position = pos


func _shockwave(radius: float) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 60
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 40.0
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = radius * 1.2
	p.initial_velocity_max = radius * 1.6
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.color = Color(0.85, 0.7, 0.5, 0.8)
	add_child(p)
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func take_damage(amount: int) -> void:
	if is_dead or not _active:
		if not _active and _rig != null:
			_start_fight()
		if is_dead:
			return
	health = maxi(health - amount, 0)
	_update_bar()
	var t := create_tween()
	t.tween_property(_rig, "modulate", Color(2.2, 2.2, 2.2), 0.05)
	t.tween_property(_rig, "modulate", Color.WHITE if _phase == 1 else Color(1.2, 0.85, 0.85), 0.12)
	if _phase == 1 and health <= max_health / 2:
		_phase = 2
		var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
		if dialog != null and not dialog.call("is_open"):
			dialog.call("show_dialog", display_name, "Las dos cabezas rugen con furia!")
		if _bar_label != null:
			_bar_label.text = display_name + "  -  FURIA"
	if health <= 0:
		_die()


func _die() -> void:
	is_dead = true
	_busy = true
	_anim_t = 0.0
	if _player != null and is_instance_valid(_player):
		if _player is CharacterBody2D:
			(_player as CharacterBody2D).velocity = Vector2.ZERO
		_player.set_physics_process(false)
		_player.set_process_unhandled_input(false)
	for h in _hurtboxes:
		(h as Area2D).set_deferred("monitorable", false)
	for k in _heads.keys():
		var t := create_tween()
		t.tween_property(_heads[k], "modulate:a", 0.0, 0.8)
	for p in get_parent().get_children():
		if p.get_script() == load("res://scripts/boss_projectile.gd"):
			p.queue_free()
	defeated.emit()
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null:
		partida.flags["dragon_derrotado"] = true
		partida.call("add_coins", 100)
		partida.call("save_game")
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_actor_sound", "hydraxis", "death")
		ajustes.call("play_sfx", "victory")
	await get_tree().create_timer(1.2).timeout
	if _bar != null:
		_bar.queue_free()
	var finale := CanvasLayer.new()
	finale.set_script(load("res://scripts/victory_cutscene.gd") as Script)
	get_tree().current_scene.add_child(finale)
	await finale.call("play")
	finale.queue_free()
	if _player != null and is_instance_valid(_player):
		_player.set_physics_process(true)
		_player.set_process_unhandled_input(true)
	if ajustes != null:
		ajustes.call("play_map_music")
	var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
	if dialog != null:
		dialog.call("show_dialog", "Victoria", "Hydraxis ha caido! La Tierra de Saqueadores vuelve a ser libre.\n" +
			"Has ganado 100 monedas. Un portal te devolvera al desierto.")
	_after_victory(false)


## Tras la victoria: portal de vuelta al desierto.
func _after_victory(instant: bool) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	var portal := Area2D.new()
	portal.name = "PortalVuelta"
	portal.set_script(load("res://scripts/portal.gd") as Script)
	portal.set("target_scene", return_scene)
	portal.set("target_spawn", return_spawn)
	parent.add_child(portal)
	portal.global_position = _home
	portal.call("open", instant)


# ---------------------------------------------------------------- barra de vida

func _build_bar() -> void:
	const UI: String = "res://assets/Game - UI - Assets/BlueStyle_gui/BlueStyle_gui UPDATE/"
	_bar = CanvasLayer.new()
	_bar.layer = 11
	add_child(_bar)
	var frame := NinePatchRect.new()
	frame.texture = load(UI + "sign in window/window.png") as Texture2D
	for m in ["patch_margin_left", "patch_margin_right", "patch_margin_top", "patch_margin_bottom"]:
		frame.set(m, 20)
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 1.0
	frame.anchor_bottom = 1.0
	frame.offset_left = -330
	frame.offset_right = 330
	frame.offset_top = -210
	frame.offset_bottom = -150
	frame.modulate = Color(1, 0.75, 0.75)
	_bar.add_child(frame)
	_bar_label = Label.new()
	_bar_label.text = display_name
	_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_label.position = Vector2(0, -24)
	_bar_label.size = Vector2(660, 26)
	_bar_label.add_theme_font_size_override("font_size", 18)
	_bar_label.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	_bar_label.add_theme_color_override("font_outline_color", Color(0.1, 0.02, 0.02))
	_bar_label.add_theme_constant_override("outline_size", 7)
	frame.add_child(_bar_label)
	_bar_fill = TextureProgressBar.new()
	_bar_fill.texture_under = load(UI + "settings/el_3.png") as Texture2D
	_bar_fill.texture_progress = load(UI + "settings/el_4.png") as Texture2D
	_bar_fill.nine_patch_stretch = true
	for m2 in ["stretch_margin_left", "stretch_margin_right"]:
		_bar_fill.set(m2, 10)
	_bar_fill.tint_progress = Color(1, 0.3, 0.15)
	_bar_fill.position = Vector2(20, 18)
	_bar_fill.size = Vector2(620, 24)
	_bar_fill.max_value = max_health
	_bar_fill.value = health
	frame.add_child(_bar_fill)


func _update_bar() -> void:
	if _bar_fill == null:
		return
	var t := create_tween()
	t.tween_property(_bar_fill, "value", float(health), 0.2)
	if _phase == 2:
		_bar_fill.tint_progress = Color(1, 0.15, 0.4)
