extends SceneTree
## Calcula, a partir de la imagen de cada mapa, la silueta de los objetos que
## salen de una colision (palmeras, obeliscos, pozos, arboles, estatuas...)
## para que el heroe se vea DETRAS de ellos. Solo LEE las escenas (no las
## modifica ni toca las colisiones) y guarda dos imagenes por mapa:
##   assets/depth/<Mapa>_color.png  pixeles del objeto (copia del suelo)
##   assets/depth/<Mapa>_base.png   R,G = y de la base del objeto (16 bits)
## En el juego, depth_layer.gd dibuja esos pixeles encima de un personaje solo
## si sus pies estan por encima (detras) de la base del objeto.
##
## Como se separa el objeto del suelo: se "inunda" el suelo desde las zonas
## libres lejos de las colisiones, avanzando entre pixeles vecinos parecidos;
## los contornos del dibujo frenan la inundacion. Lo que no se inunda y esta
## unido a una base de colision es el objeto.
##
##   Godot --headless --path <proyecto> --script res://tools/build_depth_masks.gd [-- Mapa ...] [-- debug_dir]

const MAPS: Array = ["Exterior", "Desierto", "Castillo"]
const OUT: String = "res://assets/depth/"
## Diferencia maxima de color (suma RGB 0-765) para seguir inundando el suelo.
const EDGE: int = 66
## Altura maxima de un objeto por encima de su base y separacion lateral.
const HMAX: int = 340
const WMAX: int = 140
## Celdas de distancia a una colision para sembrar suelo.
const SEED_DIST: int = 4
## Bloques para la paleta local del suelo y radio de la ventana (en bloques).
const BLOCK: int = 64
const WIN: int = 3
## Un color es suelo si es al menos este por mil de las muestras de la zona.
const GROUND_PERMIL: int = 3
## Mapas con objetos del mismo tono que el suelo (piedra sobre piedra).
const PERMIL_BY_MAP: Dictionary = {"Castillo": 9}
var _permil: int = GROUND_PERMIL
## Mapas donde las bases pequenas (estatuas, faroles) llevan silueta por forma.
const SHAPE_MAPS: Array = ["Castillo"]
var _shape: bool = false

var _debug: String = ""


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var maps: Array = []
	for a in args:
		if a in MAPS:
			maps.append(a)
		elif a.contains("/") or a.contains("\\"):
			_debug = a
	if maps.is_empty():
		maps = MAPS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for m in maps:
		var t0: int = Time.get_ticks_msec()
		_permil = int(PERMIL_BY_MAP.get(m, GROUND_PERMIL))
		_shape = m in SHAPE_MAPS
		_build(m)
		print("%s listo en %.1f s" % [m, (Time.get_ticks_msec() - t0) / 1000.0])
	quit()


func _paint(img: Image, tm: TileMap) -> void:
	var cache: Dictionary = {}
	for layer in range(tm.get_layers_count()):
		for c in tm.get_used_cells(layer):
			var sid: int = tm.get_cell_source_id(layer, c)
			var src: TileSetAtlasSource = tm.tile_set.get_source(sid) as TileSetAtlasSource
			if src == null or src.texture == null:
				continue
			if not cache.has(sid):
				var im: Image = src.texture.get_image()
				if im.is_compressed():
					im.decompress()
				im.convert(Image.FORMAT_RGBA8)
				cache[sid] = im
			var region: Rect2i = src.get_tile_texture_region(tm.get_cell_atlas_coords(layer, c))
			var tl: Vector2 = tm.map_to_local(c) - Vector2(tm.tile_set.tile_size) * 0.5 + tm.position
			img.blend_rect(cache[sid], region, Vector2i(tl.round()))


