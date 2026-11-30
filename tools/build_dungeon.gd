extends SceneTree
## Generador de la mazmorra modular de Mundo.tscn.
## Ejecutar:
## Godot --headless --path <proyecto> --script res://tools/build_dungeon.gd
##
## El resultado es una escena con:
##   - TileMaps editables (Suelo, Paredes, Decoracion)
##   - Player, QuestManager, DialogUI (burbuja ADialogueBox), HUD (Simple Health Bar)
##   - Camara ProCam2D + PCamTarget + PCamRoom por habitacion
##   - Marcadores de pasajes, NPCs y Enemigos como instancias editables
##   - Recursos QuestData en data/quests

# Mapa ampliado: 5x4 habitaciones grandes separadas por pasillos anchos.
# Salas de 31x25 tiles (impares): así existe un tile central exacto por habitación.
const W: int = 193
const H: int = 130
const GRID_COLS: int = 5
const GRID_ROWS: int = 4
const ROOM_W: int = 31
const ROOM_H: int = 25
const GAP_X: int = 8
const GAP_Y: int = 8
const MARGIN: int = 3
const TILE_SIZE: int = 32

const TILE_FLOOR: Array[int] = [0, 1, 2, 3]
const TILE_WALL: Array[int] = [16, 17, 18, 19]
const TILE_TORCH: int = 32
const TILE_RUBBLE: int = 33

# open: bits de ProCam2D para lados abiertos (Izq=1, Der=2, Arriba=4, Abajo=8)
# Pasillos de 5 tiles de ancho.
const CORRIDOR_WIDTH: int = 5
const ROOM_NAMES: Array = [
	"Entrada", "Cripta de ratas", "Biblioteca", "Observatorio", "Sala de guardias",
	"Encrucijada", "Santuario", "Tesoro", "Camara del capitan", "Arenal",
	"Laberinto", "Salon del trono", "Caverna de cristal", "Forja olvidada", "Paso de viento",
	"Jardin petrificado", "Tumbas altas", "Puente roto", "Sala de espejos", "Trono de sombras",
]

var rooms: Array = []
var corridors: Array = []


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/quests")
	_build_layout()

	var tileset := _build_tileset()
	var quests := _build_quests()

	var root := Node2D.new()
	root.name = "Mundo"
	root.set_script(load("res://scripts/mundo.gd") as Script)

	var ground := _make_tilemap("Suelo", tileset, root)
	var walls := _make_tilemap("Paredes", tileset, root)
	var decor := _make_tilemap("Decoracion", tileset, root)
	_carve_dungeon(ground, walls, decor)

	var passages := Node2D.new()
	passages.name = "Pasajes"
	root.add_child(passages)
	passages.owner = root
	_add_passage_markers(passages)

	var player_scene: PackedScene = load("res://scenes/player.tscn") as PackedScene
	var player: CharacterBody2D = player_scene.instantiate() as CharacterBody2D
	player.name = "Player"
	player.position = _tile_center(5, 11)
	root.add_child(player)
	player.owner = root
	_add_camera_target(player, root)

	var qm_script: Script = load("res://scripts/quest_manager.gd") as Script
	var quest_manager := Node.new()
	quest_manager.name = "QuestManager"
	quest_manager.set_script(qm_script)
	quest_manager.set("quests", quests)
	root.add_child(quest_manager)
	quest_manager.owner = root

	var dialog: CanvasLayer = (load("res://scenes/dialog_ui.tscn") as PackedScene).instantiate() as CanvasLayer
	dialog.name = "DialogUI"
	dialog.set("layer", 10)
	root.add_child(dialog)
	dialog.owner = root

	var enemies := Node2D.new()
	enemies.name = "Enemigos"
	root.add_child(enemies)
	enemies.owner = root
	_add_enemies(enemies, quests)

	var npcs := Node2D.new()
	npcs.name = "NPCs"
	root.add_child(npcs)
	npcs.owner = root
	_add_npcs(npcs, quests)

	var collectibles := Node2D.new()
	collectibles.name = "Coleccionables"
	root.add_child(collectibles)
	collectibles.owner = root
	_add_collectibles(collectibles)

	var camera_rooms := Node2D.new()
	camera_rooms.name = "Camaras"
	root.add_child(camera_rooms)
	camera_rooms.owner = root
	_add_camera_rooms(camera_rooms)

	_add_camera(root, player)

	var hud: CanvasLayer = (load("res://scenes/hud.tscn") as PackedScene).instantiate() as CanvasLayer
	hud.name = "HUD"
	hud.set("layer", 11)
	root.add_child(hud)
	hud.owner = root

	_add_minimap(hud, player, root)

	_add_lantern(root, player)

	var packed := PackedScene.new()
	packed.pack(root)
	var err: int = ResourceSaver.save(packed, "res://scenes/Mundo.tscn")
	print("Mazmorra guardada en Mundo.tscn, error=", err)
	root.free()
	quit()


