extends Node2D
## Dibuja en las manos del heroe los objetos que lleva:
##   - mano principal: la ranura seleccionada de la barra (si es su espada,
##     ya va pintada en la skin y aqui no se dibuja nada)
##   - otra mano: Partida.offhand (escudo, pocion, baculo, antorcha, bomba...)
## Sigue la direccion y el balanceo de la skin LPC, hace el arco del tajo al
## usar el objeto y levanta el escudo al bloquear.

## Mano derecha / izquierda respecto a los pies, por direccion.
## [posicion, delante del cuerpo]
const MAIN_HAND: Dictionary = {
	"south": [Vector2(-10, -15), true],
	"north": [Vector2(10, -17), false],
	"east": [Vector2(5, -15), true],
	"west": [Vector2(-5, -15), true],
}
const OFF_HAND: Dictionary = {
	"south": [Vector2(10, -15), true],
	"north": [Vector2(-10, -17), false],
	"east": [Vector2(-3, -18), false],
	"west": [Vector2(3, -18), false],
}
## Inclinacion del objeto (grados) segun la direccion.
const TILT: Dictionary = {"south": -20.0, "north": 20.0, "east": 35.0, "west": -35.0}

var skin: Sprite2D = null
var main_sprite: Sprite2D = null
var off_sprite: Sprite2D = null
var blocking: bool = false
var _main_id: String = ""
var _off_id: String = ""
var _swing_t: float = -1.0
var _swing_off: bool = false
var _swing_len: float = 0.3
var _partida: Node = null
## Escudos con capa LPC: se dibujan con el mismo fotograma que el cuerpo.
var _shield_fg: Sprite2D = null
var _shield_bg: Sprite2D = null


func _ready() -> void:
	_partida = get_node_or_null("/root/Partida")
	main_sprite = _make("Principal")
	off_sprite = _make("OtraMano")
	if _partida != null:
		_partida.inventory_changed.connect(refresh)
		_partida.selected_changed.connect(func(_i: int) -> void: refresh())
		_partida.gear_changed.connect(refresh)
	refresh()


