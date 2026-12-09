extends Node
## Audio: vento de dia; musica baixa e impactos nas barricadas a noite.
## A ESTRUTURA esta pronta, mas ainda nao ha arquivos de som. Quando existirem,
## basta colocar em res://assets/audio/ com estes nomes (.ogg, .wav ou .mp3):
##   vento, musica_noite, impacto_barricada
## Sem o arquivo, simplesmente nao toca nada (sem erro).
## Os volumes ficam em user://settings.cfg, separado do salvamento.

const BUS_MUSIC := "Musica"
const BUS_SFX := "Efeitos"
const SETTINGS_PATH := "user://settings.cfg"
const AUDIO_DIR := "res://assets/audio/"
const EXTENSIONS := ["ogg", "wav", "mp3"]

## Volumes de 0 a 1: geral, musica e efeitos.
var volumes: Dictionary = {"geral": 1.0, "musica": 0.8, "efeitos": 0.8}

var _streams: Dictionary = {}
var _wind: AudioStreamPlayer
var _music: AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0


func _ready() -> void:
	_ensure_buses()
	load_settings()
	_wind = _make_player(BUS_MUSIC)
	_music = _make_player(BUS_MUSIC)
	for i in 3:
		_sfx.append(_make_player(BUS_SFX))
	EventBus.dia_comecou.connect(func(_r: int): play_day_ambience())
	EventBus.noite_comecou.connect(func(_r: int): play_night_music())
	EventBus.barricada_atingida.connect(func(): play_sfx("impacto_barricada"))
	EventBus.jogador_morreu.connect(func(_c: String): stop_all())
	EventBus.ultima_noite_terminou.connect(stop_all)


## Troca (ou define) o som de uma chave. Usado pelos testes e, no futuro, por
## quem quiser carregar sons por codigo.
func register_stream(key: String, stream: AudioStream) -> void:
	_streams[key] = stream


## Som de uma chave: o registrado ou o arquivo em assets/audio. Pode ser null.
func get_stream(key: String) -> AudioStream:
	if _streams.has(key):
		return _streams[key]
	for ext in EXTENSIONS:
		var path := "%s%s.%s" % [AUDIO_DIR, key, ext]
		if ResourceLoader.exists(path):
			_streams[key] = load(path) as AudioStream
			return _streams[key]
	return null


func play_day_ambience() -> void:
	_music.stop()
	_play_loop(_wind, "vento")


func play_night_music() -> void:
	_wind.stop()
	_play_loop(_music, "musica_noite")


func play_sfx(key: String) -> void:
	var stream := get_stream(key)
	if stream == null or _sfx.is_empty():
		return
	var player := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	player.stream = stream
	player.play()


func stop_all() -> void:
	if _wind != null:
		_wind.stop()
	if _music != null:
		_music.stop()


## Qual faixa esta tocando: "vento", "musica_noite" ou "" (para testes).
func get_playing_loop() -> String:
	if _wind != null and _wind.playing:
		return "vento"
	if _music != null and _music.playing:
		return "musica_noite"
	return ""


## Muda um volume ("geral", "musica" ou "efeitos"), aplica e grava.
func set_volume(key: String, value: float) -> void:
	volumes[key] = clampf(value, 0.0, 1.0)
	_apply_volumes()
	save_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		for key in volumes:
			volumes[key] = clampf(float(config.get_value("audio", key, volumes[key])), 0.0, 1.0)
	_apply_volumes()


func save_settings() -> void:
	var config := ConfigFile.new()
	for key in volumes:
		config.set_value("audio", key, volumes[key])
	config.save(SETTINGS_PATH)


func _apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, _to_db(volumes["geral"]))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_MUSIC), _to_db(volumes["musica"]))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_SFX), _to_db(volumes["efeitos"]))


func _to_db(linear: float) -> float:
	return -80.0 if linear <= 0.001 else linear_to_db(linear)


func _ensure_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")


func _make_player(bus_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus_name
	add_child(player)
	return player


func _play_loop(player: AudioStreamPlayer, key: String) -> void:
	var stream := get_stream(key)
	if stream == null:
		player.stop()
		return
	stream = stream.duplicate()
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		var bytes_per_frame := (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if wav.stereo else 1)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = wav.data.size() / bytes_per_frame
	elif "loop" in stream:
		stream.loop = true
	player.stream = stream
	player.play()
