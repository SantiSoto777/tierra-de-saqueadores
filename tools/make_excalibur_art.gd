extends SceneTree
## Pixel art grande de Excalibur (clavada) y de su roca.
##   assets/ui/excalibur_grande.png (34x84)  assets/ui/roca_excalibur.png (136x88)
##   Godot --headless --path <proyecto> --script res://tools/make_excalibur_art.gd

const OL := Color(0.08, 0.06, 0.12)


func _init() -> void:
	_sword()
	_rock()
	quit()


func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


func _sword() -> void:
	var w: int = 34
	var h: int = 84
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx: int = 17
	var gold := Color(1.0, 0.8, 0.28)
	var gold_l := Color(1.0, 0.95, 0.6)
	var gold_d := Color(0.7, 0.45, 0.12)
	var gem := Color(0.2, 0.45, 1.0)
	var gem_l := Color(0.6, 0.85, 1.0)
	# Pomo (esfera dorada con gema).
	for y in range(0, 9):
		for x in range(cx - 5, cx + 5):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(cx, 4.5))
			if d <= 3.6:
				_px(img, x, y, gold_l if (x < cx - 1 and y < 4) else gold)
			elif d <= 4.6:
				_px(img, x, y, OL)
	_px(img, cx - 1, 4, gem)
	_px(img, cx, 4, gem)
	_px(img, cx - 1, 3, gem_l)
	# Empunadura con vendas.
	for y in range(9, 24):
		for x in range(cx - 3, cx + 3):
			var edge: bool = x == cx - 3 or x == cx + 2
			var band: bool = (y + (x - cx)) % 4 == 0
			_px(img, x, y, OL if edge else (gold_d if band else Color(0.22, 0.2, 0.45)))
	# Guarda alada.
	for y in range(24, 31):
		var span: int = 15 - absi(y - 27) * 2
		for x in range(cx - span, cx + span):
			var t: float = absf(x + 0.5 - cx) / float(span)
			var top: bool = y < 26
			var c: Color = gold_l if top else (gold if y < 29 else gold_d)
			if t > 0.85 and y == 27:
				c = gold_l
			_px(img, x, y, c)
		_px(img, cx - span - 1, y, OL)
		_px(img, cx + span, y, OL)
	for x in range(cx - 13, cx + 13):
		if img.get_pixel(x, 23).a < 0.1:
			_px(img, x, 23, OL)
		if img.get_pixel(x, 31).a < 0.1:
			_px(img, x, 31, OL)
	# Gema central de la guarda.
	for y in range(25, 30):
		for x in range(cx - 3, cx + 3):
			var d2: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(cx, 27.5))
			if d2 <= 2.2:
				_px(img, x, y, gem if d2 > 1.0 else gem_l)
			elif d2 <= 2.9:
				_px(img, x, y, OL)
	# Hoja: plateada con canal central y runas doradas; se estrecha en la punta.
	for y in range(32, h):
		var half: int = 5 if y < h - 10 else maxi(1, 5 - (y - (h - 10)) / 2)
		for x in range(cx - half - 1, cx + half + 1):
			var c2: Color
			if x == cx - half - 1 or x == cx + half:
				c2 = OL
			elif x == cx - half:
				c2 = Color(1, 1, 1)
			elif x == cx + half - 1:
				c2 = Color(0.55, 0.62, 0.78)
			elif x == cx - 1 or x == cx:
				c2 = Color(0.7, 0.82, 1.0)
			else:
				c2 = Color(0.88, 0.92, 1.0) if x < cx else Color(0.76, 0.82, 0.95)
			_px(img, x, y, c2)
		if y > 36 and y < h - 16 and y % 7 == 0:
			_px(img, cx - 1, y, gold)
			_px(img, cx, y + 1, gold)
	img.save_png(ProjectSettings.globalize_path("res://assets/ui/excalibur_grande.png"))
	print("excalibur_grande.png")


func _rock() -> void:
	var w: int = 136
	var h: int = 88
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.09
	var noise2 := FastNoiseLite.new()
	noise2.seed = 21
	noise2.frequency = 0.03
	# Silueta: pena ancha abajo y cumbre irregular.
	var inside := PackedByteArray()
	inside.resize(w * h)
	for y in range(h):
		for x in range(w):
			var nx: float = (x - w * 0.5) / (w * 0.46)
			var ny: float = (y - h * 0.66) / (h * 0.62)
			var r: float = nx * nx + ny * ny * (1.6 if ny < 0 else 0.9)
			if ny < 0:
				r += absf(nx) * absf(ny) * 1.4
			r += noise2.get_noise_2d(x, y) * 0.3
			if r < 1.0 and y < h - 2:
				inside[y * w + x] = 1
	for y in range(h):
		for x in range(w):
			if inside[y * w + x] == 0:
				continue
			var border: bool = false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or inside[q.y * w + q.x] == 0:
					border = true
			if border:
				_px(img, x, y, OL)
				continue
			# Sombreado: luz desde arriba a la izquierda, textura de piedra.
			var light: float = 0.62 - float(y) / h * 0.35 - float(x) / w * 0.12
			light += noise.get_noise_2d(x * 1.0, y * 1.0) * 0.12
			var steps: float = floor(light * 6.0) / 6.0
			var c := Color(0.42, 0.42, 0.48).lerp(Color(0.78, 0.78, 0.84), clampf(steps, 0.0, 1.0))
			# Musgo en la parte de arriba.
			if noise.get_noise_2d(x * 0.7 + 50, y * 0.7) > 0.25 and y < h * 0.55:
				c = Color(0.3, 0.52, 0.26).lerp(Color(0.45, 0.68, 0.3), clampf(light, 0, 1))
			_px(img, x, y, c)
	# Grietas.
	var cracks: Array = [[Vector2(40, 30), Vector2(52, 58)], [Vector2(96, 36), Vector2(84, 66)], [Vector2(66, 50), Vector2(74, 78)]]
	for cr in cracks:
		var a: Vector2 = cr[0]
		var b: Vector2 = cr[1]
		for i in range(30):
			var p: Vector2 = a.lerp(b, i / 29.0) + Vector2(sin(i * 1.7) * 1.5, 0)
			if inside[int(p.y) * w + int(p.x)] == 1:
				_px(img, int(p.x), int(p.y), Color(0.2, 0.2, 0.26))
	# Runas que brillan en la cara frontal.
	var runes: Array = [Vector2i(34, 56), Vector2i(50, 64), Vector2i(68, 66), Vector2i(86, 64), Vector2i(102, 56)]
	for rp in runes:
		for k in range(5):
			_px(img, rp.x + (k % 3) - 1, rp.y + k / 2 - 1, Color(0.5, 0.95, 1.0))
		_px(img, rp.x, rp.y - 2, Color(0.85, 1.0, 1.0))
	# Hendidura donde entra la espada.
	for y in range(6, 18):
		for x in range(64, 72):
			if inside[y * w + x] == 1:
				_px(img, x, y, Color(0.12, 0.1, 0.16))
	img.save_png(ProjectSettings.globalize_path("res://assets/ui/roca_excalibur.png"))
	print("roca_excalibur.png")
