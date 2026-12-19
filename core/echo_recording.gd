class_name EchoRecording
extends RefCounted
## Compact, frame-sampled 3D street trajectory relative to run start Z.
## Enables Echoes to replay alongside the cyclist on an endless auto-scrolling street.

var sample_interval: float = 0.05
var x_positions: PackedFloat32Array = PackedFloat32Array()
var z_offsets: PackedFloat32Array = PackedFloat32Array()
var yaws: PackedFloat32Array = PackedFloat32Array()
var dashing_flags: PackedByteArray = PackedByteArray()

var skin_id: String = "default_courier"
var body_color: Color = Color(0.22, 0.92, 1.0, 1.0)
var trail_color: Color = Color(0.22, 0.92, 1.0, 0.55)
var is_rainbow_trail: bool = false
var helmet_id: String = "classic"


func add_sample(x: float, z_rel: float, yaw: float, is_dashing: bool) -> void:
	x_positions.append(x)
	z_offsets.append(z_rel)
	yaws.append(yaw)
	dashing_flags.append(1 if is_dashing else 0)


func get_duration() -> float:
	if x_positions.size() <= 1:
		return 0.0
	return float(x_positions.size() - 1) * sample_interval


func is_valid() -> bool:
	return x_positions.size() >= 6


func sample_at(elapsed: float) -> Dictionary:
	if x_positions.is_empty():
		return {
			"x": 0.0,
			"z_offset": 0.0,
			"yaw": PI,
			"dashing": false,
		}

	var max_idx: int = x_positions.size() - 1
	if max_idx == 0 or elapsed <= 0.0:
		return {
			"x": x_positions[0],
			"z_offset": z_offsets[0],
			"yaw": yaws[0],
			"dashing": dashing_flags[0] == 1,
		}

	var exact_idx: float = elapsed / sample_interval
	var idx_a: int = int(floor(exact_idx))
	if idx_a >= max_idx:
		return {
			"x": x_positions[max_idx],
			"z_offset": z_offsets[max_idx],
			"yaw": yaws[max_idx],
			"dashing": dashing_flags[max_idx] == 1,
		}

	var idx_b: int = idx_a + 1
	var t: float = exact_idx - float(idx_a)
	return {
		"x": lerpf(x_positions[idx_a], x_positions[idx_b], t),
		"z_offset": lerpf(z_offsets[idx_a], z_offsets[idx_b], t),
		"yaw": lerp_angle(yaws[idx_a], yaws[idx_b], t),
		"dashing": dashing_flags[idx_a] == 1 or dashing_flags[idx_b] == 1,
	}


static func create_synthetic_runner(lane_center: float, sway_amp: float, sway_freq: float, forward_speed: float, duration: float, p_body_color: Color) -> EchoRecording:
	var rec := EchoRecording.new()
	rec.sample_interval = GameConfig.ECHO_SAMPLE_INTERVAL
	rec.skin_id = "synthetic_cyclist"
	rec.body_color = p_body_color
	rec.trail_color = Color(p_body_color.r, p_body_color.g, p_body_color.b, 0.45)

	var steps: int = maxi(10, int(duration / rec.sample_interval))
	for i: int in range(steps):
		var t: float = float(i) * rec.sample_interval
		var x: float = clampf(lane_center + sin(t * sway_freq) * sway_amp, -GameConfig.PLAYABLE_HALF_X + 0.5, GameConfig.PLAYABLE_HALF_X - 0.5)
		var dx: float = cos(t * sway_freq) * sway_amp * sway_freq
		var yaw: float = atan2(dx, -forward_speed)
		rec.add_sample(x, -t * forward_speed, yaw, false)
	return rec
