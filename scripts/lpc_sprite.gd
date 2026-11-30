extends Sprite2D
## Sprite animado para las skins LPC compuestas por tools/build_lpc_skins.gd
## (celdas de 128 px). Animaciones: walk, run, slash, hurt, idle, sit.
## Direcciones: north, west, south, east.

signal finished(anim: String)

const CELL: int = 128
## [fila base, frames, fps, bucle, filas por direccion]
const ANIMS: Dictionary = {
	"walk": [0, 8, 10.0, true, 4],
	"run": [0, 8, 16.0, true, 4],
	"slash": [4, 6, 18.0, false, 4],
	"hurt": [8, 6, 10.0, false, 1],
	"idle": [9, 2, 2.5, true, 4],
	"sit": [13, 1, 1.0, true, 4],
}
const DIRS: Dictionary = {"north": 0, "west": 1, "south": 2, "east": 3}

## Animales (assets/animales/skins): frames por animacion y sin frame "de pie".
const ANIMAL_FRAMES: Dictionary = {
	"lobo": {"walk": 5, "run": 5, "slash": 5, "hurt": 4},
	"jabali": {"walk": 4, "run": 4, "slash": 6, "hurt": 4},
	"rata": {"walk": 3, "run": 3, "slash": 3, "hurt": 3},
	"escorpion": {"walk": 4, "run": 4, "slash": 8, "hurt": 8},
}

var anim: String = "idle"
var _counts: Dictionary = {}
var _walk_offset: int = 1
var dir: String = "south"
var _t: float = 0.0
var _done: bool = false


func setup(sheet: Texture2D) -> void:
	texture = sheet
	_counts = {}
	_walk_offset = 1
	if sheet != null and sheet.resource_path.contains("/animales/"):
		_counts = ANIMAL_FRAMES.get(sheet.resource_path.get_file().get_basename(), {})
		_walk_offset = 0
	region_enabled = true
	centered = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Los pies del personaje quedan en el origen del nodo.
	offset = Vector2(0, -26)
	_apply()


func play(a: String, d: String = "") -> void:
	if d != "":
		dir = d
	if a == anim and not _done and ANIMS[a][3]:
		_apply()
		return
	anim = a
	_t = 0.0
	_done = false
	_apply()


func duration(a: String) -> float:
	return float(_frames(a)) / float(ANIMS[a][2])


func _frames(a: String) -> int:
	return int(_counts.get(a, ANIMS[a][1]))


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var spec: Array = ANIMS[anim]
	var n: int = _frames(anim)
	if not spec[3] and _t * float(spec[2]) >= float(n):
		_done = true
		_t = (float(n) - 0.5) / float(spec[2])
		_apply()
		finished.emit(anim)
		return
	_apply()


func _apply() -> void:
	var spec: Array = ANIMS[anim]
	var n: int = _frames(anim)
	var frame: int = int(_t * float(spec[2]))
	if spec[3]:
		frame = frame % n
	else:
		frame = mini(frame, n - 1)
	# Caminar (LPC): los frames 1-8 son el ciclo (el 0 es de pie).
	if anim == "walk" or anim == "run":
		frame += _walk_offset
	var row: int = int(spec[0])
	if int(spec[4]) == 4:
		row += int(DIRS.get(dir, 2))
	region_rect = Rect2(frame * CELL, row * CELL, CELL, CELL)
