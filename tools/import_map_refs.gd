extends SceneTree
## Copia las imagenes de referencia de los mapas a assets/maps como PNG y,
## opcionalmente, genera copias con cuadricula para medir coordenadas.
##
## Ejecutar:
##   Godot --headless --path <proyecto> --script res://tools/import_map_refs.gd -- <dir_origen> [<dir_grid>]

const NAMES: Dictionary = {
	"1.webp": "castillo_mapa.png",
	"2.webp": "desierto_mapa.png",
	"3.webp": "exterior_mapa.png",
}


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 1:
		push_error("Uso: -- <dir_origen> [<dir_grid>]")
		quit(1)
		return
	var src_dir: String = args[0]
	var grid_dir: String = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/maps"))
	for src_name in NAMES.keys():
		var img := Image.new()
		var err: int = img.load(src_dir.path_join(src_name))
		if err != OK:
			push_error("No se pudo cargar " + src_name)
			continue
		img.convert(Image.FORMAT_RGBA8)
		var out: String = "res://assets/maps/" + String(NAMES[src_name])
		img.save_png(ProjectSettings.globalize_path(out))
		print(out, " ", img.get_size())
		if grid_dir != "":
			_save_grid(img, grid_dir.path_join("grid_" + String(NAMES[src_name])))
	quit()


func _save_grid(src: Image, path: String) -> void:
	var img: Image = src.duplicate() as Image
	var w: int = img.get_width()
	var h: int = img.get_height()
	for x in range(0, w, 25):
		var c: Color = Color(1, 0, 0, 1) if x % 100 == 0 else Color(0, 1, 1, 0.6)
		for y in range(h):
			if x % 100 == 0 or y % 3 == 0:
				img.set_pixel(x, y, c)
	for y in range(0, h, 25):
		var c2: Color = Color(1, 0, 0, 1) if y % 100 == 0 else Color(0, 1, 1, 0.6)
		for x in range(w):
			if y % 100 == 0 or x % 3 == 0:
				img.set_pixel(x, y, c2)
	img.save_png(path)