func _build(map_name: String) -> void:
	var sc: Node = (load("res://scenes/%s.tscn" % map_name) as PackedScene).instantiate()
	var ground: TileMap = sc.get_node("Suelo")
	var col: TileMap = sc.get_node_or_null("Colision")
	if col == null:
		print("%s: sin capa Colision, se omite" % map_name)
		sc.free()
		return
	var W: int = int(sc.get("map_width_tiles")) * int(sc.get("tile_size"))
	var H: int = int(sc.get("map_height_tiles")) * int(sc.get("tile_size"))
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	_paint(img, ground)
	var water: TileMap = sc.get_node_or_null("Agua")
	if water != null:
		_paint(img, water)
	var data: PackedByteArray = img.get_data()

	# Rejilla de colisiones (celdas de cs px) y altura de su tramo vertical.
	var cs: int = col.tile_set.tile_size.x
	var gw: int = ceili(float(W) / cs)
	var gh: int = ceili(float(H) / cs)
	var solid := PackedByteArray()
	solid.resize(gw * gh)
	var off: Vector2i = Vector2i((col.position / cs).round())
	for c in col.get_used_cells(0):
		var g: Vector2i = c + off
		if g.x >= 0 and g.y >= 0 and g.x < gw and g.y < gh:
			solid[g.y * gw + g.x] = 1
	# Fondo (en px) del tramo solido de cada celda.
	var seg_bottom := PackedInt32Array()
	seg_bottom.resize(gw * gh)
	for gx in range(gw):
		var bottom: int = -1
		for gy in range(gh - 1, -1, -1):
			if solid[gy * gw + gx] == 1:
				if bottom < 0:
					bottom = (gy + 1) * cs
				seg_bottom[gy * gw + gx] = bottom
			else:
				bottom = -1
	# Distancia (celdas) a la colision mas cercana.
	var dist := PackedInt32Array()
	dist.resize(gw * gh)
	dist.fill(1 << 20)
	var q := PackedInt32Array()
	for i in range(gw * gh):
		if solid[i] == 1:
			dist[i] = 0
			q.append(i)
	var qi: int = 0
	while qi < q.size():
		var i: int = q[qi]
		qi += 1
		var x: int = i % gw
		var y: int = i / gw
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or ny < 0 or nx >= gw or ny >= gh:
				continue
			var ni: int = ny * gw + nx
			if dist[ni] > dist[i] + 1:
				dist[ni] = dist[i] + 1
				q.append(ni)

	# Paleta del suelo por zonas: histograma de colores (4 bits por canal) de
	# las celdas libres donde no puede haber un objeto encima (sin colision
	# justo debajo en HMAX px) y algo separadas de las colisiones.
	var shadow := PackedByteArray()
	shadow.resize(gw * gh)
	var reach_cells: int = HMAX / cs + 1
	for gx in range(gw):
		var since: int = 1 << 20
		for gy in range(gh - 1, -1, -1):
			if solid[gy * gw + gx] == 1:
				since = 0
			else:
				since += 1
			if since <= reach_cells:
				shadow[gy * gw + gx] = 1
	var bw: int = ceili(float(W) / BLOCK)
	var bh: int = ceili(float(H) / BLOCK)
	var raw := PackedInt32Array()
	raw.resize(bw * bh * 4096)
	var totals := PackedInt32Array()
	totals.resize(bw * bh)
	for gy in range(gh):
		for gx in range(gw):
			var ci0: int = gy * gw + gx
			if solid[ci0] == 1 or shadow[ci0] == 1 or dist[ci0] < 2:
				continue
			for yy in range(gy * cs, mini((gy + 1) * cs, H), 2):
				for xx in range(gx * cs, mini((gx + 1) * cs, W), 2):
					var pp: int = (yy * W + xx) * 4
					var bin: int = ((data[pp] >> 4) << 8) | ((data[pp + 1] >> 4) << 4) | (data[pp + 2] >> 4)
					var bk: int = (yy / BLOCK) * bw + (xx / BLOCK)
					raw[bk * 4096 + bin] += 1
					totals[bk] += 1
	# Paleta global (para zonas sin muestras).
	var glob := PackedInt32Array()
	glob.resize(4096)
	var gtot: int = 0
	for bk3 in range(bw * bh):
		if totals[bk3] == 0:
			continue
		gtot += totals[bk3]
		for bin5 in range(4096):
			glob[bin5] += raw[bk3 * 4096 + bin5]
	# Suma por ventanas (separable) de radio WIN bloques.
	var tmp := PackedInt32Array()
	tmp.resize(bw * bh * 4096)
	var ttmp := PackedInt32Array()
	ttmp.resize(bw * bh)
	for by in range(bh):
		for bx in range(bw):
			var dst: int = (by * bw + bx)
			for k in range(-WIN, WIN + 1):
				var nbx: int = bx + k
				if nbx < 0 or nbx >= bw:
					continue
				var srcb: int = by * bw + nbx
				if totals[srcb] == 0:
					continue
				ttmp[dst] += totals[srcb]
				for bin2 in range(4096):
					var v: int = raw[srcb * 4096 + bin2]
					if v != 0:
						tmp[dst * 4096 + bin2] += v
	raw.fill(0)
	totals.fill(0)
	for by in range(bh):
		for bx in range(bw):
			var dst2: int = (by * bw + bx)
			for k2 in range(-WIN, WIN + 1):
				var nby: int = by + k2
				if nby < 0 or nby >= bh:
					continue
				var srcb2: int = nby * bw + bx
				if ttmp[srcb2] == 0:
					continue
				totals[dst2] += ttmp[srcb2]
				for bin3 in range(4096):
					var v2: int = tmp[srcb2 * 4096 + bin3]
					if v2 != 0:
						raw[dst2 * 4096 + bin3] += v2
	tmp = PackedInt32Array()
	# reached = 1 -> parece suelo de la zona.
	var reached := PackedByteArray()
	reached.resize(W * H)
	for p in range(W * H):
		var x: int = p % W
		var y: int = p / W
		var bk2: int = (y / BLOCK) * bw + (x / BLOCK)
		var tot: int = totals[bk2]
		var pp2: int = p * 4
		var bin4: int = ((data[pp2] >> 4) << 8) | ((data[pp2 + 1] >> 4) << 4) | (data[pp2 + 2] >> 4)
		if tot < 200:
			if glob[bin4] * 1000 >= gtot * _permil:
				reached[p] = 1
		elif raw[bk2 * 4096 + bin4] * 1000 >= tot * _permil:
			reached[p] = 1
	# El agua nunca es un objeto.
	if water != null:
		for wc in water.get_used_cells(0):
			var wtl: Vector2i = Vector2i((water.map_to_local(wc) - Vector2(water.tile_set.tile_size) * 0.5 + water.position).round())
			for wy in range(maxi(wtl.y, 0), mini(wtl.y + water.tile_set.tile_size.y, H)):
				for wx in range(maxi(wtl.x, 0), mini(wtl.x + water.tile_set.tile_size.x, W)):
					reached[wy * W + wx] = 1
	raw = PackedInt32Array()
	# Siluetas unidas a una base de colision.
	var base := PackedInt32Array()
	base.resize(W * H)
	base.fill(-1)
	var sx := PackedInt32Array()
	sx.resize(W * H)
	var oq := PackedInt32Array()
	for gy in range(gh):
		for gx in range(gw):
			var ci: int = gy * gw + gx
			if solid[ci] == 0:
				continue
			var bot: int = seg_bottom[ci]
			for yy in range(gy * cs, mini((gy + 1) * cs, H)):
				for xx in range(gx * cs, mini((gx + 1) * cs, W)):
					var p2: int = yy * W + xx
					if reached[p2] == 0 and base[p2] < 0 and data[p2 * 4 + 3] > 0:
						base[p2] = bot
						sx[p2] = xx
						oq.append(p2)
	var oi: int = 0
	while oi < oq.size():
		var p3: int = oq[oi]
		oi += 1
		var x3: int = p3 % W
		var y3: int = p3 / W
		var b3: int = base[p3]
		var s3: int = sx[p3]
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var nx3: int = x3 + dx
				var ny3: int = y3 + dy
				if nx3 < 0 or ny3 < 0 or nx3 >= W or ny3 >= H:
					continue
				var n3: int = ny3 * W + nx3
				if base[n3] >= 0 or reached[n3] == 1 or data[n3 * 4 + 3] == 0:
					continue
				if ny3 > b3 + 2 or ny3 < b3 - HMAX or absi(nx3 - s3) > WMAX:
					continue
				base[n3] = b3
				sx[n3] = s3
				oq.append(n3)
	sx = PackedInt32Array()
	# Bases pequenas (piedra sobre piedra): silueta aproximada por forma.
	if _shape:
		var seen := PackedByteArray()
		seen.resize(gw * gh)
		for ci5 in range(gw * gh):
			if solid[ci5] == 0 or seen[ci5] == 1:
				continue
			var stack: Array = [ci5]
			seen[ci5] = 1
			var minx: int = 1 << 20
			var maxx: int = -1
			var miny: int = 1 << 20
			var maxy: int = -1
			var n5: int = 0
			while not stack.is_empty():
				var c5: int = stack.pop_back()
				n5 += 1
				var cx5: int = c5 % gw
				var cy5: int = c5 / gw
				minx = mini(minx, cx5)
				maxx = maxi(maxx, cx5)
				miny = mini(miny, cy5)
				maxy = maxi(maxy, cy5)
				for d5 in [1, -1, gw, -gw]:
					var nc: int = c5 + d5
					if nc < 0 or nc >= gw * gh or seen[nc] == 1 or solid[nc] == 0:
						continue
					if (d5 == 1 or d5 == -1) and nc / gw != cy5:
						continue
					seen[nc] = 1
					stack.append(nc)
			var bwpx: int = (maxx - minx + 1) * cs
			var bhpx: int = (maxy - miny + 1) * cs
			if bwpx > 64 or bhpx > 48 or n5 > 12:
				continue
			var bottom5: int = (maxy + 1) * cs
			var cxp: int = (minx * cs + (maxx + 1) * cs) / 2
			var half5: int = maxi(bwpx, 18)
			var top5: int = bottom5 - clampi(int(bwpx * 4.4), 140, 160)
			for yy5 in range(maxi(top5, 0), mini(bottom5, H)):
				for xx5 in range(maxi(cxp - half5, 0), mini(cxp + half5, W)):
					var p5b: int = yy5 * W + xx5
					if base[p5b] < 0:
						base[p5b] = bottom5
	# Salida.
	var out_c := PackedByteArray()
	out_c.resize(W * H * 4)
	var out_b := PackedByteArray()
	out_b.resize(W * H * 4)
	var count: int = 0
	for p4 in range(W * H):
		var bb: int = base[p4]
		if bb < 0:
			continue
		count += 1
		out_c[p4 * 4] = data[p4 * 4]
		out_c[p4 * 4 + 1] = data[p4 * 4 + 1]
		out_c[p4 * 4 + 2] = data[p4 * 4 + 2]
		out_c[p4 * 4 + 3] = 255
		out_b[p4 * 4] = (bb >> 8) & 255
		out_b[p4 * 4 + 1] = bb & 255
		out_b[p4 * 4 + 2] = 255
		out_b[p4 * 4 + 3] = 255
	var ic := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, out_c)
	var ib := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, out_b)
	ic.save_png(ProjectSettings.globalize_path(OUT + map_name + "_color.png"))
	ib.save_png(ProjectSettings.globalize_path(OUT + map_name + "_base.png"))
	print("%s: %dx%d, %d pixeles de objetos" % [map_name, W, H, count])
	if _debug != "":
		# Vista de control: objetos en rojo sobre el mapa.
		var dbg := img.duplicate() as Image
		var dd2: PackedByteArray = dbg.get_data()
		for p5 in range(W * H):
			if base[p5] >= 0:
				dd2[p5 * 4] = mini(255, dd2[p5 * 4] / 2 + 128)
				dd2[p5 * 4 + 1] = dd2[p5 * 4 + 1] / 2
				dd2[p5 * 4 + 2] = dd2[p5 * 4 + 2] / 2
		dbg = Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, dd2)
		dbg.save_png(_debug.path_join(map_name + "_depth_debug.png"))
	sc.free()
