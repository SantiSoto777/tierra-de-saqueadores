extends StaticBody2D
## NPC interactivo. Acércate con el jugador y pulsa E o Enter para hablar.
## Todas sus propiedades son editables en el Inspector.

@export var npc_name: String = "NPC"
@export var quest: Resource = null
@export_multiline var greeting: String = "Hola, viajero."
@export_multiline var active_text: String = "Sigue adelante, la mazmorra es peligrosa."
@export_multiline var completed_text: String = "¡Buen trabajo! La mazmorra está más segura."
@export var sprite_row: int = 0
@export var sprite_scale: float = 1.0
## Skin editable por instancia.
@export var skin_texture: Texture2D = null
## Skin LPC (assets/lpc/skins/*.png). Si se asigna sustituye al sprite Gumdrop.
@export var lpc_skin: Texture2D = null
## Pose LPC: idle, sit (sentado, derrotado), hurt (tendido), dance (bufon), float (misterioso).
@export_enum("idle", "sit", "hurt", "dance", "float") var lpc_pose: String = "idle"
@export_enum("south", "north", "east", "west") var lpc_dir: String = "south"

## Oficio: "" (normal), "smith" (herrero: pico y mejoras) o "cook" (cocinera).
@export var role: String = ""
## Varias misiones a la vez (tablon de contratos): se aceptan todas juntas.
@export var quest_list: Array = []

signal dialog_closed

var _lpc: Node2D = null
var _pose_t: float = 0.0
var _sprite_home: Vector2 = Vector2.ZERO

@onready var interaction_area: Area2D = $InteractionArea
@onready var sprite: Sprite2D = $Sprite2D
@onready var name_label: Label = $NameLabel

var _pending_offer: bool = false
var _dialog: CanvasLayer = null
var _quest_manager: Node = null


func _ready() -> void:
	add_to_group("npc")
	_sprite_home = sprite.position
	if skin_texture != null:
		sprite.texture = skin_texture
	sprite.region_rect = Rect2(float((sprite_row % 8) * 64), float((sprite_row / 8) * 64), 64, 64)
	sprite.scale = Vector2(sprite_scale, sprite_scale)
	if lpc_skin != null:
		sprite.visible = false
		_lpc = Sprite2D.new()
		_lpc.name = "Skin"
		_lpc.set_script(load("res://scripts/lpc_sprite.gd") as Script)
		add_child(_lpc)
		_lpc.call("setup", lpc_skin)
		match lpc_pose:
			"sit":
				_lpc.call("play", "sit", lpc_dir)
			"hurt":
				_lpc.call("play", "hurt", lpc_dir)
				_lpc.set("_t", 10.0)
			"dance":
				_lpc.call("play", "walk", lpc_dir)
			_:
				_lpc.call("play", "idle", lpc_dir)
		name_label.position.y -= 10
	name_label.text = npc_name
	_dialog = get_tree().get_first_node_in_group("dialog_ui")
	_quest_manager = get_tree().get_first_node_in_group("quest_manager")
	if _dialog != null and _dialog.has_signal("dialog_closed"):
		_dialog.dialog_closed.connect(_on_dialog_closed)


func _process(delta: float) -> void:
	_pose_t += delta
	if _lpc == null:
		# Los sprites fijos también respiran y se balancean suavemente.
		sprite.position.y = _sprite_home.y + sin(_pose_t * 1.8 + float(get_instance_id() % 31)) * 1.2
		return
	match lpc_pose:
		"idle":
			_lpc.position.y = sin(_pose_t * 1.8 + float(get_instance_id() % 31)) * 1.0
		"dance":
			# El bufon da saltitos y gira cada poco.
			_lpc.position.y = -absf(sin(_pose_t * 6.0)) * 6.0
			var dirs: Array = ["south", "east", "north", "west"]
			var d: String = dirs[int(_pose_t / 0.9) % 4]
			_lpc.call("play", "walk", d)
		"float":
			_lpc.position.y = -6.0 + sin(_pose_t * 2.0) * 4.0
		"sit":
			# Respiracion cansada.
			_lpc.scale.y = 1.0 + sin(_pose_t * 1.6) * 0.015


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode != KEY_E and event.keycode != KEY_ENTER:
		return
	if _dialog != null and _dialog.has_method("is_open") and _dialog.is_open():
		return
	for area in interaction_area.get_overlapping_areas():
		if area.is_in_group("player_hitbox"):
			interact()
			return


