extends Area2D
## Puerta/salida entre escenas. Al entrar el jugador cambia a `target_scene`
## y, al cargar la nueva escena, world_map.gd coloca al jugador en el
## Marker2D "Entradas/<target_spawn>" de esa escena.

## Punto de aparicion pendiente para la proxima escena (se comparte entre escenas).
static var pending_spawn: String = ""
## Se llego a la escena cruzando un portal: el heroe aparece con un destello.
static var arrived_by_portal: bool = false


## Animacion de llegada por portal (la llaman world_map.gd y mundo.gd).
static func play_arrival(player: Node2D) -> void:
	if not arrived_by_portal or player == null:
		return
	arrived_by_portal = false
	var Fx: Script = load("res://scripts/fx.gd") as Script
	var world: Node = player.get_parent()
	player.scale = Vector2(0.1, 0.1)
	player.rotation = -TAU
	player.modulate = Color(1.6, 1.3, 2.0, 0.0)
	Fx.call("pattern", world, player.global_position + Vector2(0, -16), Vector2(170, 120),
		Color(0.7, 0.45, 1.0, 0.75), 0.7, null, Fx.call("diamond"), 8.0, 0.85)
	Fx.call("ring", world, player.global_position, 90.0, Color(0.75, 0.6, 1.0), 0.6, 6.0)
	var t := player.create_tween().set_parallel()
	t.tween_property(player, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(player, "rotation", 0.0, 0.5).set_ease(Tween.EASE_OUT)
	t.tween_property(player, "modulate", Color.WHITE, 0.6)

@export_file("*.tscn") var target_scene: String = ""
@export var target_spawn: String = ""
@export var label_text: String = ""
## Si es true, solo se puede cruzar con el portal del castillo abierto.
@export var requires_portal: bool = false

var _busy: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _busy or not body.is_in_group("player") or target_scene == "":
		return
	if body.has_method("is_dead") and body.call("is_dead"):
		return
	var partida: Node = get_node_or_null("/root/Partida")
	if requires_portal and partida != null and not bool(partida.portal_open):
		var dialog: Node = get_tree().get_first_node_in_group("dialog_ui")
		if dialog != null and not dialog.call("is_open"):
			dialog.call("show_dialog", "Puerta sellada",
				"Una fuerza extrana bloquea el paso.\nCompleta las 4 misiones del castillo.")
		return
	_busy = true
	pending_spawn = target_spawn
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call_deferred("change_scene", target_scene)
	else:
		get_tree().call_deferred("change_scene_to_file", target_scene)
