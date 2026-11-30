extends Node
## Autoload "Ajustes": volumen de musica/efectos, pantalla completa (guardados
## en user://ajustes.cfg), musica por mapa, voces cortas de NPC, efectos de la
## interfaz y transiciones entre escenas.

const CFG_PATH: String = "user://ajustes.cfg"
const RATE: int = 22050
# Los preloads garantizan que los archivos de audio se incluyan al exportar.
const MENU_MUSIC_PATH: String = "res://assets/musica/[SIN COPYRIGHT]✔️ Mysterious LoFi Window - Janela LoFi Misteriosa🎶 [FREE]✅ #BANDASSONORAS🎧 #MISTERIO.mp3"
const MENU_MUSIC: AudioStream = preload("res://assets/musica/[SIN COPYRIGHT]✔️ Mysterious LoFi Window - Janela LoFi Misteriosa🎶 [FREE]✅ #BANDASSONORAS🎧 #MISTERIO.mp3")
const MAP_MUSIC: Dictionary = {
	"Exterior": preload("res://assets/musica/music_aldea.wav"),
	"Desierto": preload("res://assets/musica/music_desierto.wav"),
	"Castillo": preload("res://assets/musica/music_castillo.wav"),
	"Mundo": preload("res://assets/musica/music_mundo.wav"),
}
const BOSS_MUSIC: AudioStream = preload("res://assets/musica/music_hydraxis.wav")
const NPC_VOICES: Dictionary = {
	"male": preload("res://assets/audio/eleven/npc_voice_male.mp3"),
	"female": preload("res://assets/audio/eleven/npc_voice_female.mp3"),
}
const ACTOR_SOUNDS: Dictionary = {
	"player_swing": preload("res://assets/audio/eleven/player_swing.mp3"),
	"player_hurt": preload("res://assets/audio/eleven/player_hurt.mp3"),
	"animal_rat": preload("res://assets/audio/eleven/animal_rat.mp3"),
	"animal_wolf": preload("res://assets/audio/eleven/animal_wolf.mp3"),
	"animal_boar": preload("res://assets/audio/eleven/animal_boar.mp3"),
	"animal_scorpion": preload("res://assets/audio/eleven/animal_scorpion.mp3"),
	"enemy_human": preload("res://assets/audio/eleven/enemy_human.mp3"),
	"enemy_undead": preload("res://assets/audio/eleven/enemy_undead.mp3"),
	"dragon_roar": preload("res://assets/audio/eleven/dragon_roar.mp3"),
	"dragon_breath": preload("res://assets/audio/eleven/dragon_breath.mp3"),
}

var music_volume: float = 0.6
var sfx_volume: float = 0.8
var fullscreen: bool = false

var _music: AudioStreamPlayer = null
var _sfx_cache: Dictionary = {}
var _fade: ColorRect = null
var _changing: bool = false
var _last_scene: Node = null
var _current_music_path: String = ""
var _music_tween: Tween = null
var _music_fade_db: float = 0.0
var _boss_music_override: bool = false
var _was_paused: bool = false
var _pause_stream: AudioStream = null
var _pause_position: float = 0.0
var _pause_scene_path: String = ""
var _pause_restore_pending: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	_load()
	apply()
	_music = AudioStreamPlayer.new()
	_music.bus = "Master"
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	_was_paused = get_tree().paused
	_last_scene = get_tree().current_scene
	_refresh_music(true)
	call_deferred("_refresh_music", true)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.04, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.material = _transition_material()
	_fade.visible = false
	layer.add_child(_fade)


func _process(_delta: float) -> void:
	var paused: bool = get_tree().paused
	if paused != _was_paused:
		_was_paused = paused
		if paused:
			_enter_pause_music()
		else:
			_leave_pause_music()
	var scene: Node = get_tree().current_scene
	if scene != _last_scene:
		_last_scene = scene
		_on_scene_changed(scene)
	# Si un stream se detiene durante el fundido de una escena (en especial WAV),
	# vuelve a iniciar la pista elegida para el estado actual.
	if _music != null and not _music.playing:
		_refresh_music(true)


# ---------------------------------------------------------------- ajustes

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	apply()
	save()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	apply()
	save()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply()
	save()


