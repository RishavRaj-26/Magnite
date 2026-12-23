extends Node

signal mute_changed(muted: bool)

var muted: bool = false
var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _current_track: String = ""
var _streams: Dictionary = {}
var _sfx: Dictionary = {}
var _xp_combo: int = 0
var _xp_combo_timer: float = 0.0

const TRACKS := {
	"title": "res://assets/audio/title_loop.ogg",
	"battle": "res://assets/audio/battle_loop.ogg",
	"boss": "res://assets/audio/boss_loop.ogg",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -10.0
	add_child(_music_player)

	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		add_child(p)
		_sfx_players.append(p)

	_build_sfx()

func _process(delta: float) -> void:
	if _xp_combo_timer > 0.0:
		_xp_combo_timer -= delta
		if _xp_combo_timer <= 0.0:
			_xp_combo = 0

func _exit_tree() -> void:
	if _music_player:
		_music_player.stop()
		_music_player.stream = null
	for p in _sfx_players:
		p.stop()
		p.stream = null
	_streams.clear()
	_sfx.clear()
	SpriteHelper.clear_caches()

func play_music(track_key: String) -> void:
	if track_key == _current_track:
		return
	if not TRACKS.has(track_key):
		return
	_current_track = track_key
	if not _streams.has(track_key):
		var s := load(TRACKS[track_key]) as AudioStream
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_streams[track_key] = s
	var stream: AudioStream = _streams[track_key]
	if stream:
		_music_player.stream = stream
		if not muted:
			_music_player.play()

func toggle_mute() -> void:
	muted = not muted
	_music_player.stream_paused = muted
	if not muted and _music_player.stream and not _music_player.playing:
		_music_player.play()
	mute_changed.emit(muted)

func play_sfx(key: String, pitch_scale: float = 1.0, volume_offset_db: float = 0.0) -> void:
	if muted or not _sfx.has(key):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _sfx[key]
			p.pitch_scale = pitch_scale
			p.volume_db = -7.0 + volume_offset_db
			p.play()
			return
	# Steal oldest player
	var p0: AudioStreamPlayer = _sfx_players[0]
	p0.stream = _sfx[key]
	p0.pitch_scale = pitch_scale
	p0.volume_db = -7.0 + volume_offset_db
	p0.play()

func play_xp_pickup() -> void:
	_xp_combo = mini(_xp_combo + 1, 12)
	_xp_combo_timer = 0.65
	var pitch := 0.92 + float(_xp_combo) * 0.055
	play_sfx("xp", pitch, -4.0)

func _build_sfx() -> void:
	_sfx["slash"] = _make_wave(0.11, 520.0, 140.0, "noise_mix", 0.35)
	_sfx["arrow"] = _make_wave(0.08, 760.0, 290.0, "tri", 0.25)
	_sfx["hit"] = _make_wave(0.06, 220.0, 90.0, "square", 0.18)
	_sfx["explosion"] = _make_wave(0.32, 130.0, 32.0, "noise_mix", 0.5)
	_sfx["xp"] = _make_wave(0.09, 640.0, 980.0, "sine", 0.22)
	_sfx["gold"] = _make_wave(0.14, 980.0, 1380.0, "sine", 0.26)
	_sfx["meat"] = _make_wave(0.22, 420.0, 740.0, "tri", 0.3)
	_sfx["level_up"] = _make_chord([523.25, 659.25, 783.99, 1046.5], 0.42, 0.28)
	_sfx["player_hurt"] = _make_wave(0.16, 175.0, 62.0, "saw", 0.35)
	_sfx["boss_spawn"] = _make_chord([110.0, 146.83, 164.81], 0.65, 0.38)
	_sfx["dash"] = _make_wave(0.12, 340.0, 620.0, "noise_mix", 0.22)
	_sfx["click"] = _make_wave(0.045, 720.0, 540.0, "sine", 0.2)
	_sfx["victory"] = _make_chord([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.75, 0.3)
	_sfx["game_over"] = _make_wave(0.55, 220.0, 65.0, "saw", 0.3)

func _make_wave(duration: float, f_start: float, f_end: float, wave_type: String, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(duration * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f_start * 13.0)
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(rate)
		var env := (1.0 - t) * (1.0 - t)
		if t < 0.04:
			env *= t / 0.04
		var sample := 0.0
		match wave_type:
			"sine":
				sample = sin(phase)
			"tri":
				sample = asin(sin(phase)) * (2.0 / PI)
			"square":
				sample = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				sample = fmod(phase / PI, 2.0) - 1.0
			"noise_mix":
				sample = 0.55 * rng.randf_range(-1.0, 1.0) + 0.45 * sin(phase)
		var v := int(clampf(sample * env * gain, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _make_chord(freqs: Array, duration: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(duration * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(count)
		var sample := 0.0
		for idx in freqs.size():
			var start_t := float(idx) * 0.055
			if t >= start_t:
				var lt := (t - start_t) / maxf(0.05, 1.0 - start_t)
				var env := (1.0 - lt)
				if lt < 0.05:
					env *= lt / 0.05
				sample += sin(TAU * float(freqs[idx]) * (float(i) / float(rate))) * env
		sample /= maxf(1.0, float(freqs.size()) * 0.6)
		var v := int(clampf(sample * gain, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav
