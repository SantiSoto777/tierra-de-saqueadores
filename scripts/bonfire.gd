extends Area2D
## Hoguera: punto de reaparicion y de guardado. Al acercarte se enciende y
## pasa a ser tu punto de reaparicion; con E descansas (recuperas la vida) y
## se guarda la partida.

@export var bonfire_name: String = "Hoguera"
## Si ya hay una fogata dibujada en el mapa, solo se anade luz y chispas.
@export var draw_fire: bool = true

var _player_in: bool = false
var _label: Label = null
var _light: PointLight2D = null


func _ready() -> void:
	add_to_group("bonfire")
	collision_layer = 0
	collision_mask = 2
	var shape := CircleShape2D.new()
	shape.radius = 60.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	_build_visual()
	_label = Label.new()
	_label.text = bonfire_name + "  [E] descansar y guardar"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(300, 24)
	_label.position = Vector2(-150, -84)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(1, 0.82, 0.45))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 4)
	_label.visible = false
	add_child(_label)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(b: Node2D) -> void:
	if not b.is_in_group("player"):
		return
	_player_in = true
	_label.visible = true
	var partida: Node = get_node_or_null("/root/Partida")
	if partida == null:
		return
	var scene: String = get_tree().current_scene.scene_file_path
	if String(partida.bonfire_scene) != scene or partida.bonfire_pos.distance_to(global_position) > 4.0:
		partida.call("set_bonfire", scene, global_position + Vector2(0, 46))
		var FloatText: Script = load("res://scripts/float_text.gd") as Script
		FloatText.call("spawn", b, "Hoguera encendida: punto de reaparicion", Color(1, 0.8, 0.4))
		_flare()


func _on_exit(b: Node2D) -> void:
	if b.is_in_group("player"):
		_player_in = false
		_label.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
		if dialog != null and dialog.call("is_open"):
			return
		for npc in get_tree().get_nodes_in_group("npc"):
			var area: Area2D = npc.get_node_or_null("InteractionArea") as Area2D
			if area == null:
				continue
			for a in area.get_overlapping_areas():
				if a.is_in_group("player_hitbox"):
					return
		get_viewport().set_input_as_handled()
		rest()


## Descansar: vida al maximo, sin estados, punto de reaparicion y guardado.
func rest() -> void:
	var player: Node = get_tree().get_first_node_in_group("player")
	var partida: Node = get_node_or_null("/root/Partida")
	if player != null:
		player.set("health", int(player.get("max_health")))
		player.get("_statuses").clear()
		player.emit_signal("health_changed", int(player.get("health")), int(player.get("max_health")))
	if partida != null:
		partida.call("set_bonfire", get_tree().current_scene.scene_file_path, global_position + Vector2(0, 46))
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "start")
	var FloatText: Script = load("res://scripts/float_text.gd") as Script
	FloatText.call("spawn", self, "Descansas... Partida guardada", Color(0.7, 1, 0.7))
	_flare()


func _flare() -> void:
	if _light == null:
		return
	var t := create_tween()
	t.tween_property(_light, "energy", 2.2, 0.15)
	t.tween_property(_light, "energy", 1.0, 0.6)


func _build_visual() -> void:
	var soft := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = grad
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1, 0.5)
	soft.width = 64
	soft.height = 64
	if draw_fire:
		# Lenos cruzados.
		var logs := Node2D.new()
		logs.set_script(load("res://scripts/bonfire_logs.gd") as Script)
		add_child(logs)
		var fire := CPUParticles2D.new()
		fire.amount = 28
		fire.lifetime = 0.8
		fire.texture = soft
		fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		fire.emission_rect_extents = Vector2(10, 3)
		fire.direction = Vector2(0, -1)
		fire.spread = 12.0
		fire.gravity = Vector2(0, -30)
		fire.initial_velocity_min = 20.0
		fire.initial_velocity_max = 40.0
		fire.scale_amount_min = 0.3
		fire.scale_amount_max = 0.5
		var c := Curve.new()
		c.add_point(Vector2(0, 1))
		c.add_point(Vector2(1, 0.2))
		fire.scale_amount_curve = c
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 0.95, 0.6, 0.9))
		ramp.set_color(1, Color(0.6, 0.1, 0.02, 0))
		ramp.add_point(0.45, Color(1, 0.55, 0.12, 0.8))
		fire.color_ramp = ramp
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		fire.material = add
		fire.position = Vector2(0, -4)
		add_child(fire)
	var sparks := CPUParticles2D.new()
	sparks.amount = 8
	sparks.lifetime = 1.6
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 8.0
	sparks.direction = Vector2(0, -1)
	sparks.gravity = Vector2(6, -25)
	sparks.initial_velocity_min = 10.0
	sparks.initial_velocity_max = 30.0
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 2.5
	sparks.color = Color(1, 0.7, 0.3)
	sparks.position = Vector2(0, -12)
	add_child(sparks)
	_light = PointLight2D.new()
	var lt := GradientTexture2D.new()
	var lg := Gradient.new()
	lg.set_color(0, Color(1, 1, 1, 1))
	lg.set_color(1, Color(1, 1, 1, 0))
	lt.gradient = lg
	lt.fill = GradientTexture2D.FILL_RADIAL
	lt.fill_from = Vector2(0.5, 0.5)
	lt.fill_to = Vector2(1, 0.5)
	lt.width = 256
	lt.height = 256
	_light.texture = lt
	_light.color = Color(1, 0.65, 0.3)
	_light.energy = 1.0
	_light.texture_scale = 2.0
	_light.set_script(load("res://scripts/flicker_light.gd") as Script)
	_light.set("base_energy", 1.0)
	add_child(_light)
