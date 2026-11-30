extends RefCounted
## Contenido extra que se coloca al cargar el mapa, sin modificar las escenas
## (el usuario edita los .tscn a mano):
##   Exterior: la Dama del lago y la mision de Excalibur (piedra en el bosque
##             antiguo del noreste).
##   Mundo (mazmorra): la capitana Ysolde con 4 contratos contra campeones.
## Cada cosa busca un hueco libre de colisiones cerca del punto elegido.

const NPC_SCENE: String = "res://scenes/npc.tscn"
const ENEMY_SCENE: String = "res://scenes/enemy.tscn"
const COLLECTIBLE_SCENE: String = "res://scenes/collectible.tscn"

## Campeones de la mazmorra: [nombre de nodo, posicion aproximada, propiedades].
const CHAMPIONS: Array = [
	["Verdugo", Vector2(592, 2608), {"enemy_id": &"elite_verdugo", "display_name": "Verdugo del Abismo",
		"max_health": 900, "damage": 22, "speed": 55.0, "skin": "verdugo", "tint": Color(1.1, 0.8, 0.8),
		"ability": "slam", "ability_cooldown": 6.5, "aura": Color(1, 0.3, 0.2), "attack_range": 54.0,
		"windup_time": 0.6, "quest": "maz_verdugo"}],
	["Nigromante", Vector2(3088, 2608), {"enemy_id": &"elite_nigromante", "display_name": "Nigromante Sombria",
		"max_health": 700, "damage": 18, "speed": 48.0, "skin": "hechicero", "tint": Color(0.75, 0.55, 1.25),
		"ability": "nova", "ability_cooldown": 5.5, "aura": Color(0.7, 0.3, 1.0), "attack_range": 44.0,
		"windup_time": 0.5, "quest": "maz_nigromante"}],
	["ReySaqueador", Vector2(5584, 2608), {"enemy_id": &"bandit_king", "display_name": "Rey de los Saqueadores",
		"max_health": 800, "damage": 20, "speed": 78.0, "skin": "bandido", "tint": Color(1.35, 1.1, 0.55),
		"ability": "frenzy", "ability_cooldown": 6.0, "aura": Color(1, 0.8, 0.25), "attack_range": 46.0,
		"windup_time": 0.42, "quest": "maz_rey_bandido"}],
	["CaballeroEspectral", Vector2(1840, 3648), {"enemy_id": &"elite_caballero", "display_name": "Caballero Espectral",
		"max_health": 850, "damage": 20, "speed": 60.0, "skin": "caballero_caido", "tint": Color(0.6, 0.95, 1.35, 0.85),
		"ability": "blink", "ability_cooldown": 5.0, "aura": Color(0.45, 0.85, 1.0), "attack_range": 46.0,
		"windup_time": 0.5, "quest": "maz_caballero"}],
]


static func install(map: Node2D) -> void:
	var path: String = map.scene_file_path
	if path.ends_with("Exterior.tscn"):
		_exterior(map)
	elif path.ends_with("Mundo.tscn"):
		_dungeon(map)


# ---------------------------------------------------------------- huecos libres

## Punto libre (sin colision, con suelo y sin agua) lo mas cerca posible de `want`.
static func free_spot(map: Node2D, want: Vector2, half: Vector2 = Vector2(14, 10)) -> Vector2:
	for r in range(0, 420, 12):
		var steps: int = maxi(1, int(TAU * float(r) / 12.0))
		for i in range(steps):
			var a: float = TAU * float(i) / float(steps)
			var p: Vector2 = want + Vector2(cos(a), sin(a)) * float(r)
			if _is_free(map, p, half):
				return p
	return want


static func _is_free(map: Node2D, p: Vector2, half: Vector2) -> bool:
	var ground: TileMap = map.get_node_or_null("Suelo") as TileMap
	var solids: Array = []
	for n in ["Colision", "Paredes"]:
		var tm: TileMap = map.get_node_or_null(n) as TileMap
		if tm != null:
			solids.append(tm)
	var water: TileMap = map.get_node_or_null("Agua") as TileMap
	var depth: Node = map.get_node_or_null("ProfundidadArboles")
	for dx in [-half.x, 0.0, half.x]:
		for dy in [-half.y * 2.0, -half.y, 0.0, half.y]:
			var q: Vector2 = p + Vector2(dx, dy)
			if ground != null and ground.get_cell_source_id(0, ground.local_to_map(ground.to_local(q))) == -1:
				return false
			for tm in solids:
				if (tm as TileMap).get_cell_source_id(0, (tm as TileMap).local_to_map((tm as TileMap).to_local(q))) != -1:
					return false
			if water != null and water.get_cell_source_id(0, water.local_to_map(water.to_local(q))) != -1:
				return false
			if depth != null and depth.has_method("is_opened") and bool(depth.call("is_opened", q)):
				return false
	return true


static func _add_quest(map: Node2D, id: String) -> Resource:
	var qm: Node = map.get_node_or_null("QuestManager")
	var q: Resource = load("res://data/quests/%s.tres" % id)
	if qm != null and q != null and not qm.call("has_quest", StringName(id)):
		qm.quests.append(q)
	return q


static func _npc(map: Node2D, node_name: String, pos: Vector2, props: Dictionary) -> Node2D:
	var npc: Node2D = (load(NPC_SCENE) as PackedScene).instantiate()
	npc.name = node_name
	for k in props.keys():
		npc.set(k, props[k])
	var parent: Node = map.get_node_or_null("NPCs")
	(parent if parent != null else map).add_child(npc)
	npc.global_position = free_spot(map, pos)
	return npc