func apply() -> void:
	# El Master es la salida final de todas las pistas y voces. El proyecto no
	# expone un control global de mute; evitar que un estado heredado del editor
	# deje todo el juego en silencio. Los deslizadores siguen controlando cada
	# tipo de audio por separado.
	var master_index: int = AudioServer.get_bus_index("Master")
	if master_index != -1:
		AudioServer.set_bus_mute(master_index, false)
		AudioServer.set_bus_volume_db(master_index, 0.0)
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)
	if _music != null:
		_music.volume_db = _music_target_db() + _music_fade_db
	if DisplayServer.get_name() != "headless":
		var mode: int = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "musica", music_volume)
	cfg.set_value("audio", "efectos", sfx_volume)
	cfg.set_value("video", "pantalla_completa", fullscreen)
	cfg.save(CFG_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK:
		return
	music_volume = float(cfg.get_value("audio", "musica", music_volume))
	sfx_volume = float(cfg.get_value("audio", "efectos", sfx_volume))
	fullscreen = bool(cfg.get_value("video", "pantalla_completa", fullscreen))


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var i: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, "Master")


func _set_bus(bus_name: String, v: float) -> void:
	var i: int = AudioServer.get_bus_index(bus_name)
	if i == -1:
		return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


func _music_target_db() -> float:
	return linear_to_db(maxf(music_volume, 0.001))


func _set_music_fade(gain_db: float) -> void:
	_music_fade_db = gain_db
	if _music != null:
		_music.volume_db = _music_target_db() + _music_fade_db


func _find_menu_music() -> String:
	return MENU_MUSIC_PATH if MENU_MUSIC != null else ""


func _on_scene_changed(_scene: Node) -> void:
	_boss_music_override = false
	_pause_restore_pending = false
	_pause_stream = null
	_pause_position = 0.0
	_pause_scene_path = ""
	_refresh_music()


func _current_scene_path() -> String:
	var scene: Node = get_tree().current_scene
	return scene.scene_file_path if scene != null else ""


func _enter_pause_music() -> void:
	_pause_restore_pending = false
	_pause_stream = null
	if _music != null and _music.playing and _music.stream != null:
		_pause_stream = _music.stream
		_pause_position = _music.get_playback_position()
		_pause_scene_path = _current_scene_path()
		_pause_restore_pending = true
	_refresh_music()


func _leave_pause_music() -> void:
	var restore_saved_track: bool = _pause_restore_pending and _pause_stream != null and _pause_scene_path == _current_scene_path()
	var stream_to_restore: AudioStream = _pause_stream
	var position_to_restore: float = _pause_position
	_pause_restore_pending = false
	_pause_stream = null
	_pause_position = 0.0
	_pause_scene_path = ""
	if restore_saved_track:
		_play_music(stream_to_restore, false, position_to_restore)
	else:
		_refresh_music()


func _music_for_current_state() -> AudioStream:
	if get_tree().paused:
		return MENU_MUSIC
	if _boss_music_override:
		return BOSS_MUSIC
	var scene: Node = get_tree().current_scene
	if scene == null:
		return MENU_MUSIC
	var scene_name: String = scene.scene_file_path.get_file().get_basename()
	return MAP_MUSIC.get(scene_name, MENU_MUSIC) as AudioStream


func _refresh_music(immediate: bool = false) -> void:
	_play_music(_music_for_current_state(), immediate)


func play_boss_music() -> void:
	_boss_music_override = true
	_refresh_music()


func play_map_music() -> void:
	_boss_music_override = false
	_refresh_music()


func _play_music(next_stream: AudioStream, immediate: bool = false, start_position: float = 0.0) -> void:
	if next_stream == null:
		push_error("No se pudo cargar la música del estado actual.")
		return
	var path: String = next_stream.resource_path
	if path == _current_music_path and _music.playing:
		return
	if next_stream is AudioStreamMP3:
		(next_stream as AudioStreamMP3).loop = true
	elif next_stream is AudioStreamOggVorbis:
		(next_stream as AudioStreamOggVorbis).loop = true
	elif next_stream is AudioStreamWAV:
		var wav := next_stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		# El importador deja loop_end en 0 en estos WAV, lo que crea un bucle
		# vacío. Usa la duración del recurso para fijar el límite en muestras.
		var sample_count: int = int(round(wav.get_length() * float(wav.mix_rate)))
		if sample_count > 0:
			if wav.loop_begin < 0 or wav.loop_begin >= sample_count:
				wav.loop_begin = 0
			if wav.loop_end <= wav.loop_begin or wav.loop_end > sample_count:
				wav.loop_end = sample_count
	if _music_tween != null and _music_tween.is_running():
		_music_tween.kill()
	if immediate or not _music.playing:
		_music.stream = next_stream
		_set_music_fade(0.0)
		_music.play(maxf(start_position, 0.0))
		_current_music_path = path
		return
	_music_tween = create_tween()
	_music_tween.tween_method(_set_music_fade, _music_fade_db, -42.0, 0.25)
	_music_tween.tween_callback(func() -> void:
		_music.stream = next_stream
		_music.play(maxf(start_position, 0.0))
		_current_music_path = path
	)
	_music_tween.tween_method(_set_music_fade, -42.0, 0.0, 0.55)


