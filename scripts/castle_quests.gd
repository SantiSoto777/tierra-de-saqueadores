extends "res://scripts/world_map.gd"
## Mapa con fase: al completar todas sus misiones aparece el NPC misterioso y
## se abre un portal hacia la siguiente fase. Lo usan el castillo (portal a la
## aldea) y el desierto (portal a la guarida del dragon en la mazmorra).

@export var portal_position: Vector2 = Vector2.ZERO
@export var mystic_position: Vector2 = Vector2.ZERO
@export_file("*.tscn") var next_scene: String = "res://scenes/Exterior.tscn"
@export var next_spawn: String = "DesdeCastillo"
## Bandera de Partida.flags del portal ("" = portal del castillo, portal_open).
@export var portal_flag: String = ""
@export_multiline var mystic_greeting: String = "Has liberado a los caballeros y alegrado al bufon...\nEl portal de la sala del ritual esta abierto. Cruzalo: tu viaje continua en la aldea del bosque."
@export_multiline var mystic_announce: String = "Todas las misiones estan cumplidas...\nAlgo se ha despertado en la sala del ritual. Ve hacia alli."
@export var portal_color: Color = Color(0.55, 0.2, 1.0)

var _qm: Node = null
var _partida: Node = null
var _opened: bool = false


func _ready() -> void:
	super._ready()
	_partida = get_node_or_null("/root/Partida")
	_qm = get_node_or_null("QuestManager")
	if _qm == null:
		return
	_qm.quest_completed.connect(_on_quest_completed)
	if _portal_is_open():
		_spawn(true)


func _portal_is_open() -> bool:
	if _partida == null:
		return false
	if portal_flag == "":
		return bool(_partida.portal_open)
	return _partida.flags.has(portal_flag)


func _on_quest_completed(quest_id: StringName) -> void:
	var quest: Resource = _qm.get_quest(quest_id)
	var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
	if _qm.all_completed() and not _opened:
		await get_tree().create_timer(0.8).timeout
		if _partida != null:
			if portal_flag == "":
				_partida.call("open_portal")
			else:
				_partida.flags[portal_flag] = true
			_partida.call("save_game")
		_spawn(false)
	elif quest != null and dialog != null:
		dialog.call("show_dialog", "Mision completada", quest.title + "\n" + quest.reward_text)


func _quest_dialog_handled(_quest_id: StringName) -> bool:
	return true


func _spawn(instant: bool) -> void:
	if _opened:
		return
	_opened = true
	# NPC misterioso.
	var npc: Node2D = (load("res://scenes/npc.tscn") as PackedScene).instantiate()
	npc.name = "Misterioso"
	npc.position = mystic_position
	npc.set("npc_name", "???")
	npc.set("lpc_skin", load("res://assets/lpc/skins/misterioso.png"))
	npc.set("lpc_pose", "float")
	npc.set("greeting", mystic_greeting)
	var npcs: Node = get_node_or_null("NPCs")
	(npcs if npcs != null else self).add_child(npc)
	# Aura morada alrededor del NPC.
	var aura := CPUParticles2D.new()
	aura.amount = 24
	aura.lifetime = 1.8
	aura.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	aura.emission_sphere_radius = 14.0
	aura.position = Vector2(0, -20)
	aura.direction = Vector2(0, -1)
	aura.gravity = Vector2(0, -18)
	aura.initial_velocity_min = 4.0
	aura.initial_velocity_max = 12.0
	aura.scale_amount_min = 1.5
	aura.scale_amount_max = 3.0
	aura.color = Color(0.7, 0.35, 1, 0.8)
	npc.add_child(aura)

	var portal := Area2D.new()
	portal.name = "Portal"
	portal.set_script(load("res://scripts/portal.gd") as Script)
	portal.set("target_scene", next_scene)
	portal.set("target_spawn", next_spawn)
	portal.position = portal_position
	add_child(portal)
	var mat: ShaderMaterial = portal.get("_mat")
	if mat != null:
		mat.set_shader_parameter("color_a", portal_color)

	if instant:
		portal.call("open", true)
		return
	npc.modulate = Color(1, 1, 1, 0)
	var t := create_tween()
	t.tween_property(npc, "modulate:a", 1.0, 1.2)
	portal.call("open", false)
	var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
	if dialog != null:
		dialog.call("show_dialog", "???", mystic_announce)
