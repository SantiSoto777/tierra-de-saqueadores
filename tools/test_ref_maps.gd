extends SceneTree
## Prueba de humo de los mapas generados por build_ref_maps.gd:
## carga cada escena, hace una captura, mete al jugador en cada salida y
## comprueba que cambia de escena y aparece en la entrada correcta.
##
##   Godot --path <proyecto> --script res://tools/test_ref_maps.gd -- <dir_capturas>

const SceneDoor = preload("res://scripts/scene_door.gd")
const SCENES: Array = ["res://scenes/Castillo.tscn", "res://scenes/Desierto.tscn",
	"res://scenes/Exterior.tscn"]

var _out: String = ""
var _fails: int = 0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ""
	call_deferred("_run")


func _run() -> void:
	# Las puertas del castillo exigen el portal abierto.
	var partida: Node = root.get_node_or_null("Partida")
	if partida != null:
		partida.set("portal_open", true)
	for path in SCENES:
		await _load(path, "")
		var scene: Node = current_scene
		if _out != "":
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			img.save_png(_out.path_join("shot_" + scene.name + ".png"))
		var scene_name: String = scene.name
		var door_info: Array = []
		for door in scene.get_node("Salidas").get_children():
			door_info.append([String(door.name), String(door.get("target_scene")),
				String(door.get("target_spawn"))])
		for info in door_info:
			var door_name: String = info[0]
			var target: String = info[1]
			var spawn: String = info[2]
			await _load(path, "")
			var player: Node2D = current_scene.get_node("Player") as Node2D
			var d: Node2D = current_scene.get_node("Salidas/" + door_name) as Node2D
			player.global_position = d.global_position
			for i in range(70):
				await physics_frame
			for i2 in range(5):
				await process_frame
			var now: String = current_scene.scene_file_path if current_scene != null else "<null>"
			var ok: bool = now == target
			var msg: String = "%s -> %s : escena=%s" % [scene_name, door_name, now]
			if ok and spawn != "":
				var p: Node2D = current_scene.get_node("Player") as Node2D
				var m: Node2D = current_scene.get_node_or_null("Entradas/" + spawn) as Node2D
				ok = m != null and p.global_position.distance_to(m.global_position) < 40.0
				msg += " jugador_en_entrada=" + str(ok)
				# Tras aparecer no debe rebotar a otra escena.
				for i3 in range(30):
					await physics_frame
				ok = ok and current_scene.scene_file_path == target
			print(("OK   " if ok else "FAIL ") + msg)
			if not ok:
				_fails += 1
	var _p: Node = root.get_node_or_null("Partida")
	if _p != null:
		_p.call("delete_save")
	print("Fallos: ", _fails)
	quit(1 if _fails > 0 else 0)


func _load(path: String, spawn: String) -> void:
	SceneDoor.pending_spawn = spawn
	change_scene_to_file(path)
	for i in range(12):
		await process_frame
