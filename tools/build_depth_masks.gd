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
## Como se separa el objeto del suelo: la ilustracion solo usa ~96 colores, asi
## que se construye una paleta global del suelo muestreando las zonas donde no
## puede haber un objeto encima; un color de esa paleta es suelo en todo el
## mapa (incluye caminos, hierba y sombras). El agua se excluye con su mascara.
## Lo que no es suelo y esta unido a una base de colision es el objeto. Al final
## se rellenan los huecos pequenos de las copas para que el heroe quede tapado.
##
##   Godot --headless --path <proyecto> --script res://tools/build_depth_masks.gd [-- Mapa ...] [-- debug_dir]

const MAPS: Array = ["Exterior", "Desierto", "Castillo"]
const OUT: String = "res://assets/depth/"
## Altura maxima de un objeto por encima de su base y separacion lateral.
const HMAX: int = 460
const WMAX: int = 240
## Hueco maximo (area y lado) que se rellena dentro de una silueta.
const HOLE_AREA: int = 4096
const HOLE_SIDE: int = 110
## Un color es suelo si es al menos este por mil de las muestras del mapa.
const GROUND_PERMIL: int = 1
## Umbral estricto para los pixeles que caen DENTRO de una zona de colision:
## ahi el dibujo es casi todo objeto, asi que se exige mucha mas presencia para
## considerar un color "suelo". Asi entran copas, tejados y maderas que
## comparten tono con el suelo sin llenar de parches el suelo caminable.
const STRICT_PERMIL: int = 8
## Mapas con objetos del mismo tono que el suelo (piedra sobre piedra).
const PERMIL_BY_MAP: Dictionary = {"Castillo": 3}
## Mapas con objetos de tono claro parecido al suelo: umbral estricto mas alto.
const STRICT_BY_MAP: Dictionary = {"Castillo": 14}
var _permil: int = GROUND_PERMIL
var _strict: int = STRICT_PERMIL
## Props al aire libre sin colision que tambien deben tapar al heroe: cajas en
## px de mundo (x, y, ancho, alto) con la base en el borde inferior.
const PROPS: Dictionary = {
	"Exterior": [
		# Farolas del pueblo: caja ajustada al farol (poste y linterna), con la
		# base en el borde inferior. Posiciones de sus luces en build_ref_maps.gd.
		Rect2i(1308, 680, 24, 150),   # luz (660,352)
		Rect2i(1798, 526, 24, 150),   # luz (905,275)
		Rect2i(1688, 856, 24, 150),   # luz (850,440)
		Rect2i(1064, 952, 24, 150),   # luz (538,488)
	],
}
## Mapas donde las bases pequenas (estatuas, faroles, troncos) llevan silueta
## por forma: la colision solo marca el pie del objeto, asi que se levanta una
## copa aproximada desde su base.
const SHAPE_MAPS: Array = ["Castillo"]
## Limites (ancho, alto en px y celdas) del grupo solido que recibe la copa.
const SHAPE_MAX_BY_MAP: Dictionary = {
	"Castillo": Vector3i(64, 48, 12),
}
var _shape: bool = false
var _shape_max: Vector3i = Vector3i(64, 48, 12)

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
		_strict = int(STRICT_BY_MAP.get(m, STRICT_PERMIL))
		_shape = m in SHAPE_MAPS
		_shape_max = SHAPE_MAX_BY_MAP.get(m, Vector3i(64, 48, 12))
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

	# Zonas de muestreo: celdas libres donde no puede haber un objeto encima
	# (sin colision justo debajo en HMAX px) y algo separadas de las colisiones.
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
	# Paleta global del suelo (5 bits por canal): la ilustracion solo usa ~96
	# colores, asi que un color que ya aparece en suelo abierto es suelo en todo
	# el mapa. Se muestrean las zonas donde no puede haber un objeto encima.
	var glob := PackedInt32Array()
	glob.resize(32768)
	var gtot: int = 0
	for gy in range(gh):
		for gx in range(gw):
			var ci0: int = gy * gw + gx
			if solid[ci0] == 1 or shadow[ci0] == 1 or dist[ci0] < 2:
				continue
			for yy in range(gy * cs, mini((gy + 1) * cs, H), 2):
				for xx in range(gx * cs, mini((gx + 1) * cs, W), 2):
					var pp: int = (yy * W + xx) * 4
					if data[pp + 3] == 0:
						continue
					var bin: int = ((data[pp] >> 3) << 10) | ((data[pp + 1] >> 3) << 5) | (data[pp + 2] >> 3)
					glob[bin] += 1
					gtot += 1
	# reached = 1 -> suelo (paleta permisiva, para el suelo caminable);
	# reached_strict = 1 -> suelo (paleta estricta, para dentro de colisiones).
	var reached := PackedByteArray()
	reached.resize(W * H)
	var reached_strict := PackedByteArray()
	reached_strict.resize(W * H)
	for p in range(W * H):
		var pp2: int = p * 4
		if data[pp2 + 3] == 0:
			continue
		var bin4: int = ((data[pp2] >> 3) << 10) | ((data[pp2 + 1] >> 3) << 5) | (data[pp2 + 2] >> 3)
		if glob[bin4] * 1000 >= gtot * _permil:
			reached[p] = 1
		if glob[bin4] * 1000 >= gtot * _strict:
			reached_strict[p] = 1
	# El agua nunca es un objeto.
	if water != null:
		for wc in water.get_used_cells(0):
			var wtl: Vector2i = Vector2i((water.map_to_local(wc) - Vector2(water.tile_set.tile_size) * 0.5 + water.position).round())
			for wy in range(maxi(wtl.y, 0), mini(wtl.y + water.tile_set.tile_size.y, H)):
				for wx in range(maxi(wtl.x, 0), mini(wtl.x + water.tile_set.tile_size.x, W)):
					reached[wy * W + wx] = 1
					reached_strict[wy * W + wx] = 1
	# La mascara de agua generada por make_map_fx_assets.gd (R = agua/rio,
	# G = cascada) cubre tambien el agua que no tiene celdas en el TileMap.
	var agua_path: String = "res://assets/maps/%s_agua.png" % map_name.to_lower()
	if ResourceLoader.exists(agua_path):
		var agua := Image.load_from_file(ProjectSettings.globalize_path(agua_path))
		agua.convert(Image.FORMAT_RGBA8)
		if agua.get_width() != W or agua.get_height() != H:
			agua.resize(W, H, Image.INTERPOLATE_NEAREST)
		var wd: PackedByteArray = agua.get_data()
		for p6 in range(W * H):
			if wd[p6 * 4] > 127 or wd[p6 * 4 + 1] > 127:
				reached[p6] = 1
				reached_strict[p6] = 1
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
					if reached_strict[p2] == 0 and base[p2] < 0 and data[p2 * 4 + 3] > 0:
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
	# Relleno de huecos pequenos y encerrados (claros dentro de las copas): se
	# marca el exterior alcanzable desde el borde; lo que queda sin marcar es un
	# hueco y se rellena con la base del objeto que lo rodea.
	var exterior := PackedByteArray()
	exterior.resize(W * H)
	var bq := PackedInt32Array()
	for x8 in range(W):
		if base[x8] < 0:
			exterior[x8] = 1
			bq.append(x8)
		var pb8: int = (H - 1) * W + x8
		if base[pb8] < 0 and exterior[pb8] == 0:
			exterior[pb8] = 1
			bq.append(pb8)
	for y8 in range(H):
		var pl8: int = y8 * W
		if base[pl8] < 0 and exterior[pl8] == 0:
			exterior[pl8] = 1
			bq.append(pl8)
		var pr8: int = y8 * W + W - 1
		if base[pr8] < 0 and exterior[pr8] == 0:
			exterior[pr8] = 1
			bq.append(pr8)
	var bi8: int = 0
	while bi8 < bq.size():
		var p8: int = bq[bi8]
		bi8 += 1
		var x8b: int = p8 % W
		if x8b > 0 and exterior[p8 - 1] == 0 and base[p8 - 1] < 0:
			exterior[p8 - 1] = 1
			bq.append(p8 - 1)
		if x8b + 1 < W and exterior[p8 + 1] == 0 and base[p8 + 1] < 0:
			exterior[p8 + 1] = 1
			bq.append(p8 + 1)
		if p8 >= W and exterior[p8 - W] == 0 and base[p8 - W] < 0:
			exterior[p8 - W] = 1
			bq.append(p8 - W)
		if p8 + W < W * H and exterior[p8 + W] == 0 and base[p8 + W] < 0:
			exterior[p8 + W] = 1
			bq.append(p8 + W)
	bq = PackedInt32Array()
	var hq := PackedInt32Array()
	for y9 in range(H):
		var row9: int = y9 * W
		for x9 in range(W):
			var p9: int = row9 + x9
			if base[p9] >= 0 or exterior[p9] != 0:
				continue
			var hstart: int = hq.size()
			hq.append(p9)
			exterior[p9] = 2
			var head9: int = hstart
			var minx9: int = x9
			var maxx9: int = x9
			var miny9: int = y9
			var maxy9: int = y9
			var fb: int = -1
			while head9 < hq.size():
				var ph: int = hq[head9]
				head9 += 1
				var xh: int = ph % W
				var yh: int = ph / W
				minx9 = mini(minx9, xh)
				maxx9 = maxi(maxx9, xh)
				miny9 = mini(miny9, yh)
				maxy9 = maxi(maxy9, yh)
				if xh > 0:
					var nl9: int = ph - 1
					if base[nl9] >= 0:
						fb = maxi(fb, base[nl9])
					elif exterior[nl9] == 0:
						exterior[nl9] = 2
						hq.append(nl9)
				if xh + 1 < W:
					var nr9: int = ph + 1
					if base[nr9] >= 0:
						fb = maxi(fb, base[nr9])
					elif exterior[nr9] == 0:
						exterior[nr9] = 2
						hq.append(nr9)
				if ph >= W:
					var nu9: int = ph - W
					if base[nu9] >= 0:
						fb = maxi(fb, base[nu9])
					elif exterior[nu9] == 0:
						exterior[nu9] = 2
						hq.append(nu9)
				if ph + W < W * H:
					var nd9: int = ph + W
					if base[nd9] >= 0:
						fb = maxi(fb, base[nd9])
					elif exterior[nd9] == 0:
						exterior[nd9] = 2
						hq.append(nd9)
			var area9: int = hq.size() - hstart
			if fb >= 0 and area9 <= HOLE_AREA \
					and (maxx9 - minx9 + 1) <= HOLE_SIDE and (maxy9 - miny9 + 1) <= HOLE_SIDE:
				for hi9 in range(hstart, hq.size()):
					base[hq[hi9]] = fb
	hq = PackedInt32Array()
	exterior = PackedByteArray()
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
			if bwpx > _shape_max.x or bhpx > _shape_max.y or n5 > _shape_max.z:
				continue
			var bottom5: int = mini((maxy + 1) * cs, H)
			var cxp: int = (minx * cs + (maxx + 1) * cs) / 2
			# Capsula (arco arriba, base plana) en vez de un rectangulo.
			var rad5: int = clampi(bwpx / 2 + 3, 10, 30)
			var hgt5: int = clampi(int(bwpx * 3.4), 120, 180)
			var top5: int = bottom5 - hgt5
			var cap_y: int = top5 + rad5
			for yy5 in range(maxi(top5, 0), bottom5):
				var halfw: int = rad5
				if yy5 < cap_y:
					var dy5: float = float(cap_y - yy5)
					halfw = int(sqrt(maxf(0.0, float(rad5 * rad5) - dy5 * dy5)))
				for xx5 in range(maxi(cxp - halfw, 0), mini(cxp + halfw + 1, W)):
					var p5b: int = yy5 * W + xx5
					if base[p5b] < 0:
						base[p5b] = bottom5
	# Props sin colision (farolas): dentro de cada caja se separa el prop del
	# suelo con los colores del borde de la caja (el borde es suelo, el poste y
	# la linterna no). La base es el borde inferior de la caja.
	for box in PROPS.get(map_name, []):
		var r: Rect2i = box
		var x0: int = maxi(r.position.x, 0)
		var y0: int = maxi(r.position.y, 0)
		var x1: int = mini(r.position.x + r.size.x, W)
		var y1: int = mini(r.position.y + r.size.y, H)
		if x1 - x0 < 4 or y1 - y0 < 4:
			continue
		var ring: Dictionary = {}
		var ring_n: int = 0
		for yy in range(y0, y1):
			for xx in [x0, x0 + 1, x1 - 2, x1 - 1]:
				var p6: int = (yy * W + xx) * 4
				if data[p6 + 3] == 0:
					continue
				var k6: int = (data[p6] << 16) | (data[p6 + 1] << 8) | data[p6 + 2]
				ring[k6] = int(ring.get(k6, 0)) + 1
				ring_n += 1
		for xx in range(x0, x1):
			for yy in [y0, y0 + 1, y1 - 2, y1 - 1]:
				var p7: int = (yy * W + xx) * 4
				if data[p7 + 3] == 0:
					continue
				var k7: int = (data[p7] << 16) | (data[p7 + 1] << 8) | data[p7 + 2]
				ring[k7] = int(ring.get(k7, 0)) + 1
				ring_n += 1
		if ring_n == 0:
			continue
		for yy2 in range(y0, y1):
			for xx2 in range(x0, x1):
				var p8: int = yy2 * W + xx2
				if base[p8] >= 0:
					continue
				var p8b: int = p8 * 4
				if data[p8b + 3] == 0:
					continue
				var k8: int = (data[p8b] << 16) | (data[p8b + 1] << 8) | data[p8b + 2]
				if int(ring.get(k8, 0)) * 100 >= ring_n * 5:
					continue
				base[p8] = y1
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
