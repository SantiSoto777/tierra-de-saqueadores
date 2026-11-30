extends SceneTree
const PC = preload("res://tools/pixel_clean.gd")
const TILE: int = 32
const ATLAS_COLS: int = 64
## Genera, a partir de assets/maps/<mapa>_mapa.png:
##   <mapa>_hd.png    la ilustracion reescalada (Lanczos) a la resolucion del mundo
##   <mapa>_agua.png  mascara de agua (R = agua/rio, G = cascada) en px de origen
##
##   Godot --headless --path <proyecto> --script res://tools/make_map_fx_assets.gd [-- <dir_debug>]
## Despues hay que reimportar (abrir el editor) y ejecutar build_ref_maps.gd.

const MAPS: Array = [
	{
		"name": "castillo", "scale": 2,
		# Agua oscura de la cloaca.
		"water": [[Rect2(50, 1075, 460, 90), "teal"], [Rect2(228, 1035, 75, 45), "teal"]],
		"falls": [],
	},
	{
		"name": "desierto", "scale": 3,
		"water": [[Rect2(680, 280, 115, 70), "blue"], [Rect2(0, 495, 305, 520), "blue"]],
		"falls": [Rect2(155, 690, 35, 110), Rect2(215, 690, 35, 105)],
	},
	{
		"name": "exterior", "scale": 2,
		"water": [[Rect2(1060, 200, 135, 80), "blue"], [Rect2(900, 520, 476, 248), "blue"]],
		"falls": [],
	},
]


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var debug_dir: String = args[0] if args.size() > 0 else ""
	_make_noise("res://shaders/noise_a.png", 11, 0.012)
	_make_noise("res://shaders/noise_b.png", 29, 0.02)
	_make_noise("res://shaders/noise_post.png", 7, 0.03)
	for m in MAPS:
		_process_map(m, debug_dir)
	quit()


## Ruido periodico ya horneado en PNG (evita NoiseTexture2D, que se genera en
## un hilo y puede fallar si la escena se libera mientras tanto).
func _make_noise(path: String, seed: int, freq: float) -> void:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 4
	var img: Image = n.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(ProjectSettings.globalize_path(path))


func _is_water(c: Color, kind: String) -> bool:
	if kind == "teal":
		return c.h >= 0.38 and c.h <= 0.60 and c.s >= 0.15 and c.v >= 0.10 and c.v <= 0.65
	return c.h >= 0.47 and c.h <= 0.66 and c.s >= 0.25 and c.v >= 0.35


func _is_fall(c: Color) -> bool:
	return (c.h >= 0.45 and c.h <= 0.66 and c.v >= 0.55) or (c.s <= 0.25 and c.v >= 0.82)


func _process_map(m: Dictionary, debug_dir: String) -> void:
	var base: String = "res://assets/maps/" + String(m["name"])
	var src := Image.load_from_file(ProjectSettings.globalize_path(base + "_mapa.png"))
	src.convert(Image.FORMAT_RGBA8)
	var w: int = src.get_width()
	var h: int = src.get_height()
	var s: int = int(m["scale"])


	# --- Mascara de agua.
	var mask := Image.create(w, h, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))
	for entry in m["water"]:
		var r: Rect2 = entry[0]
		var kind: String = entry[1]
		for y in range(int(r.position.y), mini(int(r.end.y), h)):
			for x in range(int(r.position.x), mini(int(r.end.x), w)):
				if _is_water(src.get_pixel(x, y), kind):
					var c: Color = mask.get_pixel(x, y)
					c.r = 1.0
					mask.set_pixel(x, y, c)
	for r2 in m["falls"]:
		var rf: Rect2 = r2
		for y2 in range(int(rf.position.y), mini(int(rf.end.y), h)):
			for x2 in range(int(rf.position.x), mini(int(rf.end.x), w)):
				if _is_fall(src.get_pixel(x2, y2)):
					mask.set_pixel(x2, y2, Color(0, 1, 0, 1))
	for entry2 in m["water"]:
		_close(mask, (entry2[0] as Rect2).grow(3))
	mask.save_png(ProjectSettings.globalize_path(base + "_agua.png"))
	_make_tiles(src, mask, s, base)

	if debug_dir != "":
		var dbg: Image = src.duplicate() as Image
		for y3 in range(h):
			for x3 in range(w):
				var mc: Color = mask.get_pixel(x3, y3)
				if mc.r > 0.5:
					dbg.set_pixel(x3, y3, dbg.get_pixel(x3, y3).blend(Color(1, 0, 1, 0.6)))
				elif mc.g > 0.5:
					dbg.set_pixel(x3, y3, dbg.get_pixel(x3, y3).blend(Color(1, 1, 0, 0.7)))
		dbg.save_png(debug_dir.path_join("agua_" + String(m["name"]) + ".png"))


