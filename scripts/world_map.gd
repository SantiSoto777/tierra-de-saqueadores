extends Node2D
## Script base para los mapas nuevos (exterior diurno y castillo).
## Configura la camara del jugador segun el tamano del mapa y permite reiniciar con R.

@export var map_width_tiles: int = 96
@export var map_height_tiles: int = 64
@export var tile_size: int = 32
@export var respawn_enabled: bool = true
## El heroe se ve detras de los objetos del mapa al pasar por detras.
@export var tree_depth: bool = true

const SceneDoor = preload("res://scripts/scene_door.gd")

@onready var player: CharacterBody2D = $Player as CharacterBody2D


func _ready() -> void:
	# La capa de colision se ve en el editor (roja) pero no en el juego.
	var col: CanvasItem = get_node_or_null("Colision") as CanvasItem
	if col != null:
		col.modulate = Color(1, 1, 1, 0)
	# Profundidad: el heroe se ve detras de arboles, palmeras, pozos, estatuas...
	# (siluetas precalculadas; no toca colisiones ni la escena).
	if tree_depth:
		(load("res://scripts/depth_layer.gd") as Script).call("install", self)
	# Misiones y personajes extra (Excalibur...), colocados sin tocar la escena.
	(load("res://scripts/side_content.gd") as Script).call("install", self)
	_place_at_entry()
	SceneDoor.play_arrival(player)
	_configure_camera()
	_wire_quests()
	if player != null and player.has_signal("died"):
		player.died.connect(_on_player_died)


## Conecta enemigos y objetos de la escena con su QuestManager (si lo hay).
## La moneda por enemigo derrotado la da el propio enemigo (enemy.gd).
func _wire_quests() -> void:
	var qm: Node = get_node_or_null("QuestManager")
	var enemies: Node = get_node_or_null("Enemigos")
	if enemies != null:
		for e in enemies.get_children():
			if not e.has_signal("defeated"):
				continue
			if qm != null:
				e.defeated.connect(qm.on_enemy_defeated)
	var items: Node = get_node_or_null("Objetos")
	if items != null and qm != null:
		for it in items.get_children():
			if it.has_signal("collected"):
				it.collected.connect(qm.on_item_collected)
	if qm != null:
		qm.quest_completed.connect(func(qid: StringName) -> void:
			var q: Resource = qm.get_quest(qid)
			var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
			if q != null and dialog != null and not _quest_dialog_handled(qid):
				dialog.call("show_dialog", "Mision completada", q.title + "\n" + q.reward_text)
			# Autoguardado al completar misiones.
			var partida: Node = get_node_or_null("/root/Partida")
			if partida != null:
				partida.call("save_game"))


## Las escenas con dialogo propio al completar misiones lo sobrescriben.
func _quest_dialog_handled(_quest_id: StringName) -> bool:
	return false


## Si se llega por una salida de otra escena, coloca al jugador en el
## Marker2D "Entradas/<nombre>" correspondiente.
func _place_at_entry() -> void:
	var spawn: String = SceneDoor.pending_spawn
	SceneDoor.pending_spawn = ""
	# Reaparicion / partida cargada: en la ultima hoguera de esta escena.
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null and bool(partida.spawn_at_bonfire) and player != null:
		partida.spawn_at_bonfire = false
		if String(partida.bonfire_scene) == scene_file_path:
			player.global_position = partida.bonfire_pos
			return
	if spawn == "" or player == null:
		return
	var marker: Node2D = get_node_or_null("Entradas/" + spawn) as Node2D
	if marker != null:
		player.global_position = marker.global_position


func _configure_camera() -> void:
	if player == null:
		return
	var cam: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		cam = get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		cam = Camera2D.new()
		cam.name = "Camera2D"
		player.add_child(cam)
	cam.enabled = true
	cam.make_current()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = map_width_tiles * tile_size
	cam.limit_bottom = map_height_tiles * tile_size
	cam.zoom = Vector2.ONE


func _unhandled_input(event: InputEvent) -> void:
	# R: volver al punto de reaparicion (castillo).
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		restart_level()


## Reaparecer: en la ultima hoguera (o en el castillo si no hay ninguna).
func restart_level() -> void:
	var target: String = "res://scenes/Castillo.tscn"
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null:
		target = String(partida.call("respawn_scene"))
		partida.spawn_at_bonfire = true
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("change_scene", target)
	else:
		get_tree().change_scene_to_file(target)


func _on_player_died() -> void:
	if not respawn_enabled:
		return
	var penalty: String = ""
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null:
		penalty = "\n" + String(partida.call("apply_death_penalty"))
	var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
	if dialog != null:
		dialog.call("show_dialog", "Has caido", "Despiertas junto a la ultima hoguera..." + penalty)
	await get_tree().create_timer(1.8).timeout
	restart_level()
