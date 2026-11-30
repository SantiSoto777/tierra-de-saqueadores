extends SceneTree
## Imagen de control: celdas de colision (rojo) sobre el suelo de un mapa,
## recortada. Solo lee la escena.
##   Godot --headless --path <proyecto> --script res://tools/dump_collision.gd -- <png_salida> <Mapa> x y w h

func _init() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var sc: Node = (load("res://scenes/%s.tscn" % a[1]) as PackedScene).instantiate()
	var rect := Rect2i(int(a[2]), int(a[3]), int(a[4]), int(a[5]))
	var img := Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
	var ground: TileMap = sc.get_node("Suelo")
	for c in ground.get_used_cells(0):
		var src: TileSetAtlasSource = ground.tile_set.get_source(ground.get_cell_source_id(0, c)) as TileSetAtlasSource
		var tl: Vector2i = Vector2i((ground.map_to_local(c) - Vector2(ground.tile_set.tile_size) * 0.5).round()) - rect.position
		if tl.x < -64 or tl.y < -64 or tl.x > rect.size.x or tl.y > rect.size.y:
			continue
		var im: Image = src.texture.get_image()
		im.convert(Image.FORMAT_RGBA8)
		img.blend_rect(im, src.get_tile_texture_region(ground.get_cell_atlas_coords(0, c)), tl)
	var col: TileMap = sc.get_node("Colision")
	var cs: int = col.tile_set.tile_size.x
	for c in col.get_used_cells(0):
		var tl2: Vector2i = c * cs - rect.position
		for y in range(cs):
			for x in range(cs):
				var p := tl2 + Vector2i(x, y)
				if p.x >= 0 and p.y >= 0 and p.x < rect.size.x and p.y < rect.size.y:
					var o: Color = img.get_pixelv(p)
					img.set_pixelv(p, o.lerp(Color(1, 0, 0), 0.35 if (x > 0 and y > 0) else 0.8))
	img.save_png(a[0])
	sc.free()
	quit()
