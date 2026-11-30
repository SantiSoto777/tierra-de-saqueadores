extends Node2D
## Sonido ambiente generado por codigo (no necesita archivos de audio).
## Usa un AudioStreamPlayer normal y atenua el volumen segun la distancia al
## jugador: AudioStreamPlayer2D falla en Godot 4.2 al cambiar de escena cuando
## el minimapa comparte el World2D.
## Crea al arrancar un bucle de unos segundos segun `kind` y lo reproduce.
##   wind      viento (ruido marron con rafagas)
##   water     rio / estanque (chapoteo suave)
##   waterfall cascada (ruido intenso)
##   fire      fuego crepitante
##   cave      zumbido grave de mazmorra con goteo
##   birds     pajaros lejanos
## Como hijo del jugador suena siempre igual; colocado en el mapa se atenua
## con la distancia (max_distance).

@export_enum("wind", "water", "waterfall", "fire", "cave", "birds") var kind: String = "wind"
@export var loop_seconds: float = 6.0
@export var volume_db: float = -10.0
## Distancia (px) a partir de la cual no se oye. 0 = se oye igual en todo el mapa.
@export var max_distance: float = 0.0
@export var attenuation: float = 1.6

const RATE: int = 22050
static var _cache: Dictionary = {}

var _player: AudioStreamPlayer = null
var _listener: Node2D = null


func _ready() -> void:
	var key: String = "%s_%d" % [kind, int(loop_seconds)]
	if not _cache.has(key):
		_cache[key] = _generate(kind, loop_seconds)
	_player = AudioStreamPlayer.new()
	_player.stream = _cache[key]
	if AudioServer.get_bus_index("SFX") != -1:
		_player.bus = "SFX"
	add_child(_player)
	_update_volume()
	# Empieza en un punto aleatorio para que varias fuentes no suenen igual.
	_player.play(randf() * loop_seconds * 0.9)


func _process(_delta: float) -> void:
	_update_volume()


func _update_volume() -> void:
	if _player == null:
		return
	if max_distance <= 0.0:
		_player.volume_db = volume_db
		return
	if _listener == null or not is_instance_valid(_listener):
		_listener = get_tree().get_first_node_in_group("player") as Node2D
	if _listener == null:
		_player.volume_db = -80.0
		return
	var d: float = global_position.distance_to(_listener.global_position)
	var k: float = clampf(1.0 - d / max_distance, 0.0, 1.0)
	_player.volume_db = -80.0 if k <= 0.0 else volume_db + linear_to_db(pow(k, attenuation))


static func _generate(k: String, seconds: float) -> AudioStreamWAV:
	var n: int = int(RATE * seconds)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var brown: float = 0.0
	var lp: float = 0.0
	var lp2: float = 0.0
	var crack: float = 0.0
	var drip_phase: float = 0.0
	var drip_env: float = 0.0
	var drip_freq: float = 0.0
	var chirp_env: float = 0.0
	var chirp_phase: float = 0.0
	var chirp_freq: float = 0.0
	var chirp_left: int = 0
	for i in range(n):
		var t: float = float(i) / RATE
		var white: float = rng.randf_range(-1.0, 1.0)
		brown = clampf(brown * 0.995 + white * 0.04, -1.0, 1.0)
		var s: float = 0.0
		match k:
			"wind":
				var gust: float = 0.55 + 0.45 * sin(TAU * t / seconds) * sin(TAU * t * 2.0 / seconds + 0.8)
				lp += (white - lp) * (0.02 + 0.03 * gust)
				s = brown * 0.7 * gust + lp * 0.9 * gust
			"water":
				lp += (white - lp) * 0.18
				lp2 += (lp - lp2) * 0.35
				var bubble: float = 0.6 + 0.4 * sin(TAU * t * 3.0 / seconds * 4.0)
				s = (lp - lp2) * 1.6 * bubble + brown * 0.25
			"waterfall":
				lp += (white - lp) * 0.35
				s = lp * 0.8 + brown * 0.5
			"fire":
				lp += (white - lp) * 0.05
				s = brown * 0.55 + lp * 0.3
				if rng.randf() < 0.0009:
					crack = rng.randf_range(0.5, 1.0)
				s += white * crack
				crack *= 0.985
			"cave":
				s = sin(TAU * 55.0 * t) * 0.18 + sin(TAU * 82.5 * t + 0.3) * 0.12 + brown * 0.35
				if drip_env < 0.001 and rng.randf() < 0.00012:
					drip_env = 1.0
					drip_freq = rng.randf_range(900.0, 1500.0)
				drip_phase += TAU * drip_freq / RATE
				s += sin(drip_phase) * drip_env * 0.35
				drip_env *= 0.9993
			"birds":
				s = brown * 0.08
				if chirp_left <= 0 and rng.randf() < 0.00025:
					chirp_left = int(RATE * rng.randf_range(0.06, 0.14))
					chirp_freq = rng.randf_range(2600.0, 4200.0)
					chirp_env = 1.0
				if chirp_left > 0:
					chirp_left -= 1
					chirp_freq += rng.randf_range(-6.0, 9.0)
					chirp_phase += TAU * chirp_freq / RATE
					s += sin(chirp_phase) * 0.3 * chirp_env
					chirp_env *= 0.9997
		buf[i] = s
	# Fundido cruzado entre el final y el principio para un bucle sin cortes.
	var fade: int = int(RATE * 0.4)
	for j in range(fade):
		var a: float = float(j) / fade
		buf[j] = buf[j] * a + buf[n - fade + j] * (1.0 - a)
	var peak: float = 0.0001
	for v in buf:
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize((n - fade) * 2)
	for i2 in range(n - fade):
		data.encode_s16(i2 * 2, int(clampf(buf[i2] / peak * 0.8, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n - fade
	return wav
