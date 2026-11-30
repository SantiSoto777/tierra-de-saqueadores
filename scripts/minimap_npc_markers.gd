extends Node2D
## Mantiene un marcador vivo por cada nodo del grupo npc en el SubViewport.

const NPC_VISIBILITY_LAYER: int = 1 << 19
const ROOT_MASK_META: StringName = &"minimap_root_canvas_mask"

@export var marker_scale: float = 0.35
@export var marker_color: Color = Color(0.25, 0.8, 1.0, 1.0)

var _markers: Dictionary = {}
var _icon: Texture2D
var _scan_elapsed: float = 0.0
var _root_viewport: Viewport


func _ready() -> void:
	add_to_group("minimap_npc_markers")
	# MiniMap construye su SubViewport en _ready; deja terminar esa fase antes
	# de pedir setup para no añadir hijos mientras el padre prepara la escena.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var minimap := get_parent()
	if minimap == null:
		return
	if minimap.get("sub_viewport") == null and minimap.has_method("setup"):
		minimap.call("setup")
	var viewport := minimap.get("sub_viewport") as SubViewport
	if viewport == null:
		return
	viewport.canvas_cull_mask |= NPC_VISIBILITY_LAYER
	_root_viewport = get_viewport()
	_hide_npc_layer_from_main_view()
	_icon = _make_marker_texture()
	get_tree().node_added.connect(_on_node_added)
	get_tree().node_removed.connect(_on_node_removed)
	_scan_npcs()


func _exit_tree() -> void:
	if get_tree() != null:
		if get_tree().node_added.is_connected(_on_node_added):
			get_tree().node_added.disconnect(_on_node_added)
		if get_tree().node_removed.is_connected(_on_node_removed):
			get_tree().node_removed.disconnect(_on_node_removed)
	for npc in _markers.keys():
		_remove_marker(npc)
	_restore_npc_layer_from_main_view()


func _hide_npc_layer_from_main_view() -> void:
	if _root_viewport == null:
		return
	if not _root_viewport.has_meta(ROOT_MASK_META):
		_root_viewport.set_meta(ROOT_MASK_META, _root_viewport.canvas_cull_mask)
	_root_viewport.canvas_cull_mask &= ~NPC_VISIBILITY_LAYER


func _restore_npc_layer_from_main_view() -> void:
	if _root_viewport == null:
		return
	for node in get_tree().get_nodes_in_group("minimap_npc_markers"):
		if node != self and is_instance_valid(node) and node.is_inside_tree():
			return
	if _root_viewport.has_meta(ROOT_MASK_META):
		_root_viewport.canvas_cull_mask = int(_root_viewport.get_meta(ROOT_MASK_META))
		_root_viewport.remove_meta(ROOT_MASK_META)


func _make_marker_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.6, Color.WHITE)
	var icon := GradientTexture2D.new()
	icon.gradient = gradient
	icon.fill = GradientTexture2D.FILL_RADIAL
	icon.fill_from = Vector2(0.5, 0.5)
	icon.fill_to = Vector2(1, 0.5)
	icon.width = 64
	icon.height = 64
	return icon


func _on_node_added(node: Node) -> void:
	if node.is_in_group("npc"):
		_register_npc.call_deferred(node)


func _on_node_removed(node: Node) -> void:
	if _markers.has(node):
		_remove_marker(node)


func _scan_npcs() -> void:
	for npc in get_tree().get_nodes_in_group("npc"):
		_register_npc(npc)


func _register_npc(npc: Node) -> void:
	if not is_instance_valid(npc) or not npc.is_inside_tree() or not npc is Node2D:
		return
	if _markers.has(npc):
		return
	var minimap := get_parent()
	if minimap == null:
		return
	var viewport := minimap.get("sub_viewport") as SubViewport
	if viewport == null:
		return
	var dot := Sprite2D.new()
	dot.name = "NPCMarker_%s_%s" % [String(npc.name), npc.get_instance_id()]
	dot.texture = _icon
	dot.modulate = marker_color
	dot.scale = Vector2.ONE * marker_scale
	dot.z_index = 20
	dot.visibility_layer = NPC_VISIBILITY_LAYER
	viewport.add_child(dot)
	dot.global_position = (npc as Node2D).global_position
	_markers[npc] = dot
	if not npc.tree_exiting.is_connected(_on_npc_exiting.bind(npc)):
		npc.tree_exiting.connect(_on_npc_exiting.bind(npc), CONNECT_ONE_SHOT)


func _on_npc_exiting(npc: Node) -> void:
	_remove_marker(npc)


func _remove_marker(npc: Node) -> void:
	if not _markers.has(npc):
		return
	var dot: Sprite2D = _markers[npc] as Sprite2D
	_markers.erase(npc)
	if is_instance_valid(dot):
		dot.queue_free()


func _process(delta: float) -> void:
	_scan_elapsed += delta
	if _scan_elapsed >= 0.5:
		_scan_elapsed = 0.0
		_scan_npcs()
	for npc in _markers.keys():
		if not is_instance_valid(npc) or not is_instance_valid(_markers[npc]):
			_markers.erase(npc)
			continue
		if not npc.is_in_group("npc"):
			_remove_marker(npc)
			continue
		if npc is Node2D:
			(_markers[npc] as Sprite2D).global_position = (npc as Node2D).global_position