func _build_layout() -> void:
	rooms = []
	corridors = []

	# Salas en rejilla. La sala 0 es la aldea donde viven todos los NPCs.
	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			var index: int = r * GRID_COLS + c
			var x1: int = MARGIN + c * (ROOM_W + GAP_X)
			var y1: int = MARGIN + r * (ROOM_H + GAP_Y)
			var open: int = 0
			if c > 0:
				open |= 1
			if c < GRID_COLS - 1:
				open |= 2
			if r > 0:
				open |= 4
			if r < GRID_ROWS - 1:
				open |= 8
			rooms.append({
				"name": ROOM_NAMES[index],
				"x1": x1, "y1": y1,
				"x2": x1 + ROOM_W - 1, "y2": y1 + ROOM_H - 1,
				"open": open,
			})

	# Pasillos horizontales entre columnas.
	for r in range(GRID_ROWS):
		for c in range(GRID_COLS - 1):
			var a: Dictionary = rooms[r * GRID_COLS + c]
			var b: Dictionary = rooms[r * GRID_COLS + c + 1]
			var cy: int = (int(a["y1"]) + int(a["y2"])) / 2
			corridors.append({
				"x1": int(a["x2"]), "y1": cy - CORRIDOR_WIDTH / 2,
				"x2": int(b["x1"]), "y2": cy + CORRIDOR_WIDTH / 2,
			})

	# Pasillos verticales entre filas.
	for r in range(GRID_ROWS - 1):
		for c in range(GRID_COLS):
			var a: Dictionary = rooms[r * GRID_COLS + c]
			var b: Dictionary = rooms[(r + 1) * GRID_COLS + c]
			var cx: int = (int(a["x1"]) + int(a["x2"])) / 2
			corridors.append({
				"x1": cx - CORRIDOR_WIDTH / 2, "y1": int(a["y2"]),
				"x2": cx + CORRIDOR_WIDTH / 2, "y2": int(b["y1"]),
			})


func _tile_center(x: int, y: int) -> Vector2:
	return Vector2(float(x * TILE_SIZE + TILE_SIZE / 2), float(y * TILE_SIZE + TILE_SIZE / 2))


func _room_center(room: Dictionary) -> Vector2:
	# El centro es el tile central de la sala construida, no un punto entre tiles.
	var center_tile_x: int = int(room["x1"]) + ROOM_W / 2
	var center_tile_y: int = int(room["y1"]) + ROOM_H / 2
	return _tile_center(center_tile_x, center_tile_y)


func _make_tilemap(layer_name: String, tileset: TileSet, root: Node) -> TileMap:
	var tm := TileMap.new()
	tm.name = layer_name
	tm.tile_set = tileset
	tm.format = 2
	tm.set_layer_name(0, layer_name)
	root.add_child(tm)
	tm.owner = root
	return tm


func _build_tileset() -> TileSet:
	var texture: Texture2D = load("res://assets/world/Dungeon_Tileset_32x32.png") as Texture2D
	if texture == null:
		push_error("Falta assets/world/Dungeon_Tileset_32x32.png. Ejecuta tools/make_dungeon_tileset.ps1")
		quit(1)

	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	tileset.set_physics_layer_collision_mask(0, 0)

	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	tileset.add_source(source, 0)

	var square := PackedVector2Array([
		Vector2(-15, -15), Vector2(15, -15), Vector2(15, 15), Vector2(-15, 15),
	])
	var ids: Array[int] = [0, 1, 2, 3, 16, 17, 18, 19, TILE_TORCH, TILE_RUBBLE]
	for id in ids:
		var atlas := Vector2i(id % 16, id / 16)
		source.create_tile(atlas)
		if TILE_WALL.has(id):
			var td: TileData = source.get_tile_data(atlas, 0)
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, square)

	var err: int = ResourceSaver.save(tileset, "res://assets/world/dungeon_tileset.tres")
	print("Tileset guardado, error=", err)
	return tileset


