extends SceneTree
## Dibuja iconos de 16x16 para amuletos y anillos en assets/ui/iconos/.
##   Godot --headless --path <proyecto> --script res://tools/make_accessory_icons.gd

const OUT: String = "res://assets/ui/iconos/"
const DARK := Color(0.12, 0.08, 0.06)

const AMULETS: Dictionary = {
	"amuleto_oasis": Color(0.2, 0.75, 0.95),
	"amuleto_escamas": Color(0.35, 0.85, 0.3),
	"amuleto_fuego": Color(1.0, 0.45, 0.12),
	"amuleto_vida": Color(0.95, 0.2, 0.3),
}
const RINGS: Dictionary = {
	"anillo_fuerza": Color(0.9, 0.15, 0.2),
	"anillo_viento": Color(0.6, 0.95, 0.85),
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id in AMULETS.keys():
		_amulet(AMULETS[id]).save_png(ProjectSettings.globalize_path(OUT + id + ".png"))
	for id2 in RINGS.keys():
		_ring(RINGS[id2]).save_png(ProjectSettings.globalize_path(OUT + id2 + ".png"))
	print("iconos listos")
	quit()


func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < 16 and y < 16:
		img.set_pixel(x, y, c)


## Colgante: cadena dorada en V y gema redonda con brillo.
func _amulet(gem: Color) -> Image:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var gold := Color(1, 0.8, 0.25)
	for i in range(6):
		_px(img, 2 + i, 1 + i, gold)
		_px(img, 13 - i, 1 + i, gold)
	for y in range(16):
		for x in range(16):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(8, 10.5))
			if d <= 4.6:
				_px(img, x, y, DARK if d > 3.6 else gem)
			if d <= 3.6 and d > 2.6 and y > 10:
				_px(img, x, y, gem.darkened(0.35))
	_px(img, 7, 9, Color(1, 1, 1))
	_px(img, 6, 10, gem.lightened(0.5))
	_px(img, 7, 6, gold)
	_px(img, 8, 6, gold)
	return img


## Anillo: aro dorado visto en angulo con piedra encima.
func _ring(gem: Color) -> Image:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var gold := Color(1, 0.8, 0.25)
	for y in range(16):
		for x in range(16):
			var v := Vector2((x + 0.5 - 8.0) / 6.0, (y + 0.5 - 10.0) / 4.0)
			var d: float = v.length()
			if d <= 1.0 and d >= 0.62:
				_px(img, x, y, gold.darkened(0.25) if y > 10 else gold)
			elif d > 1.0 and d < 1.18:
				_px(img, x, y, DARK)
	for y2 in range(2, 7):
		for x2 in range(5, 11):
			var d2: float = Vector2(x2 + 0.5, y2 + 0.5).distance_to(Vector2(8, 4.5))
			if d2 <= 3.0:
				_px(img, x2, y2, DARK if d2 > 2.2 else gem)
	_px(img, 7, 3, Color(1, 1, 1))
	return img
