extends Node
## Autoload "Partida": estado que sobrevive a cambios de escena y a morir.
##   - progreso de misiones (lo usa QuestManager)
##   - barra de 6 ranuras (equipables y consumibles) y ranura seleccionada
##   - bolsa de materiales (mineral, lingotes, carne cruda, cascabeles...)
##   - monedas, nivel de espada y de armadura (herrero)
##   - objetos ya recogidos, avisos ya dados y si el portal esta abierto

signal inventory_changed
signal selected_changed(index: int)
signal portal_opened
signal item_gained(id: String, count: int)
signal coins_changed(total: int, gained: int)
signal gear_changed

const SLOTS: int = 6
const RESPAWN_SCENE: String = "res://scenes/Castillo.tscn"
const TINY_SHEET: String = "res://assets/kenney_rpg/tiny_dungeon/tilemap.png"
const ROGUE_SHEET: String = "res://assets/kenney_rpg/roguelikeSheet_transparent.png"

## Catalogo de objetos. kind:
##   weapon  -> danio base del ataque (la espada propia sube de nivel)
##   shield  -> multiplica el danio recibido
##   speed   -> multiplica la velocidad
##   light   -> radio de la luz del jugador
##   tool    -> herramienta (el pico rompe rocas)
##   heal    -> consumible: cura al usarlo (Q)
##   material/quest -> van a la bolsa, no ocupan la barra
const ITEMS: Dictionary = {
	"espada_hierro": {"name": "Espada de hierro", "kind": "weapon", "value": 10, "icon": Vector2i(8, 8),
		"desc": "Danio 10"},
	"espada_caballero": {"name": "Espada del caballero", "kind": "weapon", "value": 22, "icon": Vector2i(10, 8),
		"desc": "Danio 22"},
	"escudo": {"name": "Escudo de Aldric", "kind": "shield", "value": 0.5, "icon": Vector2i(6, 8),
		"desc": "Recibes la mitad de danio. En la otra mano: clic derecho/F para bloquear"},
	"escudo_madera": {"name": "Escudo de madera", "kind": "shield", "value": 0.8, "icon": Vector2i(5, 8),
		"desc": "-20% danio. En la otra mano: clic derecho/F para bloquear"},
	"bomba": {"name": "Bomba", "kind": "throw", "value": 40, "path": "res://assets/ui/iconos/bomba.png",
		"desc": "Se lanza y explota (danio 40 en area)"},
	"baculo": {"name": "Baculo veloz", "kind": "speed", "value": 1.35, "icon": Vector2i(10, 10),
		"desc": "+35% velocidad. Usalo para lanzar un rayo magico (otra mano: esquiva)"},
	"antorcha": {"name": "Antorcha", "kind": "light", "value": 2.4, "icon": Vector2i(17, 7), "sheet": "rogue",
		"desc": "Ilumina mas lejos. Usala para soltar una llamarada"},
	"excalibur": {"name": "Excalibur", "kind": "weapon", "value": 30, "path": "res://assets/ui/iconos/excalibur.png",
		"desc": "Danio 30. K: Juicio de Avalon (bandidos, campeones y dragon; 5 min)"},
	"pico": {"name": "Pico de minero", "kind": "tool", "value": 0, "icon": Vector2i(9, 9),
		"desc": "Equipalo y golpea las rocas"},
	"pocion": {"name": "Pocion de vida", "kind": "heal", "value": 45, "icon": Vector2i(7, 9),
		"desc": "Q: cura 45"},
	"agua": {"name": "Agua bendita", "kind": "heal", "value": 20, "icon": Vector2i(8, 9), "desc": "Q: cura 20"},
	"carne_asada": {"name": "Carne asada", "kind": "heal", "value": 15, "icon": Vector2i(54, 15),
		"sheet": "rogue", "desc": "Q: cura 15"},
	"carne_cruda": {"name": "Carne cruda", "kind": "material", "value": 0, "icon": Vector2i(56, 12),
		"sheet": "rogue", "desc": "Llevala a la cocinera"},
	"mineral": {"name": "Mineral de hierro", "kind": "material", "value": 0, "icon": Vector2i(54, 21),
		"sheet": "rogue", "desc": "Fundelo en la forja"},
	"lingote": {"name": "Lingote de hierro", "kind": "material", "value": 0, "icon": Vector2i(50, 16),
		"sheet": "rogue", "desc": "Para el herrero"},
	"cascabel": {"name": "Cascabel", "kind": "quest", "value": 0, "icon": Vector2i(44, 11), "sheet": "rogue",
		"desc": "Del bufon Pipo"},
	# --- Desierto
	"odre": {"name": "Odre de agua", "kind": "quest", "value": 0, "icon": Vector2i(54, 12), "sheet": "rogue",
		"desc": "Para la ciudad de las cupulas"},
	"tablilla": {"name": "Tablilla antigua", "kind": "quest", "value": 0, "icon": Vector2i(51, 11), "sheet": "rogue",
		"desc": "Para el sabio del obelisco"},
	"ambar": {"name": "Ambar del desierto", "kind": "quest", "value": 0, "icon": Vector2i(45, 10), "sheet": "rogue",
		"desc": "Para el minero"},
	"elixir": {"name": "Elixir del desierto", "kind": "heal", "value": 70, "icon": Vector2i(9, 9),
		"desc": "Q: cura 70"},
	# --- Amuletos y anillos (se equipan desde la mochila, tecla I)
	"amuleto_oasis": {"name": "Amuleto del oasis", "kind": "amulet", "value": 0, "path": "res://assets/ui/iconos/amuleto_oasis.png", "stats": {"regen": 2.0}, "desc": "Regeneras 2 de vida por segundo"},
	"amuleto_escamas": {"name": "Amuleto de escamas", "kind": "amulet", "value": 0, "path": "res://assets/ui/iconos/amuleto_escamas.png", "stats": {"poison_res": 0.6}, "desc": "-60% danio de veneno"},
	"amuleto_fuego": {"name": "Amuleto de brasas", "kind": "amulet", "value": 0, "path": "res://assets/ui/iconos/amuleto_fuego.png", "stats": {"fire_res": 0.6}, "desc": "-60% danio de fuego"},
	"amuleto_vida": {"name": "Amuleto del faraon", "kind": "amulet", "value": 0, "path": "res://assets/ui/iconos/amuleto_vida.png", "stats": {"hp": 40, "defense": 0.1}, "desc": "+40 vida, -10% danio"},
	"anillo_fuerza": {"name": "Anillo de fuerza", "kind": "ring", "value": 0, "path": "res://assets/ui/iconos/anillo_fuerza.png", "stats": {"damage": 0.3}, "desc": "+30% danio"},
	"anillo_viento": {"name": "Anillo del viento", "kind": "ring", "value": 0, "path": "res://assets/ui/iconos/anillo_viento.png", "stats": {"speed": 0.15}, "desc": "+15% velocidad"},
	# --- Recompensas de los campeones de la mazmorra
	"amuleto_dragon": {"name": "Amuleto de escama de dragon", "kind": "amulet", "value": 0, "path": "res://assets/ui/iconos/amuleto_dragon.png", "stats": {"fire_res": 0.5, "defense": 0.15}, "desc": "-50% fuego, -15% danio"},
	"anillo_vampiro": {"name": "Anillo del nigromante", "kind": "ring", "value": 0, "path": "res://assets/ui/iconos/anillo_vampiro.png", "stats": {"regen": 1.5, "damage": 0.1}, "desc": "Regeneras 1.5/s, +10% danio"},
	"anillo_saqueador": {"name": "Anillo del rey saqueador", "kind": "ring", "value": 0, "path": "res://assets/ui/iconos/anillo_saqueador.png", "stats": {"damage": 0.2, "speed": 0.1}, "desc": "+20% danio, +10% velocidad"},
	"escudo_espectral": {"name": "Escudo espectral", "kind": "shield", "value": 0.6, "icon": Vector2i(6, 8), "tint": Color(0.6, 0.95, 1.4),
		"desc": "-40% danio. En la otra mano: clic derecho/F para bloquear"},}

