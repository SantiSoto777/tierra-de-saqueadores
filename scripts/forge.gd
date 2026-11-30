extends Area2D
## Forja: acercate y pulsa E para fundir todo el mineral de hierro en
## lingotes (1 mineral = 1 lingote, un poco de espera por cada uno).

@export var seconds_per_ingot: float = 0.7

var _player_in: bool = false
var _busy: bool = false
var _label: Label = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := CircleShape2D.new()
	shape.radius = 56.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	_label = Label.new()
	_label.text = "Forja  [E] fundir mineral"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(240, 24)
	_label.position = Vector2(-120, -78)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(1, 0.8, 0.45))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 4)
	_label.visible = false
	add_child(_label)
	body_entered.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_in = true
			_label.visible = true)
	body_exited.connect(func(b: Node2D) -> void:
		if b.is_in_group("player"):
			_player_in = false
			_label.visible = false)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in or _busy:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
		if dialog != null and dialog.call("is_open"):
			return
		# Si hay un personaje al alcance (el herrero), hablar tiene prioridad.
		for npc in get_tree().get_nodes_in_group("npc"):
			var area: Area2D = npc.get_node_or_null("InteractionArea") as Area2D
			if area == null:
				continue
			for a in area.get_overlapping_areas():
				if a.is_in_group("player_hitbox"):
					return
		get_viewport().set_input_as_handled()
		smelt()


func smelt() -> void:
	var partida: Node = get_node_or_null("/root/Partida")
	var FloatText: Script = load("res://scripts/float_text.gd") as Script
	if partida == null:
		return
	var ore: int = int(partida.call("count_item", "mineral"))
	if ore <= 0:
		FloatText.call("spawn", self, "No tienes mineral de hierro", Color(1, 0.6, 0.5))
		return
	_busy = true
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	for i in range(ore):
		_sparks()
		if ajustes != null:
			ajustes.call("play_sfx", "click")
		await get_tree().create_timer(seconds_per_ingot).timeout
		partida.call("remove_item", "mineral", 1)
		partida.call("add_item", "lingote", 1)
		FloatText.call("spawn", self, "+1 Lingote de hierro", Color(0.85, 0.9, 1))
	if ajustes != null:
		ajustes.call("play_sfx", "open")
	_busy = false


func _sparks() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 18
	p.lifetime = 0.6
	p.explosiveness = 0.9
	p.direction = Vector2(0, -1)
	p.spread = 60.0
	p.gravity = Vector2(0, 220)
	p.initial_velocity_min = 70.0
	p.initial_velocity_max = 150.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.95, 0.5, 1))
	ramp.set_color(1, Color(1, 0.3, 0.05, 0))
	p.color_ramp = ramp
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	add_child(p)
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)
