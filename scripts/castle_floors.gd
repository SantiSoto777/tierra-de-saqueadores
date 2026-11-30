extends "res://scripts/world_map.gd"
## Gestiona las dos plantas del castillo y las escaleras que las conectan.
## Cada piso es un Node2D con sus TileMaps; el inactivo se desactiva para no
## dibujarse ni colisionar. Las escaleras son Area2D con meta "to_floor",
## "target_position" y "return_stair".

@export var floor_count: int = 2

var _floors: Array = []
var _stairs: Array = []
var current_floor: int = 0


func _ready() -> void:
	super._ready()
	_discover_floors()
	_apply_floor(0)


func _discover_floors() -> void:
	if not _floors.is_empty():
		return
	for i in range(floor_count):
		_floors.append(get_node_or_null("Pisos/Piso%d" % i))

	var stairs_root: Node = get_node_or_null("Escaleras")
	if stairs_root != null:
		for child in stairs_root.get_children():
			if child is Area2D:
				var area: Area2D = child as Area2D
				if not area.body_entered.is_connected(_on_stair_entered):
					area.body_entered.connect(_on_stair_entered.bind(area))
				if not area.body_exited.is_connected(_on_stair_exited):
					area.body_exited.connect(_on_stair_exited.bind(area))
				_stairs.append(area)


func _apply_floor(index: int) -> void:
	if _floors.is_empty():
		_discover_floors()
	current_floor = index
	for i in range(_floors.size()):
		var group: Node = _floors[i] as Node
		if group == null:
			continue
		group.visible = i == index
		for child in group.get_children():
			if child is TileMap:
				(child as TileMap).set_layer_enabled(0, i == index)
	for area in _stairs:
		(area as Area2D).monitoring = int(area.get_meta("from_floor", 0)) == index


func _on_stair_entered(body: Node2D, stair: Area2D) -> void:
	if not body.is_in_group("player") or not bool(stair.get_meta("armed", true)):
		return
	stair.set_meta("armed", false)

	# La escalera de destino tambien se desarma para no rebotar al llegar.
	var return_path: NodePath = stair.get_meta("return_stair", NodePath(""))
	var destination: Node = get_node_or_null(return_path)
	if destination != null:
		destination.set_meta("armed", false)

	_apply_floor(int(stair.get_meta("to_floor", 0)))
	body.global_position = stair.get_meta("target_position", body.global_position)


func _on_stair_exited(_body: Node2D, stair: Area2D) -> void:
	if _body.is_in_group("player"):
		stair.set_meta("armed", true)
