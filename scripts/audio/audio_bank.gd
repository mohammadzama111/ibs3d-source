extends Node





const SFX: = "SFX"
const MUSIC: = "Music"

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_index: = 0
var _music_player: AudioStreamPlayer
var _last_ui_ms: = 0


func _init() -> void :
	# Load the streams as early as the autoload exists: the bike builds its horn player in its own
	# _ready, and if that runs before this node's _ready the horn would come out silent. Loading here
	# costs the same and removes the ordering dependency.
	_load_streams()


func _ready() -> void :
	_ensure_buses()
	if _streams.is_empty():
		_load_streams()
	_build_pool(8)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = MUSIC
	add_child(_music_player)
	apply_volumes()
	GameState.settings_changed.connect(apply_volumes)


func _ensure_buses() -> void :
	for bus_name in [SFX, MUSIC]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _load_streams() -> void :
	var names: = [
		"engine_idle", "engine_hi", "engine_start", "horn", "brake", "shift", 
		"wind", "rain", "ui_click", "coin", "mission_complete", "crash", 
		"nitro", "ambience", 
	]
	for n in names:
		var path: = "res://assets/audio/%s.ogg" % n
		if not ResourceLoader.exists(path):
			path = "res://assets/audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
		else:
			push_warning("missing audio: %s" % path)


func _build_pool(size: int) -> void :
	for i in range(size):
		var p: = AudioStreamPlayer.new()
		p.bus = SFX
		add_child(p)
		_pool.append(p)


func apply_volumes() -> void :
	var master: = float(GameState.get_setting("master"))
	var sfx: = float(GameState.get_setting("sfx"))
	var music: = float(GameState.get_setting("music"))
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(master, 0.0001, 1.0)))
	var si: = AudioServer.get_bus_index(SFX)
	if si >= 0:
		AudioServer.set_bus_volume_db(si, linear_to_db(clampf(sfx, 0.0001, 1.0)))
	var mi: = AudioServer.get_bus_index(MUSIC)
	if mi >= 0:
		AudioServer.set_bus_volume_db(mi, linear_to_db(clampf(music, 0.0001, 1.0)))


func stream(name: String) -> AudioStream:
	return _streams.get(name, null)


func play(name: String, volume_db: = 0.0, pitch: = 1.0) -> void :
	var s: AudioStream = _streams.get(name, null)
	if s == null:
		return
	var p: = _pool[_pool_index]
	_pool_index = (_pool_index + 1) % _pool.size()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = clampf(pitch, 0.3, 3.0)
	p.play()


func play_ui() -> void :

	var now: = Time.get_ticks_msec()
	if now - _last_ui_ms < 40:
		return
	_last_ui_ms = now
	play("ui_click", -6.0)


func _looped(src: AudioStream) -> AudioStream:
	# Streams ship as OGG Vorbis (engine_idle stays WAV, see STATUS 23:06), so a loop has to be set by
	# type: AudioStreamWAV takes loop_mode/loop_end, AudioStreamOggVorbis takes loop. The old code cast
	# everything to AudioStreamWAV, which silently did nothing for an OGG stream.
	if src is AudioStreamWAV:
		var w: = (src as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * 22050.0)
		return w
	if src is AudioStreamOggVorbis:
		var o: = (src as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		o.loop = true
		return o
	return src


func play_music(loop: = true) -> void :
	var s: AudioStream = _streams.get("ambience", null)
	if s == null or _music_player == null:
		return
	if loop:
		s = _looped(s)
	_music_player.stream = s
	_music_player.volume_db = -14.0
	_music_player.play()


func stop_music() -> void :
	if _music_player:
		_music_player.stop()
