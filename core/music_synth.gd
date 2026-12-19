extends Node
## Lightweight procedural Sunset-Synthwave background music generator.
## Synthesizes a seamless 8-bar 116 BPM warm arcade loop in memory (zero external audio deps)
## with dynamic volume and tempo intensity for Menu vs Active Run vs Low-Time Urgency.

const MIX_RATE: int = 22050
const BPM: float = 116.0

var _player: AudioStreamPlayer
var _enabled: bool = true
var _target_db: float = -15.5
var _target_pitch: float = 0.97


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = &"Master"
	_player.volume_db = -16.0
	_player.pitch_scale = 0.97
	add_child(_player)
	_player.stream = _generate_sunset_loop()
	if _enabled:
		_player.play()


func set_enabled(on: bool) -> void:
	_enabled = on
	if _player == null:
		return
	if _enabled:
		if not _player.playing:
			_player.play()
	else:
		_player.stop()


func set_intensity(in_run: bool, urgent_or_overdrive: bool) -> void:
	if not in_run:
		_target_db = -16.0
		_target_pitch = 0.97
	elif urgent_or_overdrive:
		_target_db = -11.0
		_target_pitch = 1.05
	else:
		_target_db = -12.2
		_target_pitch = 1.0


func _process(delta: float) -> void:
	if _player == null or not _player.playing:
		return
	_player.volume_db = lerpf(_player.volume_db, _target_db, clampf(delta * 3.5, 0.0, 1.0))
	_player.pitch_scale = lerpf(_player.pitch_scale, _target_pitch, clampf(delta * 3.5, 0.0, 1.0))


func _generate_sunset_loop() -> AudioStreamWAV:
	# 4 bars (16 beats, 32 eighth-notes) warm Sunset-Arcade groove: Fmaj7 -> G6 -> Em7 -> Am7
	var eighth_sec: float = (60.0 / BPM) * 0.5
	var steps: int = 32
	var samples_per_step: int = maxi(1, int(round(eighth_sec * float(MIX_RATE))))
	var total_samples: int = samples_per_step * steps

	var bytes := PackedByteArray()
	bytes.resize(total_samples * 2)

	var bass_roots: Array[float] = [87.31, 98.00, 82.41, 110.00] # F2, G2, E2, A2
	var chords: Array = [
		[261.63, 329.63, 392.00], # Fmaj7 upper (C4 E4 G4)
		[293.66, 392.00, 493.88], # G6 (D4 G4 B4)
		[246.94, 329.63, 392.00], # Em7 (B3 E4 G4)
		[261.63, 329.63, 440.00], # Am7 (C4 E4 A4)
	]
	var arp_pattern: Array[int] = [0, 1, 2, 1, 2, 0, 1, 2]

	var bass_phase: float = 0.0
	var arp_phase: float = 0.0
	var pad_p0: float = 0.0
	var pad_p1: float = 0.0
	var pad_p2: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42024

	for step_idx: int in range(steps):
		var bar: int = int(floor(float(step_idx) / 8.0))
		var step_in_bar: int = step_idx % 8
		var root_f: float = bass_roots[bar]
		var bass_f: float = root_f * (2.0 if (step_in_bar % 2 == 1) else 1.0)
		var chord: Array = chords[bar]
		var arp_f: float = float(chord[arp_pattern[step_in_bar]]) * 2.0
		var is_kick: bool = (step_in_bar % 2 == 0)
		var is_hat: bool = (step_in_bar % 2 == 1)

		var kick_phase: float = 0.0
		for i: int in range(samples_per_step):
			var sample_idx: int = step_idx * samples_per_step + i
			var t: float = float(i) / float(samples_per_step)
			var dt: float = 1.0 / float(MIX_RATE)

			# Driving warm analog octave bass
			bass_phase += TAU * bass_f * dt
			var bass_env: float = (1.0 - t * 0.72) * minf(1.0, float(i) / 45.0)
			var bass_sig: float = (sin(bass_phase) * 0.75 + sin(bass_phase * 2.0) * 0.25) * 0.24 * bass_env

			# Warm electric-piano pad triad
			pad_p0 += TAU * float(chord[0]) * dt
			pad_p1 += TAU * float(chord[1]) * dt
			pad_p2 += TAU * float(chord[2]) * dt
			var pad_sig: float = (sin(pad_p0) + sin(pad_p1) + sin(pad_p2)) * 0.055

			# Dreamy sunset arpeggio pluck
			arp_phase += TAU * arp_f * dt
			var arp_env: float = exp(-t * 4.2) * minf(1.0, float(i) / 35.0)
			var arp_sig: float = sin(arp_phase) * 0.11 * arp_env

			# Soft punchy kick + crisp off-beat hat
			var drum_sig: float = 0.0
			if is_kick and t < 0.45:
				var kt: float = t / 0.45
				var kf: float = lerpf(135.0, 44.0, kt)
				kick_phase += TAU * kf * dt
				drum_sig += sin(kick_phase) * (1.0 - kt) * 0.26
			elif is_hat and t < 0.18:
				var ht: float = t / 0.18
				drum_sig += rng.randf_range(-1.0, 1.0) * (1.0 - ht) * 0.065

			var mix: float = clampf(bass_sig + pad_sig + arp_sig + drum_sig, -0.95, 0.95)
			bytes.encode_s16(sample_idx * 2, int(mix * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_samples
	wav.data = bytes
	return wav
