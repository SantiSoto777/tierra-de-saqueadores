extends SceneTree
## Prueba de dificultad, castigo al morir, soltar/guardar objetos y capa superior.
##   Godot --path <proyecto> --script res://tools/test_dificultad.gd -- <dir_capturas>

var _out: String = ""
var _fails: int = 0


func _init() -> void:
	_out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	call_deferred("_run")


func _log(s: String) -> void:
	if _out == "":
		return
	var path: String = _out.path_join("dif_progress.txt")
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	f.seek_end()
	f.store_line(s)
	f.close()


func _check(ok: bool, msg: String) -> void:
	_log(("OK   " if ok else "FAIL ") + msg)
	print(("OK   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _boar_hp(diff: int) -> Array:
	var partida: Node = root.get_node("Partida")
	partida.call("new_game", diff)
	change_scene_to_file("res://scenes/Exterior.tscn")
	await _frames(20)
	var b: Node = current_scene.get_node("Enemigos/Jabali")
	return [int(b.get("max_health")), int(b.get("damage"))]


func _run() -> void:
	var partida: Node = root.get_node("Partida")
	var stats: Array = []
	for d in range(4):
		stats.append(await _boar_hp(d))
	print("vida/danio del jabali por dificultad: ", stats)
	_check(stats[0][0] < stats[1][0] and stats[1][0] < stats[2][0] and stats[2][0] < stats[3][0],
		"La vida de los enemigos escala con la dificultad")
	_check(stats[0][1] < stats[1][1] and stats[1][1] < stats[2][1] and stats[2][1] < stats[3][1],
		"El danio de los enemigos escala con la dificultad")
	# Costes del herrero.
	partida.call("new_game", 0)
	var c0: int = int(partida.call("next_armor_cost")["lingotes"])
	partida.call("new_game", 3)
	var c3: int = int(partida.call("next_armor_cost")["lingotes"])
	_check(c3 > c0, "Las mejoras cuestan mas en dificil (%d -> %d lingotes)" % [c0, c3])

	# Castigos al morir.
	partida.call("new_game", 0)
	partida.call("add_coins", 100)
	partida.call("apply_death_penalty")
	_check(int(partida.coins) == 90, "Facil: pierdes el 10%% de monedas (%d)" % partida.coins)
	partida.call("new_game", 2)
	partida.call("add_coins", 100)
	partida.armor_level = 2
	partida.call("apply_death_penalty")
	_check(int(partida.coins) == 60 and int(partida.armor_level) == 1, "Dificil: -40 por ciento de monedas y armadura baja un nivel")
	partida.call("new_game", 3)
	partida.call("add_coins", 100)
	partida.armor_level = 2
	partida.weapon_level = 3
	var msg: String = partida.call("apply_death_penalty")
	_check(int(partida.coins) == 0 and int(partida.armor_level) == 1 and int(partida.weapon_level) == 2,
		"Caballero real: todas las monedas, armadura y espada bajan")
	print("   mensaje: ", msg.replace("\n", " | "))
	partida.call("delete_save")

	# Guardar en mochila, sacar a la barra, soltar y recoger.
	partida.call("new_game", 1)
	partida.call("add_item", "pocion", 3)
	change_scene_to_file("res://scenes/Exterior.tscn")
	await _frames(20)
	var player: Node2D = current_scene.get_node("Player")
	var idx: int = -1
	for i in range(6):
		if not partida.slots[i].is_empty() and partida.slots[i]["id"] == "pocion":
			idx = i
	partida.call("store_slot", idx)
	_check(partida.slots[idx].is_empty() and int(partida.bag.get("pocion", 0)) == 3, "Guardar pociones en la mochila")
	_check(int(partida.call("count_item", "pocion")) == 3, "Siguen contando en el inventario")
	partida.call("take_to_bar", "pocion")
	_check(int(partida.call("count_item", "pocion")) == 3 and not partida.bag.has("pocion"), "Volver a pasarlas a la barra")
	for i2 in range(6):
		if not partida.slots[i2].is_empty() and partida.slots[i2]["id"] == "pocion":
			partida.call("select", i2)
	player.call("drop_selected")
	await _frames(5)
	_check(int(partida.call("count_item", "pocion")) == 2, "G suelta una pocion")
	var dropped: Node2D = null
	for c in current_scene.get_children():
		if c.is_in_group("collectible") and c.get("inventory_item") == "pocion":
			dropped = c
	_check(dropped != null, "La pocion soltada aparece en el suelo")
	if dropped != null:
		player.global_position = dropped.global_position + Vector2(0, 80)
		await _frames(90)
		player.global_position = dropped.global_position
		await _frames(30)
		_check(int(partida.call("count_item", "pocion")) == 3, "Se puede volver a recoger")

	partida.call("delete_save")
	print("Fallos: ", _fails)
	quit(1 if _fails > 0 else 0)