## Cierre morfologico (dilatar + erosionar) del canal R para tapar los huecos
## de brillos y nenufares dentro del agua.
func _close(mask: Image, area: Rect2) -> void:
	var ri: Rect2i = Rect2i(area).intersection(Rect2i(0, 0, mask.get_width(), mask.get_height()))
	var w: int = ri.size.x
	var h: int = ri.size.y
	var r := PackedByteArray()
	r.resize(w * h)
	for y in range(h):
		for x in range(w):
			r[y * w + x] = 1 if mask.get_pixel(ri.position.x + x, ri.position.y + y).r > 0.5 else 0
	var dil: PackedByteArray = _morph(r, w, h, 2, true)
	var clo: PackedByteArray = _morph(dil, w, h, 2, false)
	for y2 in range(h):
		for x2 in range(w):
			if clo[y2 * w + x2] == 1:
				var p := Vector2i(ri.position.x + x2, ri.position.y + y2)
				var c: Color = mask.get_pixelv(p)
				if c.g < 0.5:
					c.r = 1.0
					mask.set_pixelv(p, c)


func _morph(src: PackedByteArray, w: int, h: int, rad: int, dilate: bool) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(w * h)
	for y in range(h):
		for x in range(w):
			var v: int = 0 if dilate else 1
			for dy in range(-rad, rad + 1):
				var yy: int = clampi(y + dy, 0, h - 1)
				for dx in range(-rad, rad + 1):
					var xx: int = clampi(x + dx, 0, w - 1)
					var p: int = src[yy * w + xx]
					if dilate and p == 1:
						v = 1
						break
					if not dilate and p == 0:
						v = 0
						break
				if (dilate and v == 1) or (not dilate and v == 0):
					break
			out[y * w + x] = v
	return out


## Corta la ilustracion (limpiada a pixel art y escalada sin filtrado) en tiles
## de 32 px, elimina los repetidos y guarda:
##   <mapa>_atlas.png  atlas de tiles unicos (64 columnas)
##   <mapa>_tiles.json {w, h, cells: [indice por celda], water: [0/1 por celda]}
func _make_tiles(src: Image, mask: Image, s: int, base: String) -> void:
	var clean: Image = PC.despeckle(PC.quantize(src, 96))
	var w: int = src.get_width() * s
	var h: int = src.get_height() * s
	clean.resize(w, h, Image.INTERPOLATE_NEAREST)
	var tw: int = int(ceil(float(w) / TILE))
	var th: int = int(ceil(float(h) / TILE))
	var canvas := Image.create(tw * TILE, th * TILE, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 1))
	canvas.blit_rect(clean, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var index: Dictionary = {}
	var tiles: Array = []
	var cells := PackedInt32Array()
	var water := PackedByteArray()
	for ty in range(th):
		for tx in range(tw):
			var tile: Image = canvas.get_region(Rect2i(tx * TILE, ty * TILE, TILE, TILE))
			var key: String = tile.get_data().hex_encode().md5_text()
			if not index.has(key):
				index[key] = tiles.size()
				tiles.append(tile)
			cells.append(int(index[key]))
			# Agua si la mitad de la celda es agua en la mascara.
			var wc: int = 0
			for sy in range(4):
				for sx in range(4):
					var px: int = clampi(int((tx * TILE + (sx + 0.5) * 8) / s), 0, mask.get_width() - 1)
					var py: int = clampi(int((ty * TILE + (sy + 0.5) * 8) / s), 0, mask.get_height() - 1)
					var mc: Color = mask.get_pixel(px, py)
					if mc.r > 0.5 or mc.g > 0.5:
						wc += 1
			water.append(1 if wc >= 8 else 0)
	var rows: int = int(ceil(float(tiles.size()) / ATLAS_COLS))
	var atlas := Image.create(ATLAS_COLS * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	for i in range(tiles.size()):
		atlas.blit_rect(tiles[i], Rect2i(0, 0, TILE, TILE),
			Vector2i((i % ATLAS_COLS) * TILE, (i / ATLAS_COLS) * TILE))
	atlas.save_png(ProjectSettings.globalize_path(base + "_atlas.png"))
	var f := FileAccess.open(ProjectSettings.globalize_path(base + "_tiles.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"w": tw, "h": th, "count": tiles.size(),
		"cells": Array(cells), "water": Array(water)}))
	f.close()
	print(base, ": ", tw, "x", th, " celdas, ", tiles.size(), " tiles unicos")