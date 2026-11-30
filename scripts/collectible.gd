extends Area2D
## Objeto recogible. Al entrar el jugador avisa al QuestManager y, si tiene
## `inventory_item`, lo guarda en el inventario (Partida). Una vez recogido no
## vuelve a aparecer aunque se recargue la escena.

signal collected(item_id: StringName, item_name: String)

@export var item_id: StringName = &""
@export var item_name: String = "Objeto"
## Id del catalogo Partida.ITEMS que se anade al inventario ("" = ninguno).
@export var inventory_item: String = ""
## Textura editable por instancia (si se deja vacía se usa la de la escena).
@export var skin_texture: Texture2D = null
## Segundos antes de poder recogerlo (objetos soltados por el jugador).
@export var pickup_delay: float = 0.0
@export var bob_amplitude: float = 3.0
@export var bob_speed: float = 3.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var label: Label = $Label

var _time: float = 0.0
var _collected: bool = false


func _key() -> String:
	var scene: Node = get_tree().current_scene
	return (scene.scene_file_path if scene != null else "") + ":" + String(get_path())


func _ready() -> void:
	add_to_group("collectible")
	var partida: Node = get_node_or_null("/root/Partida")
	if pickup_delay <= 0.0 and partida != null and partida.collected.has(_key()):
		queue_free()
		return
	body_entered.connect(_on_body_entered)
	if inventory_item != "" and partida != null:
		var icon: Texture2D = partida.call("icon", inventory_item)
		if icon != null and sprite != null:
			sprite.texture = icon
			sprite.scale = Vector2(2, 2)
	elif skin_texture != null and sprite != null:
		sprite.texture = skin_texture
	if label != null:
		label.text = item_name
	# Brillo para que se vea en zonas oscuras.
	var glow := PointLight2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	gt.width = 64
	gt.height = 64
	glow.texture = gt
	glow.color = Color(1, 0.9, 0.5)
	glow.energy = 0.6
	glow.texture_scale = 1.6
	add_child(glow)


func _process(delta: float) -> void:
	if _collected or sprite == null:
		return
	_time += delta
	sprite.position.y = sin(_time * bob_speed) * bob_amplitude


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	if _time < pickup_delay:
		# Recien soltado: se recoge al volver a pisarlo pasado un momento.
		get_tree().create_timer(pickup_delay - _time + 0.05).timeout.connect(func() -> void:
			if is_instance_valid(self) and not _collected and overlaps_body(body):
				_on_body_entered(body))
		return
	var partida: Node = get_node_or_null("/root/Partida")
	if inventory_item != "" and partida != null:
		if not partida.call("add_item", inventory_item, 1):
			var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
			if dialog != null and not dialog.call("is_open"):
				dialog.call("show_dialog", "Inventario", "No te caben mas objetos (6 ranuras).")
			return
	_collected = true
	if partida != null and pickup_delay <= 0.0:
		partida.collected[_key()] = true
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "open")
	collected.emit(item_id, item_name)
	set_deferred("monitoring", false)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.4, 1.4), 0.12)
	tween.tween_property(self, "modulate:a", 0.0, 0.18)
	await tween.finished
	queue_free()