func _build_quests() -> Array:
	var quest_script: Script = load("res://scripts/quest_data.gd") as Script
	var data: Array = [
		{
			"file": "quest_rats.tres", "id": "quest_rats", "title": "Ratas en la cripta",
			"description": "Elimina 3 ratas que infestan la cripta.",
			"type": "kill", "target": "rat", "goal": 3, "reward": "Recompensa: 100 monedas",
		},
		{
			"file": "quest_captain.tres", "id": "quest_captain", "title": "El capitan caido",
			"description": "Derrota al capitan en la camara del sur.",
			"type": "kill", "target": "captain", "goal": 1, "reward": "Recompensa: llave de la cripta",
		},
		{
			"file": "quest_wraith.tres", "id": "quest_wraith", "title": "El espectro del santuario",
			"description": "Acaba con el espectro que protege el santuario.",
			"type": "kill", "target": "wraith", "goal": 1, "reward": "Recompensa: tesoro antiguo",
		},
		{
			"file": "quest_cadaver.tres", "id": "quest_cadaver", "title": "Los restos del explorador",
			"description": "Encuentra el cadaver del explorador perdido en la Encrucijada.",
			"type": "find", "target": "cadaver", "goal": 1, "reward": "Recompensa: 5 monedas",
		},
		{
			"file": "quest_coffer.tres", "id": "quest_coffer", "title": "El cofre del mercader",
			"description": "Recupera el cofre escondido en el Salon del trono.",
			"type": "find", "target": "coffer", "goal": 1, "reward": "Recompensa: 5 monedas",
		},
	]
	var quests: Array = []
	for item in data:
		var quest := quest_script.new() as Resource
		quest.set("id", StringName(item["id"]))
		quest.set("title", item["title"])
		quest.set("description", item["description"])
		quest.set("quest_type", StringName(item["type"]))
		quest.set("target_enemy_id", StringName(item["target"]))
		quest.set("goal", item["goal"])
		quest.set("reward_text", item["reward"])
		var path: String = "res://data/quests/" + item["file"]
		ResourceSaver.save(quest, path)
		quests.append(load(path))
	return quests


func _hash(x: int, y: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663) ^ 83492791)


func _put(tm: TileMap, x: int, y: int, id: int) -> void:
	if x < 0 or y < 0 or x >= W or y >= H:
		return
	tm.set_cell(0, Vector2i(x, y), 0, Vector2i(id % 16, id / 16), 0)


