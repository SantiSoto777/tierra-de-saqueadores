extends SceneTree
## Prueba de la aldea: herrero (pico, rocas, forja, mejoras de espada y
## armadura), caza de jabalies con la cocinera y misiones secundarias.
##   Godot --path <proyecto> --script res://tools/test_aldea.gd -- <dir_capturas>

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


func _select(partida: Node, id: String) -> void:
	for i in range(6):
		var s: Dictionary = partida.slots[i]
		if not s.is_empty() and s["id"] == id:
			partida.call("select", i)


func _run() -> void:
	var partida: Node = root.get_node("Partida")
	partida.call("new_game")
	change_scene_to_file("res://scenes/Exterior.tscn")
	await _frames(25)
	var scene: Node = current_scene
	var player: Node2D = scene.get_node("Player")
	var s: float = float(scene.get("tile_size"))

	# Skins en todos los personajes.
	var skinned: int = 0
	var total: int = 0
	for group in ["NPCs", "Enemigos"]:
		for n in scene.get_node(group).get_children():
			total += 1
			if n.get_node_or_null("Skin") != null:
				skinned += 1
	_check(skinned == total, "Skins en %d/%d personajes de la aldea" % [skinned, total])
	player.global_position = Vector2(560, 470) * s
	await _frames(40)
	await _shot("al_plaza")

	# Herrero: da el pico.
	var smith: Node = scene.get_node("NPCs/Herrero")
	smith.call("interact")
	await _frames(3)
	_check(int(partida.call("count_item", "pico")) == 1, "El herrero da el pico")
	await _close_dialog()

	# Picar una roca: sin pico equipado no rompe; con pico si.
	var rock: Node2D = scene.get_node("Rocas/Roca0")
	rock.call("take_damage", 10)
	_check(int(partida.call("count_item", "mineral")) == 0, "Sin pico equipado la roca no se rompe")
	_select(partida, "pico")
	for i in range(3):
		rock.call("take_damage", 10)
		await _frames(2)
	var ore: int = int(partida.call("count_item", "mineral"))
	_check(ore >= 1 and ore <= 2, "La roca suelta %d mineral (1-2)" % ore)
	player.global_position = rock.global_position + Vector2(0, 50)
	await _frames(30)
	await _shot("al_roca")

	# Forja: funde el mineral.
	var forge: Node = scene.get_node("Forja")
	partida.call("add_item", "mineral", 4)
	var before: int = int(partida.call("count_item", "mineral"))
	await forge.call("smelt")
	_check(int(partida.call("count_item", "lingote")) == before and int(partida.call("count_item", "mineral")) == 0,
		"La forja convierte %d mineral en lingotes" % before)

	# Herrero: mejoras de espada (cada nivel mas caro).
	_select(partida, "espada_hierro")
	partida.call("add_item", "lingote", 20)
	partida.call("add_coins", 200)
	var dmg: Array = [int(player.call("current_damage"))]
	for i in range(3):
		_check(bool(partida.call("upgrade_weapon")), "Mejora de espada al nivel %d" % (i + 1))
		await _frames(3)
		dmg.append(int(player.call("current_damage")))
	_check(dmg[0] < dmg[1] and dmg[1] < dmg[2] and dmg[2] < dmg[3], "Danio por nivel: %s" % str(dmg))
	_check(not bool(partida.call("upgrade_weapon")), "No se puede pasar del nivel 3")

	# Armadura: 3 niveles, mas vida y defensa, algo menos de velocidad.
	partida.call("add_item", "lingote", 20)
	var hp: Array = [int(player.max_health)]
	for i in range(3):
		_check(bool(partida.call("upgrade_armor")), "Armadura nivel %d" % (i + 1))
		await _frames(30)
		hp.append(int(player.max_health))
		player.global_position = Vector2(560, 470) * s
		await _frames(10)
		await _shot("al_armadura_%d" % (i + 1))
	_check(hp[0] < hp[1] and hp[1] < hp[2] and hp[2] < hp[3], "Vida maxima por nivel: %s" % str(hp))
	var skin_path: String = String(player.get_node("Skin").texture.resource_path)
	_check(skin_path.ends_with("heroe_a3_w3.png"), "Skin del heroe con armadura 3 y espada 3: " + skin_path.get_file())
	var armor: Dictionary = partida.call("armor")
	_check(float(armor["speed"]) < 1.0 and float(armor["defense"]) > 0.0, "La armadura protege y frena un poco")

	# Menu del herrero (captura).
	await _close_dialog()
	smith.call("interact")
	await _frames(20)
	await _shot("al_herreria")
	var menu: Node = root.get_node_or_null("MenuHerrero")
	_check(menu != null, "El herrero abre la herreria")
	if menu != null:
		menu.call("_close")
	await _frames(5)

	# Cocinera: mision de caza, carne aleatoria y cocinado.
	var cook: Node = scene.get_node("NPCs/Cocinera")
	cook.call("interact")
	await _close_dialog()
	cook.call("interact")
	await _close_dialog()
	var qm: Node = scene.get_node("QuestManager")
	_check(qm.get_status(&"aldea_cocinera") == "active", "Mision de la cocinera aceptada")
	var coins_before: int = int(partida.coins)
	# Se cazan los jabalies vivos hasta completar la mision (3).
	for b in ["Jabali", "Jabali2", "Jabali3", "Jabali4"]:
		var jb: Node = scene.get_node("Enemigos/" + b)
		if not bool(jb.get("is_dead")) and qm.get_status(&"aldea_cocinera") != "completed":
			jb.call("take_damage", 999)
			await _frames(2)
	var raw: int = int(partida.call("count_item", "carne_cruda"))
	_check(raw >= 3 and raw <= 14, "Los jabalies sueltan %d de carne" % raw)
	_check(qm.get_status(&"aldea_cocinera") == "completed", "Mision de caza completada")
	_check(int(partida.coins) >= coins_before + 15, "Recompensa en monedas")
	await _close_dialog()
	cook.call("interact")
	await _frames(3)
	_check(int(partida.call("count_item", "carne_asada")) == raw and int(partida.call("count_item", "carne_cruda")) == 0,
		"La cocinera asa toda la carne")
	await _close_dialog()

	# Comer carne asada: +15 vida.
	_select(partida, "carne_asada")
	player.call("take_damage", 40)
	var h0: int = int(player.health)
	player.call("use_item")
	_check(int(player.health) == mini(h0 + 15, int(player.max_health)), "La carne asada cura 15 (%d -> %d)" % [h0, player.health])

	# Misiones secundarias del tendero y del guardia.
	for npc_name in ["Tendero", "GuardiaPueblo"]:
		var npc: Node = scene.get_node("NPCs/" + npc_name)
		npc.call("interact")
		await _close_dialog()
		npc.call("interact")
		await _close_dialog()
	for e in ["Lobo", "Lobo2", "Bandido"]:
		scene.get_node("Enemigos/" + e).call("take_damage", 999)
		await _frames(2)
	_check(qm.get_status(&"aldea_tendero") == "completed", "Mision de los lobos completada")
	_check(qm.get_status(&"aldea_guardia") == "completed", "Mision del bandido completada")
	await _close_dialog()

	# Lobos y jabalies (captura con animales vivos tras reaparecer el resto).
	player.global_position = Vector2(1180, 300) * s
	await _frames(40)
	await _shot("al_claro")
	player.global_position = Vector2(820, 630) * s
	await _frames(40)
	await _shot("al_jabali")

	# Desierto: skins.
	change_scene_to_file("res://scenes/Desierto.tscn")
	await _frames(25)
	var ds: Node = current_scene
	var dsk: int = 0
	var dtot: int = 0
	for group in ["NPCs", "Enemigos"]:
		for n in ds.get_node(group).get_children():
			dtot += 1
			if n.get_node_or_null("Skin") != null:
				dsk += 1
	_check(dsk == dtot, "Skins en %d/%d personajes del desierto" % [dsk, dtot])
	ds.get_node("Player").global_position = Vector2(720, 600) * float(ds.get("tile_size"))
	await _frames(40)
	await _shot("al_desierto")
	var _p: Node = root.get_node_or_null("Partida")
	if _p != null:
		_p.call("delete_save")
	print("Fallos: ", _fails)
	quit(1 if _fails > 0 else 0)