func interact() -> void:
	# El dialogo y el gestor de misiones pueden estar listos despues que el NPC.
	if _dialog == null:
		_dialog = get_tree().get_first_node_in_group("dialog_ui")
		if _dialog != null and _dialog.has_signal("dialog_closed"):
			_dialog.dialog_closed.connect(_on_dialog_closed)
	if _quest_manager == null:
		_quest_manager = get_tree().get_first_node_in_group("quest_manager")
	if _dialog == null:
		return
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_npc_voice", npc_name, lpc_pose)
	if role == "smith":
		_smith()
		return
	if not quest_list.is_empty():
		_contracts()
		return
	if role == "cook" and not _cook_wants_quest():
		_cook()
		return
	if quest == null:
		_dialog.show_dialog(npc_name, greeting)
		return

	var status: String = "not_started"
	if _quest_manager != null:
		status = _quest_manager.get_status(quest.id)

	if _pending_offer:
		_pending_offer = false
		if _quest_manager != null:
			_quest_manager.start_quest(quest.id)
		_dialog.show_dialog(npc_name, "¡Gracias! " + quest.title + "\n" + quest.description)
		return

	match status:
		"not_started":
			_pending_offer = true
			_dialog.show_dialog(npc_name, quest.title + "\n\n" + quest.description + "\n\n[Pulsa E para aceptar]")
		"active":
			var current: int = 0
			if _quest_manager != null:
				current = _quest_manager.get_progress(quest.id)
			_dialog.show_dialog(npc_name, active_text + "\n\n" + quest.title + ": %d/%d" % [current, quest.goal])
		"completed":
			_dialog.show_dialog(npc_name, completed_text + "\n" + quest.reward_text)
		_:
			_dialog.show_dialog(npc_name, greeting)


func _on_dialog_closed() -> void:
	# La oferta permanece hasta que el jugador pulsa E de nuevo para aceptarla.
	# _pending_offer solo se limpia al aceptar la misión en interact().
	pass


# ---------------------------------------------------------------- oficios

## Herrero: la primera vez da el pico y explica; despues abre la herreria.
func _smith() -> void:
	var partida: Node = get_node_or_null("/root/Partida")
	if partida == null:
		return
	if not partida.flags.has("pico"):
		partida.flags["pico"] = true
		if not partida.call("add_item", "pico", 1):
			_dialog.show_dialog(npc_name, "Haz sitio en tu barra y vuelve: tengo un pico para ti.")
			partida.flags.erase("pico")
			return
		_dialog.show_dialog(npc_name, "Toma este pico. Equipalo (teclas 1-6) y golpea las rocas con vetas " +
			"brillantes para sacar mineral de hierro.\nFundelo en la forja (pulsa E junto al fuego) " +
			"y traeme los lingotes: mejorare tu espada o te forjare una armadura.")
		return
	var menu: Script = load("res://scripts/smithy_menu.gd") as Script
	menu.call("open_menu", get_tree())


## La cocinera primero ofrece su mision; con la mision aceptada, cocina.
func _cook_wants_quest() -> bool:
	if quest == null or _quest_manager == null:
		return false
	return _pending_offer or _quest_manager.get_status(quest.id) == "not_started"


## Cocinera: convierte toda la carne cruda en carne asada (+15 vida cada una).
func _cook() -> void:
	var partida: Node = get_node_or_null("/root/Partida")
	if partida == null:
		return
	var raw: int = int(partida.call("count_item", "carne_cruda"))
	if raw <= 0:
		var extra: String = ""
		if quest != null and _quest_manager != null and _quest_manager.get_status(quest.id) == "active":
			extra = "\n\n" + quest.title + ": %d/%d" % [_quest_manager.get_progress(quest.id), quest.goal]
		_dialog.show_dialog(npc_name, "Sin carne no hay guiso. Caza jabalies en el bosque y " +
			"traeme su carne: te la asare para que recuperes fuerzas." + extra)
		return
	partida.call("remove_item", "carne_cruda", raw)
	partida.call("add_item", "carne_asada", raw)
	var ajustes: Node = get_node_or_null("/root/Ajustes")
	if ajustes != null:
		ajustes.call("play_sfx", "start")
	_dialog.show_dialog(npc_name, "Mmm, que bien huele! Aqui tienes %d racion%s de carne asada.\n" % [
		raw, "" if raw == 1 else "es"] + "Cada una te devuelve 15 de vida (pulsa Q con ella equipada).")

# ---------------------------------------------------------------- contratos

## NPC con varias misiones: las ofrece todas, se aceptan juntas con E y
## despues muestra el progreso de cada una.
func _contracts() -> void:
	if _quest_manager == null:
		_dialog.show_dialog(npc_name, greeting)
		return
	var pending: Array = []
	for q in quest_list:
		if q != null and _quest_manager.get_status(q.id) == "not_started":
			pending.append(q)
	if _pending_offer and not pending.is_empty():
		_pending_offer = false
		for q in pending:
			_quest_manager.start_quest(q.id)
		_dialog.show_dialog(npc_name, "Que la luz te guie. Contratos aceptados:\n" + _contract_lines())
		return
	if not pending.is_empty():
		_pending_offer = true
		var titles: PackedStringArray = []
		for q in pending:
			titles.append("- " + q.title)
		_dialog.show_dialog(npc_name, greeting + "\n\n" + "\n".join(titles) + "\n\n[Pulsa E para aceptar los contratos]")
		return
	var done: bool = true
	for q in quest_list:
		if q != null and _quest_manager.get_status(q.id) != "completed":
			done = false
	_dialog.show_dialog(npc_name, (completed_text if done else active_text) + "\n\n" + _contract_lines())


func _contract_lines() -> String:
	var lines: PackedStringArray = []
	for q in quest_list:
		if q == null:
			continue
		var st: String = _quest_manager.get_status(q.id)
		var mark: String = "[hecho]" if st == "completed" else "%d/%d" % [_quest_manager.get_progress(q.id), q.goal]
		lines.append("%s  %s" % [q.title, mark])
	return "\n".join(lines)