## Ranuras de equipo de la mochila.
const EQUIP_SLOTS: Dictionary = {"amulet": "Amuleto", "ring": "Anillo"}
const SAVE_PATH: String = "user://partida.save"
const BAG_CELLS: int = 16

## Dificultades: multiplicadores de enemigos, botin, recompensas y costes, y
## el castigo al morir (porcentaje de monedas y niveles que se pierden).
const DIFFICULTIES: Array = [
	{"name": "Facil", "color": Color(0.45, 1, 0.45), "enemy_hp": 0.75, "enemy_dmg": 0.65, "aggro": 0.85,
		"loot": 1.5, "rewards": 1.3, "costs": 0.8, "lose_coins": 0.10, "lose_armor": 0, "lose_weapon": 0,
		"desc": "Enemigos debiles, mas botin.\nAl morir pierdes el 10% de tus monedas."},
	{"name": "Normal", "color": Color(1, 0.9, 0.4), "enemy_hp": 1.15, "enemy_dmg": 1.15, "aggro": 1.0,
		"loot": 1.0, "rewards": 1.0, "costs": 1.0, "lose_coins": 0.25, "lose_armor": 0, "lose_weapon": 0,
		"desc": "La aventura tal como es.\nAl morir pierdes el 25% de tus monedas."},
	{"name": "Dificil", "color": Color(1, 0.55, 0.25), "enemy_hp": 1.5, "enemy_dmg": 1.45, "aggro": 1.2,
		"loot": 0.8, "rewards": 0.85, "costs": 1.25, "lose_coins": 0.40, "lose_armor": 1, "lose_weapon": 0,
		"desc": "Enemigos duros, menos botin, mejoras caras.\nAl morir pierdes el 40% de tus monedas\ny tu armadura baja un nivel."},
	{"name": "Caballero real", "color": Color(1, 0.25, 0.3), "enemy_hp": 2.0, "enemy_dmg": 1.9, "aggro": 1.45,
		"loot": 0.6, "rewards": 0.7, "costs": 1.5, "lose_coins": 1.0, "lose_armor": 1, "lose_weapon": 1,
		"desc": "Solo para leyendas. Enemigos implacables.\nAl morir pierdes TODAS tus monedas\ny bajan un nivel tu armadura y tu espada."},
]