# ---------------------------------------------------------------- exterior

static func _exterior(map: Node2D) -> void:
	var quest: Resource = _add_quest(map, "aldea_excalibur")
	_npc(map, "DamaDelLago", Vector2(2400, 1045), {
		"npc_name": "Dama del lago",
		"lpc_skin": load("res://assets/lpc/skins/sabia.png"),
		"lpc_pose": "float",
		"quest": quest,
		"greeting": "El agua me susurra tu nombre, viajero.",
		"active_text": "Excalibur te espera en la piedra del bosque antiguo, al noreste. Solo se deja sacar por quien la busca.",
		"completed_text": "La espada te ha elegido. Su Juicio de Avalon fulmina a bandidos, campeones y dragones... " +
			"pero necesita 5 minutos para volver a despertar. Pulsa K con ella en la mano.",
	})
	var partida: Node = map.get_node_or_null("/root/Partida")
	var qm: Node = map.get_node_or_null("QuestManager")
	if partida == null or qm == null or partida.flags.has("excalibur"):
		return
	partida.item_gained.connect(func(id: String, _c: int) -> void:
		if id == "excalibur":
			partida.flags["excalibur"] = true)
	if qm.call("get_status", &"aldea_excalibur") == "active":
		_spawn_stone(map)
	else:
		qm.quest_started.connect(func(qid: StringName) -> void:
			if qid == &"aldea_excalibur" and is_instance_valid(map):
				_spawn_stone(map))


## La piedra con Excalibur clavada (excalibur_stone.gd).
static func _spawn_stone(map: Node2D) -> void:
	if map.get_node_or_null("PiedraExcalibur") != null:
		return
	var pos: Vector2 = free_spot(map, Vector2(2410, 360), Vector2(56, 16))
	var holder := Node2D.new()
	holder.name = "PiedraExcalibur"
	holder.set_script(load("res://scripts/excalibur_stone.gd") as Script)
	map.add_child(holder)
	holder.global_position = pos
	holder.connect("taken", func() -> void:
		if is_instance_valid(holder):
			Fx_burst(holder))

static func Fx_burst(holder: Node2D) -> void:
	var Fx: Script = load("res://scripts/fx.gd") as Script
	var world: Node = holder.get_parent()
	Fx.call("ring", world, holder.global_position, 110.0, Color(1, 0.85, 0.4), 0.6, 7.0)
	var dialog: Node = holder.get_tree().get_first_node_in_group("dialog_ui")
	if dialog != null:
		dialog.call("show_dialog", "Excalibur",
			"La espada se desliza de la piedra como si te esperara.\nEquipala (1-6) y pulsa K: Juicio de Avalon.\n" +
			"Solo hiere a bandidos, campeones y al dragon, y tarda 5 minutos en recargarse.")
	for l in holder.get_children():
		if l is PointLight2D:
			var t := holder.create_tween()
			t.tween_property(l, "energy", 0.0, 1.5)


# ---------------------------------------------------------------- mazmorra

static func _dungeon(map: Node2D) -> void:
	var quests: Array = []
	for c in CHAMPIONS:
		quests.append(_add_quest(map, String(c[2]["quest"])))
	_npc(map, "Ysolde", Vector2(3860, 3560), {
		"npc_name": "Capitana Ysolde",
		"lpc_skin": load("res://assets/lpc/skins/caballero_veterano.png"),
		"quest_list": quests,
		"greeting": "Cuatro campeones malditos rondan estas salas. Si los derrotas, la guarida del dragon " +
			"sera menos temible. Te pagare bien por cada uno:",
		"active_text": "Siguen ahi abajo. Busca el aura que los rodea... y no te quedes en los circulos rojos.",
		"completed_text": "Has hecho lo que ningun caballero logro. El dragon te espera, campeon.",
	})
	var partida: Node = map.get_node_or_null("/root/Partida")
	var qm: Node = map.get_node_or_null("QuestManager")
	var enemies: Node = map.get_node_or_null("Enemigos")
	if enemies == null:
		return
	for c in CHAMPIONS:
		var props: Dictionary = c[2]
		var flag: String = "campeon_" + String(props["enemy_id"])
		if partida != null and partida.flags.has(flag):
			continue
		if qm != null and qm.call("get_status", StringName(props["quest"])) == "completed":
			continue
		var e: CharacterBody2D = (load(ENEMY_SCENE) as PackedScene).instantiate()
		e.set_script(load("res://scripts/elite_enemy.gd") as Script)
		e.name = String(c[0])
		e.set("enemy_id", props["enemy_id"])
		e.set("display_name", props["display_name"])
		e.set("max_health", props["max_health"])
		e.set("damage", props["damage"])
		e.set("speed", props["speed"])
		e.set("lpc_skin", load("res://assets/lpc/skins/%s.png" % props["skin"]))
		e.set("skin_tint", props["tint"])
		e.set("ability", props["ability"])
		e.set("ability_cooldown", props["ability_cooldown"])
		e.set("aura_color", props["aura"])
		e.set("attack_range", props["attack_range"])
		e.set("windup_time", props["windup_time"])
		e.set("chase_radius", 300.0)
		e.set("patrol_distance", 40.0)
		e.set("coin_reward", 10)
		e.set("drops", {"elixir": Vector2i(1, 1)})
		e.position = free_spot(map, c[1], Vector2(22, 14))
		enemies.add_child(e)
		if partida != null:
			e.defeated.connect(func(_id: StringName, _n: String) -> void:
				partida.flags[flag] = true)
