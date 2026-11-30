extends SceneTree
## Prueba de profundidad: el heroe detras/delante de objetos del mapa, sin
## tocar colisiones. Capturas con zoom en cada sitio.
##   Godot --path <proyecto> --script res://tools/test_profundidad.gd -- <dir_capturas>

var _out: String = ""
var _fails: int = 0

## [mapa, nombre, punto aproximado del objeto (px de mapa)]
const SPOTS: Array = [
	["Exterior", "pozo", Vector2(1600, 1050)],
	["Exterior", "comida", Vector2(1200, 960)],
	["Exterior", "farol", Vector2(1700, 900)],
	["Desierto", "obelisco", Vector2(3671, 1150)],
	["Desierto", "palmera", Vector2(2065, 800)],
	["Castillo", "estatua", Vector2(1100, 1760)],
	["Castillo", "antorcha", Vector2(1100, 1540)],
]


func _init() -> void:
	_out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	call_deferred("_run")


func _log(s: String) -> void:
	print(s)
	if _out == "":
		return
	var path: String = _out.path_join("prof_progress.txt")
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	f.seek_end()
	f.store_line(s)
	f.close()


func _check(ok: bool, msg: String) -> void:
	_log(("OK   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(name: String) -> void:
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _base_at(img: Image, p: Vector2i) -> int:
	if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
		return -1
	var c: Color = img.get_pixelv(p)
	if c.b < 0.5:
		return -1
	return int(round(c.r * 255.0)) * 256 + int(round(c.g * 255.0))


func _run() -> void:
	var partida: Node = root.get_node("Partida")
	partida.call("new_game", 1)
	var current_map: String = ""
	var base_img: Image = null
	for spot in SPOTS:
		var map: String = spot[0]
		if map != current_map:
			current_map = map
			var cells_before: int = ((load("res://scenes/%s.tscn" % map) as PackedScene).instantiate()
				.get_node("Colision") as TileMap).get_used_cells(0).size()
			change_scene_to_file("res://scenes/%s.tscn" % map)
			await _frames(25)
			_check(current_scene.get_node_or_null("Profundidad") != null, "%s: capa de profundidad" % map)
			_check((current_scene.get_node("Colision") as TileMap).get_used_cells(0).size() == cells_before,
				"%s: las colisiones siguen intactas (%d celdas)" % [map, cells_before])
			base_img = (load("res://assets/depth/%s_base.png" % map) as Texture2D).get_image()
			for e in current_scene.get_node("Enemigos").get_children():
				e.global_position = Vector2(-5000, -5000)
				e.set_physics_process(false)
		var scene: Node = current_scene
		var player: CharacterBody2D = scene.get_node("Player")
		player.set("max_health", 99999)
		player.set("health", 99999)
		var cam: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
		if cam != null:
			cam.zoom = Vector2(2.2, 2.2)
		# Pixel de objeto mas cercano al punto.
		var want: Vector2i = Vector2i(spot[2])
		var best: Vector2i = Vector2i(-1, -1)
		for r in range(0, 160, 2):
			for dx in range(-r, r + 1, 2):
				for dy in [-r, r]:
					var q := want + Vector2i(dx, dy)
					if _base_at(base_img, q) >= 0:
						best = q
						break
				if best.x >= 0:
					break
			if best.x >= 0:
				break
		if best.x < 0:
			_check(false, "%s: objeto encontrado" % spot[1])
			continue
		var b: int = _base_at(base_img, best)
		# Detras: pies por encima de la base, en un sitio sin colision.
		var behind := Vector2(best.x, b - 14)
		for k in range(12):
			if not player.test_move(Transform2D(0.0, behind), Vector2.ZERO):
				break
			behind.y -= 6
		player.global_position = behind
		await _frames(12)
		await _shot("pf_%s_detras" % spot[1])
		# Cuantos pixeles del objeto caen sobre el cuerpo del heroe.
		var hidden: int = 0
		for yy in range(int(behind.y) - 50, int(behind.y)):
			for xx in range(int(behind.x) - 12, int(behind.x) + 12):
				if _base_at(base_img, Vector2i(xx, yy)) > behind.y + 1:
					hidden += 1
		_check(hidden > 30, "%s: el heroe queda detras (%d px tapados)" % [spot[1], hidden])
		player.global_position = Vector2(best.x, b + 16)
		await _frames(12)
		await _shot("pf_%s_delante" % spot[1])
	_log("Fallos: %d" % _fails)
	quit(1 if _fails > 0 else 0)
