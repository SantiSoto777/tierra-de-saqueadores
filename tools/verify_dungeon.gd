extends SceneTree
## Prueba rápida headless de la mazmorra ampliada.
## Godot --headless --path <proyecto> --script res://tools/verify_dungeon.gd

func _init() -> void:
	var scene: PackedScene = load("res://scenes/Mundo.tscn") as PackedScene
	var world: Node2D = scene.instantiate() as Node2D
	root.add_child(world)
	# La IA patrulla en cuanto arranca: guardamos la posición de aparición original.
	var spawn_positions: Dictionary = {}
	for group_name in ["Enemigos", "NPCs"]:
		for character in world.get_node(group_name).get_children():
			spawn_positions[character.name] = character.global_position
	await process_frame
	await process_frame

	var player: CharacterBody2D = world.get_node("Player") as CharacterBody2D
	var qm: Node = world.get_node("QuestManager")
	var enemies: Node = world.get_node("Enemigos")
	var npcs: Node = world.get_node("NPCs")
	var ground: TileMap = world.get_node("Suelo") as TileMap
	var walls: TileMap = world.get_node("Paredes") as TileMap
	var collectibles: Node = world.get_node("Coleccionables")

	_check(player != null, "Player existe")
	_check(player.max_health == 100, "Player 100 HP")
	_check(player.base_damage == 10, "Player 10 danio base")
	_check(player.special_damage == 30, "Player 30 danio especial")
	_check(qm != null, "QuestManager existe")
	_check(qm.get("quests").size() == 5, "5 misiones (3 matar + 2 buscar, got %d)" % qm.get("quests").size())
	_check(qm.get_quest(&"quest_cadaver").get("quest_type") == &"find", "Mision de buscar cadaver")
	_check(qm.get_quest(&"quest_coffer").get("quest_type") == &"find", "Mision de buscar cofre")
	_check(enemies.get_child_count() == 7, "7 enemigos (got %d)" % enemies.get_child_count())
	_check(npcs.get_child_count() == 5, "5 NPCs (got %d)" % npcs.get_child_count())
	_check(collectibles.get_child_count() == 2, "2 objetos de mision secundaria (got %d)" % collectibles.get_child_count())

	# Un personaje por sala: enemigos y NPCs de misión centrados en su habitación.
	var expected_rooms: Dictionary = {
		"Rata_1": 1, "Rata_2": 3, "Rata_3": 5, "Capitan": 8,
		"Rata_4": 9, "Espectro": 6, "Guardian": 19,
		"Guia": 0, "Bibliotecaria": 2, "Guardia": 4, "Sabia": 7, "Mercader": 11,
	}
	var character_positions: Dictionary = {}
	var centered_count: int = 0
	for character in enemies.get_children() + npcs.get_children():
		character_positions[character.global_position] = true
		var room_index: int = int(expected_rooms.get(character.name, -1))
		var spawn_position: Vector2 = spawn_positions.get(character.name, Vector2(-9999, -9999))
		if room_index >= 0 and spawn_position.distance_to(_room_center(room_index)) < 1.0:
			centered_count += 1
	_check(centered_count == 12, "12 personajes centrados en su sala (got %d)" % centered_count)
	_check(character_positions.size() == 12, "12 personajes en posiciones distintas (got %d)" % character_positions.size())
	_check(ground.get_used_cells(0).size() > 14000, "Mapa ampliado (got %d celdas)" % ground.get_used_cells(0).size())
	_check(walls.get_used_cells(0).size() > 7000, "Paredes generadas (got %d)" % walls.get_used_cells(0).size())

	# Cada marcador de pasaje debe caer sobre suelo, con 5 tiles de ancho.
	var markers: Node = world.get_node("Pasajes")
	_check(markers.get_child_count() == 31, "31 marcadores de pasaje (got %d)" % markers.get_child_count())
	var open_passages: int = 0
	var wide_passages: int = 0
	for marker in markers.get_children():
		var cell := Vector2i(int(marker.position.x / 32.0), int(marker.position.y / 32.0))
		if ground.get_cell_atlas_coords(0, cell).y != 0:
			continue
		open_passages += 1
		var wide := true
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				if ground.get_cell_atlas_coords(0, cell + Vector2i(dx, dy)).y != 0:
					wide = false
		if wide:
			wide_passages += 1
	_check(open_passages == markers.get_child_count(), "Pasajes transitables (got %d/%d)" % [open_passages, markers.get_child_count()])
	_check(wide_passages == markers.get_child_count(), "Pasillos de 5 tiles (got %d/%d)" % [wide_passages, markers.get_child_count()])

	# Assets integrados.
	# ProCam2D se reparenta al autoload "procam" al iniciar (comportamiento del addon).
	_check(get_nodes_in_group("procam").size() >= 1, "ProCam2D instanciado")
	_check(player.get_node_or_null("CamTarget") != null, "PCamTarget siguiendo al jugador")
	_check(get_nodes_in_group("procam_rooms").size() == 20, "20 PCamRoom (got %d)" % get_nodes_in_group("procam_rooms").size())
	var hp: Node = world.get_node_or_null("HUD/Panel/HPBar")
	_check(hp != null and hp.has_method("init_bar") and hp.has_method("update_bar"), "Simple Health Bar instalado")
	if hp != null and hp.has_method("update_bar"):
		hp.call("update_bar", 60.0)
		_check(float(hp.get("value")) == 60.0, "Barra de vida responde a update_bar")

	var shade: Node = player.get_node_or_null("LanternShade")
	_check(shade != null, "LanternShade siguiendo al jugador")
	_check(shade != null and int(shade.get("layer")) == 5, "Capa de oscuridad Lantern en layer 5")
	var lights: Node = world.get_node_or_null("Luces")
	_check(lights != null and lights.get_child_count() == 20, "20 antorchas Lantern (got %d)" % (lights.get_child_count() if lights != null else -1))
	_check(int(world.get_node("DialogUI").get("layer")) > 5, "DialogUI por encima de las sombras")
	_check(int(world.get_node("HUD").get("layer")) > 5, "HUD por encima de las sombras")

	# MiniMap del addon, dentro del HUD y siguiendo al jugador.
	var minimap: Node = world.get_node_or_null("HUD/MiniMap")
	_check(minimap != null, "MiniMap instalado en el HUD")
	if minimap != null:
		_check(minimap.get("target") == player, "MiniMap sigue al jugador")
		_check(Vector2i(minimap.get("window_size")) == Vector2i(256, 160), "MiniMap 256x160 (got %s)" % str(minimap.get("window_size")))
		_check(is_equal_approx(float(minimap.get("zoom")), 0.5), "MiniMap zoom cercano (got %s)" % str(minimap.get("zoom")))
		var marker_texture: Texture2D = minimap.get("marker_image") as Texture2D
		_check(marker_texture is AtlasTexture and (marker_texture as AtlasTexture).atlas != null and (marker_texture as AtlasTexture).atlas.resource_path.ends_with("Ninja_P6.png"), "Marcador del jugador usa su skin")
		await process_frame
		await process_frame
		_check(minimap.get("sub_viewport") != null, "MiniMap SubViewport creado")
		_check(minimap.get("camera_2d") != null, "MiniMap camara creada")
		_check(minimap.get("marker") != null, "MiniMap marcador creado")
		var markers_root: Node = minimap.get_node_or_null("NPCMarkers")
		_check(markers_root != null, "Marcadores NPC instalados")
		var viewport: SubViewport = minimap.get("sub_viewport") as SubViewport
		var npc_marker_count: int = 0
		if viewport != null:
			for child in viewport.get_children():
				if String(child.name).begins_with("NPCMarker_"):
					npc_marker_count += 1
		_check(npc_marker_count == 5, "5 NPCs visibles en el minimapa (got %d)" % npc_marker_count)
		var first_npc: Node2D = npcs.get_child(0) as Node2D
		var first_marker: Sprite2D = null
		if viewport != null:
			first_marker = viewport.get_node_or_null("NPCMarker_" + first_npc.name) as Sprite2D
		_check(first_marker != null and first_marker.global_position.distance_to(first_npc.global_position) < 1.0, "Marcador NPC sigue al NPC")

	var dialog: Node = world.get_node("DialogUI")
	var bubble: Node = world.get_node_or_null("DialogUI/DialogueBubble")
	_check(bubble != null and bubble.has_method("talk"), "Burbuja ADialogueBox instalada")
	if bubble != null and bubble.has_method("talk"):
		bubble.call("talk", ["Prueba de la burbuja de dialogo"])
		_check(bool(bubble.call("is_open")), "Burbuja se abre con talk()")
		var closed: Array = [false]
		dialog.dialog_closed.connect(func(): closed[0] = true)
		for i in range(4):
			bubble.call("advance")
		_check(not bool(bubble.call("is_open")), "Burbuja se cierra con advance()")
		_check(bool(closed[0]), "dialog_closed emitido al cerrar")

	var guardia: Node = world.get_node("NPCs/Guardia")
	guardia.interact()
	_check(dialog.has_method("is_open") and dialog.is_open(), "NPC abre la burbuja")
	dialog.hide_dialog()
	guardia.interact()
	_check(qm.get_status(&"quest_captain") == "active", "NPC acepta mision al pulsar E dos veces")

	_check(player.special_effect_scene != null, "Efecto del ataque especial asignado")
	var player_sprite: Sprite2D = world.get_node("Player/NinjaP3") as Sprite2D
	_check(player_sprite != null and player_sprite.texture.resource_path.ends_with("Ninja_P6.png"), "Skin del jugador Ninja_P6")
	var skin_paths: Dictionary = {}
	var player_skin_path: String = player_sprite.texture.resource_path if player_sprite != null and player_sprite.texture != null else ""
	var repeated_player_skin: bool = false
	for enemy in enemies.get_children():
		_check(enemy.max_health == 150, "%s 150 HP" % enemy.name)
		_check(enemy.damage == 7, "%s 7 danio (got %d)" % [enemy.name, enemy.damage])
		var enemy_hp: Node = enemy.get_node_or_null("HPBar")
		_check(enemy_hp != null and enemy_hp.has_method("update_bar"), "%s con barra de vida" % enemy.name)
		_check(enemy.has_signal("attack_started"), "%s senal de ataque" % enemy.name)
		_check(int(enemy.get("attack_row_south")) == 768, "%s filas de ataque configuradas" % enemy.name)
		var enemy_texture: Texture2D = enemy.get("skin_texture") as Texture2D
		_check(enemy_texture != null, "%s skin asignada" % enemy.name)
		if enemy_texture != null:
			skin_paths[enemy_texture.resource_path] = true
			if enemy_texture.resource_path == player_skin_path:
				repeated_player_skin = true
	_check(skin_paths.size() == 7, "7 skins de enemigo distintas (got %d)" % skin_paths.size())
	_check(not repeated_player_skin, "Ningun enemigo usa la skin del jugador")

	# Signo de exclamación al detectar al jugador.
	var alert_enemy: Node = enemies.get_node("Espectro")
	var alert_label: Label = alert_enemy.get_node("AlertMark") as Label
	_check(alert_label != null and alert_label.text == "!", "Signo de exclamacion instalado")
	if alert_label != null:
		_check(not alert_label.visible, "Exclamacion oculta al inicio")
		var detections: Array = [0]
		alert_enemy.detected.connect(func(_id, _name): detections[0] += 1)
		var saved_player_pos: Vector2 = player.global_position
		var saved_enemy_pos: Vector2 = alert_enemy.global_position
		player.global_position = saved_enemy_pos + Vector2(64.0, 0.0)
		await create_timer(0.1).timeout
		await process_frame
		_check(alert_label.visible, "Exclamacion visible al detectar")
		_check(int(detections[0]) == 1, "Senal detected emitida (got %d)" % int(detections[0]))
		player.global_position = saved_player_pos + Vector2(10000.0, 0.0)
		await create_timer(alert_enemy.alert_duration + 0.1).timeout
		_check(not alert_label.visible, "Exclamacion se oculta al perder deteccion")
		player.global_position = saved_player_pos
		alert_enemy.global_position = saved_enemy_pos

	qm.start_quest(&"quest_rats")
	_check(qm.get_status(&"quest_rats") == "active", "Mision ratas activa")
	qm.on_enemy_defeated(&"rat")
	qm.on_enemy_defeated(&"rat")
	_check(qm.get_progress(&"quest_rats") == 2, "Progreso 2/3")
	qm.on_enemy_defeated(&"rat")
	_check(qm.get_status(&"quest_rats") == "completed", "Mision ratas completada")

	var rat: Node = enemies.get_child(0)
	rat.take_damage(150)
	_check(rat.is_dead, "Enemigo muere con 150 de danio")

	var target: Node = enemies.get_child(1)
	target.global_position = player.global_position + Vector2(0.0, 42.0)
	player.facing = "south"
	player.attack(false)
	await create_timer(0.2).timeout
	_check(target.health == 140, "Ataque base quita 10 (got %d)" % target.health)

	await create_timer(0.3).timeout
	player._special_timer = 0.0
	player.attack(true)
	await create_timer(0.2).timeout
	_check(target.health == 110, "Ataque especial quita 30 (got %d)" % target.health)

	qm.start_quest(&"quest_captain")
	var captain: Node = enemies.get_node("Capitan")
	_check(captain.defeated.get_connections().size() > 0, "Senal de muerte conectada")
	captain.take_damage(150)
	_check(qm.get_status(&"quest_captain") == "completed", "Mision capitan completada por senal")

	# Monedas: 1 por enemigo eliminado (rata + capitan) y 5 por cada mision (ratas + capitan).
	_check(player.coins == 12, "Monedas 1/enemigo y 5/mision (got %d)" % player.coins)

	# Misiones secundarias: recoger objetos por señal completa la mision de busqueda.
	qm.start_quest(&"quest_cadaver")
	var cadaver_item: Node = collectibles.get_node("Cadaver_explorador")
	cadaver_item.collected.emit(&"cadaver", "Cadaver del explorador")
	_check(qm.get_status(&"quest_cadaver") == "completed", "Mision de buscar cadaver completada por señal")
	qm.start_quest(&"quest_coffer")
	var coffer_item: Node = collectibles.get_node("Cofre_perdido")
	coffer_item.collected.emit(&"coffer", "Cofre perdido")
	_check(qm.get_status(&"quest_coffer") == "completed", "Mision de buscar cofre completada por señal")

	# Regeneración del jugador tras 10 segundos sin daño.
	player.health = 50
	player._time_since_damage = 9.9
	player._regen_remainder = 0.0
	await create_timer(0.3).timeout
	_check(player.health > 50, "Jugador recupera vida tras 10s (got %d)" % player.health)

	# Regeneración del enemigo tras 10 segundos sin daño.
	var guardian: Node = enemies.get_node("Guardian")
	guardian.health = 100
	guardian._time_since_damage = 9.9
	guardian._regen_remainder = 0.0
	await create_timer(0.3).timeout
	_check(guardian.health > 100, "Enemigo recupera vida tras 10s (got %d)" % guardian.health)

	print("VERIFICACION COMPLETADA")
	quit(0)


func _room_center(index: int) -> Vector2:
	# Debe coincidir con build_dungeon.gd: salas de 31x25 y centro en el tile central.
	var col: int = index % 5
	var row: int = index / 5
	var x1: int = 3 + col * (31 + 8)
	var y1: int = 3 + row * (25 + 8)
	return Vector2(float((x1 + 15) * 32 + 16), float((y1 + 12) * 32 + 16))


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		push_error("FALLO: " + message)
