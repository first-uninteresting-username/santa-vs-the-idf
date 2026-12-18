class_name AudioService
extends Node
## Audio routing, original procedural SFX, and licensed-track playback hooks
## (docs/GAME_SPEC.md Section 12). Music masters are loaded from assets/music when present;
## missing masters never crash the game and are reported as warnings.

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 12
const SFX_3D_POOL_SIZE: int = 10
const MUSIC_DIR: String = "res://assets/music/"
const DUCK_DB: float = -7.0
const DUCK_RECOVERY_PER_SECOND: float = 18.0

var sfx_streams: Dictionary = {}
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_3d_players: Array[AudioStreamPlayer3D] = []
var music_player: AudioStreamPlayer
var music_tracks: Dictionary = {}
var music_streams: Dictionary = {}
var music_warnings: Dictionary = {}
var current_music_id: String = ""
var _music_duck_left: float = 0.0
var _music_base_db: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_build_sfx_streams()
	for i: int in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		add_child(player)
		sfx_players.append(player)
	for i: int in SFX_3D_POOL_SIZE:
		var player3d := AudioStreamPlayer3D.new()
		player3d.name = "Sfx3DPlayer%d" % i
		player3d.max_distance = 32.0
		player3d.unit_size = 6.0
		add_child(player3d)
		sfx_3d_players.append(player3d)
	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	music_player.bus = &"Music"
	add_child(music_player)


func _process(delta: float) -> void:
	if _music_duck_left > 0.0:
		_music_duck_left = maxf(0.0, _music_duck_left - delta)
		if music_player != null:
			var target: float = _music_base_db + (DUCK_DB if _music_duck_left > 0.0 else 0.0)
			music_player.volume_db = move_toward(music_player.volume_db, target, DUCK_RECOVERY_PER_SECOND * delta)


func _build_sfx_streams() -> void:
	sfx_streams["fire_carbine"] = _make_wav(0.075, 520.0, 210.0, 0.35, 0.45)
	sfx_streams["fire_shotgun"] = _make_wav(0.18, 180.0, 55.0, 0.65, 0.65)
	sfx_streams["fire_launcher"] = _make_wav(0.22, 120.0, 45.0, 0.45, 0.7)
	sfx_streams["fire_rail"] = _make_wav(0.30, 880.0, 220.0, 0.10, 0.5)
	sfx_streams["alt_fire"] = _make_wav(0.12, 340.0, 140.0, 0.35, 0.45)
	sfx_streams["fire_dry"] = _make_wav(0.05, 140.0, 90.0, 0.05, 0.25)
	sfx_streams["weapon_switch"] = _make_wav(0.07, 240.0, 320.0, 0.1, 0.25)
	sfx_streams["hit"] = _make_wav(0.045, 720.0, 420.0, 0.12, 0.32)
	sfx_streams["hit_blocked"] = _make_wav(0.07, 190.0, 130.0, 0.15, 0.3)
	sfx_streams["enemy_death"] = _make_wav(0.22, 260.0, 70.0, 0.5, 0.45)
	sfx_streams["enemy_telegraph"] = _make_wav(0.13, 660.0, 880.0, 0.05, 0.38, 1)
	sfx_streams["parry"] = _make_wav(0.22, 990.0, 1480.0, 0.05, 0.42, 1)
	sfx_streams["player_hit"] = _make_wav(0.16, 160.0, 80.0, 0.5, 0.55)
	sfx_streams["pickup"] = _make_wav(0.14, 520.0, 920.0, 0.02, 0.35, 1)
	sfx_streams["ui_click"] = _make_wav(0.05, 480.0, 560.0, 0.0, 0.25, 1)
	sfx_streams["ui_confirm"] = _make_wav(0.14, 440.0, 760.0, 0.0, 0.3, 1)
	sfx_streams["boss_phase"] = _make_wav(0.35, 110.0, 55.0, 0.25, 0.55, 2)
	sfx_streams["arena_clear"] = _make_wav(0.30, 440.0, 660.0, 0.0, 0.35, 1)


