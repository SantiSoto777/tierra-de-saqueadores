extends SceneTree
## Convierte las hojas de animales descargadas (assets/animales) al formato de
## celdas de 128 px que usa scripts/lpc_sprite.gd:
##   filas 0-3 walk (N, W, S, E), 4-7 slash (ataque), 8 hurt (muerte), 9-12 idle.
## Los animales no tienen frame "de pie" al principio del ciclo: lpc_sprite.gd
## usa los recuentos de ANIMAL_FRAMES.
##
## Fuentes y licencias (ver assets/animales/CREDITOS_ANIMALES.txt):
##   lobo      [LPC] Wolf Animation - William.Thompsonj / Redshrike (CC-BY 3.0/4.0, GPL)
##   jabali    LPC Wild Boar - BenCreating, daneeklu, Sharm (CC-BY-SA 3.0, GPL 3.0)
##   rata      [LPC] Rat, Cat and Dog - Tuomo Untinen (Reemax) (CC-BY 3.0, CC-BY-SA 3.0, GPL)
##   escorpion Top down scorpion - Warlock's Gauntlet team (CC-BY 3.0)
##
##   Godot --headless --path <proyecto> --script res://tools/build_animal_skins.gd

const SRC: String = "res://assets/animales/"
const OUT: String = "res://assets/animales/skins/"
const CELL: int = 128
## Los pies del personaje van en y = 90 dentro de la celda (offset -26 en lpc_sprite).
const FEET: int = 92

