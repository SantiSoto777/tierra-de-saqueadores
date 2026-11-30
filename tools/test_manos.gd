extends SceneTree
## Prueba de: objeto en la mano, otra mano (escudo/pociones), especiales por
## nivel, moneda por enemigo, ataque de los enemigos y profundidad de arboles.
##   Godot --path <proyecto> --script res://tools/test_manos.gd -- <dir_capturas>

var _out: String = ""
var _fails: int = 0
var _col_count: int = 0


func _init() -> void:
	_out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	call_deferred("_run")


func _log(s: String) -> void:
	print(s)
	if _out == "":
		return
	var path: String = _out.path_join("manos_progress.txt")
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


func _select(partida: Node, id: String) -> void:
	for i in range(6):
		var s: Dictionary = partida.slots[i]
		if not s.is_empty() and s["id"] == id:
			partida.call("select", i)


## Quita a todos los enemigos de en medio salvo `keep`.
func _park_enemies(scene: Node, keep: Array) -> void:
	for e in scene.get_node("Enemigos").get_children():
		if not (e in keep):
			e.global_position = Vector2(-5000, -5000)
			e.set_physics_process(false)


func _run() -> void:
	var partida: Node = root.get_node("Partida")
	partida.call("new_game", 1)
	change_scene_to_file("res://scenes/Exterior.tscn")
	await _frames(25)
	var scene: Node = current_scene
	var player: Node2D = scene.get_node("Player")
	var skin: Sprite2D = player.get_node("Skin")
	var s: float = float(scene.get("tile_size"))
	var spot: Vector2 = Vector2(560, 470) * s
	var packed: Node = (load("res://scenes/Exterior.tscn") as PackedScene).instantiate()
	_col_count = (packed.get_node("Colision") as TileMap).get_used_cells(0).size()
	packed.free()
	player.global_position = spot
	_log("inicio")

	# --- Manos
	_check(not partida.offhand.is_empty() and partida.offhand["id"] == "escudo_madera", "Empiezas con escudo de madera en la otra mano")
	_check(String(skin.texture.resource_path).ends_with("heroe_a0_w0.png"), "Con la espada en la mano: skin con espada")
	partida.call("add_item", "pocion", 2)
	_select(partida, "pocion")
	await _frames(3)
	_check(String(skin.texture.resource_path).ends_with("heroe_a0_sin.png"), "Con la pocion en la mano: skin sin espada (" + skin.texture.resource_path.get_file() + ")")
	var manos: Node = player.get_node("Manos")
	_check((manos.get("main_sprite") as Sprite2D).texture != null, "La pocion se dibuja en la mano")
	var sfg: Sprite2D = manos.get("_shield_fg")
	_check(sfg != null and sfg.texture != null and sfg.region_rect == skin.region_rect, "El escudo (capa LPC) sigue el fotograma del cuerpo")
	_check(sfg.visible and (manos.get("off_sprite") as Sprite2D).texture == null, "Sin icono flotante del escudo")
	await _frames(10)
	await _shot("mn_pocion_mano")
	# Espacio con la pocion: bebe, no ataca.
	player.call("take_damage", 50)
	var h0: int = int(player.health)
	player.call("attack", false)
	await _frames(3)
	_check(int(player.health) > h0 and int(partida.call("count_item", "pocion")) == 1, "Con la pocion en la mano, atacar = beber (%d -> %d)" % [h0, player.health])
	_check(not bool(player.get("is_attacking")), "Y no lanza un tajo de espada")

	# Antorcha en la mano: llamarada, no espada.
	partida.call("add_item", "antorcha", 1)
	_select(partida, "antorcha")
	await _frames(5)
	player.set("facing", "east")
	player.call("attack", false)
	await _frames(6)
	await _shot("mn_antorcha")
	await _frames(30)

	# Escudo: bloqueo.
	player.set("health", 100)
	player.call("take_damage", 20)
	var normal_loss: int = 100 - int(player.health)
	player.set("health", 100)
	player.set("hold_block", true)
	await _frames(4)
	await _shot("mn_bloqueo")
	player.call("take_damage", 20)
	var block_loss: int = 100 - int(player.health)
	player.set("hold_block", false)
	_check(block_loss < normal_loss and block_loss <= 3, "Bloquear con el escudo para casi todo (%d vs %d)" % [block_loss, normal_loss])

	# X: intercambiar mano y otra mano.
	_select(partida, "pocion")
	partida.call("swap_offhand")
	_check(partida.offhand["id"] == "pocion" and partida.call("selected_item")["id"] == "escudo_madera", "X cambia la mano por la otra mano")
	player.set("health", 40)
	player.call("use_offhand")
	await _frames(2)
	_check(int(player.health) > 40, "Clic derecho/F con pocion en la otra mano: bebe")
	partida.call("swap_offhand")
	partida.offhand = {"id": "escudo_madera", "count": 1}
	partida.call("add_item", "bomba", 3)
	_check(int(partida.call("count_item", "bomba")) == 3, "Las bombas se apilan")

	# --- Monedas: cada enemigo derrotado da una.
	var wolf: Node2D = scene.get_node("Enemigos/Lobo")
	var c0: int = int(partida.coins)
	wolf.call("take_damage", 9999)
	await _frames(5)
	_check(int(partida.coins) == c0 + 1, "Un enemigo derrotado da 1 moneda (%d -> %d)" % [c0, partida.coins])
	await _shot("mn_moneda")

	# --- Ataque de los enemigos: se prepara y luego golpea.
	var boar: Node2D = scene.get_node("Enemigos/Jabali")
	_park_enemies(scene, [boar])
	_select(partida, "espada_hierro")
	player.global_position = spot
	player.set("health", 999)
	player.set("max_health", 999)
	boar.global_position = spot + Vector2(36, 0)
	boar.set("_attack_timer", 0.0)
	var saw_windup: bool = false
	var hp_at_windup: int = -1
	var hit_after: bool = false
	var shot_windup: bool = false
	for i in range(150):
		await physics_frame
		var st: String = String(boar.get("_state"))
		if st == "windup" and not saw_windup:
			saw_windup = true
			hp_at_windup = int(player.health)
		if st == "windup" and not shot_windup and float(boar.get("_state_time")) > 0.2:
			shot_windup = true
			await _shot("mn_jabali_prepara")
		if saw_windup and st == "strike" and float(boar.get("_state_time")) > 0.05 and float(boar.get("_state_time")) < 0.09:
			await _shot("mn_jabali_embiste")
		if saw_windup and int(player.health) < hp_at_windup:
			hit_after = true
			break
	_check(saw_windup, "El enemigo se prepara antes de atacar (aviso visible)")
	_check(hit_after, "Y despues golpea con la embestida")
	# Si te apartas durante la preparacion, falla.
	await _frames(70)
	boar.set("_attack_timer", 0.0)
	player.global_position = spot
	boar.global_position = spot + Vector2(36, 0)
	var dodged: bool = false
	for i in range(120):
		await physics_frame
		if String(boar.get("_state")) == "windup":
			var hp: int = int(player.health)
			player.global_position = spot + Vector2(-140, 0)
			for j in range(40):
				await physics_frame
			dodged = int(player.health) == hp
			break
	_check(dodged, "Apartarse durante la preparacion esquiva el golpe")

	# --- Especiales por nivel: cada uno mas fuerte.
	boar.set_physics_process(false)
	boar.set("max_health", 99999)
	boar.set("health", 99999)
	var dealt: Array = []
	for lv in range(4):
		partida.weapon_level = lv
		partida.emit_signal("gear_changed")
		await _frames(3)
		player.global_position = spot
		player.set("facing", "east")
		boar.global_position = spot + Vector2(40, 0)
		boar.set("health", 99999)
		boar.set("_knock", Vector2.ZERO)
		player.set("_skill_cd", [0.0, 0.0, 0.0, 0.0])
		player.set("is_attacking", false)
		player.call("use_skill", lv)
		for f in range(14):
			await process_frame
		await _shot("mn_especial_%d" % lv)
		for f in range(70):
			await process_frame
		dealt.append(99999 - int(boar.get("health")))
	_log("   danio de los especiales por nivel: " + str(dealt))
	_check(dealt[0] > 0 and dealt[0] < dealt[1] and dealt[1] < dealt[2] and dealt[2] < dealt[3],
		"Cada habilidad nueva es mas poderosa: " + str(dealt))
	for e2 in range(6):
		if partida.slots[e2].is_empty():
			partida.call("select", e2)
			break
	player.set("is_attacking", false)
	player.set("_skill_cd", [0.0, 0.0, 0.0, 0.0])
	player.call("attack", true)
	_check(float(player.get("_skill_cd")[0]) == 0.0, "Sin arma en la mano no hay especial")

	# --- Profundidad (detalle en test_profundidad.gd).
	_check(scene.get_node_or_null("Profundidad") != null, "Capa de profundidad cargada")
	_check(scene.get_node_or_null("Colision").get_used_cells(0).size() == _col_count, "Las colisiones no se tocan")

	# Menu sin vinetas.
	change_scene_to_file("res://scenes/MenuPrincipal.tscn")
	await _frames(30)
	_check(current_scene.get_node_or_null("Escenas") == null, "El menu ya no tiene las animaciones")
	await _shot("mn_menu")

	partida.call("delete_save")
	_log("Fallos: %d" % _fails)
	quit(1 if _fails > 0 else 0)
