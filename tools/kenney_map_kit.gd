extends RefCounted
## Utilidades compartidas por los generadores de mapas Kenney.
## Todo es estatico: los scripts se ejecutan con --script y no necesitan nodos.

const SHEETS: String = "res://assets/Gumdrop_Characters/Gumdrop_Character_Assets/SpriteSheets/"


static func load_tmx(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("No se pudo abrir " + path)
		return {}
	var text: String = f.get_as_text()
	f.close()
	var map_re := RegEx.new()
	map_re.compile("width=\"(\\d+)\" height=\"(\\d+)\"")
	var mm: RegExMatch = map_re.search(text)
	if mm == null:
		push_error("TMX sin width/height: " + path)
		return {}
	var w: int = int(mm.get_string(1))
	var h: int = int(mm.get_string(2))
	var layer_re := RegEx.new()
	layer_re.compile("(?s)<layer name=\"([^\"]+)\"[^>]*>\\s*<data encoding=\"base64\" compression=\"zlib\">\\s*([^<]+?)\\s*</data>")
	var layers: Dictionary = {}
	for m in layer_re.search_all(text):
		var lname: String = m.get_string(1)
		var b64: String = m.get_string(2)
		b64 = b64.replace("\n", "").replace("\r", "").replace("\t", "").replace(" ", "")
		var raw: PackedByteArray = Marshalls.base64_to_raw(b64)
		var out: PackedByteArray = raw.decompress(w * h * 4, FileAccess.COMPRESSION_DEFLATE)
		if out.size() != w * h * 4:
			push_error("No se pudo descomprimir la capa " + lname)
			continue
		var gids: Array = []
		gids.resize(w * h)
		for i in range(w * h):
			gids[i] = out.decode_u32(i * 4) & 0x0FFFFFFF
		layers[lname] = gids
	return {"w": w, "h": h, "layers": layers}


static func walkable_set(tileset: TileSet) -> Dictionary:
	var result: Dictionary = {}
	for gid in tileset.get_meta("walkable_ids", []):
		result[int(gid)] = true
	return result


static func reverse_map(tileset: TileSet) -> Dictionary:
	return tileset.get_meta("atlas_to_gid", {}) as Dictionary


static func put_gid(tm: TileMap, x: int, y: int, gid: int, tileset: TileSet) -> void:
	if gid <= 0:
		return
	var mapping: Dictionary = tileset.get_meta("gid_to_atlas", {})
	if not mapping.has(gid):
		return
	tm.set_cell(0, Vector2i(x, y), 0, mapping[gid])


static func gid_at(tm: TileMap, x: int, y: int, rev: Dictionary) -> int:
	var cell := Vector2i(x, y)
	if tm.get_cell_source_id(0, cell) == -1:
		return 0
	return int(rev.get(tm.get_cell_atlas_coords(0, cell), 0))


static func cell_walkable(tms: Array, walkable: Dictionary, rev: Dictionary,
		x: int, y: int) -> bool:
	var any: bool = false
	for tm in tms:
		var gid: int = gid_at(tm as TileMap, x, y, rev)
		if gid <= 0:
			continue
		any = true
		if not walkable.has(gid):
			return false
	return any


static func nearest_walkable(tms: Array, walkable: Dictionary, rev: Dictionary,
		x: int, y: int, radius: int = 18) -> Vector2i:
	for r in range(radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if r > 0 and absi(dx) != r and absi(dy) != r:
					continue
				if cell_walkable(tms, walkable, rev, x + dx, y + dy):
					return Vector2i(x + dx, y + dy)
	return Vector2i(x, y)


static func center(x: int, y: int) -> Vector2:
	return Vector2(float(x * 32 + 16), float(y * 32 + 16))


static func make_tilemap(layer_name: String, tileset_path: String, parent: Node,
		owner_node: Node = null) -> TileMap:
	var tm := TileMap.new()
	tm.name = layer_name
	tm.tile_set = load(tileset_path) as TileSet
	tm.format = 2
	tm.set_layer_name(0, layer_name)
	parent.add_child(tm)
	tm.owner = owner_node if owner_node != null else parent
	return tm


static func add_player(root: Node, pos: Vector2) -> CharacterBody2D:
	var scene: PackedScene = load("res://scenes/player.tscn") as PackedScene
	var player: CharacterBody2D = scene.instantiate() as CharacterBody2D
	player.name = "Player"
	player.position = pos
	root.add_child(player)
	player.owner = root

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.enabled = true
	cam.position = Vector2.ZERO
	player.add_child(cam)
	cam.owner = root

	var script: Script = load("res://addons/ProCam2D/scripts/pcam_target.gd") as Script
	if script != null:
		var target := Node2D.new()
		target.name = "CamTarget"
		target.set_script(script)
		target.set("influence", Vector2.ONE)
		target.set("radius", 120.0)
		target.set("disable_outside_limits", true)
		player.add_child(target)
		target.owner = root
	return player


static func add_minimap(hud: CanvasLayer, player: Node2D, root: Node, zoom: float) -> void:
	var scene: PackedScene = load("res://addons/minimap/minimap_node.tscn") as PackedScene
	if scene == null:
		return
	var minimap: Control = scene.instantiate() as Control
	minimap.name = "MiniMap"
	minimap.set("target", player)
	minimap.set("window_size", Vector2i(256, 160))
	minimap.set("zoom", zoom)
	var marker := AtlasTexture.new()
	marker.atlas = load(SHEETS + "Ninja_P6.png") as Texture2D
	marker.region = Rect2(0, 0, 64, 64)
	minimap.set("marker_image", marker)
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

	var markers_script: Script = load("res://scripts/minimap_npc_markers.gd") as Script
	if markers_script != null:
		var npc_markers := Node2D.new()
		npc_markers.name = "NPCMarkers"
		npc_markers.set_script(markers_script)
		minimap.add_child(npc_markers)
		npc_markers.owner = root


static func add_hud(root: Node, player: Node2D, zoom: float) -> void:
	var scene: PackedScene = load("res://scenes/hud.tscn") as PackedScene
	var hud: CanvasLayer = scene.instantiate() as CanvasLayer
	hud.name = "HUD"
	hud.set("layer", 11)
	root.add_child(hud)
	hud.owner = root
	add_minimap(hud, player, root, zoom)


static func add_npc(parent: Node, npc_name: String, label: String, pos: Vector2,
		texture_path: String, row: int, greeting: String) -> void:
	var scene: PackedScene = load("res://scenes/npc.tscn") as PackedScene
	var npc: StaticBody2D = scene.instantiate() as StaticBody2D
	npc.name = npc_name
	npc.position = pos
	npc.set("npc_name", label)
	npc.set("quest", null)
	npc.set("greeting", greeting)
	npc.set("active_text", greeting)
	npc.set("completed_text", "Gracias por ayudar.")
	npc.set("sprite_row", row)
	npc.set("skin_texture", load(SHEETS + texture_path) as Texture2D)
	parent.add_child(npc)
	npc.owner = parent.owner


static func add_enemy(parent: Node, enemy_name: String, label: String, id: String,
		pos: Vector2, texture_path: String, tint: Color,
		health: int = 150, damage: int = 7) -> void:
	var scene: PackedScene = load("res://scenes/enemy.tscn") as PackedScene
	var enemy: CharacterBody2D = scene.instantiate() as CharacterBody2D
	enemy.name = enemy_name
	enemy.position = pos
	enemy.set("enemy_id", StringName(id))
	enemy.set("display_name", label)
	enemy.set("max_health", health)
	enemy.set("damage", damage)
	enemy.set("patrol_distance", 0.0)
	enemy.set("skin_texture", load(SHEETS + texture_path) as Texture2D)
	enemy.set("skin_tint", tint)
	parent.add_child(enemy)
	enemy.owner = parent.owner


static func save_scene(root: Node, path: String, label: String) -> void:
	var packed := PackedScene.new()
	var err: int = packed.pack(root)
	var save_err: int = ResourceSaver.save(packed, path)
	print(label, " guardada en ", path, " pack=", err, " save=", save_err)
	root.free()
