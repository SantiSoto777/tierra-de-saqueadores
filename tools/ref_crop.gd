extends SceneTree
## Herramienta de medicion: recorta una zona de una imagen, la amplia y le
## dibuja una cuadricula (cian cada 25 px, rojo cada 100 px, en px de origen).
##
##   Godot --headless --path <proyecto> --script res://tools/ref_crop.gd -- <img> <x> <y> <w> <h> <escala> <salida.png>


func _init() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var img := Image.new()
	img.load(a[0])
	img.convert(Image.FORMAT_RGBA8)
	var x0: int = int(a[1])
	var y0: int = int(a[2])
	var w: int = int(a[3])
	var h: int = int(a[4])
	var s: int = int(a[5])
	var crop: Image = img.get_region(Rect2i(x0, y0, w, h))
	crop.resize(w * s, h * s, Image.INTERPOLATE_NEAREST)
	for px in range(w):
		var gx: int = x0 + px
		if gx % 25 != 0:
			continue
		var c: Color = Color(1, 0.1, 0.1) if gx % 100 == 0 else Color(0, 1, 1)
		for py in range(h * s):
			if gx % 100 == 0 or py % 4 < 2:
				crop.set_pixel(px * s, py, c)
	for py2 in range(h):
		var gy: int = y0 + py2
		if gy % 25 != 0:
			continue
		var c2: Color = Color(1, 0.1, 0.1) if gy % 100 == 0 else Color(0, 1, 1)
		for px2 in range(w * s):
			if gy % 100 == 0 or px2 % 4 < 2:
				crop.set_pixel(px2, py2 * s, c2)
	crop.save_png(a[6])
	quit()
