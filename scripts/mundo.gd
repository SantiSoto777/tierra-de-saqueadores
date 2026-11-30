extends Node2D
## Mundo de mazmorra: configura la cámara ProCam2D, conecta enemigos y objetos
## con las misiones, y permite reiniciar con R cuando el jugador muere.

const MAP_W: int = 193
const MAP_H: int = 130
const TILE: int = 32

@export var respawn_enabled: bool = true

const SceneDoor = preload("res://scripts/scene_door.gd")

@onready var player: CharacterBody2D = $Player as CharacterBody2D
@onready var quest_manager: Node = $QuestManager


func _ready() -> void:
	_place_at_entry()
	SceneDoor.play_arrival(player)
	_configure_camera()
	# Campeones de la mazmorra y sus contratos (sin tocar la escena).
	(load("res://scripts/side_content.gd") as Script).call("install", self)

	if player != null and player.has_signal("died"):
		player.died.connect(_on_player_died)

	var enemies: Node = get_node_or_null("Enemigos")
	if enemies != null and quest_manager != null:
		for enemy in enemies.get_children():
			if enemy.has_signal("defeated"):
				if not enemy.defeated.is_connected(quest_manager.on_enemy_defeated):
					enemy.defeated.connect(quest_manager.on_enemy_defeated)
				if not enemy.defeated.is_connected(_on_enemy_defeated):
					enemy.defeated.connect(_on_enemy_defeated)

	var collectibles: Node = get_node_or_null("Coleccionables")
	if collectibles != null and quest_manager != null:
		for item in collectibles.get_children():
			if item.has_signal("collected"):
				if not item.collected.is_connected(quest_manager.on_item_collected):
					item.collected.connect(quest_manager.on_item_collected)
				if not item.collected.is_connected(_on_item_collected):
					item.collected.connect(_on_item_collected)

	if quest_manager != null and quest_manager.has_signal("quest_completed"):
		quest_manager.quest_completed.connect(_on_quest_completed)


func _on_enemy_defeated(_enemy_id: StringName, _enemy_name: String) -> void:
	# La moneda por enemigo eliminado la da el propio enemigo (enemy.gd).
	pass


func _on_item_collected(_item_id: StringName, item_name: String) -> void:
	# Aviso visual al recoger un objeto de una misión secundaria.
	var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
	if dialog != null and dialog.has_method("show_dialog"):
		dialog.call("show_dialog", "Objeto encontrado", "Has encontrado: " + item_name)


func _on_quest_completed(_quest_id: StringName) -> void:
	# Cinco monedas por cada misión completada.
	if player != null:
		player.add_coins(5)


func _configure_camera() -> void:
	# La cámara del addon ProCam2D se crea en la escena (nodo "ProCamera").
	# Si por edición no estuviera, el autoload "procam" sigue disponible.
	var cam: Node = get_node_or_null("ProCamera")
	if cam == null:
		var group := get_tree().get_nodes_in_group("procam")
		if not group.is_empty():
			cam = group[0]
	if cam != null:
		cam.set("left_limit", 0)
		cam.set("top_limit", 0)
		cam.set("right_limit", MAP_W * TILE)
		cam.set("bottom_limit", MAP_H * TILE)
		cam.set("auto_zoom", false)
		cam.set("zoom", 1.0)

	var procam: Node = get_node_or_null("/root/procam")
	if procam != null:
		procam.set("left_limit", 0)
		procam.set("top_limit", 0)
		procam.set("right_limit", MAP_W * TILE)
		procam.set("bottom_limit", MAP_H * TILE)


func _unhandled_input(event: InputEvent) -> void:
	# R: volver a la ultima hoguera. (Las teclas 1-6 son de la barra de objetos.)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		restart_level()


## Llegada por el portal (Entradas/<nombre>) o reaparicion en la hoguera.
func _place_at_entry() -> void:
	var spawn: String = SceneDoor.pending_spawn
	SceneDoor.pending_spawn = ""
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
