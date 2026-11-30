extends SceneTree
## Convierte las capas LPC de escudo (hojas "universales" de 64 px, assets/lpc/shield)
## al formato de las skins del heroe (celdas de 128 px, ver build_lpc_skins.gd):
##   filas 0-3 walk (9), 4-7 slash (6), 8 hurt (6), 9-12 idle (2), 13-16 sit (3)
## Asi el escudo de la otra mano sigue cada fotograma del cuerpo.
## Salida: assets/lpc/skins/escudo_<id>_fg.png (delante) y _bg.png (detras).
##   Godot --headless --path <proyecto> --script res://tools/build_shield_layers.gd

const LPC: String = "res://assets/lpc/"
const OUT: String = "res://assets/lpc/skins/"
const CELL: int = 128
const F: int = 64

## id -> {"fg": [[ruta, tinte]...], "bg": [...]}
const SHIELDS: Dictionary = {
	"escudo_madera": {
		"fg": [["shield/heater/original/wood/fg.png", Color(1, 1, 1)], ["shield/heater/original/trim/fg.png", Color(0.85, 0.8, 0.7)]],
		"bg": [["shield/heater/original/wood/bg.png", Color(1, 1, 1)], ["shield/heater/original/trim/bg.png", Color(0.85, 0.8, 0.7)]],
	},
	"escudo": {"fg": [["shield/kite/male/kite_gray.png", Color(1, 1, 1)]], "bg": []},
	"escudo_espectral": {"fg": [["shield/kite/male/kite_blue_blue.png", Color(0.75, 1.05, 1.35)]], "bg": []},
}

## [fila destino, frames, fila origen en la hoja universal (4 direcciones salvo hurt)]
const MAP: Array = [
	[0, 9, 8, 4],    # walk
	[4, 6, 12, 4],   # slash
	[8, 6, 20, 1],   # hurt
]


func _init() -> void:
	for id in SHIELDS.keys():
		for side in ["fg", "bg"]:
			var layers: Array = SHIELDS[id][side]
			if layers.is_empty():
				continue
			var sheet := Image.create(9 * CELL, 17 * CELL, false, Image.FORMAT_RGBA8)
			for l in layers:
				var src: Image = Image.load_from_file(ProjectSettings.globalize_path(LPC + String(l[0])))
				src.convert(Image.FORMAT_RGBA8)
				_draw(sheet, src, l[1])
			var path: String = OUT + "%s_%s.png" % [id, side]
			sheet.save_png(ProjectSettings.globalize_path(path))
			print(path)
	quit()


func _draw(sheet: Image, src: Image, tint: Color) -> void:
	var off: int = (CELL - F) / 2
	for m in MAP:
		for r in range(int(m[3])):
			for f in range(int(m[1])):
				_blit(sheet, src, tint, Vector2i(f * F, (int(m[2]) + r) * F), Vector2i(f * CELL + off, (int(m[0]) + r) * CELL + off))
	# idle (2 frames) y sit (3 frames): primer frame de caminar.
	for r2 in range(4):
		for f2 in range(2):
			_blit(sheet, src, tint, Vector2i(0, (8 + r2) * F), Vector2i(f2 * CELL + off, (9 + r2) * CELL + off))
		for f3 in range(3):
			_blit(sheet, src, tint, Vector2i(0, (8 + r2) * F), Vector2i(f3 * CELL + off, (13 + r2) * CELL + off))


func _blit(sheet: Image, src: Image, tint: Color, sp: Vector2i, dp: Vector2i) -> void:
	if sp.x + F > src.get_width() or sp.y + F > src.get_height():
		return
	for y in range(F):
		for x in range(F):
			var c: Color = src.get_pixel(sp.x + x, sp.y + y)
			if c.a < 0.02:
				continue
			c = Color(minf(c.r * tint.r, 1.0), minf(c.g * tint.g, 1.0), minf(c.b * tint.b, 1.0), c.a)
			sheet.set_pixel(dp.x + x, dp.y + y, sheet.get_pixel(dp.x + x, dp.y + y).blend(c))