## Espada propia por nivel (la mejora el herrero): nombre, danio, icono, coste.
const WEAPON_LEVELS: Array = [
	{"name": "Espada de hierro", "damage": 10, "icon": Vector2i(8, 8), "lingotes": 0, "monedas": 0},
	{"name": "Sable templado", "damage": 16, "icon": Vector2i(9, 8), "lingotes": 2, "monedas": 0},
	{"name": "Mandoble de acero", "damage": 25, "icon": Vector2i(10, 8), "lingotes": 4, "monedas": 15},
	{"name": "Espada de luz", "damage": 36, "icon": Vector2i(10, 8), "lingotes": 7, "monedas": 35,
		"tint": Color(0.55, 0.85, 1.6)},
]
## Armadura por nivel: reduccion de danio, vida extra, multiplicador de velocidad, coste.
const ARMOR_LEVELS: Array = [
	{"name": "Ropa de cuero", "defense": 0.0, "hp": 0, "speed": 1.0, "lingotes": 0, "monedas": 0},
	{"name": "Malla de hierro", "defense": 0.15, "hp": 25, "speed": 0.95, "lingotes": 3, "monedas": 0},
	{"name": "Armadura de acero", "defense": 0.30, "hp": 50, "speed": 0.9, "lingotes": 5, "monedas": 20},
	{"name": "Armadura dorada", "defense": 0.45, "hp": 90, "speed": 0.86, "lingotes": 9, "monedas": 45},
]

