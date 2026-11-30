extends Control
## Guia de misiones: si pasas un rato sin avanzar (o pulsas H) aparece un
## cuadro con la pista de la mision activa y una flecha en pantalla que apunta
## al objetivo mas cercano (enemigo, objeto, roca o personaje).

const UiKit = preload("res://scripts/ui_kit.gd")
const IDLE_SECONDS: float = 30.0
const SHOW_SECONDS: float = 12.0
const DIRS: Array = ["este", "sureste", "sur", "suroeste", "oeste", "noroeste", "norte", "noreste"]

var _qm: Node = null
var _idle: float = 0.0
var _shown: float = 0.0
var _box: NinePatchRect = null
var _title: Label = null
var _text: Label = null
var _arrow: Polygon2D = null
var _target: Node2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box = NinePatchRect.new()
	_box.texture = load(UiKit.UI + "sign in window/window.png") as Texture2D
	for m in ["patch_margin_left", "patch_margin_right", "patch_margin_top", "patch_margin_bottom"]:
		_box.set(m, 20)
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.offset_left = -250
	_box.offset_right = 250
	_box.offset_top = 70
	_box.offset_bottom = 70 + 150
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var tag: TextureRect = UiKit.title_bar("PISTA", Vector2(150, 38), 17, "titles/titleBar3.png")
	tag.position = Vector2(175, -16)
	_box.add_child(tag)
	_title = UiKit.label("", 16, Color(1, 0.88, 0.45), 4)
	_title.position = Vector2(20, 24)
	_title.size = Vector2(460, 22)
	_box.add_child(_title)
	_text = UiKit.label("", 13, Color.WHITE, 4)
	_text.position = Vector2(20, 46)
	_text.size = Vector2(460, 96)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_text)
	_box.visible = false
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(22, 0), Vector2(-10, -13), Vector2(-4, 0), Vector2(-10, 13)])
	_arrow.color = Color(1, 0.85, 0.3, 0.95)
	_arrow.visible = false
	add_child(_arrow)
	call_deferred("_connect")


func _connect() -> void:
	_qm = get_tree().get_first_node_in_group("quest_manager")
	if _qm != null:
		_qm.quest_started.connect(func(_q: StringName) -> void: _reset())
		_qm.quest_progress.connect(func(_q: StringName, _c: int, _t: int) -> void: _reset())
		_qm.quest_completed.connect(func(_q: StringName) -> void: _reset())


func _reset() -> void:
	_idle = 0.0
	_hide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		if _box.visible:
			_hide()
		else:
			show_hint()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _box.visible:
		_shown += delta
		_update_arrow()
		if _shown >= SHOW_SECONDS:
			_hide()
		return
	_idle += delta
	if _idle >= IDLE_SECONDS:
		show_hint()


func _hide() -> void:
	_box.visible = false
	_arrow.visible = false
	_target = null


## Muestra la pista de la mision activa (o a quien pedirle una mision).
func show_hint() -> bool:
	_idle = 0.0
	_shown = 0.0
	if _qm == null:
		_qm = get_tree().get_first_node_in_group("quest_manager")
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if _qm == null or player == null:
		return false
	var quest: Resource = null
	for q in _qm.quests:
		if q != null and _qm.get_status(q.id) == "active":
			quest = q
			break
	var title: String = ""
	var text: String = ""
	_target = null
	if quest != null:
		title = "%s  (%d/%d)" % [quest.title, _qm.get_progress(quest.id), quest.goal]
		text = String(quest.get("hint")) if String(quest.get("hint")) != "" else String(quest.description)
		_target = _nearest_target(quest, player.global_position)
	else:
		var giver: Node2D = _nearest_giver(player.global_position)
		if giver == null:
			return false
		title = "Nueva mision disponible"
		text = "%s tiene un encargo para ti. Acercate y pulsa E." % giver.get("npc_name")
		_target = giver
	if _target != null:
		var v: Vector2 = _target.global_position - player.global_position
		var idx: int = int(round(v.angle() / (PI / 4.0))) % 8
		if idx < 0:
			idx += 8
		text += "\nObjetivo mas cercano: al %s, a unos %d pasos." % [DIRS[idx], int(v.length() / 32.0)]
	_title.text = title
	_text.text = text
	_box.visible = true
	_box.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_box, "modulate:a", 1.0, 0.25)
	_arrow.visible = _target != null
	return true


func _nearest_target(quest: Resource, from: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	var target_id: String = String(quest.target_enemy_id)
	var candidates: Array = []
	if quest.quest_type == &"kill":
		for e in get_tree().get_nodes_in_group("enemy"):
			if String(e.get("enemy_id")) == target_id and not bool(e.get("is_dead")):
				candidates.append(e)
	else:
		for c in get_tree().get_nodes_in_group("collectible"):
			if String(c.get("item_id")) == target_id or String(c.get("inventory_item")) == target_id:
				if not bool(c.get("_collected")):
					candidates.append(c)
		for r in get_tree().get_nodes_in_group("mine_rock"):
			if String(r.get("ore_item")) == target_id and not bool(r.get("_depleted")):
				candidates.append(r)
	for n in candidates:
		var d: float = (n as Node2D).global_position.distance_to(from)
		if d < best_d:
			best_d = d
			best = n
	return best


func _nearest_giver(from: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for npc in get_tree().get_nodes_in_group("npc"):
		var q: Resource = npc.get("quest")
		if q == null or _qm.get_status(q.id) != "not_started":
			continue
		var d: float = (npc as Node2D).global_position.distance_to(from)
		if d < best_d:
			best_d = d
			best = npc
	return best


## Flecha en pantalla alrededor del jugador apuntando al objetivo.
func _update_arrow() -> void:
	if _target == null or not is_instance_valid(_target):
		_arrow.visible = false
		return
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var v: Vector2 = _target.global_position - player.global_position
	if v.length() < 60.0:
		_arrow.visible = false
		return
	_arrow.visible = true
	var screen_center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	_arrow.position = screen_center + v.normalized() * 90.0
	_arrow.rotation = v.angle()
	_arrow.scale = Vector2.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() / 150.0))
