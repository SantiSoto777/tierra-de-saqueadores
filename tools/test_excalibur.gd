extends SceneTree
## Prueba de: habilidades por nivel de espada, portales (apertura, entrada y
## llegada), mision de Excalibur y su Juicio de Avalon, y los 4 contratos de
## campeones de la mazmorra.
##   Godot --path <proyecto> --script res://tools/test_excalibur.gd -- <dir_capturas>

var _out: String = ""
var _fails: int = 0


func _init() -> void:
	_out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	call_deferred("_run")


func _log(s: String) -> void:
	print(s)
	if _out == "":
		return
	var path: String = _out.path_join("excal_progress.txt")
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


func _secs(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _select(partida: Node, id: String) -> void:
	for i in range(6):
		var s: Dictionary = partida.slots[i]
		if not s.is_empty() and s["id"] == id:
			partida.call("select", i)


func _close_dialog() -> void:
	var d: Node = get_first_node_in_group(&"dialog_ui")
	for i in range(6):
		if d == null or not d.call("is_open"):
			return
		d.call("hide_dialog")
		await _frames(3)


func _tough(player: Node) -> void:
	player.set("max_health", 99999)
	player.set("health", 99999)


func _run() -> void:
	var partida: Node = root.get_node("Partida")
	partida.call("new_game", 1)

	# ------------------------------------------------ habilidades por nivel
	change_scene_to_file("res://scenes/Exterior.tscn")
	await _frames(25)
	var scene: Node = current_scene
	var player: Node2D = scene.get_node("Player")
	_tough(player)
	var counts: Array = []
	for lv in range(4):
		partida.weapon_level = lv
		counts.append(int(player.call("skills_unlocked")))
	_check(counts == [1, 2, 3, 4], "Una habilidad mas por cada nivel de espada: %s" % str(counts))
	partida.weapon_level = 1
	player.set("_skill_cd", [0.0, 0.0, 0.0, 0.0])
	player.call("use_skill", 2)
	await _frames(2)
	_check(float(player.get("_skill_cd")[2]) == 0.0, "Nivel 1: la tercera habilidad sigue bloqueada")
	player.call("use_skill", 1)
	await _frames(2)
	_check(float(player.get("_skill_cd")[1]) > 0.0, "Nivel 1: la segunda habilidad (L) se puede usar")
	await _secs(0.8)
	player.set("is_attacking", false)
	partida.weapon_level = 3
	player.call("use_skill", 3)
	await _secs(0.35)
	await _shot("ex_habilidad_P")
	await _secs(1.2)
	player.set("is_attacking", false)

	# ------------------------------------------------ portal: apertura y entrada
	var portal: Area2D = Area2D.new()
	portal.set_script(load("res://scripts/portal.gd") as Script)
	portal.set("target_scene", "res://scenes/Desierto.tscn")
	portal.set("target_spawn", "DesdeAldea")
	scene.add_child(portal)
	portal.global_position = player.global_position + Vector2(0, -150)
	_check(int(portal.z_index) >= 16, "El portal se dibuja por encima de copas y tejados")
	portal.call("open", false)
	await _secs(0.3)
	await _shot("ex_portal_abriendo_1")
	await _secs(0.6)
	await _shot("ex_portal_abriendo_2")
	await _secs(1.0)
	await _shot("ex_portal_abierto")
	_check(bool(portal.get("_ready_to_use")), "El portal termina de abrirse")
	player.global_position = portal.global_position + Vector2(0, 20)
	await _secs(0.35)
	await _shot("ex_portal_entrando")
	await _secs(2.2)
	_check(current_scene != scene and current_scene.scene_file_path.ends_with("Desierto.tscn"), "Cruzar el portal lleva a la otra escena")
	var p2: Node2D = current_scene.get_node("Player")
	await _shot("ex_portal_llegada")
	await _secs(0.8)
	_check(p2.scale.distance_to(Vector2.ONE) < 0.05 and p2.modulate.a > 0.95, "El heroe aparece con la animacion de llegada")

	# ------------------------------------------------ Excalibur
	change_scene_to_file("res://scenes/Exterior.tscn")
	await _frames(25)
	scene = current_scene
	player = scene.get_node("Player")
	_tough(player)
	var lady: Node2D = scene.get_node_or_null("NPCs/DamaDelLago")
	_check(lady != null, "La Dama del lago esta junto al rio")
	var qm: Node = scene.get_node("QuestManager")
	if lady != null:
		player.global_position = lady.global_position + Vector2(0, 50)
		await _frames(20)
		lady.call("interact")
		await _frames(3)
		await _shot("ex_dama")
		await _close_dialog()
		lady.call("interact")
		await _close_dialog()
	_check(qm.call("get_status", &"aldea_excalibur") == "active", "Mision de Excalibur aceptada")
	var stone: Node2D = scene.get_node_or_null("PiedraExcalibur")
	_check(stone != null, "Aparece la piedra con Excalibur en el bosque")
	if stone != null:
		player.global_position = stone.global_position + Vector2(0, 70)
		await _frames(30)
		await _shot("ex_piedra")
		player.global_position = stone.global_position + Vector2(0, 14)
		await _frames(20)
	_check(int(partida.call("count_item", "excalibur")) == 1, "Excalibur recogida")
	_check(qm.call("get_status", &"aldea_excalibur") == "completed", "Mision de Excalibur completada")
	await _close_dialog()
	_select(partida, "excalibur")
	await _frames(3)
	var st: Array = player.call("skill_state")
	_check(not st.is_empty() and bool(st[0]["excalibur"]), "Con Excalibur en la mano, K es el Juicio de Avalon")
	_check(String(player.get_node("Skin").texture.resource_path).ends_with("_exc.png"), "El heroe empuna Excalibur (skin con la espada dorada)")
	await _frames(10)
	await _shot("ex_empunando")
	# Sin enemigos validos cerca no se gasta.
	player.global_position = Vector2(1200, 860)
	await _frames(5)
	player.call("use_skill", 0)
	await _frames(3)
	_check(float(partida.call("excalibur_cooldown_left")) == 0.0, "Sin bandidos ni jefes cerca, Avalon no se gasta")
	# Contra el bandido y un lobo.
	var bandit: Node2D = scene.get_node("Enemigos/Bandido")
	var wolf: Node2D = scene.get_node("Enemigos/Lobo")
	for e in scene.get_node("Enemigos").get_children():
		if e != bandit and e != wolf:
			e.global_position = Vector2(-5000, -5000)
			e.set_physics_process(false)
	bandit.set_physics_process(false)
	wolf.set_physics_process(false)
	bandit.set("max_health", 2000)
	bandit.set("health", 2000)
	player.global_position = Vector2(1360, 400)
	bandit.global_position = Vector2(1360, 330)
	wolf.global_position = Vector2(1440, 400)
	await _frames(5)
	var wolf_hp: int = int(wolf.get("health"))
	player.call("use_skill", 0)
	await _secs(0.62)
	await _shot("ex_avalon")
	await _secs(1.4)
	var left: float = float(partida.call("excalibur_cooldown_left"))
	_check(left > 290.0 and left <= 300.0, "Avalon tarda 5 minutos en volver (%.0f s)" % left)
	_check(int(bandit.get("health")) <= 2000 - 900, "Avalon destroza al bandido (%d/2000)" % int(bandit.get("health")))
	_check(int(wolf.get("health")) == wolf_hp, "Avalon no afecta al lobo (%d -> %d)" % [wolf_hp, int(wolf.get("health"))])
	player.set("is_attacking", false)
	bandit.set("health", 2000)
	player.call("use_skill", 0)
	await _frames(5)
	_check(int(bandit.get("health")) == 2000, "No se puede repetir hasta que se recargue")
	await _shot("ex_avalon_recarga")

	# ------------------------------------------------ mazmorra: 4 campeones
	change_scene_to_file("res://scenes/Mundo.tscn")
	await _frames(30)
	scene = current_scene
	player = scene.get_node("Player")
	_tough(player)
	qm = scene.get_node("QuestManager")
	var ysolde: Node2D = scene.get_node_or_null("NPCs/Ysolde")
	_check(ysolde != null, "La capitana Ysolde ofrece contratos en la mazmorra")
	if ysolde != null:
		player.global_position = ysolde.global_position + Vector2(0, 50)
		await _frames(25)
		ysolde.call("interact")
		await _frames(3)
		await _shot("ex_ysolde")
		await _close_dialog()
		ysolde.call("interact")
		await _close_dialog()
	var ids: Array = [&"maz_verdugo", &"maz_nigromante", &"maz_rey_bandido", &"maz_caballero"]
	var active: int = 0
	for q in ids:
		if qm.call("get_status", q) == "active":
			active += 1
	_check(active == 4, "4 misiones de campeones aceptadas (%d)" % active)
	var champs: Array = get_nodes_in_group("elite")
	_check(champs.size() == 4, "4 campeones en la mazmorra (%d)" % champs.size())
	var rewards: Dictionary = {"elite_verdugo": "amuleto_dragon", "elite_nigromante": "anillo_vampiro",
		"bandit_king": "anillo_saqueador", "elite_caballero": "escudo_espectral"}
	for e in champs:
		var c: CharacterBody2D = e
		player.global_position = c.global_position + Vector2(0, 120)
		player.set("health", 99999)
		var used: bool = false
		for f in range(420):
			await physics_frame
			if bool(c.get("_casting")):
				used = true
			if f == 140:
				await _shot("ex_campeon_" + String(c.get("enemy_id")))
		_check(used, "%s usa su habilidad" % c.get("display_name"))
		var hp_lost: int = 99999 - int(player.get("health"))
		_log("   %s quito %d de vida" % [c.get("display_name"), hp_lost])
		var eid: String = String(c.get("enemy_id"))
		c.call("take_damage", 999999)
		await _frames(5)
		_check(int(partida.call("count_item", rewards[eid])) == 1, "Recompensa de %s: %s" % [eid, rewards[eid]])
		await _close_dialog()
	var done: int = 0
	for q in ids:
		if qm.call("get_status", q) == "completed":
			done += 1
	_check(done == 4, "Los 4 contratos completados (%d)" % done)
	# Al volver, los campeones derrotados no reaparecen.
	change_scene_to_file("res://scenes/Mundo.tscn")
	await _frames(30)
	_check(get_nodes_in_group("elite").size() == 0, "Los campeones derrotados no reaparecen")

	partida.call("delete_save")
	_log("Fallos: %d" % _fails)
	quit(1 if _fails > 0 else 0)