var quest_progress: Dictionary = {}
var collected: Dictionary = {}
var flags: Dictionary = {}
var portal_open: bool = false
## Cada ranura: {"id": String, "count": int} o {} si esta vacia.
var slots: Array = []
var bag: Dictionary = {}
var selected: int = 0
var coins: int = 0
var weapon_level: int = 0
var armor_level: int = 0
## Equipo de la mochila: {"amulet": id, "ring": id}.
var equipped: Dictionary = {}
## Otra mano (escudo, pociones, baculo, antorcha, bombas...): {"id", "count"} o {}.
## Se usa con clic derecho o F; X la intercambia con la ranura seleccionada.
var offhand: Dictionary = {}
## Momento (unix, s) en que Excalibur vuelve a estar lista.
var excalibur_ready_at: float = 0.0
## Ultima hoguera: escena y posicion de reaparicion.
var bonfire_scene: String = ""
var bonfire_pos: Vector2 = Vector2.ZERO
## Al cargar o reaparecer, el jugador sale en la hoguera.
var spawn_at_bonfire: bool = false
## 0 Facil, 1 Normal, 2 Dificil, 3 Caballero real.
var difficulty: int = 1

var _icon_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	new_game()


func new_game(diff: int = -1) -> void:
	if diff >= 0:
		difficulty = clampi(diff, 0, DIFFICULTIES.size() - 1)
	quest_progress = {}
	collected = {}
	flags = {}
	portal_open = false
	bag = {}
	coins = 0
	weapon_level = 0
	armor_level = 0
	equipped = {}
	bonfire_scene = ""
	bonfire_pos = Vector2.ZERO
	spawn_at_bonfire = false
	slots = []
	for i in range(SLOTS):
		slots.append({})
	slots[0] = {"id": "espada_hierro", "count": 1}
	offhand = {"id": "escudo_madera", "count": 1}
	excalibur_ready_at = 0.0
	selected = 0
	_icon_cache.erase("espada_hierro")
	inventory_changed.emit()
	gear_changed.emit()


# ---------------------------------------------------------------- catalogo

func item_info(id: String) -> Dictionary:
	var info: Dictionary = ITEMS.get(id, {})
	if id == "espada_hierro" and not info.is_empty():
		info = info.duplicate()
		var lv: Dictionary = WEAPON_LEVELS[weapon_level]
		info["name"] = lv["name"]
		info["value"] = lv["damage"]
		info["icon"] = lv["icon"]
		info["desc"] = "Danio %d  (nivel %d/3)" % [lv["damage"], weapon_level]
		if lv.has("tint"):
			info["tint"] = lv["tint"]
	return info


## Icono del objeto como AtlasTexture de 16 px.
func icon(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id]
	var info: Dictionary = item_info(id)
	if info.is_empty():
		return null
	if info.has("path"):
		_icon_cache[id] = load(String(info["path"])) as Texture2D
		return _icon_cache[id]
	var t := AtlasTexture.new()
	var c: Vector2i = info["icon"]
	t.atlas = load(ROGUE_SHEET if info.get("sheet", "") == "rogue" else TINY_SHEET) as Texture2D
	t.region = Rect2(c.x * 17, c.y * 17, 16, 16)
	_icon_cache[id] = t
	return t


func _goes_to_bag(id: String) -> bool:
	var k: String = String(ITEMS.get(id, {}).get("kind", ""))
	return k == "material" or k == "quest" or k == "amulet" or k == "ring"


# ---------------------------------------------------------------- inventario

