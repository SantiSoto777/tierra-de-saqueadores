@tool
extends SubViewportContainer
class_name MiniMap

var sub_viewport: SubViewport
var border: Line2D
var placeholder: ColorRect
var camera_2d: Camera2D
var marker: Sprite2D
@onready var sub_viewport_container: SubViewportContainer = $"."

@export var zoom: float = 0.5:
	set(value):
		zoom = value
		if camera_2d != null:
			camera_2d.zoom = Vector2(zoom, zoom)

@export var window_size: Vector2i = Vector2i(256, 128):
	set(value):
		window_size = value
		if sub_viewport != null:
			sub_viewport.size = window_size
			if marker != null:
				marker.position = Vector2(window_size) * 0.5
			update_border()

@export var hide_layer2: bool = false
@export var target: Node2D
@export var hide_marker: bool = false
@export var marker_image: Texture2D:
	set(value):
		marker_image = value
		if marker != null and value != null:
			marker.texture = value
@export var marker_scale: Vector2 = Vector2.ONE:
	set(value):
		marker_scale = value
		if marker != null:
			marker.scale = value

@export var border_line_color: Color = Color.BLACK:
	set(value):
		border_line_color = value
		if border != null:
			border.default_color = border_line_color

@export var frame_image: PackedScene:
	set(value):
		frame_image = value
		if frame_image != null and sub_viewport != null:
			_add_frame()

var _saved_player_layers: Dictionary = {}
var _watched_player_nodes: Array[Node] = []


func setup() -> void:
	if sub_viewport != null:
		return

	sub_viewport = SubViewport.new()
	sub_viewport.name = "MapViewport"
	sub_viewport.disable_3d = true
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	# Solo dibuja el mundo normal y los marcadores NPC (capa 20). El jugador se
	# mueve a la capa 2 y queda excluido para que no aparezca duplicado.
	sub_viewport.canvas_cull_mask = 1 | (1 << 19)
	add_child(sub_viewport)
	if Engine.is_editor_hint():
		sub_viewport.owner = get_tree().edited_scene_root

	camera_2d = Camera2D.new()
	camera_2d.name = "MapCamera"
	camera_2d.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	camera_2d.ignore_rotation = true
	camera_2d.position_smoothing_enabled = false
	camera_2d.zoom = Vector2(zoom, zoom)
	sub_viewport.add_child(camera_2d)
	if Engine.is_editor_hint():
		camera_2d.owner = get_tree().edited_scene_root
	camera_2d.enabled = true

	marker = Sprite2D.new()
	marker.name = "CurrentPlayerMarker"
	marker.texture = _make_player_marker_texture()
	marker.scale = Vector2.ONE
	marker.z_index = 100
	marker.visible = not hide_marker
	add_child(marker)
	if Engine.is_editor_hint():
		marker.owner = get_tree().edited_scene_root

	border = Line2D.new()
	border.name = "Border"
	border.width = 2.0
	border.default_color = border_line_color
	add_child(border)
	if Engine.is_editor_hint():
		border.owner = get_tree().edited_scene_root

	placeholder = ColorRect.new()
	placeholder.name = "Placeholder"
	placeholder.hide()
	add_child(placeholder)
	if Engine.is_editor_hint():
		placeholder.owner = get_tree().edited_scene_root


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		setup()


func _ready() -> void:
	setup()
	# Las escenas usan un marco fijo de 256 x 160; conserva el tamaño exportado
	# del SubViewport sin que el contenedor lo redimensione automáticamente.
	stretch = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_viewport.size = window_size
	sub_viewport.world_2d = get_tree().root.world_2d
	marker.position = Vector2(window_size) * 0.5
	marker.visible = not hide_marker
	# Las escenas antiguas enlazan un frame de Ninja_P6. Se conserva la
	# propiedad exportada por compatibilidad, pero el centro siempre muestra
	# el indicador genérico del jugador actual.
	marker.texture = _make_player_marker_texture()
	marker.scale = Vector2.ONE
	_update_border()
	if frame_image != null:
		_add_frame()
	if target != null:
		_apply_player_layer_recursive(target)
		if not target.tree_exiting.is_connected(_restore_player_layers):
			target.tree_exiting.connect(_restore_player_layers, CONNECT_ONE_SHOT)
	if not tree_exiting.is_connected(_restore_player_layers):
		tree_exiting.connect(_restore_player_layers, CONNECT_ONE_SHOT)


func _add_frame() -> void:
	if frame_image == null or sub_viewport == null:
		return
	for child in get_children():
		if child.name == "MapFrame":
			child.queue_free()
	var frame: Node = frame_image.instantiate()
	frame.name = "MapFrame"
	if frame is NinePatchRect:
		(frame as NinePatchRect).custom_minimum_size = Vector2(window_size)
		(frame as NinePatchRect).size = Vector2(window_size)
		(frame as NinePatchRect).mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	if Engine.is_editor_hint():
		frame.owner = get_tree().edited_scene_root


func _make_player_marker_texture() -> Texture2D:
	var image := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	var center := Vector2(11.5, 11.5)
	for y in range(24):
		for x in range(24):
			var distance := Vector2(x, y).distance_to(center)
			if distance <= 9.5:
				image.set_pixel(x, y, Color(0.18, 0.12, 0.05, 1.0))
			if distance <= 7.0:
				image.set_pixel(x, y, Color(1.0, 0.78, 0.25, 1.0))
			if distance <= 6.0:
				image.set_pixel(x, y, Color(0.98, 0.91, 0.63, 1.0))
	return ImageTexture.create_from_image(image)


func _apply_player_layer_recursive(node: Node) -> void:
	if node is CanvasItem:
		var item := node as CanvasItem
		if not _saved_player_layers.has(item):
			_saved_player_layers[item] = item.visibility_layer
		item.visibility_layer = 1 << 1
	if not _watched_player_nodes.has(node):
		_watched_player_nodes.append(node)
		if not node.child_entered_tree.is_connected(_on_player_child_entered_tree):
			node.child_entered_tree.connect(_on_player_child_entered_tree)
	for child in node.get_children():
		_apply_player_layer_recursive(child)


func _on_player_child_entered_tree(child: Node) -> void:
	_apply_player_layer_recursive(child)


func _restore_player_layers() -> void:
	for item in _saved_player_layers.keys():
		if is_instance_valid(item):
			(item as CanvasItem).visibility_layer = int(_saved_player_layers[item])
	for node in _watched_player_nodes:
		if is_instance_valid(node) and node.child_entered_tree.is_connected(_on_player_child_entered_tree):
			node.child_entered_tree.disconnect(_on_player_child_entered_tree)
	_saved_player_layers.clear()
	_watched_player_nodes.clear()


func _update_border() -> void:
	if border == null:
		return
	border.clear_points()
	border.add_point(Vector2(2.5, 2.5))
	border.add_point(Vector2(window_size.x - 2.5, 2.5))
	border.add_point(Vector2(window_size.x - 2.5, window_size.y - 2.5))
	border.add_point(Vector2(2.5, window_size.y - 2.5))
	border.add_point(Vector2(2.5, 2.5))


func update_border() -> void:
	_update_border()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
	if not is_instance_valid(target) or not is_instance_valid(camera_2d):
		return
	if target.is_inside_tree():
		camera_2d.global_position = target.global_position
