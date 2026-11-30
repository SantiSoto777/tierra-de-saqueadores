extends Sprite2D
## Profundidad: el heroe (y los NPC/enemigos cercanos) se ven DETRAS de
## palmeras, arboles, pozos, estatuas, casas... cuando pasan por encima de su
## base. No toca colisiones ni escenas: usa las siluetas precalculadas por
## tools/build_depth_masks.gd (assets/depth/<Mapa>_color.png y _base.png) y
## el shader depth_occlusion.gdshader.

const MAX_CHARS: int = 16
const RANGE: float = 700.0

var _mat: ShaderMaterial = null
var _player: Node2D = null


static func install(map: Node2D) -> Node2D:
	var name_: String = map.scene_file_path.get_file().get_basename()
	var color_path: String = "res://assets/depth/%s_color.png" % name_
	var base_path: String = "res://assets/depth/%s_base.png" % name_
	if not ResourceLoader.exists(color_path) or not ResourceLoader.exists(base_path):
		return null
	var s := Sprite2D.new()
	s.name = "Profundidad"
	s.set_script(load("res://scripts/depth_layer.gd") as Script)
	map.add_child(s)
	s.call("setup", load(color_path) as Texture2D, load(base_path) as Texture2D)
	return s


func setup(color: Texture2D, base: Texture2D) -> void:
	texture = color
	centered = false
	position = Vector2.ZERO
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 15
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/depth_occlusion.gdshader") as Shader
	_mat.set_shader_parameter("base_tex", base)
	material = _mat


func _process(_delta: float) -> void:
	if _mat == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var arr: Array = []
	if _player != null:
		arr.append(_entry(_player, 1.0))
	var origin: Vector2 = _player.global_position if _player != null else Vector2.ZERO
	for group in ["npc", "enemy"]:
		for n in get_tree().get_nodes_in_group(group):
			if arr.size() >= MAX_CHARS:
				break
			if not (n is Node2D) or not (n as Node2D).visible:
				continue
			if n.get("is_dead") == true:
				continue
			if (n as Node2D).global_position.distance_to(origin) > RANGE:
				continue
			arr.append(_entry(n, (n as Node2D).scale.y))
	var real: int = arr.size()
	while arr.size() < MAX_CHARS:
		arr.append(Vector4.ZERO)
	_mat.set_shader_parameter("chars", arr)
	_mat.set_shader_parameter("count", real)


## Pies, media anchura y altura del personaje (incluye nombre y barra de vida).
func _entry(n: Node2D, k: float) -> Vector4:
	var p: Vector2 = n.global_position
	return Vector4(p.x, p.y, 18.0 * k, 62.0 * k)
