extends SceneTree
## Convierte las dos salas inferiores derechas de la mazmorra (Mundo.tscn) en
## la guarida del dragon: una sala amplia de 70x25 tiles con columnas,
## antorchas, una hoguera a la entrada, el punto de llegada del portal del
## desierto (Entradas/DesdeDesierto) y el jefe (dragon_boss.gd).
## Parte siempre de scenes/Mundo.tscn (ya con los skins aplicados).
##
##   Godot --headless --path <proyecto> --script res://tools/build_boss_lair.gd

const T: int = 32
const ARENA := Rect2i(120, 101, 70, 27)   # tiles (x, y, ancho, alto)
const FLOOR: Array = [0, 1, 2, 3]
const WALL: Array = [16, 17, 18, 19]
const RUBBLE: int = 33


func _init() -> void:
	var packed: PackedScene = load("res://scenes/Mundo.tscn") as PackedScene
	var root: Node = packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var ground: TileMap = root.get_node("Suelo")
	var walls: TileMap = root.get_node("Paredes")
	var decor: TileMap = root.get_node("Decoracion")
	var px := Rect2(Vector2(ARENA.position * T), Vector2(ARENA.size * T))

	# Quitar lo que habia dentro de las dos salas.
	for group in ["Enemigos", "NPCs", "Coleccionables", "Luces", "Camaras", "Guarida"]:
		var g: Node = root.get_node_or_null(group)
		if g == null:
			continue
		if group == "Guarida":
			g.free()
			continue
		for c in g.get_children():
			if c is Node2D and px.grow(32).has_point((c as Node2D).position):
				c.free()

	# Suelo y muros: sala unica con borde de muro.
	for y in range(ARENA.position.y - 1, ARENA.end.y + 1):
		for x in range(ARENA.position.x - 1, ARENA.end.x + 1):
			var cell := Vector2i(x, y)
			var border: bool = x < ARENA.position.x or y < ARENA.position.y or x >= ARENA.end.x or y >= ARENA.end.y
			if border:
				if walls.get_cell_source_id(0, cell) == -1 and ground.get_cell_source_id(0, cell) != -1:
					continue   # pasillos que entran a la sala: se respetan
				_put(walls, cell, WALL[(x * 7 + y * 3) % 4])
				continue
			walls.set_cell(0, cell, -1)
			decor.set_cell(0, cell, -1)
			_put(ground, cell, FLOOR[(x * 13 + y * 7) % 4])
	# Columnas rotas para cubrirse del fuego.
	for c2 in [Vector2i(140, 106), Vector2i(140, 121), Vector2i(156, 106), Vector2i(156, 121)]:
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			_put(walls, c2 + o, WALL[(c2.x + o.x) % 4])
		_put(decor, c2 + Vector2i(2, 1), RUBBLE)
	# Escombros y huesos dispersos.
	for d in [Vector2i(130, 103), Vector2i(150, 125), Vector2i(170, 103), Vector2i(184, 124),
			Vector2i(165, 112), Vector2i(176, 117), Vector2i(128, 124)]:
		_put(decor, d, RUBBLE)

	var lair := Node2D.new()
	lair.name = "Guarida"
	root.add_child(lair)
	lair.owner = root

	# Antorchas en las paredes (misma estetica que el resto de la mazmorra).
	var torch_scene: PackedScene = load("res://addons/lantern/presets/flame/wall_torch.tscn") as PackedScene
	var torch_pos: Array = []
	for x2 in range(ARENA.position.x + 4, ARENA.end.x - 2, 9):
		torch_pos.append(Vector2((x2 + 0.5) * T, (ARENA.position.y + 0.6) * T))
		torch_pos.append(Vector2((x2 + 0.5) * T, (ARENA.end.y - 0.6) * T))
	var ti: int = 0
	for tp in torch_pos:
		if torch_scene != null:
			var torch: Node2D = torch_scene.instantiate()
			torch.name = "Antorcha%d" % ti
			torch.position = tp
			lair.add_child(torch)
			torch.owner = root
		var light := PointLight2D.new()
		light.name = "Luz%d" % ti
		light.position = tp
		light.texture = _soft()
		light.texture_scale = 3.0
		light.energy = 0.9
		light.color = Color(1, 0.6, 0.28)
		light.set_script(load("res://scripts/flicker_light.gd") as Script)
		light.set("base_energy", 0.9)
		lair.add_child(light)
		light.owner = root
		ti += 1
	# Brasas del suelo de la guarida.
	var embers := CPUParticles2D.new()
	embers.name = "Brasas"
	embers.position = px.get_center()
	embers.amount = 60
	embers.lifetime = 5.0
	embers.preprocess = 5.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = px.size * 0.5
	embers.direction = Vector2(0, -1)
	embers.spread = 40.0
	embers.gravity = Vector2(0, -8)
	embers.initial_velocity_max = 12.0
	embers.scale_amount_min = 1.5
	embers.scale_amount_max = 3.0
	embers.color = Color(1, 0.45, 0.15, 0.8)
	lair.add_child(embers)
	embers.owner = root

	# Entrada del portal y hoguera.
	var entries: Node = root.get_node_or_null("Entradas")
	if entries == null:
		entries = Node2D.new()
		entries.name = "Entradas"
		root.add_child(entries)
		entries.owner = root
	var old: Node = entries.get_node_or_null("DesdeDesierto")
	if old != null:
		old.free()
	var m := Marker2D.new()
	m.name = "DesdeDesierto"
	m.position = Vector2((ARENA.position.x + 4) * T, (ARENA.position.y + 13) * T)
	entries.add_child(m)
	m.owner = root
	var bonfire := Area2D.new()
	bonfire.name = "Hoguera"
	bonfire.set_script(load("res://scripts/bonfire.gd") as Script)
	bonfire.set("bonfire_name", "Hoguera de la guarida")
	bonfire.position = Vector2((ARENA.position.x + 4) * T, (ARENA.position.y + 9) * T)
	lair.add_child(bonfire)
	bonfire.owner = root

	# El dragon.
	var dragon := Node2D.new()
	dragon.name = "Dragon"
	dragon.set_script(load("res://scripts/dragon_boss.gd") as Script)
	dragon.position = Vector2((ARENA.end.x - 12) * T, (ARENA.position.y + 13) * T)
	dragon.set("arena", px)
	dragon.set("facing_angle", -PI / 2.0)
	lair.add_child(dragon)
	dragon.owner = root

	var out := PackedScene.new()
	out.pack(root)
	print("Guarida creada err=", ResourceSaver.save(out, "res://scenes/Mundo.tscn"))
	root.free()
	quit()


func _put(tm: TileMap, cell: Vector2i, id: int) -> void:
	tm.set_cell(0, cell, 0, Vector2i(id % 16, id / 16))


func _soft() -> Texture2D:
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	gt.width = 128
	gt.height = 128
	return gt
