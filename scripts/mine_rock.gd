extends StaticBody2D
## Roca con vetas de hierro. Con el pico equipado, cada golpe la agrieta; al
## romperse suelta mineral (cantidad aleatoria) y vuelve a crecer al rato.

@export var hits_needed: int = 3
@export var ore_min: int = 1
@export var ore_max: int = 2
@export var regrow_time: float = 45.0
## Lo que suelta: "mineral" (hierro) o "ambar" (vetas doradas del desierto).
@export var ore_item: String = "mineral"

const ROGUE_SHEET: String = "res://assets/kenney_rpg/roguelikeSheet_transparent.png"

var _hits: int = 0
var _depleted: bool = false
var _sprite: Sprite2D = null
var _sparkle: CPUParticles2D = null
var _hint_t: float = 0.0


func _ready() -> void:
	add_to_group("mine_rock")
	collision_layer = 1
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(26, 16)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -4)
	add_child(cs)

	# Zona que recibe los golpes del ataque del jugador (capa de enemigos).
	var hit := Area2D.new()
	hit.name = "Hitbox"
	hit.collision_layer = 4
	hit.collision_mask = 0
	var hs := CircleShape2D.new()
	hs.radius = 20.0
	var hcs := CollisionShape2D.new()
	hcs.shape = hs
	hcs.position = Vector2(0, -8)
	hit.add_child(hcs)
	add_child(hit)

	_sprite = Sprite2D.new()
	var t := AtlasTexture.new()
	t.atlas = load(ROGUE_SHEET) as Texture2D
	t.region = Rect2(54 * 17, 21 * 17, 16, 16)
	_sprite.texture = t
	_sprite.scale = Vector2(2.4, 2.4)
	_sprite.offset = Vector2(0, -7)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ore_item == "ambar":
		_sprite.self_modulate = Color(1.25, 0.95, 0.55)
	add_child(_sprite)

	# Vetas brillantes de mineral.
	_sparkle = CPUParticles2D.new()
	_sparkle.amount = 4
	_sparkle.lifetime = 1.2
	_sparkle.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sparkle.emission_rect_extents = Vector2(12, 8)
	_sparkle.position = Vector2(0, -16)
	_sparkle.gravity = Vector2.ZERO
	_sparkle.initial_velocity_max = 2.0
	_sparkle.scale_amount_min = 1.5
	_sparkle.scale_amount_max = 2.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.7, 0.3, 0))
	ramp.set_color(1, Color(1, 0.7, 0.3, 0))
	ramp.add_point(0.5, Color(1, 0.75, 0.35, 1))
	_sparkle.color_ramp = ramp
	add_child(_sparkle)


func _process(delta: float) -> void:
	_hint_t = maxf(_hint_t - delta, 0.0)


## Lo llama el ataque del jugador.
func take_damage(_amount: int) -> void:
	if _depleted:
		return
	var partida: Node = get_node_or_null("/root/Partida")
	var FloatText: Script = load("res://scripts/float_text.gd") as Script
	if partida == null or not partida.call("has_selected", "pico"):
		if _hint_t <= 0.0:
			_hint_t = 2.0
			var msg: String = "Necesitas el pico" if partida == null or partida.count_item("pico") == 0 \
				else "Equipa el pico (1-6)"
			FloatText.call("spawn", self, msg, Color(1, 0.6, 0.5))
		return
	_hits += 1
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "click")
	_chips()
	var tw := create_tween()
	tw.tween_property(_sprite, "position:x", 3.0, 0.04)
	tw.tween_property(_sprite, "position:x", -3.0, 0.04)
	tw.tween_property(_sprite, "position:x", 0.0, 0.04)
	if _hits < hits_needed:
		_sprite.modulate = Color(1, 1, 1).darkened(0.12 * _hits)
		return
	var n: int = randi_range(ore_min, ore_max)
	n = maxi(1, int(round(float(n) * float(partida.call("diff")["loot"]))))
	partida.call("add_item", ore_item, n)
	FloatText.call("spawn", self, "+%d %s" % [n, partida.call("item_info", ore_item).get("name", ore_item)])
	_set_depleted(true)
	await get_tree().create_timer(regrow_time).timeout
	if is_inside_tree():
		_set_depleted(false)


func _set_depleted(on: bool) -> void:
	_depleted = on
	_hits = 0
	_sparkle.emitting = not on
	var tw := create_tween()
	tw.tween_property(_sprite, "scale", Vector2(1.4, 1.2) if on else Vector2(2.4, 2.4), 0.25)
	_sprite.modulate = Color(0.55, 0.5, 0.5) if on else Color.WHITE


func _chips() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 10
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.position = Vector2(0, -14)
	p.direction = Vector2(0, -1)
	p.spread = 80.0
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 120.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color = Color(0.6, 0.55, 0.5)
	add_child(p)
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)