## Anade un objeto. Materiales a la bolsa; consumibles se apilan en la barra.
## Devuelve false si no hay sitio.
func add_item(id: String, count: int = 1) -> bool:
	var info: Dictionary = item_info(id)
	if info.is_empty() or count <= 0:
		return false
	if _goes_to_bag(id):
		bag[id] = int(bag.get(id, 0)) + count
		inventory_changed.emit()
		item_gained.emit(id, count)
		return true
	if is_stackable(id):
		var stacks: Array = slots.duplicate()
		stacks.append(offhand)
		for s in stacks:
			if not s.is_empty() and s["id"] == id:
				s["count"] = int(s["count"]) + count
				inventory_changed.emit()
				item_gained.emit(id, count)
				return true
	for i in range(SLOTS):
		if slots[i].is_empty():
			slots[i] = {"id": id, "count": count}
			inventory_changed.emit()
			item_gained.emit(id, count)
			return true
	# Barra llena: va a la mochila si queda hueco.
	if bag.has(id) or bag_items().size() < BAG_CELLS:
		bag[id] = int(bag.get(id, 0)) + count
		inventory_changed.emit()
		item_gained.emit(id, count)
		return true
	return false


func count_item(id: String) -> int:
	if _goes_to_bag(id):
		return int(bag.get(id, 0))
	var n: int = int(bag.get(id, 0))
	for s in slots:
		if not s.is_empty() and s["id"] == id:
			n += int(s["count"])
	if not offhand.is_empty() and offhand["id"] == id:
		n += int(offhand["count"])
	return n


func remove_item(id: String, count: int = 1) -> void:
	if _goes_to_bag(id):
		bag[id] = maxi(int(bag.get(id, 0)) - count, 0)
		if int(bag[id]) == 0:
			bag.erase(id)
		inventory_changed.emit()
		return
	for i in range(SLOTS):
		var s: Dictionary = slots[i]
		if s.is_empty() or s["id"] != id:
			continue
		var take: int = mini(count, int(s["count"]))
		s["count"] = int(s["count"]) - take
		count -= take
		if int(s["count"]) <= 0:
			slots[i] = {}
		if count <= 0:
			break
	if count > 0 and not offhand.is_empty() and offhand["id"] == id:
		var take2: int = mini(count, int(offhand["count"]))
		offhand["count"] = int(offhand["count"]) - take2
		count -= take2
		if int(offhand["count"]) <= 0:
			offhand = {}
			gear_changed.emit()
	if count > 0 and bag.has(id):
		bag[id] = maxi(int(bag[id]) - count, 0)
		if int(bag[id]) == 0:
			bag.erase(id)
	inventory_changed.emit()


func select(index: int) -> void:
	selected = clampi(index, 0, SLOTS - 1)
	selected_changed.emit(selected)


func selected_item() -> Dictionary:
	var s: Dictionary = slots[selected]
	if s.is_empty():
		return {}
	var info: Dictionary = item_info(s["id"]).duplicate()
	info["id"] = s["id"]
	info["count"] = s["count"]
	return info


## Valor del efecto del objeto equipado de ese tipo, o `default`. El arma y
## las herramientas solo cuentan en la mano principal (ranura seleccionada);
## escudo, baculo y antorcha dan su efecto pasivo en cualquiera de las manos.
func equipped_value(kind: String, default: Variant) -> Variant:
	var it: Dictionary = selected_item()
	var main_ok: bool = not it.is_empty() and it["kind"] == kind
	var off: Dictionary = offhand_item()
	var off_ok: bool = not off.is_empty() and off["kind"] == kind and kind in ["shield", "speed", "light"]
	if main_ok and off_ok:
		match kind:
			"shield": return float(it["value"]) * float(off["value"])
			_: return maxf(float(it["value"]), float(off["value"]))
	if main_ok:
		return it["value"]
	if off_ok:
		return off["value"]
	return default


## Los consumibles y las bombas se apilan.
func is_stackable(id: String) -> bool:
	var k: String = String(ITEMS.get(id, {}).get("kind", ""))
	return k == "heal" or k == "throw"


## Objeto de la otra mano con su informacion ({} si esta vacia).
func offhand_item() -> Dictionary:
	if offhand.is_empty():
		return {}
	var info: Dictionary = item_info(offhand["id"]).duplicate()
	info["id"] = offhand["id"]
	info["count"] = offhand["count"]
	return info


