extends SceneTree
## Iconos de 16 px de los objetos nuevos de la mano (bomba).
##   Godot --headless --path <proyecto> --script res://tools/make_hand_icons.gd

func _init() -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var outline := Color(0.12, 0.08, 0.14)
	var body := Color(0.22, 0.22, 0.3)
	var shine := Color(0.55, 0.58, 0.72)
	var c := Vector2(7.5, 9.5)
	for y in range(16):
		for x in range(16):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(c + Vector2(0.5, 0.5))
			if d <= 5.2:
				img.set_pixel(x, y, body)
			elif d <= 6.3:
				img.set_pixel(x, y, outline)
	# Brillo.
	for p in [Vector2i(5, 7), Vector2i(6, 7), Vector2i(5, 8)]:
		img.set_pixel(p.x, p.y, shine)
	# Boquilla y mecha.
	for p in [Vector2i(9, 3), Vector2i(10, 3), Vector2i(9, 4), Vector2i(10, 4)]:
		img.set_pixel(p.x, p.y, outline)
	for p in [Vector2i(11, 2), Vector2i(12, 1)]:
		img.set_pixel(p.x, p.y, Color(0.75, 0.6, 0.4))
	img.set_pixel(13, 0, Color(1, 0.85, 0.2))
	img.set_pixel(13, 1, Color(1, 0.5, 0.1))
	img.set_pixel(12, 0, Color(1, 0.95, 0.6))
	img.save_png(ProjectSettings.globalize_path("res://assets/ui/iconos/bomba.png"))
	print("bomba.png")
	_excalibur()
	_ring("anillo_vampiro", Color(0.85, 0.15, 0.25), Color(0.6, 0.6, 0.65))
	_ring("anillo_saqueador", Color(0.3, 0.9, 0.4), Color(1.0, 0.78, 0.25))
	_amulet("amuleto_dragon", Color(0.95, 0.35, 0.15))


func _ring(file: String, gem: Color, band: Color) -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var ol := Color(0.1, 0.08, 0.14)
	for y in range(16):
		for x in range(16):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(8, 10))
			if d >= 3.2 and d <= 4.6:
				img.set_pixel(x, y, band)
			elif d > 4.6 and d <= 5.6 or d >= 2.3 and d < 3.2:
				img.set_pixel(x, y, ol)
	for y in range(2, 7):
		for x in range(5, 11):
			var d2: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(8, 4.5))
			if d2 <= 2.2:
				img.set_pixel(x, y, gem)
			elif d2 <= 3.0:
				img.set_pixel(x, y, ol)
	img.set_pixel(7, 3, Color(1, 1, 1))
	img.save_png(ProjectSettings.globalize_path("res://assets/ui/iconos/%s.png" % file))
	print(file)


func _amulet(file: String, gem: Color) -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var ol := Color(0.1, 0.08, 0.14)
	var gold := Color(1.0, 0.8, 0.25)
	# Cadena.
	for i in range(7):
		img.set_pixel(2 + i, 1 + i, gold if i % 2 == 0 else ol)
		img.set_pixel(13 - i, 1 + i, gold if i % 2 == 0 else ol)
	# Escama (rombo).
	for y in range(7, 16):
		for x in range(3, 13):
			var d: float = absf(x - 7.5) + absf(y - 11.0) * 1.1
			if d <= 3.6:
				img.set_pixel(x, y, gem if d < 2.6 else gem.darkened(0.35))
			elif d <= 4.6:
				img.set_pixel(x, y, ol)
	img.set_pixel(7, 10, Color(1, 0.95, 0.7))
	img.save_png(ProjectSettings.globalize_path("res://assets/ui/iconos/%s.png" % file))
	print(file)


## Excalibur: hoja plateada brillante, guarda dorada y gema azul (vertical).
func _excalibur() -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var ol := Color(0.1, 0.08, 0.16)
	var steel := Color(0.88, 0.93, 1.0)
	var shine := Color(1, 1, 1)
	var edge := Color(0.6, 0.7, 0.85)
	var gold := Color(1.0, 0.8, 0.25)
	var gold_d := Color(0.75, 0.5, 0.12)
	# Hoja (x 7-8, y 0-10) con contorno.
	for y in range(0, 11):
		img.set_pixel(6, y, ol)
		img.set_pixel(9, y, ol)
		img.set_pixel(7, y, shine if y < 9 else steel)
		img.set_pixel(8, y, edge)
	img.set_pixel(7, 0, ol)
	img.set_pixel(8, 0, ol)
	img.set_pixel(7, 1, steel)
	img.set_pixel(8, 1, steel)
	# Guarda.
	for x in range(3, 13):
		img.set_pixel(x, 10, ol)
		img.set_pixel(x, 12, ol)
		img.set_pixel(x, 11, gold if x != 3 and x != 12 else ol)
	img.set_pixel(7, 11, Color(0.25, 0.55, 1.0))
	img.set_pixel(8, 11, Color(0.5, 0.8, 1.0))
	# Empunadura y pomo.
	for y in range(13, 15):
		img.set_pixel(6, y, ol)
		img.set_pixel(9, y, ol)
		img.set_pixel(7, y, gold_d)
		img.set_pixel(8, y, gold)
	for x in range(6, 10):
		img.set_pixel(x, 15, ol)
	img.set_pixel(7, 15, gold)
	img.set_pixel(8, 15, gold)
	img.save_png(ProjectSettings.globalize_path("res://assets/ui/iconos/excalibur.png"))
	print("excalibur.png")
	quit()