# ---------------------------------------------------------------- escenas

## Cambia de escena con un fundido a negro.
func change_scene(path: String) -> void:
	if _changing:
		return
	_changing = true
	get_tree().paused = false
	await transition_in(Color(0.02, 0.02, 0.05))
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await transition_out()
	_changing = false


## Efecto del pack GODOT TRANSITIONS: la pantalla se cubre con circulos que
## crecen desde los bordes hacia el centro.
func _transition_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/GODOT TRANSITIONS/SourceCode/shader/transition.gdshader") as Shader
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1))
	grad.set_color(1, Color(0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.15, 0.5)
	gt.width = 256
	gt.height = 256
	var cgrad := Gradient.new()
	cgrad.set_color(0, Color(0, 0, 0))
	cgrad.set_color(1, Color(1, 1, 1))
	var shape := GradientTexture2D.new()
	shape.gradient = cgrad
	shape.fill = GradientTexture2D.FILL_RADIAL
	shape.fill_from = Vector2(0.5, 0.5)
	shape.fill_to = Vector2(1.0, 0.5)
	shape.width = 64
	shape.height = 64
	mat.set_shader_parameter("gradient_texture", gt)
	mat.set_shader_parameter("shape_texture", shape)
	mat.set_shader_parameter("shape_tiling", 18.0)
	mat.set_shader_parameter("shape_feathering", 0.05)
	mat.set_shader_parameter("width", 0.45)
	mat.set_shader_parameter("factor", 0.0)
	return mat


func _set_transition(f: float) -> void:
	(_fade.material as ShaderMaterial).set_shader_parameter("factor", f)


## Cubre la pantalla (factor 0 -> 1).
func transition_in(color: Color, seconds: float = 0.5) -> void:
	var mat: ShaderMaterial = _fade.material as ShaderMaterial
	mat.set_shader_parameter("base_color", color)
	mat.set_shader_parameter("node_resolution", get_viewport().get_visible_rect().size)
	_fade.visible = true
	_set_transition(0.0)
	var t := create_tween()
	t.tween_method(_set_transition, 0.0, 1.0, seconds)
	await t.finished


## Descubre la pantalla (factor 1 -> 0).
func transition_out(seconds: float = 0.55) -> void:
	var t := create_tween()
	t.tween_method(_set_transition, 1.0, 0.0, seconds)
	await t.finished
	_fade.visible = false


## Destello: cubre a medias con un color y vuelve (apertura del portal).
func transition_pulse(color: Color, peak: float = 0.55) -> void:
	var mat: ShaderMaterial = _fade.material as ShaderMaterial
	mat.set_shader_parameter("base_color", color)
	mat.set_shader_parameter("node_resolution", get_viewport().get_visible_rect().size)
	_fade.visible = true
	var t := create_tween()
	t.tween_method(_set_transition, 0.0, peak, 0.35)
	t.tween_method(_set_transition, peak, 0.0, 0.6)
	await t.finished
	_fade.visible = false


# ---------------------------------------------------------------- sonidos UI

## kind: hover, click, open, back, start
func play_sfx(kind: String) -> void:
	if not _sfx_cache.has(kind):
		_sfx_cache[kind] = _generate(kind)
	var p := AudioStreamPlayer.new()
	# El Master evita que un bus personalizado sin salida silencie todo el juego.
	p.bus = "Master"
	p.stream = _sfx_cache[kind]
	p.volume_db = linear_to_db(maxf(sfx_volume, 0.001))
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## Vocalización breve de NPC al iniciar un diálogo, sin palabras encima del texto.
func play_npc_voice(character_name: String, pose: String = "") -> void:
	var name_lower: String = character_name.to_lower()
	var female_names: Array[String] = ["cocin", "sabia", "bibliotec", "capitana", "nómada", "nomada",
		"sacerdot", "dama", "ysolde"]
	var female: bool = pose == "float"
	for marker in female_names:
		if name_lower.contains(marker):
			female = true
			break
	var stream: AudioStream = NPC_VOICES["female" if female else "male"] as AudioStream
	if stream == null:
		play_sfx("dialogue")
		return
	var player := AudioStreamPlayer.new()
	player.bus = "Master"
	player.stream = stream
	player.pitch_scale = randf_range(0.94, 1.06)
	player.volume_db = linear_to_db(maxf(sfx_volume * 0.6, 0.001)) - 3.0
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


## Sonido contextual para protagonista, enemigos y fauna (incluye variación leve por instancia).
func play_actor_sound(actor_name: String, event: String = "attack") -> void:
	var actor: String = actor_name.to_lower()
	var key: String = "enemy_human"
	if actor.contains("player") or actor.contains("jugador") or actor.contains("heroe") or actor.contains("héroe"):
		key = "player_swing" if event == "attack" else "player_hurt"
	elif actor.contains("dragon") or actor.contains("hydraxis") or actor.contains("hydra"):
		key = "dragon_breath" if event == "breath" else "dragon_roar"
	elif actor.contains("rat") or actor.contains("rata"):
		key = "animal_rat"
	elif actor.contains("wolf") or actor.contains("lobo"):
		key = "animal_wolf"
	elif actor.contains("boar") or actor.contains("jabali") or actor.contains("jabalí"):
		key = "animal_boar"
	elif actor.contains("scorpion") or actor.contains("escorpion") or actor.contains("escorpión"):
		key = "animal_scorpion"
	elif actor.contains("wraith") or actor.contains("specter") or actor.contains("espectro") or actor.contains("mummy") or actor.contains("momia") or actor.contains("skeleton") or actor.contains("esqueleto"):
		key = "enemy_undead"
	var stream: AudioStream = ACTOR_SOUNDS.get(key) as AudioStream
	_play_audio_asset(stream, 0.9, randf_range(0.94, 1.06))


func _play_audio_asset(stream: AudioStream, gain: float = 1.0, pitch: float = 1.0) -> void:
	if stream == null:
		push_warning("No se pudo cargar un efecto de audio contextual.")
		return
	var player := AudioStreamPlayer.new()
	player.bus = "Master"
	player.stream = stream
	player.volume_db = linear_to_db(maxf(sfx_volume * gain, 0.001))
	player.pitch_scale = pitch
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


func _generate(kind: String) -> AudioStreamWAV:
	# Notas: [frecuencia inicial, final, duracion, retardo]
	var notes: Array = []
	var wave: String = "square"
	var vol: float = 0.35
	match kind:
		"hover":
			notes = [[1200.0, 1500.0, 0.05, 0.0]]
			wave = "sine"
			vol = 0.25
		"click":
			notes = [[660.0, 440.0, 0.09, 0.0], [990.0, 880.0, 0.07, 0.05]]
		"open":
			notes = [[523.0, 523.0, 0.08, 0.0], [659.0, 659.0, 0.08, 0.07], [784.0, 784.0, 0.12, 0.14]]
			vol = 0.28
		"back":
			notes = [[784.0, 784.0, 0.07, 0.0], [523.0, 392.0, 0.12, 0.06]]
			vol = 0.28
		"start":
			notes = [[392.0, 392.0, 0.1, 0.0], [523.0, 523.0, 0.1, 0.09], [659.0, 659.0, 0.1, 0.18],
				[1047.0, 1047.0, 0.35, 0.27]]
			vol = 0.3
		"victory":
			notes = [[392.0, 392.0, 0.55, 0.0], [523.0, 523.0, 0.55, 0.0], [659.0, 659.0, 0.55, 0.0],
				[784.0, 784.0, 0.85, 0.45], [1047.0, 1047.0, 1.1, 0.9]]
			wave = "sine"
			vol = 0.32
		"dialogue":
			notes = [[470.0, 360.0, 0.12, 0.0], [620.0, 490.0, 0.1, 0.06]]
			wave = "sine"
			vol = 0.2
		_:
			notes = [[800.0, 600.0, 0.06, 0.0]]
	var length: float = 0.0
	for n in notes:
		length = maxf(length, float(n[2]) + float(n[3]))
	var count: int = int(RATE * (length + 0.05))
	var buf := PackedFloat32Array()
	buf.resize(count)
	for n2 in notes:
		var f0: float = n2[0]
		var f1: float = n2[1]
		var dur: float = n2[2]
		var start: int = int(float(n2[3]) * RATE)
		var phase: float = 0.0
		for i in range(int(dur * RATE)):
			var t: float = float(i) / (dur * RATE)
			var f: float = lerpf(f0, f1, t)
			phase += TAU * f / RATE
			var s: float = sin(phase)
			if wave == "square":
				s = clampf(s * 3.0, -1.0, 1.0) * 0.6 + sin(phase) * 0.4
			var env: float = minf(t * 20.0, 1.0) * pow(1.0 - t, 2.0)
			var idx: int = start + i
			if idx < count:
				buf[idx] += s * env * vol
	var data := PackedByteArray()
	data.resize(count * 2)
	for j in range(count):
		data.encode_s16(j * 2, int(clampf(buf[j], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
