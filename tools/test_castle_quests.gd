extends SceneTree
## Prueba del flujo del castillo: puerta sellada, 4 misiones, portal,
## barra de objetos y reaparicion. Guarda capturas en <dir>.
##   Godot --path <proyecto> --script res://tools/test_castle_quests.gd -- <dir>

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



func _run() -> void:
	var partida: Node = root.get_node("Partida")
	partida.call("new_game")
	change_scene_to_file("res://scenes/Castillo.tscn")
	await _frames(20)
	var scene: Node = current_scene
	var player: Node2D = scene.get_node("Player")
	var s: float = float(scene.get("tile_size"))

	# Vista con NPCs LPC y barra.
	player.global_position = Vector2(650, 470) * s
	await _frames(40)
	await _shot("cq_inicio")
	player.global_position = Vector2(330, 250) * s
	await _frames(40)
	await _shot("cq_aldric")
	player.global_position = Vector2(220, 890) * s
	await _frames(40)
	await _shot("cq_bertrand")

	# Puerta sellada.
	player.global_position = scene.get_node("Salidas/SalidaSur").global_position
	await _frames(60)
	_check(current_scene == scene, "Puerta sur sellada sin portal")
	await _close_dialog()

	# Aceptar las 4 misiones (ofrecer + aceptar).
	var qm: Node = scene.get_node("QuestManager")
	for n in ["Pipo", "SirAldric", "SirBertrand", "SirCedric"]:
		var npc: Node = scene.get_node("NPCs/" + n)
		npc.call("interact")
		await _close_dialog()
		npc.call("interact")
		await _close_dialog()
	_check(qm.get_status(&"castillo_aldric") == "active", "Mision de Aldric aceptada")
	_check(qm.get_status(&"castillo_pipo") == "active", "Mision de Pipo aceptada")

	# Matar esqueletos y carcelero.
	for e in ["Esqueleto1", "Esqueleto2", "Esqueleto3", "Carcelero"]:
		var en: Node = scene.get_node_or_null("Enemigos/" + e)
		if en != null:
			en.call("take_damage", 999)
	await _frames(10)
	_check(qm.get_status(&"castillo_aldric") == "completed", "Aldric: 3 esqueletos")
	_check(qm.get_status(&"castillo_cedric") == "completed", "Cedric: carcelero")
	await _close_dialog()

	# Recoger espada y cascabeles caminando sobre ellos.
	for it in ["EspadaCaballero", "Cascabel1", "Cascabel2", "Cascabel3", "Pocion1"]:
		var node: Node2D = scene.get_node_or_null("Objetos/" + it)
		if node == null:
			_check(false, "Falta objeto " + it)
			continue
		player.global_position = node.global_position
		await _frames(20)
		await _close_dialog()
	_check(qm.get_status(&"castillo_bertrand") == "completed", "Bertrand: espada encontrada")
	_check(qm.get_status(&"castillo_pipo") == "completed", "Pipo: 3 cascabeles")
	_check(int(partida.call("count_item", "cascabel")) == 0, "Cascabeles entregados al bufon")
	for id in ["escudo", "espada_caballero", "baculo", "antorcha", "pocion"]:
		_check(int(partida.call("count_item", id)) > 0, "Inventario tiene " + id)

	# Portal y NPC misterioso.
	await _frames(150)
	await _close_dialog()
	_check(bool(partida.portal_open), "Portal abierto tras las 4 misiones")
	var portal: Node2D = scene.get_node_or_null("Portal")
	_check(portal != null and scene.get_node_or_null("NPCs/Misterioso") != null, "Aparece NPC misterioso y portal")
	if portal != null:
		player.global_position = portal.global_position + Vector2(0, 170)
		await _frames(60)
		await _shot("cq_portal")

	# Barra: equipar la espada del caballero.
	for i in range(6):
		var sl: Dictionary = partida.slots[i]
		if not sl.is_empty() and sl["id"] == "espada_caballero":
			partida.call("select", i)
	await _frames(5)
	_check(int(player.call("current_damage")) == 22, "Espada del caballero equipada (danio 22)")
	await _shot("cq_barra")

	# Cruzar el portal.
	if portal != null:
		player.global_position = portal.global_position
		await _frames(150)
		_check(current_scene != null and current_scene.scene_file_path == "res://scenes/Exterior.tscn",
			"El portal lleva a la aldea")

	# Morir en la aldea -> reaparecer en el castillo.
	var p2: Node = current_scene.get_node("Player")
	p2.call("take_damage", 9999)
	await _frames(260)
	_check(current_scene != null and current_scene.scene_file_path == "res://scenes/Castillo.tscn",
		"Al morir reaparece en el castillo")
	_check(current_scene.get_node_or_null("Portal") != null, "El portal sigue abierto tras reaparecer")
	var _p: Node = root.get_node_or_null("Partida")
	if _p != null:
		_p.call("delete_save")
	print("Fallos: ", _fails)
	quit(1 if _fails > 0 else 0)
