extends Node2D
## Excalibur clavada en su roca (bosque antiguo del Exterior): pixel art
## grande, rayos de luz que giran, resplandor, motas doradas y runas.
## La espada es un recogible (collectible.tscn). La roca tiene una colision
## propia solo en su base y se dibuja delante o detras del heroe segun su posicion.

const Fx = preload("res://scripts/fx.gd")

signal taken

var _rays: Node2D = null
var _sword: Sprite2D = null
var _glow: Sprite2D = null
var _light: PointLight2D = null
var _rock: Sprite2D = null
var _t: float = 0.0
var _player: Node2D = null
var _taken: bool = false


func _ready() -> void:
	# Resplandor en el suelo.
	_glow = Sprite2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.9, 0.5, 0.22))
	g.set_color(1, Color(1, 0.8, 0.3, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	gt.width = 128
	gt.height = 128
	_glow.texture = gt
	_glow.scale = Vector2(2.4, 1.2)
	_glow.position = Vector2(0, 6)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)
	# Rayos de luz detras de la espada.
	_rays = Node2D.new()
	_rays.position = Vector2(0, -112)
	_rays.material = add
	add_child(_rays)
	for i in range(10):
		var r := Polygon2D.new()
		var a: float = TAU * i / 10.0
		var len: float = 120.0 if i % 2 == 0 else 80.0
		r.polygon = PackedVector2Array([Vector2.ZERO, Vector2(cos(a - 0.09), sin(a - 0.09)) * len,
			Vector2(cos(a + 0.09), sin(a + 0.09)) * len])
		r.vertex_colors = PackedColorArray([Color(1, 0.95, 0.6, 0.35), Color(1, 0.85, 0.4, 0.0), Color(1, 0.85, 0.4, 0.0)])
		r.use_parent_material = true
		_rays.add_child(r)
	# Espada (detras de la roca: la hoja entra en la hendidura).
	_sword = Sprite2D.new()
	_sword.texture = load("res://assets/ui/excalibur_grande.png") as Texture2D
	_sword.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sword.position = Vector2(0, -108)
	add_child(_sword)
	# Roca.
	_rock = Sprite2D.new()
	_rock.texture = load("res://assets/ui/roca_excalibur.png") as Texture2D
	_rock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rock.offset = Vector2(0, -44)
	add_child(_rock)
	# Luz y motas.
	_light = PointLight2D.new()
	var lg := Gradient.new()
	lg.set_color(0, Color(1, 1, 1, 1))
	lg.set_color(1, Color(1, 1, 1, 0))
	var lt := GradientTexture2D.new()
	lt.gradient = lg
	lt.fill = GradientTexture2D.FILL_RADIAL
	lt.fill_from = Vector2(0.5, 0.5)
	lt.fill_to = Vector2(1, 0.5)
	lt.width = 128
	lt.height = 128
	_light.texture = lt
	_light.color = Color(1, 0.85, 0.45)
	_light.energy = 0.6
	_light.texture_scale = 2.4
	_light.position = Vector2(0, -130)
	add_child(_light)
	var motes := CPUParticles2D.new()
	motes.amount = 30
	motes.lifetime = 2.2
	motes.position = Vector2(0, -100)
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(40, 50)
	motes.gravity = Vector2(0, -14)
	motes.initial_velocity_min = 2.0
	motes.initial_velocity_max = 8.0
	motes.scale_amount_min = 1.0
	motes.scale_amount_max = 2.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.95, 0.6, 0.0))
	ramp.set_color(1, Color(1, 0.85, 0.4, 0.0))
	ramp.add_point(0.4, Color(1, 0.95, 0.7, 0.9))
	motes.color_ramp = ramp
	motes.material = add
	add_child(motes)
	# Base solida de la roca (colision nueva y propia, no se tocan las del mapa).
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(104, 22)
	shape.shape = rect
	shape.position = Vector2(0, -12)
	body.add_child(shape)
	add_child(body)
	# Recogible: la espada.
	var c: Area2D = (load("res://scenes/collectible.tscn") as PackedScene).instantiate()
	c.name = "Excalibur"
	c.set("item_id", &"excalibur")
	c.set("item_name", "Excalibur")
	c.set("inventory_item", "excalibur")
	c.set("bob_amplitude", 0.0)
	add_child(c)
	c.position = Vector2(0, -30)
	var spr: Node2D = c.get_node_or_null("Sprite2D") as Node2D
	if spr != null:
		spr.visible = false
	var lbl: Control = c.get_node_or_null("Label") as Control
	if lbl != null:
		lbl.position.y -= 150
	# La zona de recogida cubre el frente de la roca.
	for ch in c.get_children():
		if ch is CollisionShape2D:
			var cc := CircleShape2D.new()
			cc.radius = 40.0
			(ch as CollisionShape2D).shape = cc
	c.connect("collected", _on_taken)


func _process(delta: float) -> void:
	_t += delta
	if _rays != null and not _taken:
		_rays.rotation += delta * 0.25
		_rays.modulate.a = 0.75 + sin(_t * 1.7) * 0.25
	if _sword != null:
		var k: float = 1.0 + (sin(_t * 2.4) * 0.5 + 0.5) * 0.35
		_sword.modulate = Color(k, k, k * 0.95)
	if _light != null and not _taken:
		_light.energy = 0.55 + sin(_t * 2.0) * 0.15
	# Delante o detras del heroe: se reordena respecto a el en el arbol.
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player != null and _player.get_parent() == get_parent():
		var behind: bool = _player.global_position.y < global_position.y - 6.0
		var pi: int = _player.get_index()
		var me: int = get_index()
		if behind and me < pi:
			get_parent().move_child(self, pi)
		elif not behind and me > pi:
			get_parent().move_child(self, pi)


func _on_taken(_id: StringName, _n: String) -> void:
	_taken = true
	var world: Node = get_parent()
	Fx.light_beam(world, global_position + Vector2(0, -20), 90.0, 420.0, Color(1, 0.92, 0.6, 0.95), 1.6)
	Fx.ring(world, global_position + Vector2(0, -20), 150.0, Color(1, 0.85, 0.4), 0.7, 8.0)
	Fx.shake(self, 6.0, 0.4)
	if _sword != null:
		var t := create_tween()
		t.tween_property(_sword, "position:y", _sword.position.y - 70.0, 0.5).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(_sword, "modulate:a", 0.0, 0.6)
	var t2 := create_tween()
	t2.tween_property(_rays, "modulate:a", 0.0, 1.2)
	t2.parallel().tween_property(_light, "energy", 0.0, 1.5)
	taken.emit()
