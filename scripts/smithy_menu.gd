extends CanvasLayer
## Menu del herrero (estilo Game-UI): mejorar la espada (3 niveles) y forjar
## armadura (3 niveles). Cada nivel cuesta mas lingotes y monedas. Pausa el
## juego mientras esta abierto.

const UiKit = preload("res://scripts/ui_kit.gd")

var _partida: Node = null
var _panel: NinePatchRect = null
var _info: Label = null
var _weapon_btn: TextureButton = null
var _armor_btn: TextureButton = null
var _weapon_cost: Label = null
var _armor_cost: Label = null
var _close_btn: TextureButton = null


static func open_menu(tree: SceneTree) -> void:
	if tree.root.get_node_or_null("MenuHerrero") != null:
		return
	var m := CanvasLayer.new()
	m.name = "MenuHerrero"
	m.set_script(load("res://scripts/smithy_menu.gd") as Script)
	tree.root.add_child(m)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_partida = get_node_or_null("/root/Partida")
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_panel = UiKit.panel(Vector2(620, 430))
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = Vector2(-310, -200)
	_panel.pivot_offset = Vector2(310, 215)
	add_child(_panel)
	var title: TextureRect = UiKit.title_bar("HERRERIA", Vector2(340, 90), 34, "titles/titleBar3.png")
	title.position = Vector2(140, -44)
	_panel.add_child(title)

	_info = UiKit.label("", 18)
	_info.position = Vector2(30, 58)
	_info.size = Vector2(560, 60)
	_panel.add_child(_info)

	_weapon_btn = UiKit.button("MEJORAR ESPADA", "green", Vector2(270, 70), 22)
	_weapon_btn.position = Vector2(30, 140)
	_weapon_btn.pressed.connect(_on_weapon)
	_panel.add_child(_weapon_btn)
	_weapon_cost = UiKit.label("", 16)
	_weapon_cost.position = Vector2(30, 214)
	_weapon_cost.size = Vector2(270, 70)
	_panel.add_child(_weapon_cost)

	_armor_btn = UiKit.button("FORJAR ARMADURA", "yellow", Vector2(270, 70), 22)
	_armor_btn.position = Vector2(320, 140)
	_armor_btn.pressed.connect(_on_armor)
	_panel.add_child(_armor_btn)
	_armor_cost = UiKit.label("", 16)
	_armor_cost.position = Vector2(320, 214)
	_armor_cost.size = Vector2(270, 70)
	_panel.add_child(_armor_cost)

	var close: TextureButton = UiKit.button("SALIR", "red_small", Vector2(170, 62), 22)
	_close_btn = close
	close.position = Vector2(225, 330)
	close.pressed.connect(_close)
	_panel.add_child(close)

	_refresh()
	_panel.scale = Vector2(0.8, 0.8)
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_panel, "scale", Vector2.ONE, 0.25)
	UiKit.sfx(self, "open")
	if not _weapon_btn.disabled:
		_weapon_btn.grab_focus()
	elif not _armor_btn.disabled:
		_armor_btn.grab_focus()
	else:
		_close_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _cost_text(cost: Dictionary, what: String, extra: String) -> String:
	if cost.is_empty():
		return what + " al maximo (nivel 3)"
	var have: int = int(_partida.call("count_item", "lingote"))
	return "%s\n%s\nCoste: %d lingotes (tienes %d) + %d monedas" % [
		cost["name"], extra, cost["lingotes"], have, cost["monedas"]]


func _refresh() -> void:
	if _partida == null:
		return
	var a: Dictionary = _partida.call("armor")
	var w: Dictionary = _partida.WEAPON_LEVELS[int(_partida.weapon_level)]
	_info.text = "Espada: %s (danio %d, nivel %d/3)\nArmadura: %s (nivel %d/3)   Monedas: %d" % [
		w["name"], w["damage"], _partida.weapon_level, a["name"], _partida.armor_level, _partida.coins]
	var wc: Dictionary = _partida.call("next_weapon_cost")
	var ac: Dictionary = _partida.call("next_armor_cost")
	_weapon_cost.text = _cost_text(wc, "Espada",
		"" if wc.is_empty() else "Danio %d + habilidad %s" % [int(wc["damage"]),
			(load("res://scripts/special_attacks.gd") as Script).call("info", int(_partida.weapon_level) + 1)["name"]])
	_armor_cost.text = _cost_text(ac, "Armadura",
		"" if ac.is_empty() else "-%d%% danio, +%d vida, %d%% velocidad" % [
			int(float(ac["defense"]) * 100), ac["hp"], int(round((float(ac["speed"]) - 1.0) * 100))])
	_weapon_btn.disabled = not _partida.call("can_pay", wc)
	_armor_btn.disabled = not _partida.call("can_pay", ac)
	for b in [_weapon_btn, _armor_btn]:
		var btn: TextureButton = b
		btn.self_modulate = Color(1, 1, 1) if not btn.disabled else Color(0.45, 0.45, 0.5)
		btn.focus_mode = Control.FOCUS_NONE if btn.disabled else Control.FOCUS_ALL
	if _weapon_btn.disabled and _armor_btn.disabled and _close_btn != null:
		_close_btn.grab_focus()


func _on_weapon() -> void:
	if _partida.call("upgrade_weapon"):
		UiKit.sfx(self, "start")
		_flash()
	_refresh()


func _on_armor() -> void:
	if _partida.call("upgrade_armor"):
		UiKit.sfx(self, "start")
		_flash()
	_refresh()


func _flash() -> void:
	var t := create_tween()
	t.tween_property(_panel, "modulate", Color(1.6, 1.4, 0.8), 0.1)
	t.tween_property(_panel, "modulate", Color.WHITE, 0.35)


func _close() -> void:
	UiKit.sfx(self, "back")
	get_tree().paused = false
	queue_free()