var _img: Dictionary = {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_lobo()
	_jabali()
	_rata()
	_escorpion()
	_credits()
	quit()


func _src(name: String) -> Image:
	if not _img.has(name):
		var i := Image.load_from_file(ProjectSettings.globalize_path(SRC + name))
		i.convert(Image.FORMAT_RGBA8)
		_img[name] = i
	return _img[name]


func _new_sheet() -> Image:
	return Image.create(9 * CELL, 13 * CELL, false, Image.FORMAT_RGBA8)


## Copia un frame centrado en la celda (col, fila), apoyado sobre FEET.
func _put(sheet: Image, frame: Image, col: int, row: int, scale: int = 1, lift: int = 0) -> void:
	var f: Image = frame
	if scale != 1:
		f = frame.duplicate() as Image
		f.resize(frame.get_width() * scale, frame.get_height() * scale, Image.INTERPOLATE_NEAREST)
	# Recorta al contenido para apoyar los pies en FEET.
	var used: Rect2i = f.get_used_rect()
	if used.size == Vector2i.ZERO:
		return
	var x: int = col * CELL + (CELL - f.get_width()) / 2
	var y: int = row * CELL + FEET - used.end.y - lift
	sheet.blend_rect(f, Rect2i(Vector2i.ZERO, f.get_size()), Vector2i(x, y))


func _frame(name: String, r: Rect2i) -> Image:
	return _src(name).get_region(r)


func _save(sheet: Image, name: String) -> void:
	sheet.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("animal ", name)


## Lobo: arriba/abajo en frames de 32x64 (mitad izquierda), lados en 64x32.
func _lobo() -> void:
	var s := _new_sheet()
	var f: String = "lobo.png"
	for i in range(5):
		# walk
		_put(s, _frame(f, Rect2i(160 + i * 32, 192, 32, 64)), i, 0)
		_put(s, _frame(f, Rect2i(320 + i * 64, 288, 64, 32)), i, 1)
		_put(s, _frame(f, Rect2i(i * 32, 192, 32, 64)), i, 2)
		_put(s, _frame(f, Rect2i(320 + i * 64, 96, 64, 32)), i, 3)
		# mordisco
		_put(s, _frame(f, Rect2i(160 + i * 32, 256, 32, 64)), i, 4)
		_put(s, _frame(f, Rect2i(320 + i * 64, 352, 64, 32)), i, 5)
		_put(s, _frame(f, Rect2i(i * 32, 256, 32, 64)), i, 6)
		_put(s, _frame(f, Rect2i(320 + i * 64, 160, 64, 32)), i, 7)
	for i2 in range(4):
		_put(s, _frame(f, Rect2i(320 + i2 * 64, 0, 64, 32)), i2, 8)
	_idle_from_walk(s)
	_save(s, "lobo")


## Jabali: frames de 64x64, filas arriba, izquierda, abajo, derecha.
func _jabali() -> void:
	var s := _new_sheet()
	for r in range(4):
		for i in range(4):
			_put(s, _frame("jabali/jabali_walk.png", Rect2i(i * 64, r * 64, 64, 64)), i, r)
		for i2 in range(6):
			_put(s, _frame("jabali/jabali_attack.png", Rect2i(i2 * 64, r * 64, 64, 64)), i2, 4 + r)
	for i3 in range(4):
		_put(s, _frame("jabali/jabali_die.png", Rect2i(i3 * 64, 3 * 64, 64, 64)), i3, 8)
	_idle_from_walk(s)
	_save(s, "jabali")


## Rata gigante: frames de 32x32 ampliados x2. Filas: arriba, izquierda, derecha, abajo.
func _rata() -> void:
	var s := _new_sheet()
	var map: Array = [2, 1, 3, 0]  # fila de origen (abajo, izq, der, arriba) -> destino N W S E
	for src_row in range(4):
		var dst: int = map[src_row]
		for i in range(3):
			var fr: Image = _frame("lpccatratdog.png", Rect2i(i * 32, src_row * 32, 32, 32))
			_put(s, fr, i, dst, 2)
			# Ataque: salto hacia delante con el mismo ciclo.
			_put(s, fr, i, 4 + dst, 2, 4 if i == 1 else 0)
	# Muerte: la rata vista de frente, cayendo de lado.
	for i2 in range(3):
		var d: Image = _frame("lpccatratdog.png", Rect2i(i2 * 32, 32, 32, 32))
		d.flip_y()
		_put(s, d if i2 == 2 else _frame("lpccatratdog.png", Rect2i(i2 * 32, 96, 32, 32)), i2, 8, 2)
	_idle_from_walk(s)
	_save(s, "rata")


## Escorpion: vista cenital de una sola orientacion (mirando arriba); se rota
## para las demas direcciones. Frames de 64x64.
func _escorpion() -> void:
	var s := _new_sheet()
	var rot: Array = [0, 3, 2, 1]  # N, W, S, E en cuartos de giro horario
	for d in range(4):
		for i in range(4):
			_put(s, _rotated(_frame("escorpion_move.png", Rect2i(i * 64, 0, 64, 64)), rot[d]), i, d)
		for i2 in range(8):
			_put(s, _rotated(_frame("escorpion_attack.png", Rect2i(i2 * 64, 0, 64, 64)), rot[d]), i2, 4 + d)
	for i3 in range(8):
		_put(s, _frame("escorpion_death.png", Rect2i(i3 * 64, 0, 64, 64)), i3, 8)
	_idle_from_walk(s)
	_save(s, "escorpion")


func _rotated(img: Image, quarters: int) -> Image:
	var out: Image = img.duplicate() as Image
	for q in range(quarters):
		out.rotate_90(CLOCKWISE)
	return out


## idle (filas 9-12) = primer frame de caminar, dos veces.
func _idle_from_walk(s: Image) -> void:
	for d in range(4):
		var f: Image = s.get_region(Rect2i(0, d * CELL, CELL, CELL))
		for i in range(2):
			s.blit_rect(f, Rect2i(0, 0, CELL, CELL), Vector2i(i * CELL, (9 + d) * CELL))


func _credits() -> void:
	var out := FileAccess.open(SRC + "CREDITOS_ANIMALES.txt", FileAccess.WRITE)
	out.store_line("Sprites de animales")
	out.store_line("")
	out.store_line("Lobo: \"[LPC] Wolf Animation\" por William.Thompsonj, arte de Stephen Challener (Redshrike).")
	out.store_line("  https://opengameart.org/content/lpc-wolf-animation  (CC-BY 3.0/4.0, GPL 2.0/3.0, OGA-BY 3.0)")
	out.store_line("Jabali: \"LPC Wild Boar\" por Benjamin K. Smith (BenCreating), Daniel Eddeland (daneeklu) y")
	out.store_line("  Lanea Zimmerman (Sharm). Encargado por Castelonia.")
	out.store_line("  https://opengameart.org/content/lpc-wild-boar  (CC-BY-SA 3.0, GPL 3.0)")
	out.store_line("Rata: \"[LPC] Rat, Cat and Dog\" - Rat/Cat/Dog por Tuomo Untinen (Reemax).")
	out.store_line("  https://opengameart.org/content/lpc-rat-cat-and-dog  (CC-BY 3.0, CC-BY-SA 3.0, GPL 2.0/3.0)")
	out.store_line("Escorpion: \"Top down scorpion, animated\" - Warlock's Gauntlet team (rAum, jackFlower,")
	out.store_line("  DrZoliparia, Neil2D). https://opengameart.org/content/top-down-scorpion-animated  (CC-BY 3.0)")
	out.close()
