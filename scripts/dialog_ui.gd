extends CanvasLayer
## Burbuja de diálogo del asset ADialogueBox (portado a Godot 4).
## Se cierra/avanza con E / Espacio / Enter o clic izquierdo.

signal dialog_closed

@onready var bubble: NinePatchRect = $DialogueBubble as NinePatchRect
@onready var speaker_label: Label = $SpeakerLabel


func _ready() -> void:
	add_to_group("dialog_ui")
	speaker_label.visible = false
	if bubble != null and bubble.has_signal("dialogue_exit"):
		bubble.dialogue_exit.connect(_on_bubble_exit)
	if not get_viewport().size_changed.is_connected(_layout_speaker):
		get_viewport().size_changed.connect(_layout_speaker)
	_layout_speaker()


func is_open() -> bool:
	return bubble != null and bubble.has_method("is_open") and bubble.is_open()


func show_dialog(speaker: String, text: String) -> void:
	if bubble == null:
		return
	speaker_label.text = speaker
	speaker_label.visible = true
	_layout_speaker()
	bubble.call("talk", [text])


func hide_dialog() -> void:
	if bubble != null and bubble.has_method("close"):
		bubble.call("close")


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	var advance := false
	if event is InputEventKey and event.pressed and not event.echo:
		advance = event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true
	if advance:
		if bubble.has_method("advance"):
			bubble.call("advance")
		get_viewport().set_input_as_handled()


func _on_bubble_exit() -> void:
	speaker_label.visible = false
	dialog_closed.emit()


func _layout_speaker() -> void:
	if speaker_label == null:
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var width: float = minf(maxf(viewport_size.x - 24.0, 180.0), 860.0)
	var height: float = minf(maxf(viewport_size.y * 0.25, 104.0), 220.0)
	height = minf(height, maxf(viewport_size.y - 18.0, 72.0))
	var bottom: float = clampf(viewport_size.y * 0.035, 8.0, 24.0)
	speaker_label.anchor_left = 0.5
	speaker_label.anchor_right = 0.5
	speaker_label.anchor_top = 1.0
	speaker_label.anchor_bottom = 1.0
	speaker_label.offset_left = -width * 0.5 + 16.0
	speaker_label.offset_right = width * 0.5 - 16.0
	speaker_label.offset_top = -(height + bottom) + 6.0
	speaker_label.offset_bottom = -(height + bottom) + 30.0
	speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speaker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speaker_label.clip_text = true
