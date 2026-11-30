extends SceneTree
## Prueba del desierto (6 misiones, portal), mochila con amuletos, pista,
## hogueras/guardado y el dragon de la mazmorra.
##   Godot --path <proyecto> --script res://tools/test_desierto.gd -- <dir_capturas>

var _out: String = ""
var _fails: int = 0


func _init() -> void:
	_out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("OK   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1
	# Progreso en archivo: si el proceso se cuelga, la salida en bufer se pierde.
	if _out != "":
		var path: String = _out.path_join("des_progress.txt")
		var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(("OK   " if ok else "FAIL ") + msg)
		f.close()


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(name: String) -> void:
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _close_dialog() -> void:
	var d: Node = get_first_node_in_group(&"dialog_ui")
	for i in range(6):
		if d == null or not d.call("is_open"):
			return
		d.call("hide_dialog")
		await _frames(3)


func _select(partida: Node, id: String) -> void:
	for i in range(6):
		var s: Dictionary = partida.slots[i]
		if not s.is_empty() and s["id"] == id:
			partida.call("select", i)


func _run() -> void:
	var partida: Node = root.get_node("Partida")
	partida.call("new_game")
	partida.call("delete_save")
	partida.call("add_item", "pico", 1)
	change_scene_to_file("res://scenes/Desierto.tscn")
	await _frames(30)
	var scene: Node = current_scene
	var player: Node2D = scene.get_node("Player")
	var qm: Node = scene.get_node("QuestManager")

	# Skins en todos los personajes.
	var skinned: int = 0
	var total: int = 0
	for group in ["NPCs", "Enemigos"]:
		for n in scene.get_node(group).get_children():
			total += 1
			if n.get_node_or_null("Skin") != null:
				skinned += 1
	_check(skinned == total, "Skins en %d/%d personajes del desierto" % [skinned, total])

	# Pista sin mision activa: indica a quien hablar.
	var guide: Node = scene.get_node("HUD/GuiaMisiones")
	_check(bool(guide.call("show_hint")), "La pista indica a quien pedir mision")
	await _frames(10)
	await _shot("de_pista_inicio")

	# Aceptar las 6 misiones.
	for npc_name in ["Mercader", "Capitana", "Nomada", "Minero", "Sabio", "Sacerdotisa"]:
		var npc: Node = scene.get_node("NPCs/" + npc_name)
		npc.call("interact")
		await _close_dialog()
		npc.call("interact")
		await _close_dialog()
	var active: int = 0
	for q in qm.quests:
		if qm.get_status(q.id) == "active":
			active += 1
	_check(active == 6, "6 misiones del desierto aceptadas (%d)" % active)

	# Pista con mision activa y flecha.
	player.global_position = Vector2(265, 260) * 3.0
	await _frames(10)
	_check(bool(guide.call("show_hint")), "La pista muestra el objetivo de la mision activa")
	await _frames(20)
	await _shot("de_pista_mision")

	# Odres y tablillas: caminar sobre ellos.
	for it in ["Odre1", "Odre2", "Odre3", "Odre4", "Tablilla1", "Tablilla2", "Tablilla3"]:
		var node: Node2D = scene.get_node_or_null("Objetos/" + it)
		if node == null:
			_check(false, "Falta " + it)
			continue
		player.global_position = node.global_position
		await _frames(15)
		await _close_dialog()
	_check(qm.get_status(&"des_agua") == "completed", "Mision del agua (4 odres)")
	_check(qm.get_status(&"des_tablillas") == "completed", "Mision de las tablillas (3)")

	# Ambar: picar rocas doradas.
	_select(partida, "pico")
	for r in scene.get_node("Rocas").get_children():
		for i in range(3):
			r.call("take_damage", 10)
			await _frames(2)
		if qm.get_status(&"des_ambar") == "completed":
			break
	_check(qm.get_status(&"des_ambar") == "completed", "Mision del ambar (5 de las rocas doradas)")

	# Combates.
	for e in scene.get_node("Enemigos").get_children():
		e.call("take_damage", 9999)
		await _frames(2)
	await _frames(10)
	for qid in [&"des_escorpiones", &"des_bandidos", &"des_faraon"]:
		_check(qm.get_status(qid) == "completed", "Mision %s" % qid)
	for id in ["amuleto_oasis", "amuleto_escamas", "amuleto_fuego", "amuleto_vida", "anillo_fuerza", "anillo_viento"]:
		_check(int(partida.call("count_item", id)) == 1, "Recompensa: " + id)

	# Portal del obelisco.
	await _frames(120)
	await _close_dialog()
	_check(partida.flags.has("portal_desierto"), "Portal del desierto abierto")
	var portal: Node2D = scene.get_node_or_null("Portal")
	_check(portal != null and scene.get_node_or_null("NPCs/Misterioso") != null, "NPC misterioso y portal en el obelisco")
	if portal != null:
		player.global_position = portal.global_position + Vector2(0, 160)
		await _frames(40)
		await _shot("de_portal")

	# Mochila: equipar amuleto y anillo.
	var dmg0: int = int(player.call("current_damage"))
	var hp0: int = int(player.max_health)
	partida.call("toggle_equip", "anillo_fuerza")
	partida.call("toggle_equip", "amuleto_vida")
	await _frames(3)
	_check(int(player.call("current_damage")) > dmg0, "Anillo de fuerza sube el danio (%d -> %d)" % [dmg0, player.call("current_damage")])
	_check(int(player.max_health) == hp0 + 40, "Amuleto del faraon: +40 vida (%d -> %d)" % [hp0, player.max_health])
	(load("res://scripts/inventory_menu.gd") as Script).call("toggle", self)
	await _frames(15)
	await _shot("de_mochila")
	_check(root.get_node_or_null("Mochila") != null, "La mochila se abre")
	(load("res://scripts/inventory_menu.gd") as Script).call("toggle", self)
	await _frames(5)

	# Hoguera: descansar guarda la partida.
	var bf: Node2D = scene.get_node("Hogueras/Hoguera2")
	player.global_position = bf.global_position + Vector2(0, 46)
	await _frames(10)
	bf.call("rest")
	await _frames(5)
	_check(bool(partida.call("has_save")), "La hoguera guarda la partida")
	_check(String(partida.bonfire_scene) == "res://scenes/Desierto.tscn", "La hoguera es el punto de reaparicion")
	await _shot("de_hoguera")
	# Cargar partida guardada.
	var coins: int = int(partida.coins)
	partida.call("new_game")
	_check(bool(partida.call("load_game")) and int(partida.coins) == coins and partida.flags.has("portal_desierto"),
		"Cargar partida recupera monedas y portal")
	_check(String(partida.equipped.get("ring", "")) == "anillo_fuerza", "Cargar partida recupera el equipo")

	# Cruzar el portal a la guarida.
	scene = current_scene
	portal = scene.get_node_or_null("Portal")
	player = scene.get_node("Player")
	player.global_position = portal.global_position
	await _frames(150)
	_check(current_scene.scene_file_path == "res://scenes/Mundo.tscn", "El portal lleva a la mazmorra")
	var mundo: Node = current_scene
	var p2: Node2D = mundo.get_node("Player")
	var marker: Node2D = mundo.get_node("Entradas/DesdeDesierto")
	_check(p2.global_position.distance_to(marker.global_position) < 40.0, "Llegas a la entrada de la guarida")
	await _frames(30)
	await _shot("de_guarida")

	# Dragon: se activa, ataca con fuego y veneno.
	var dragon: Node2D = mundo.get_node("Guarida/Dragon")
	p2.global_position = dragon.global_position + Vector2(-520, 0)
	await _frames(40)
	_check(bool(dragon.get("_active")), "El dragon empieza el combate")
	await _close_dialog()
	p2.set("max_health", 9999)
	p2.set("health", 9999)
	var saw_fire: bool = false
	var saw_poison: bool = false
	for i in range(600):
		await process_frame
		for c in dragon.get_parent().get_children():
			var k: Variant = c.get("kind")
			if k == "fire":
				saw_fire = true
			elif k == "poison":
				saw_poison = true
		if i == 200:
			await _shot("de_dragon_ataque")
		if saw_fire and saw_poison and i > 220:
			break
	_check(saw_fire, "La cabeza de fuego escupe fuego")
	_check(saw_poison, "La cabeza de veneno escupe veneno")
	await _shot("de_dragon_ataque2")
	dragon.call("take_damage", int(dragon.get("max_health")) / 2 + 20)
	await _frames(10)
	_check(int(dragon.get("_phase")) == 2, "Fase 2 al bajar de la mitad de vida")
	await _close_dialog()
	dragon.call("take_damage", 9999)
	await _frames(200)
	_check(partida.flags.has("dragon_derrotado"), "Dragon derrotado y guardado")
	_check(mundo.get_node_or_null("Guarida/PortalVuelta") != null, "Portal de vuelta al desierto")
	await _shot("de_victoria")
	var _p: Node = root.get_node_or_null("Partida")
	if _p != null:
		_p.call("delete_save")
	print("Fallos: ", _fails)
	quit(1 if _fails > 0 else 0)