func _make(n: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = n
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.offset = Vector2(0, -6)
	s.scale = Vector2(1.15, 1.15)
	add_child(s)
	return s


## Vuelve a leer que hay en cada mano.
func refresh() -> void:
	if _partida == null:
		return
	var it: Dictionary = _partida.call("selected_item")
	_main_id = "" if it.is_empty() or String(it["id"]) in ["espada_hierro", "excalibur"] else String(it["id"])
	_set_excalibur_aura(not it.is_empty() and String(it["id"]) == "excalibur")
	var off: Dictionary = _partida.call("offhand_item")
	_off_id = "" if off.is_empty() else String(off["id"])
	main_sprite.texture = _partida.call("icon", _main_id) if _main_id != "" else null
	main_sprite.modulate = it.get("tint", Color.WHITE) if not it.is_empty() else Color.WHITE
	off_sprite.texture = _partida.call("icon", _off_id) if _off_id != "" else null
	off_sprite.modulate = off.get("tint", Color.WHITE) if not off.is_empty() else Color.WHITE
	_setup_shield_layers()


## Si el objeto de la otra mano tiene capa LPC (escudos), se usa en vez del icono.
func _setup_shield_layers() -> void:
	if _shield_fg == null:
		return
	var fg_path: String = "res://assets/lpc/skins/%s_fg.png" % _off_id
	var bg_path: String = "res://assets/lpc/skins/%s_bg.png" % _off_id
	var has_fg: bool = _off_id != "" and ResourceLoader.exists(fg_path)
	_shield_fg.texture = load(fg_path) as Texture2D if has_fg else null
	_shield_bg.texture = load(bg_path) as Texture2D if has_fg and ResourceLoader.exists(bg_path) else null
	if has_fg:
		off_sprite.texture = null


## Arco del objeto al usarlo (mano principal u otra mano).
func swing(offhand: bool = false, length: float = 0.3) -> void:
	_swing_t = 0.0
	_swing_off = offhand
	_swing_len = length


func _process(delta: float) -> void:
	if skin == null or not is_instance_valid(skin):
		return
	var dir: String = String(skin.get("dir"))
	if not MAIN_HAND.has(dir):
		dir = "south"
	var anim: String = String(skin.get("anim"))
	_sync_shield(dir)
	# Herido o sentado: los iconos de las manos se ocultan (evita que floten).
	var busy: bool = anim == "hurt" or anim == "sit"
	main_sprite.visible = not busy
	off_sprite.visible = not busy
	if busy:
		return
	var bob: float = 0.0
	if anim == "walk" or anim == "run":
		var f: int = int(float(skin.get("_t")) * (16.0 if anim == "run" else 10.0))
		bob = -1.0 if f % 2 == 1 else 0.0
	var swing_k: float = -1.0
	if _swing_t >= 0.0:
		_swing_t += delta
		swing_k = clampf(_swing_t / _swing_len, 0.0, 1.0)
		if _swing_t >= _swing_len:
			_swing_t = -1.0
	_place(main_sprite, MAIN_HAND[dir], dir, bob, swing_k if not _swing_off else -1.0, false)
	_place(off_sprite, OFF_HAND[dir], dir, bob, swing_k if _swing_off else -1.0, blocking)


func _place(s: Sprite2D, spec: Array, dir: String, bob: float, swing_k: float, raised: bool) -> void:
	if s.texture == null:
		s.visible = false
		return
	s.visible = true
	var pos: Vector2 = spec[0]
	var front: bool = spec[1]
	var rot: float = TILT[dir]
	s.flip_h = dir == "west"
	if raised:
		# Escudo en alto delante del cuerpo.
		front = true
		match dir:
			"south": pos = Vector2(0, -12)
			"north": pos = Vector2(0, -22)
			"east": pos = Vector2(10, -18)
			"west": pos = Vector2(-10, -18)
		rot = 0.0
		s.scale = Vector2(1.45, 1.45)
	else:
		s.scale = Vector2(1.15, 1.15)
	if swing_k >= 0.0:
		# Arco de -100 a +70 grados hacia donde mira.
		front = true
		var a: float = lerpf(-100.0, 70.0, ease(swing_k, 0.5))
		var reach: Vector2 = {"south": Vector2(0, 8), "north": Vector2(0, -8), "east": Vector2(8, 0),
			"west": Vector2(-8, 0)}[dir]
		pos += reach * sin(swing_k * PI)
		rot = TILT[dir] + (a if dir != "west" else -a)
	s.position = pos + Vector2(0, bob)
	s.rotation_degrees = rot
	# Delante o detras del cuerpo: cambia de capa (antes o despues de la skin).
	var layer: Node2D = self if front else _back
	if s.get_parent() != layer:
		s.reparent(layer, false)


## Capa de los objetos que van por detras del cuerpo (antes de la skin).
var _back: Node2D = null


func attach(skin_sprite: Sprite2D) -> void:
	skin = skin_sprite
	var p: Node = skin.get_parent()
	_back = Node2D.new()
	_back.name = "ManosDetras"
	p.add_child(_back)
	p.move_child(_back, skin.get_index())
	p.move_child(self, skin.get_index() + 1)
	_shield_bg = Sprite2D.new()
	_shield_bg.name = "EscudoDetras"
	_shield_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_back.add_child(_shield_bg)
	_shield_fg = Sprite2D.new()
	_shield_fg.name = "EscudoDelante"
	_shield_fg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_shield_fg)
	refresh()


## Copia el fotograma del cuerpo a las capas del escudo (delante y detras).
func _sync_shield(dir: String) -> void:
	if _shield_fg == null:
		return
	for s in [_shield_fg, _shield_bg]:
		var sp: Sprite2D = s
		sp.visible = sp.texture != null
		if not sp.visible:
			continue
		sp.region_enabled = true
		sp.region_rect = skin.region_rect
		sp.centered = skin.centered
		sp.offset = skin.offset
		sp.position = skin.position
		sp.scale = skin.scale
		sp.modulate = Color(1.35, 1.35, 1.45) if blocking else Color.WHITE
		# Escudo en alto: un poco adelantado hacia donde mira.
		if blocking:
			sp.position += {"south": Vector2(0, 2), "north": Vector2(0, -3), "east": Vector2(3, 0),
				"west": Vector2(-3, 0)}[dir]

## Con Excalibur en la mano: motas doradas y una luz suave alrededor.
var _aura: Node2D = null


func _set_excalibur_aura(on: bool) -> void:
	if not on:
		if _aura != null:
			_aura.queue_free()
			_aura = null
		return
	if _aura != null or skin == null:
		return
	_aura = Node2D.new()
	_aura.name = "AuraExcalibur"
	skin.get_parent().add_child(_aura)
	var p := CPUParticles2D.new()
	p.amount = 22
	p.lifetime = 1.1
	p.position = Vector2(0, -22)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 16.0
	p.gravity = Vector2(0, -26)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 8.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.95, 0.6, 0.9))
	ramp.set_color(1, Color(1, 0.8, 0.3, 0.0))
	p.color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = add
	_aura.add_child(p)
	var light := PointLight2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	gt.width = 128
	gt.height = 128
	light.texture = gt
	light.color = Color(1, 0.85, 0.45)
	light.energy = 0.55
	light.texture_scale = 1.3
	light.position = Vector2(0, -20)
	_aura.add_child(light)