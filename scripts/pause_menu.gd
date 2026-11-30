extends CanvasLayer
## Autoload "Pausa": ESC durante el juego pausa y muestra un menu con
## Continuar / Opciones / Menu principal / Salir (estilo Game-UI).

const UiKit = preload("res://scripts/ui_kit.gd")
const MENU_SCENE: String = "res://scenes/MenuPrincipal.tscn"

var _root: Control = null
var _main: NinePatchRect = null
var _options: Control = null
var _buttons: Array = []


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	_main = UiKit.panel(Vector2(400, 420))
	_main.set_anchors_preset(Control.PRESET_CENTER)
	_main.position = Vector2(-200, -190)
	_main.pivot_offset = Vector2(200, 210)
	_root.add_child(_main)
	var title: TextureRect = UiKit.title_bar("PAUSA", Vector2(300, 84), 34, "titles/titleBar3.png")
	title.position = Vector2(50, -42)
	_main.add_child(title)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.position = Vector2(80, 70)
	box.size = Vector2(240, 320)
	_main.add_child(box)
	for d in [["CONTINUAR", "green", resume], ["OPCIONES", "yellow", _on_options],
			["MENU", "yellow", _on_menu], ["SALIR", "red", _on_quit]]:
		var b: TextureButton = UiKit.button(String(d[0]), String(d[1]), Vector2(240, 66), 26)
		b.pressed.connect(d[2])
		box.add_child(b)
		_buttons.append(b)

	_options = UiKit.options_panel(_back_from_options)
	_options.set_anchors_preset(Control.PRESET_CENTER)
	_options.position = Vector2(-260, -180)
	_options.visible = false
	_root.add_child(_options)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if (event as InputEventKey).keycode != KEY_ESCAPE:
		return
	var scene: Node = get_tree().current_scene
	if scene == null or scene.scene_file_path == MENU_SCENE:
		return
	get_viewport().set_input_as_handled()
	if not _root.visible:
		open()
	elif _options.visible:
		_back_from_options()
	else:
		resume()


func open() -> void:
	get_tree().paused = true
	_root.visible = true
	_main.visible = true
	_options.visible = false
	UiKit.sfx(self, "open")
	_main.scale = Vector2(0.75, 0.75)
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_main, "scale", Vector2.ONE, 0.25)
	(_buttons[0] as Control).grab_focus()


func resume() -> void:
	UiKit.sfx(self, "back")
	_root.visible = false
	get_tree().paused = false


func _on_options() -> void:
	UiKit.sfx(self, "open")
	_main.visible = false
	_options.visible = true
	var f: Control = _options.get_meta("first_focus", null)
	if f != null:
		f.grab_focus()


func _back_from_options() -> void:
	_options.visible = false
	_main.visible = true
	(_buttons[1] as Control).grab_focus()


func _on_menu() -> void:
	UiKit.sfx(self, "click")
	_root.visible = false
	var a: Node = get_node_or_null("/root/Ajustes")
	if a != null:
		a.call("change_scene", MENU_SCENE)
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file(MENU_SCENE)


func _on_quit() -> void:
	get_tree().quit()
