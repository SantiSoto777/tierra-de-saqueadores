extends Node
## Gestiona misiones de eliminación y de búsqueda. Se añade al grupo "quest_manager".
## Los NPCs ofrecen misiones, los enemigos avisan al morir y los objetos avisan al recogerse.

signal quest_started(quest_id: StringName)
signal quest_progress(quest_id: StringName, current: int, total: int)
signal quest_completed(quest_id: StringName)

## Arrastra aquí recursos QuestData desde data/quests para crear tus misiones.
@export var quests: Array = []

var _progress: Dictionary = {}


func _ready() -> void:
	add_to_group("quest_manager")
	# El progreso vive en el autoload Partida para sobrevivir a morir y a
	# los cambios de escena.
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null:
		_progress = partida.quest_progress
		# Los objetos del inventario (recogidos, soltados por enemigos o
		# fabricados) cuentan para las misiones de busqueda.
		partida.item_gained.connect(_on_item_gained)
	quest_completed.connect(_on_completed)


func _on_completed(quest_id: StringName) -> void:
	var quest: Resource = get_quest(quest_id)
	var partida: Node = get_node_or_null("/root/Partida")
	if quest == null or partida == null:
		return
	if quest.get("consume_items") and quest.quest_type == &"find":
		partida.call("remove_item", String(quest.target_enemy_id), int(quest.goal))
	var reward: String = String(quest.get("reward_item"))
	if reward != "":
		partida.call("add_item", reward, 1)
	var reward_coins: int = int(round(float(quest.get("reward_coins")) * float(partida.call("diff")["rewards"])))
	if reward_coins > 0:
		partida.call("add_coins", reward_coins)


func _on_item_gained(id: String, count: int) -> void:
	for i in range(count):
		_advance(&"find", StringName(id))


func all_completed() -> bool:
	for quest in quests:
		if quest != null and get_status(quest.id) != "completed":
			return false
	return not quests.is_empty()


func get_quest(quest_id: StringName) -> Resource:
	for quest in quests:
		if quest != null and quest.id == quest_id:
			return quest
	return null


func has_quest(quest_id: StringName) -> bool:
	return get_quest(quest_id) != null


func start_quest(quest_id: StringName) -> bool:
	if _progress.has(quest_id) or get_quest(quest_id) == null:
		return false
	var quest: Resource = get_quest(quest_id)
	var start: int = 0
	# Si ya llevas los objetos buscados, cuentan desde el principio.
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null and quest.quest_type == &"find":
		start = mini(int(partida.call("count_item", String(quest.target_enemy_id))), quest.goal)
	_progress[quest_id] = start
	quest_started.emit(quest_id)
	quest_progress.emit(quest_id, start, quest.goal)
	if start >= quest.goal:
		quest_completed.emit(quest_id)
	return true


func get_status(quest_id: StringName) -> String:
	if not _progress.has(quest_id):
		return "not_started"
	var quest := get_quest(quest_id)
	if quest == null:
		return "not_started"
	if int(_progress[quest_id]) >= quest.goal:
		return "completed"
	return "active"


func get_progress(quest_id: StringName) -> int:
	return int(_progress.get(quest_id, 0))


func on_enemy_defeated(enemy_id: StringName, _enemy_name: String = "") -> void:
	_advance(&"kill", enemy_id)


func on_item_collected(item_id: StringName, _item_name: String = "") -> void:
	# Los objetos de inventario ya cuentan via Partida.item_gained.
	var partida: Node = get_node_or_null("/root/Partida")
	if partida != null and partida.ITEMS.has(String(item_id)):
		return
	_advance(&"find", item_id)


func _advance(quest_type: StringName, target_id: StringName) -> void:
	for quest in quests:
		if quest == null:
			continue
		var type: StringName = quest.get("quest_type") if quest.has_method("get") else &"kill"
		if type != quest_type:
			continue
		if quest.target_enemy_id != target_id:
			continue
		if not _progress.has(quest.id):
			continue
		var current: int = int(_progress[quest.id])
		if current >= quest.goal:
			continue
		current += 1
		_progress[quest.id] = current
		quest_progress.emit(quest.id, current, quest.goal)
		if current >= quest.goal:
			quest_completed.emit(quest.id)


func get_summary_text() -> String:
	var lines: PackedStringArray = ["MISIONES"]
	for quest in quests:
		if quest == null or not _progress.has(quest.id):
			continue
		var current: int = _progress[quest.id]
		var mark: String = "✓" if current >= quest.goal else "•"
		lines.append("%s %s  %d/%d" % [mark, quest.title, current, quest.goal])
	if lines.size() == 1:
		lines.append("Habla con los NPC para conseguir misiones")
	return "\n".join(lines)