## X: intercambia la ranura seleccionada con la otra mano.
func swap_offhand() -> void:
	var cur: Dictionary = slots[selected]
	slots[selected] = offhand
	offhand = cur
	inventory_changed.emit()
	gear_changed.emit()
	selected_changed.emit(selected)


## Gasta una unidad del objeto de la otra mano.
func consume_offhand() -> void:
	if offhand.is_empty():
		return
	offhand["count"] = int(offhand["count"]) - 1
	if int(offhand["count"]) <= 0:
		offhand = {}
		gear_changed.emit()
	inventory_changed.emit()


## Mochila -> otra mano (lo que hubiera en la otra mano vuelve a la mochila).
func take_to_offhand(id: String) -> bool:
	if _goes_to_bag(id) or int(bag.get(id, 0)) <= 0:
		return false
	var n: int = int(bag[id])
	bag.erase(id)
	if not offhand.is_empty():
		if offhand["id"] == id:
			n += int(offhand["count"])
		else:
			bag[offhand["id"]] = int(bag.get(offhand["id"], 0)) + int(offhand["count"])
	offhand = {"id": id, "count": n}
	inventory_changed.emit()
	gear_changed.emit()
	return true


## Otra mano -> mochila.
func store_offhand() -> bool:
	if offhand.is_empty():
		return false
	bag[offhand["id"]] = int(bag.get(offhand["id"], 0)) + int(offhand["count"])
	offhand = {}
	inventory_changed.emit()
	gear_changed.emit()
	return true


func has_selected(id: String) -> bool:
	var it: Dictionary = selected_item()
	return not it.is_empty() and it["id"] == id


## Usa el objeto seleccionado si es consumible. Devuelve lo curado.
func use_selected() -> int:
	var it: Dictionary = selected_item()
	if it.is_empty() or it["kind"] != "heal":
		return 0
	remove_item(it["id"], 1)
	return int(it["value"])


# ---------------------------------------------------------------- monedas y equipo

func add_coins(amount: int) -> void:
	if amount == 0:
		return
	coins = maxi(coins + amount, 0)
	coins_changed.emit(coins, amount)


func armor() -> Dictionary:
	return ARMOR_LEVELS[armor_level]


## Coste de la siguiente mejora ({} si ya esta al maximo).
func next_weapon_cost() -> Dictionary:
	return {} if weapon_level >= 3 else _scaled_cost(WEAPON_LEVELS[weapon_level + 1])


func next_armor_cost() -> Dictionary:
	return {} if armor_level >= 3 else _scaled_cost(ARMOR_LEVELS[armor_level + 1])


func _scaled_cost(cost: Dictionary) -> Dictionary:
	var c: Dictionary = cost.duplicate()
	var k: float = float(diff()["costs"])
	c["lingotes"] = maxi(1, int(round(float(cost["lingotes"]) * k)))
	c["monedas"] = int(round(float(cost["monedas"]) * k))
	return c


func can_pay(cost: Dictionary) -> bool:
	return not cost.is_empty() and count_item("lingote") >= int(cost["lingotes"]) \
		and coins >= int(cost["monedas"])


func _pay(cost: Dictionary) -> void:
	remove_item("lingote", int(cost["lingotes"]))
	add_coins(-int(cost["monedas"]))


func upgrade_weapon() -> bool:
	var cost: Dictionary = next_weapon_cost()
	if not can_pay(cost):
		return false
	_pay(cost)
	weapon_level += 1
	_icon_cache.erase("espada_hierro")
	inventory_changed.emit()
	gear_changed.emit()
	return true


func upgrade_armor() -> bool:
	var cost: Dictionary = next_armor_cost()
	if not can_pay(cost):
		return false
	_pay(cost)
	armor_level += 1
	gear_changed.emit()
	return true