func _make_wav(duration: float, freq_start: float, freq_end: float, noise_mix: float, volume: float, waveform: int = 0) -> AudioStreamWAV:
	var sample_count: int = maxi(1, int(duration * float(SAMPLE_RATE)))
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var seed_value: int = 0x13579BDF
	for i: int in sample_count:
		var t: float = float(i) / float(sample_count)
		var freq: float = lerpf(freq_start, freq_end, t)
		var phase: float = float(i) / float(SAMPLE_RATE) * freq * TAU
		var value: float = 0.0
		if waveform == 0:
			value = sin(phase)
		elif waveform == 1:
			value = 1.0 if sin(phase) >= 0.0 else -1.0
		else:
			value = 2.0 * absf(2.0 * (float(i) * freq / float(SAMPLE_RATE) - floorf(float(i) * freq / float(SAMPLE_RATE))) - 1.0) - 1.0
		seed_value = (seed_value * 1103515245 + 12345) & 0x7FFFFFFF
		var noise: float = (float(seed_value % 65536) / 32768.0) - 1.0
		var envelope: float = pow(1.0 - t, 2.0)
		var sample: float = clampf(lerpf(value, noise, clampf(noise_mix, 0.0, 1.0)) * volume * envelope, -1.0, 1.0)
		var int_sample: int = int(round(sample * 32767.0))
		data.encode_s16(i * 2, int_sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream


func play_sfx(sfx_name: String, bus: String = "SFX", volume_db: float = 0.0, pitch: float = 1.0) -> void:
	_ensure_initialized()
	if not is_inside_tree():
		return
	var stream: AudioStreamWAV = sfx_streams.get(sfx_name, null) as AudioStreamWAV
	if stream == null:
		return
	for player: AudioStreamPlayer in sfx_players:
		if not player.playing:
			player.stream = stream
			player.bus = StringName(bus)
			player.volume_db = volume_db
			player.pitch_scale = pitch
			player.play()
			return
	var fallback: AudioStreamPlayer = sfx_players[0]
	fallback.stream = stream
	fallback.bus = StringName(bus)
	fallback.volume_db = volume_db
	fallback.pitch_scale = pitch
	fallback.play()


func play_ui(sfx_name: String, volume_db: float = -4.0) -> void:
	play_sfx(sfx_name, "UI", volume_db)


func play_positional(sfx_name: String, world_position: Vector3, volume_db: float = 0.0, pitch: float = 1.0, max_distance: float = 32.0) -> void:
	_ensure_initialized()
	var stream: AudioStreamWAV = sfx_streams.get(sfx_name, null) as AudioStreamWAV
	if stream == null or not is_inside_tree():
		return
	for player: AudioStreamPlayer3D in sfx_3d_players:
		if not player.playing:
			player.stream = stream
			player.bus = &"SFX"
			player.volume_db = volume_db
			player.pitch_scale = pitch
			player.max_distance = max_distance
			player.global_position = world_position
			player.play()
			return


func preload_music_tracks(tracks: Array) -> void:
	_ensure_initialized()
	for raw: Variant in tracks:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var track: Dictionary = raw
		var track_id: String = String(track.get("id", ""))
		if track_id.is_empty():
			continue
		music_tracks[track_id] = track
		var stream: AudioStream = _load_track_stream(track)
		if stream != null:
			music_streams[track_id] = stream
		else:
			music_warnings[track_id] = "licensed audio master not bundled"


func _load_track_stream(track: Dictionary) -> AudioStream:
	var candidates: Array[String] = []
	var audio_file: String = String(track.get("audio_file", ""))
	if not audio_file.is_empty():
		candidates.append(audio_file if audio_file.begins_with("res://") else MUSIC_DIR + audio_file)
	var slug: String = String(track.get("filename_slug", track.get("id", "")))
	for extension: String in ["ogg", "mp3", "wav"]:
		candidates.append("%s%s.%s" % [MUSIC_DIR, slug, extension])
	for path: String in candidates:
		if not ResourceLoader.exists(path):
			continue
		var loaded: Resource = load(path)
		if loaded is AudioStream:
			var stream: AudioStream = loaded as AudioStream
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
			elif stream is AudioStreamMP3:
				(stream as AudioStreamMP3).loop = true
			elif stream is AudioStreamWAV:
				var wav := stream as AudioStreamWAV
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				var end_time: float = float(track.get("loop_end", 0.0))
				if end_time > 0.0:
					wav.loop_end = int(end_time * float(wav.mix_rate))
			return stream
	return null


func play_music(track_id: String) -> bool:
	_ensure_initialized()
	var track: Dictionary = music_tracks.get(track_id, {})
	if track.is_empty():
		music_warnings[track_id] = "unknown track id"
		return false
	var stream: AudioStream = music_streams.get(track_id, null) as AudioStream
	if stream == null:
		music_warnings[track_id] = "licensed audio master not bundled"
		current_music_id = track_id
		return false
	_music_base_db = float(track.get("gain_db", 0.0))
	music_player.stream = stream
	music_player.bus = &"Music"
	music_player.volume_db = _music_base_db
	if is_inside_tree():
		music_player.play()
	current_music_id = track_id
	return true


func stop_music() -> void:
	_ensure_initialized()
	if music_player != null:
		music_player.stop()


func duck_music(seconds: float = 0.6) -> void:
	_ensure_initialized()
	_music_duck_left = maxf(_music_duck_left, seconds)
	if music_player != null and music_player.playing:
		music_player.volume_db = _music_base_db + DUCK_DB
