extends Area2D
const SceneDoor = preload("res://scripts/scene_door.gd")
const Fx = preload("res://scripts/fx.gd")
## Portal magico: se abre con una animacion (crece, destello con el efecto de
## GODOT TRANSITIONS, particulas y luz) y lleva al jugador a otra escena.

@export_file("*.tscn") var target_scene: String = "res://scenes/Exterior.tscn"
@export var target_spawn: String = "DesdeCastillo"
@export var radius: float = 70.0

var _visual: Sprite2D = null
var _mat: ShaderMaterial = null
var _busy: bool = false
var _ready_to_use: bool = false
var _base_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	# Por encima de la capa de copas/tejados (z 15) para que nunca quede tapado.
	z_index = 16
	var shape := CircleShape2D.new()
	shape.radius = radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)

	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_visual = Sprite2D.new()
	_visual.texture = ImageTexture.create_from_image(img)
	_visual.scale = Vector2(radius * 2.6, radius * 2.6) / 4.0
	_base_scale = _visual.scale
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/portal.gdshader") as Shader
	_mat.set_shader_parameter("open", 0.0)
	_visual.material = _mat
	add_child(_visual)

	var light := PointLight2D.new()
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
	light.texture = gt
	light.color = Color(0.6, 0.35, 1.0)
	light.energy = 0.0
	light.texture_scale = 3.0
	light.name = "Luz"
	add_child(light)

	var p := CPUParticles2D.new()
	p.name = "Chispas"
	p.amount = 60
	p.lifetime = 1.6
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * 0.9
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, -20)
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 10.0
	# Las chispas giran y caen hacia el centro (absorcion).
	p.radial_accel_min = -60.0
	p.radial_accel_max = -30.0
	p.tangential_accel_min = 50.0
	p.tangential_accel_max = 90.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.7, 0.4, 1, 0))
	ramp.set_color(1, Color(0.3, 0.9, 1, 0))
	ramp.add_point(0.3, Color(0.85, 0.6, 1, 1))
	p.color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = add
	p.emitting = false
	add_child(p)

	body_entered.connect(_on_body_entered)


## Animacion de apertura. `instant` lo deja abierto sin animar.
func open(instant: bool = false) -> void:
	var light: PointLight2D = get_node("Luz")
	var sparks: CPUParticles2D = get_node("Chispas")
	if instant:
		sparks.emitting = true
		_mat.set_shader_parameter("open", 1.0)
		light.energy = 1.3
		_ready_to_use = true
		return
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "start")
	var world: Node = get_parent()
	# 1) Columna de luz que baja y circulo de runas en el suelo.
	Fx.light_beam(world, global_position + Vector2(0, 10), radius * 1.3, 380.0, Color(_glow_color().lightened(0.3), 0.9), 1.3)
	Fx.pattern(world, global_position, Vector2(radius * 2.4, radius * 1.6), Color(_glow_color(), 0.6), 0.9,
		null, Fx.diamond(), 8.0, 0.8)
	Fx.ring(world, global_position, radius * 1.4, _glow_color(), 0.9, 6.0)
	var t0 := create_tween()
	t0.tween_property(light, "energy", 0.6, 0.5)
	await get_tree().create_timer(0.45).timeout
	# 2) El portal crece suave (sin rebotes) mientras gira la luz.
	if ajustes != null:
		ajustes.call("transition_pulse", Color(0.35, 0.1, 0.6))
	var t := create_tween().set_parallel()
	t.tween_method(_set_open, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(light, "energy", 1.6, 0.9)
	await get_tree().create_timer(0.55).timeout
	# 3) Destello final, onda y chispas.
	sparks.emitting = true
	Fx.pattern(world, global_position, Vector2(radius * 3.2, radius * 2.2), Color(_glow_color(), 0.7), 0.7,
		null, Fx.dot(), 9.0, 0.85)
	Fx.ring(world, global_position, radius * 2.0, Color(1, 1, 1, 0.9), 0.5, 7.0)
	Fx.shake(self, 5.0, 0.35)
	var f := create_tween()
	f.tween_method(_set_flash, 0.9, 0.0, 0.6)
	await t.finished
	light.energy = 1.3
	_ready_to_use = true


func _set_open(v: float) -> void:
	_mat.set_shader_parameter("open", maxf(v, 0.0))


func _set_flash(v: float) -> void:
	_mat.set_shader_parameter("flash", v)


func _glow_color() -> Color:
	var c: Variant = _mat.get_shader_parameter("color_a")
	return (c as Color) if c is Color else Color(0.55, 0.2, 1.0)


## Respira suavemente y la luz titila mientras esta abierto.
func _process(_delta: float) -> void:
	if not _ready_to_use or _busy:
		return
	var tt: float = Time.get_ticks_msec() / 1000.0
	_visual.scale = _base_scale * (1.0 + sin(tt * 2.2) * 0.025)
	var light: PointLight2D = get_node("Luz")
	light.energy = 1.25 + sin(tt * 3.1) * 0.12 + sin(tt * 7.3) * 0.05


func _on_body_entered(body: Node2D) -> void:
	if _busy or not _ready_to_use or not body.is_in_group("player"):
		return
	_busy = true
	SceneDoor.pending_spawn = target_spawn
	SceneDoor.arrived_by_portal = true
	if body.has_method("set_physics_process"):
		body.set_physics_process(false)
	# El heroe gira y es absorbido; el portal se enciende.
	var skin: Node2D = body.get_node_or_null("Skin") as Node2D
	if skin != null:
		skin.call("play", "hurt")
	var t := create_tween().set_parallel()
	t.tween_property(body, "global_position", global_position + Vector2(0, 6), 0.55).set_ease(Tween.EASE_IN)
	t.tween_property(body, "rotation", TAU * 2.0, 0.6).set_ease(Tween.EASE_IN)
	t.tween_property(body, "scale", Vector2(0.05, 0.05), 0.6).set_ease(Tween.EASE_IN)
	t.tween_property(body, "modulate", Color(0.8, 0.6, 1.4, 0.0), 0.6)
	t.tween_property(_visual, "scale", _base_scale * 1.2, 0.6)
	t.tween_method(_set_flash, 0.0, 0.8, 0.6)
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "open")
	await t.finished
	Fx.pattern(get_parent(), global_position, Vector2(radius * 3.0, radius * 2.0), Color(1, 1, 1, 0.8), 0.5,
		null, Fx.diamond(), 8.0)
	if ajustes != null:
		ajustes.call("change_scene", target_scene)
	else:
		get_tree().change_scene_to_file(target_scene)