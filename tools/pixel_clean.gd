extends RefCounted
## Limpieza "pixel art" de una ilustracion: reduce la paleta con k-means
## (quita el ruido de compresion y deja colores planos) y escala sin filtrado.


## Devuelve una copia con la paleta reducida a `k` colores.
static func quantize(src: Image, k: int, seed: int = 1) -> Image:
	var img: Image = src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# Muestras para el k-means.
	var samples: Array = []
	for i in range(12000):
		var c: Color = img.get_pixel(rng.randi_range(0, w - 1), rng.randi_range(0, h - 1))
		samples.append(Vector3(c.r, c.g, c.b))
	# k-means++ simplificado: centros iniciales repartidos.
	var centers: Array = [samples[0]]
	while centers.size() < k:
		var best: Vector3 = samples[0]
		var best_d: float = -1.0
		for t in range(40):
			var s: Vector3 = samples[rng.randi_range(0, samples.size() - 1)]
			var d: float = INF
			for cc in centers:
				d = minf(d, s.distance_squared_to(cc))
			if d > best_d:
				best_d = d
				best = s
		centers.append(best)
	for it in range(8):
		var sums: Array = []
		var counts: Array = []
		for j in range(k):
			sums.append(Vector3.ZERO)
			counts.append(0)
		for s2 in samples:
			var bi: int = _nearest(s2, centers)
			sums[bi] += s2
			counts[bi] += 1
		for j2 in range(k):
			if counts[j2] > 0:
				centers[j2] = sums[j2] / float(counts[j2])
	# Mapeo de cada pixel con cache por color reducido a 5 bits por canal.
	var cache: Dictionary = {}
	for y in range(h):
		for x in range(w):
			var c2: Color = img.get_pixel(x, y)
			var key: int = (int(c2.r * 31.0) << 10) | (int(c2.g * 31.0) << 5) | int(c2.b * 31.0)
			var out: Color
			if cache.has(key):
				out = cache[key]
			else:
				var v: Vector3 = centers[_nearest(Vector3(c2.r, c2.g, c2.b), centers)]
				out = Color(v.x, v.y, v.z, 1.0)
				cache[key] = out
			img.set_pixel(x, y, out)
	return img


static func _nearest(v: Vector3, centers: Array) -> int:
	var bi: int = 0
	var bd: float = INF
	for i in range(centers.size()):
		var d: float = v.distance_squared_to(centers[i])
		if d < bd:
			bd = d
			bi = i
	return bi


## Filtro de mayoria 3x3: quita pixeles sueltos que quedan tras cuantizar.
static func despeckle(img: Image) -> Image:
	var out: Image = img.duplicate() as Image
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c: Color = img.get_pixel(x, y)
			var same: int = 0
			var counts: Dictionary = {}
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var n: Color = img.get_pixel(x + dx, y + dy)
					if n == c:
						same += 1
					counts[n] = int(counts.get(n, 0)) + 1
			if same == 0:
				var best: Color = c
				var bn: int = 0
				for key in counts.keys():
					if int(counts[key]) > bn:
						bn = int(counts[key])
						best = key
				if bn >= 4:
					out.set_pixel(x, y, best)
	return out
