extends SceneTree
## Prueba con teclas reales (E, 1-6, Q, Espacio) como las pulsaria el jugador:
## herrero, forja, rocas, cocinera. Tambien captura el HUD nuevo.
##   Godot --path <proyecto> --script res://tools/test_input.gd -- <dir_capturas>

var _out: String = ""
var _fails: int = 0


func _init() -> void:
	_out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("OK   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _key(code: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = code
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	await _frames(2)
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(4)


func _shot(name: String) -> void:
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _close_dialog() -> void:
	var d: Node = get_first_node_in_group(&"dialog_ui")
	for i in range(8):
		if d == null or not d.call("is_open"):
			return
		await _key(KEY_E)
		await _frames(4)


## Lleva al jugador junto a un nodo (para que su zona de interaccion lo detecte).
func _go(player: Node2D, target: Node2D, offset: Vector2 = Vector2(0, 30)) -> void:
	player.global_position = target.global_position + offset
	await _frames(8)


func _run() -> void:
	var partida: Node = root.get_node("Partida")
	partida.call("new_game")
	change_scene_to_file("res://scenes/Exterior.tscn")
	await _frames(30)
	var scene: Node = current_scene
	var player: Node2D = scene.get_node("Player")

	# HUD
	player.call("take_damage", 30)
	await _frames(60)
	await _shot("in_hud")

	# Herrero con E: da el pico.
	var smith: Node2D = scene.get_node("NPCs/Herrero")
	await _go(player, smith)
	await _key(KEY_E)
	await _frames(5)
	_check(int(partida.call("count_item", "pico")) == 1, "Herrero (tecla E): da el pico")
	await _shot("in_herrero")
	await _close_dialog()

	# Equipar el pico con la tecla de su ranura y picar con Espacio.
	var slot: int = -1
	for i in range(6):
		if not partida.slots[i].is_empty() and partida.slots[i]["id"] == "pico":
			slot = i
	await _key(KEY_1 + slot)
	_check(bool(partida.call("has_selected", "pico")), "Tecla %d equipa el pico" % (slot + 1))
	var rock: Node2D = scene.get_node("Rocas/Roca2")
	await _go(player, rock, Vector2(0, -26))
	player.set("facing", "south")
	for i in range(4):
		await _key(KEY_SPACE)
		await _frames(30)
	_check(int(partida.call("count_item", "mineral")) >= 1, "Picando con Espacio se saca mineral (%d)" % partida.call("count_item", "mineral"))

	# Forja con E (junto al herrero, sin que el herrero robe la tecla).
	var forge: Node2D = scene.get_node("Forja")
	await _go(player, forge, Vector2(0, 0))
	var ore: int = int(partida.call("count_item", "mineral"))
	await _key(KEY_E)
	await _frames(int(60 * 0.8 * ore) + 30)
	_check(int(partida.call("count_item", "lingote")) == ore, "Forja (tecla E): %d lingotes" % partida.call("count_item", "lingote"))

	# Herrero otra vez: abre la herreria.
	await _go(player, smith)
	await _key(KEY_E)
	await _frames(10)
	_check(root.get_node_or_null("MenuHerrero") != null, "Herrero (tecla E): abre la herreria")
	await _shot("in_herreria")
	var menu: Node = root.get_node_or_null("MenuHerrero")
	if menu != null:
		menu.call("_close")
	await _frames(5)

	# Cocinera con E: mision, carne y cocinado.
	var cook: Node2D = scene.get_node("NPCs/Cocinera")
	await _go(player, cook)
	await _key(KEY_E)
	await _close_dialog()
	await _key(KEY_E)
	await _close_dialog()
	partida.call("add_item", "carne_cruda", 3)
	await _key(KEY_E)
	await _frames(5)
	_check(int(partida.call("count_item", "carne_asada")) == 3, "Cocinera (tecla E): asa la carne")
	await _close_dialog()

	# Comer con Q.
	for i in range(6):
		if not partida.slots[i].is_empty() and partida.slots[i]["id"] == "carne_asada":
			await _key(KEY_1 + i)
	var h0: int = int(player.health)
	await _key(KEY_Q)
	_check(int(player.health) > h0, "Tecla Q: comer carne asada (%d -> %d)" % [h0, player.health])

	# Castillo: HUD y skins.
	change_scene_to_file("res://scenes/Castillo.tscn")
	await _frames(40)
	current_scene.get_node("Player").global_position = Vector2(650, 470) * 2.0
	await _frames(40)
	await _shot("in_castillo")
	var _p: Node = root.get_node_or_null("Partida")
	if _p != null:
		_p.call("delete_save")
	print("Fallos: ", _fails)
	quit(1 if _fails > 0 else 0)
