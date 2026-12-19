class_name SfxSynth
extends Node
## Lightweight procedural arcade SFX player using in-memory AudioStreamWAV buffers.
## Zero external audio file dependencies; reusable across templates.

const MIX_RATE: int = 22050

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func _ready() -> void:
	for i: int in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		add_child(p)
		_players.append(p)
	_build_default_bank()


func play(sfx_name: String, pitch_jitter: float = 0.04, volume_db: float = -6.0) -> void:
	if muted or not _streams.has(sfx_name):
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()


func _build_default_bank() -> void:
	_streams["dash"] = _make_sweep(420.0, 140.0, 0.11, 0.35, "noise_mix")
	_streams["pickup"] = _make_arp([523.25, 783.99], 0.055, 0.32)
	_streams["dropoff"] = _make_arp([587.33, 783.99, 1046.5], 0.06, 0.35)
	_streams["near_miss"] = _make_arp([987.77, 1318.51], 0.045, 0.30)
	_streams["hit"] = _make_sweep(190.0, 55.0, 0.18, 0.45, "square")
	_streams["powerup"] = _make_arp([440.0, 659.25, 880.0, 1174.66], 0.05, 0.32)
	_streams["coin"] = _make_sweep(1174.66, 1567.98, 0.07, 0.25, "sine")
	_streams["tick"] = _make_sweep(880.0, 660.0, 0.04, 0.22, "sine")
	_streams["game_over"] = _make_arp([392.0, 329.63, 261.63], 0.11, 0.35)
	_streams["ui_click"] = _make_sweep(680.0, 860.0, 0.045, 0.18, "sine")
	_streams["ui_buy"] = _make_arp([523.25, 659.25, 1046.5], 0.055, 0.26)
	_streams["case_tick"] = _make_sweep(1380.0, 880.0, 0.024, 0.22, "square")
	_streams["case_win"] = _make_arp([523.25, 659.25, 783.99, 1046.5, 1318.51], 0.068, 0.34)
	_streams["stunt_jump"] = _make_arp([392.0, 587.33, 783.99, 1174.66], 0.048, 0.32)
	_streams["vip_delivery"] = _make_arp([587.33, 880.0, 1174.66, 1567.98], 0.062, 0.36)
	_streams["bell"] = _make_arp([2093.0, 2637.0], 0.055, 0.24)
	_streams["speed_pad"] = _make_sweep(480.0, 1320.0, 0.16, 0.28, "sine")


func _make_sweep(freq_start: float, freq_end: float, duration: float, amp: float, wave: String) -> AudioStreamWAV:
	var sample_count: int = maxi(1, int(duration * float(MIX_RATE)))
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	var phase: float = 0.0

	for i: int in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(MIX_RATE)
		var env: float = (1.0 - t) * minf(1.0, float(i) / 60.0)
		var s: float = 0.0
		match wave:
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			"noise_mix":
				s = sin(phase) * 0.55 + randf_range(-0.45, 0.45)
			_:
				s = sin(phase)
		var pcm: int = clampi(int(s * amp * env * 32767.0), -32767, 32767)
		bytes.encode_s16(i * 2, pcm)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = bytes
	return stream


func _make_arp(freqs: Array[float], note_duration: float, amp: float) -> AudioStreamWAV:
	var per_note: int = maxi(1, int(note_duration * float(MIX_RATE)))
	var total_samples: int = per_note * freqs.size()
	var bytes := PackedByteArray()
	bytes.resize(total_samples * 2)

	var write_idx: int = 0
	for freq: float in freqs:
		var phase: float = 0.0
		for i: int in range(per_note):
			var t: float = float(i) / float(per_note)
			phase += TAU * freq / float(MIX_RATE)
			var env: float = (1.0 - t * 0.85) * minf(1.0, float(i) / 40.0)
			var s: float = sin(phase) * 0.8 + sin(phase * 2.0) * 0.2
			var pcm: int = clampi(int(s * amp * env * 32767.0), -32767, 32767)
			bytes.encode_s16(write_idx * 2, pcm)
			write_idx += 1

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = bytes
	return stream