## Skin del heroe segun armadura y espada. Si en la mano no lleva su espada,
## la skin va sin arma y el objeto de la mano se dibuja aparte.
func hero_skin_path() -> String:
	if has_selected("excalibur"):
		return "res://assets/lpc/skins/heroe_a%d_exc.png" % armor_level
	if not has_selected("espada_hierro"):
		return "res://assets/lpc/skins/heroe_a%d_sin.png" % armor_level
	return "res://assets/lpc/skins/heroe_a%d_w%d.png" % [armor_level, weapon_level]


# ---------------------------------------------------------------- portal

func open_portal() -> void:
	if portal_open:
		return
	portal_open = true
	portal_opened.emit()


# ---------------------------------------------------------------- equipo (mochila)

func is_equippable(id: String) -> bool:
	return EQUIP_SLOTS.has(String(ITEMS.get(id, {}).get("kind", "")))


## Equipa (o quita si ya estaba) un amuleto/anillo que tengas en la mochila.
func toggle_equip(id: String) -> void:
	if not is_equippable(id) or count_item(id) <= 0:
		return
	var slot: String = ITEMS[id]["kind"]
	if equipped.get(slot, "") == id:
		equipped.erase(slot)
	else:
		equipped[slot] = id
	gear_changed.emit()
	inventory_changed.emit()


## Suma de una estadistica de los accesorios equipados
## (damage, speed, defense, hp, regen, fire_res, poison_res).
func stat(name: String) -> float:
	var total: float = 0.0
	for slot in equipped.keys():
		var id: String = equipped[slot]
		total += float(ITEMS.get(id, {}).get("stats", {}).get(name, 0.0))
	return total


func bag_items() -> Array:
	var out: Array = []
	for id in ITEMS.keys():
		if int(bag.get(id, 0)) > 0:
			out.append(id)
	return out


# ---------------------------------------------------------------- hogueras y guardado

func respawn_scene() -> String:
	return bonfire_scene if bonfire_scene != "" else RESPAWN_SCENE


func set_bonfire(scene_path: String, pos: Vector2) -> void:
	bonfire_scene = scene_path
	bonfire_pos = pos
	save_game()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	var data: Dictionary = {
		"version": 1,
		"quest_progress": quest_progress, "collected": collected, "flags": flags,
		"portal_open": portal_open, "slots": slots, "bag": bag, "selected": selected,
		"coins": coins, "weapon_level": weapon_level, "armor_level": armor_level,
		"equipped": equipped, "bonfire_scene": bonfire_scene, "bonfire_pos": bonfire_pos,
		"difficulty": difficulty, "offhand": offhand, "excalibur_ready_at": excalibur_ready_at,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_var(data)
	f.close()


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data: Variant = f.get_var()
	f.close()
	if not (data is Dictionary):
		return false
	new_game()
	# Se modifican los diccionarios en sitio: QuestManager guarda una referencia.
	quest_progress.merge(data.get("quest_progress", {}), true)
	collected = data.get("collected", {})
	flags = data.get("flags", {})
	portal_open = bool(data.get("portal_open", false))
	var loaded_slots: Array = data.get("slots", [])
	for i in range(mini(loaded_slots.size(), SLOTS)):
		slots[i] = loaded_slots[i]
	bag = data.get("bag", {})
	selected = int(data.get("selected", 0))
	coins = int(data.get("coins", 0))
	weapon_level = int(data.get("weapon_level", 0))
	armor_level = int(data.get("armor_level", 0))
	equipped = data.get("equipped", {})
	bonfire_scene = String(data.get("bonfire_scene", ""))
	bonfire_pos = data.get("bonfire_pos", Vector2.ZERO)
	difficulty = int(data.get("difficulty", 1))
	offhand = data.get("offhand", offhand)
	excalibur_ready_at = float(data.get("excalibur_ready_at", 0.0))
	_icon_cache.clear()
	inventory_changed.emit()
	gear_changed.emit()
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

# ---------------------------------------------------------------- dificultad

func diff() -> Dictionary:
	return DIFFICULTIES[difficulty]


## Castigo al morir segun la dificultad. Devuelve el texto que se muestra.
func apply_death_penalty() -> String:
	var d: Dictionary = diff()
	var lines: PackedStringArray = []
	var lost: int = int(ceil(float(coins) * float(d["lose_coins"])))
	if lost > 0:
		add_coins(-lost)
		lines.append("Pierdes %d monedas." % lost)
	if int(d["lose_armor"]) > 0 and armor_level > 0:
		armor_level -= 1
		lines.append("Tu armadura baja a: %s." % ARMOR_LEVELS[armor_level]["name"])
	if int(d["lose_weapon"]) > 0 and weapon_level > 0:
		weapon_level -= 1
		_icon_cache.erase("espada_hierro")
		lines.append("Tu espada baja a: %s." % WEAPON_LEVELS[weapon_level]["name"])
	if not lines.is_empty():
		inventory_changed.emit()
		gear_changed.emit()
	save_game()
	return "\n".join(lines) if not lines.is_empty() else "No has perdido nada."


# ---------------------------------------------------------------- barra <-> mochila, soltar

## Pasa la ranura `index` de la barra a la mochila.
func store_slot(index: int) -> bool:
	var s: Dictionary = slots[index]
	if s.is_empty():
		return false
	bag[s["id"]] = int(bag.get(s["id"], 0)) + int(s["count"])
	slots[index] = {}
	inventory_changed.emit()
	gear_changed.emit()
	return true


## Saca un objeto de la mochila a la barra (todo el monton). Solo objetos de
## barra (armas, herramientas, consumibles...).
func take_to_bar(id: String) -> bool:
	if _goes_to_bag(id) or int(bag.get(id, 0)) <= 0:
		return false
	for i in range(SLOTS):
		if slots[i].is_empty() or slots[i]["id"] == id:
			var n: int = int(bag[id])
			bag.erase(id)
			if slots[i].is_empty():
				slots[i] = {"id": id, "count": n}
			else:
				slots[i]["count"] = int(slots[i]["count"]) + n
			inventory_changed.emit()
			gear_changed.emit()
			return true
	return false


## Quita una unidad de un objeto para soltarla en el suelo. Desequipa el
## accesorio si era el ultimo. Devuelve false si no habia.
func drop_one(id: String, from_bar_index: int = -1) -> bool:
	if from_bar_index >= 0:
		var s: Dictionary = slots[from_bar_index]
		if s.is_empty() or s["id"] != id:
			return false
		s["count"] = int(s["count"]) - 1
		if int(s["count"]) <= 0:
			slots[from_bar_index] = {}
	else:
		if int(bag.get(id, 0)) <= 0:
			return false
		bag[id] = int(bag[id]) - 1
		if int(bag[id]) <= 0:
			bag.erase(id)
			for slot in equipped.keys():
				if equipped[slot] == id:
					equipped.erase(slot)
	inventory_changed.emit()
	gear_changed.emit()
	return true


## Suelta en el mundo un objeto recogible junto a `who`.
func spawn_dropped(id: String, who: Node2D) -> void:
	var scene: Node = who.get_tree().current_scene
	var c: Node2D = (load("res://scenes/collectible.tscn") as PackedScene).instantiate()
	c.set("inventory_item", id)
	c.set("item_id", StringName(id))
	c.set("item_name", String(item_info(id).get("name", id)))
	c.set("pickup_delay", 1.2)
	scene.add_child(c)
	c.global_position = who.global_position + Vector2(randf_range(-26, 26), randf_range(14, 30))

# ---------------------------------------------------------------- Excalibur

func excalibur_cooldown_left() -> float:
	return maxf(excalibur_ready_at - Time.get_unix_time_from_system(), 0.0)


func start_excalibur_cooldown() -> void:
	excalibur_ready_at = Time.get_unix_time_from_system() + 300.0
	save_game()