func _is_floor(tm: TileMap, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= W or y >= H:
		return false
	var atlas: Vector2i = tm.get_cell_atlas_coords(0, Vector2i(x, y))
	return atlas.y == 0


func _carve_dungeon(ground: TileMap, walls: TileMap, decor: TileMap) -> void:
	for y in range(H):
		for x in range(W):
			_put(walls, x, y, TILE_WALL[_hash(x, y) % TILE_WALL.size()])

	for room in rooms:
		for y in range(int(room["y1"]), int(room["y2"]) + 1):
			for x in range(int(room["x1"]), int(room["x2"]) + 1):
				_carve_cell(ground, walls, x, y)

	for corridor in corridors:
		for y in range(int(corridor["y1"]), int(corridor["y2"]) + 1):
			for x in range(int(corridor["x1"]), int(corridor["x2"]) + 1):
				_carve_cell(ground, walls, x, y)

	for y in range(1, H - 1):
		for x in range(1, W - 1):
			if not _is_floor(ground, x, y):
				continue
			var h: int = _hash(x + 41, y + 17) % 100
			if h < 2 and (
				not _is_floor(ground, x - 1, y) or not _is_floor(ground, x + 1, y)
				or not _is_floor(ground, x, y - 1) or not _is_floor(ground, x, y + 1)
			):
				_put(decor, x, y, TILE_TORCH)
			elif h < 9:
				_put(decor, x, y, TILE_RUBBLE)


func _carve_cell(ground: TileMap, walls: TileMap, x: int, y: int) -> void:
	walls.set_cell(0, Vector2i(x, y), -1, Vector2i(-1, -1), 0)
	_put(ground, x, y, TILE_FLOOR[_hash(x + 3, y + 7) % TILE_FLOOR.size()])


func _add_passage_markers(parent: Node) -> void:
	for corridor in corridors:
		var marker := Marker2D.new()
		marker.name = "Pasaje_%d_%d" % [int(corridor["x1"]), int(corridor["y1"])]
		marker.position = _tile_center(
			(int(corridor["x1"]) + int(corridor["x2"])) / 2,
			(int(corridor["y1"]) + int(corridor["y2"])) / 2
		)
		parent.add_child(marker)
		marker.owner = parent.owner


func _find_quest(quests: Array, id: String) -> Resource:
	for quest in quests:
		if quest != null and quest.get("id") == StringName(id):
			return quest
	return null


func _add_enemies(parent: Node, _quests: Array) -> void:
	var enemy_scene: PackedScene = load("res://scenes/enemy.tscn") as PackedScene
	# Cada enemigo usa un spritesheet distinto para que la skin no se repita.
	var sheet_dir: String = "res://assets/Gumdrop_Characters/Gumdrop_Character_Assets/SpriteSheets/"
	var skins: Array = [
		load(sheet_dir + "Raver_P0.png") as Texture2D,
		load(sheet_dir + "Raver_PN.png") as Texture2D,
		load(sheet_dir + "Modern_Hoodlum_P1.png") as Texture2D,
		load(sheet_dir + "Ninja_P1.PNG") as Texture2D,
		load(sheet_dir + "Modern_Hoodlum_P2.png") as Texture2D,
		load(sheet_dir + "Ninja_P3.png") as Texture2D,
		load(sheet_dir + "Warrior_P3.png") as Texture2D,
	]

	# Un enemigo por habitación, centrado en ella.
	var specs: Array = [
		{"name": "Rata_1", "id": "rat", "label": "Rata", "room": 1, "tex": skins[0], "tint": Color(1, 1, 1, 1)},
		{"name": "Rata_2", "id": "rat", "label": "Rata", "room": 3, "tex": skins[1], "tint": Color(0.9, 0.9, 1, 1)},
		{"name": "Rata_3", "id": "rat", "label": "Rata", "room": 5, "tex": skins[2], "tint": Color(1, 0.95, 0.85, 1)},
		{"name": "Capitan", "id": "captain", "label": "Capitán", "room": 8, "tex": skins[3], "tint": Color(1, 0.9, 0.7, 1)},
		{"name": "Rata_4", "id": "rat", "label": "Rata", "room": 9, "tex": skins[4], "tint": Color(0.85, 1, 0.9, 1)},
		{"name": "Espectro", "id": "wraith", "label": "Espectro", "room": 6, "tex": skins[5], "tint": Color(0.7, 0.85, 1, 1)},
		{"name": "Guardian", "id": "captain", "label": "Guardián", "room": 19, "tex": skins[6], "tint": Color(0.8, 0.8, 1, 1)},
	]

	for spec in specs:
		var enemy: CharacterBody2D = enemy_scene.instantiate() as CharacterBody2D
		enemy.name = spec["name"]
		enemy.position = _room_center(rooms[int(spec["room"])])
		enemy.set("enemy_id", StringName(spec["id"]))
		enemy.set("display_name", spec["label"])
		enemy.set("max_health", 150)
		enemy.set("damage", 7)
		# Se queda en su tile central hasta que detecta al jugador.
		enemy.set("patrol_distance", 0.0)
		enemy.set("skin_texture", spec["tex"])
		enemy.set("skin_tint", spec["tint"])
		parent.add_child(enemy)
		enemy.owner = parent.owner


func _add_npcs(parent: Node, quests: Array) -> void:
	var npc_scene: PackedScene = load("res://scenes/npc.tscn") as PackedScene
	var peasant: Texture2D = load("res://assets/Gumdrop_Characters/Gumdrop_Character_Assets/SpriteSheets/Peasant_P1.PNG") as Texture2D
	var human: Texture2D = load("res://assets/Gumdrop_Characters/Gumdrop_Character_Assets/SpriteSheets/Human_P1.png") as Texture2D
	var hero: Texture2D = load("res://assets/Gumdrop_Characters/Gumdrop_Character_Assets/SpriteSheets/Hero_P1.png") as Texture2D

	# Un NPC de misión por habitación, centrado en ella (sin solaparse con enemigos).
	var specs: Array = [
		{
			"name": "Guia", "label": "Guía de la entrada", "room": 0,
			"quest": "quest_rats", "tex": peasant, "row": 0,
			"greeting": "Ten cuidado, la cripta está llena de ratas.",
			"active": "¿Ya eliminaste las tres ratas?",
			"done": "La cripta está limpia. ¡Buen trabajo!",
		},
		{
			"name": "Bibliotecaria", "label": "Bibliotecaria", "room": 2,
			"quest": "quest_cadaver", "tex": peasant, "row": 192,
			"greeting": "Un explorador desapareció en la Encrucijada. Encuentra sus restos.",
			"active": "Busca el cadáver del explorador en la Encrucijada.",
			"done": "Gracias por darle sepultura digna.",
		},
		{
			"name": "Guardia", "label": "Guardia herido", "room": 4,
			"quest": "quest_captain", "tex": human, "row": 128,
			"greeting": "El capitán cayó en la cámara del sur...",
			"active": "Necesito que derrotes al capitán.",
			"done": "El capitán descansa ahora. Te debo la vida.",
		},
		{
			"name": "Sabia", "label": "Sabia del santuario", "room": 7,
			"quest": "quest_wraith", "tex": hero, "row": 64,
			"greeting": "Siento una presencia fría en el santuario.",
			"active": "El espectro aún vagabundea por el santuario.",
			"done": "La paz ha vuelto al santuario. Gracias.",
		},
		{
			"name": "Mercader", "label": "Mercader del tesoro", "room": 11,
			"quest": "quest_coffer", "tex": human, "row": 256,
			"greeting": "Perdí un cofre en el Salón del trono. ¿Puedes recuperarlo?",
			"active": "El cofre sigue en el Salón del trono.",
			"done": "¡Mi cofre! Toma tu recompensa.",
		},
	]

	for spec in specs:
		var npc: StaticBody2D = npc_scene.instantiate() as StaticBody2D
		npc.name = spec["name"]
		npc.position = _room_center(rooms[int(spec["room"])])
		npc.set("npc_name", spec["label"])
		npc.set("quest", _find_quest(quests, String(spec["quest"])))
		npc.set("greeting", spec["greeting"])
		npc.set("active_text", spec["active"])
		npc.set("completed_text", spec["done"])
		npc.set("sprite_row", int(spec["row"]))
		npc.set("skin_texture", spec["tex"])
		parent.add_child(npc)
		npc.owner = parent.owner


func _add_collectibles(parent: Node) -> void:
	var scene: PackedScene = load("res://scenes/collectible.tscn") as PackedScene
	var coffer_tex: Texture2D = load("res://assets/quest/coffer.png") as Texture2D
	var specs: Array = [
		{
			"name": "Cadaver_explorador", "id": "cadaver", "label": "Cadáver del explorador",
			"room": 5, "tex": load("res://assets/quest/cadaver.png") as Texture2D,
		},
		{
			"name": "Cofre_perdido", "id": "coffer", "label": "Cofre perdido",
			"room": 11, "tex": coffer_tex,
		},
	]
	for spec in specs:
		var item: Area2D = scene.instantiate() as Area2D
		item.name = spec["name"]
		item.position = _room_center(rooms[int(spec["room"])]) + Vector2(64.0, 48.0)
		item.set("item_id", StringName(spec["id"]))
		item.set("item_name", spec["label"])
		item.set("skin_texture", spec["tex"])
		parent.add_child(item)
		item.owner = parent.owner


# ---------- Integración del addon MiniMap ----------

func _add_minimap(hud: CanvasLayer, player: Node2D, root: Node) -> void:
	var minimap_scene: PackedScene = load("res://addons/minimap/minimap_node.tscn") as PackedScene
	if minimap_scene == null:
		push_warning("No se encontró el addon MiniMap; el juego se genera sin minimapa.")
		return

	var minimap: Control = minimap_scene.instantiate() as Control
	minimap.name = "MiniMap"
	minimap.set("target", player)
	minimap.set("window_size", Vector2i(256, 160))
	# Marcador del jugador: un frame real de su spritesheet (Ninja_P6).
	var player_sheet: Texture2D = load("res://assets/Gumdrop_Characters/Gumdrop_Character_Assets/SpriteSheets/Ninja_P6.png") as Texture2D
	var player_marker := AtlasTexture.new()
	player_marker.atlas = player_sheet
	player_marker.region = Rect2(0.0, 0.0, 64.0, 64.0)
	minimap.set("zoom", 0.5)
	minimap.set("marker_image", player_marker)
	minimap.set("marker_scale", Vector2(0.45, 0.45))
	minimap.set("border_line_color", Color(0.08, 0.08, 0.12, 0.9))
	minimap.set("frame_image", load("res://addons/minimap/demo/nine_patch_rect.tscn") as PackedScene)
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -268.0
	minimap.offset_top = 12.0
	minimap.offset_right = -12.0
	minimap.offset_bottom = 172.0
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(minimap)
	minimap.owner = root

	# Puntos azules que siguen a los NPCs dentro del minimapa.
	var markers_script: Script = load("res://scripts/minimap_npc_markers.gd") as Script
	if markers_script != null:
		var npc_markers := Node2D.new()
		npc_markers.name = "NPCMarkers"
		npc_markers.set_script(markers_script)
		minimap.add_child(npc_markers)
		npc_markers.owner = root


# ---------- Integración del addon Lantern (sombras y luz ambiental) ----------

func _add_lantern(root: Node, player: Node2D) -> void:
	var shade_scene: PackedScene = load("res://addons/lantern/presets/shade/torch_radius.tscn") as PackedScene
	var torch_scene: PackedScene = load("res://addons/lantern/presets/flame/wall_torch.tscn") as PackedScene
	if shade_scene == null:
		push_warning("No se encontró Lantern; la mazmorra se genera sin sombras.")
		return

	var shade: Node2D = shade_scene.instantiate() as Node2D
	shade.name = "LanternShade"
	shade.set("radius", 210.0)
	shade.set("softness", 0.42)
	shade.set("breathe", 0.035)
	shade.set("layer", 5)
	player.add_child(shade)
	shade.owner = root

	if torch_scene == null:
		return
	var lights := Node2D.new()
	lights.name = "Luces"
	root.add_child(lights)
	lights.owner = root
	for room in rooms:
		var torch: Node2D = torch_scene.instantiate() as Node2D
		torch.name = "Antorcha_" + String(room["name"]).replace(" ", "_").replace("á", "a").replace("í", "i")
		torch.position = _room_center(room) + Vector2(-120.0, -96.0)
		torch.set("radius", 96.0)
		lights.add_child(torch)
		torch.owner = root


# ---------- Integración del addon ProCam2D ----------

func _add_camera_target(player: Node2D, root: Node) -> void:
	var script: Script = load("res://addons/ProCam2D/scripts/pcam_target.gd") as Script
	var target := Node2D.new()
	target.name = "CamTarget"
	target.set_script(script)
	target.position = Vector2.ZERO
	target.set("influence", Vector2.ONE)
	target.set("radius", 120.0)
	target.set("disable_outside_limits", true)
	player.add_child(target)
	target.owner = root


func _add_camera_rooms(parent: Node) -> void:
	var script: Script = load("res://addons/ProCam2D/scripts/pcam_room.gd") as Script
	for room in rooms:
		var node := Node2D.new()
		node.name = "Sala_" + String(room["name"]).replace(" ", "_").replace("á", "a").replace("í", "i")
		node.set_script(script)
		node.position = _room_center(room)
		var size_px := Vector2(
			float((int(room["x2"]) - int(room["x1"]) + 1) * TILE_SIZE),
			float((int(room["y2"]) - int(room["y1"]) + 1) * TILE_SIZE)
		)
		node.set("room_size", size_px + Vector2(800, 500))
		node.set("zoom", 1.0)
		node.set("open_sides", int(room["open"]))
		parent.add_child(node)
		node.owner = parent.owner


func _add_camera(root: Node, player: Node2D) -> void:
	var script: Script = load("res://addons/ProCam2D/scripts/procam2d.gd") as Script
	var camera := Node2D.new()
	camera.name = "ProCamera"
	camera.set_script(script)
	camera.position = player.position
	camera.set("left_limit", 0)
	camera.set("top_limit", 0)
	camera.set("right_limit", W * TILE_SIZE)
	camera.set("bottom_limit", H * TILE_SIZE)
	camera.set("auto_zoom", false)
	camera.set("zoom", 1.0)
	camera.set("allow_rotation", false)
	camera.set("drag_type", 0)
	root.add_child(camera)
	camera.owner = root
