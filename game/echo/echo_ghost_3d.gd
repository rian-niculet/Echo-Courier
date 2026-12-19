class_name EchoGhost3D
extends Node3D
## Active 3D Echo cyclist using sculpted Courier Bicycle + CC0 Kenney 3D rider in holographic material.

const ModelLibrary = preload("res://core/model_library.gd")

signal hit_player(echo: EchoGhost3D)
signal near_miss_triggered(echo: EchoGhost3D, world_pos: Vector3)
signal dash_wake_spawned(world_pos: Vector3)

var recording: EchoRecording
var echo_index: int = 0
var is_boss: bool = false
var _target_player: Player3D
var _is_interceptor: bool = false

var _playback_time: float = 0.0
var _race_time: float = 0.0
var _duration: float = 0.0
var _telegraph_timer: float = 0.0
var _stun_timer: float = 0.0
var _overdrive_timer: float = 0.0
var _magnet_timer: float = 0.0
var _stolen_coins: int = 0
var _near_miss_cooldown: float = 0.0

var _dash_burst_timer: float = 0.0
var _dash_cooldown: float = 2.8
var _was_rec_dashing: bool = false
var _locked_x: float = 0.0
var _x_locked: bool = false

var _prev_x: float = 0.0
var _visual_yaw: float = PI
var _active: bool = false
var _player_in_near_zone: bool = false
var _hit_during_pass: bool = false

var _trail_points: PackedVector3Array = PackedVector3Array()
var _trail_imm := ImmediateMesh.new()
var _ghost_mat := StandardMaterial3D.new()
var _ring_mat := StandardMaterial3D.new()
var _trail_mat := StandardMaterial3D.new()
var _ghost_bike_rear: Node3D
var _ghost_bike_front: Node3D
var _ghost_bike_crank: Node3D
var _ghost_rider_skel: Skeleton3D
var _ghost_pedal_phase: float = 0.0
var _ghost_helmet_mount: Node3D

@onready var _tag_label: Label3D = $TagLabel
@onready var _visual_pivot: Node3D = $VisualPivot
@onready var _rear_wheel: MeshInstance3D = $VisualPivot/RearWheel
@onready var _front_wheel: MeshInstance3D = $VisualPivot/FrontWheel
@onready var _frame_mesh: MeshInstance3D = $VisualPivot/FrameMesh
@onready var _body_mesh: MeshInstance3D = $VisualPivot/BodyMesh
@onready var _head_mesh: MeshInstance3D = $VisualPivot/HeadMesh
@onready var _hazard_ring: MeshInstance3D = $VisualPivot/HazardRing
@onready var _near_ring: MeshInstance3D = $VisualPivot/NearRing
@onready var _telegraph_ring: MeshInstance3D = $TelegraphRing
@onready var _trail_mesh: MeshInstance3D = $TrailMesh
@onready var _hit_area: Area3D = $HitArea
@onready var _near_miss_area: Area3D = $NearMissArea


func _ready() -> void:
	_hit_area.add_to_group("echo_collector")
	_hit_area.area_entered.connect(_on_hit_area_entered)
	_near_miss_area.area_entered.connect(_on_near_miss_entered)
	_near_miss_area.area_exited.connect(_on_near_miss_exited)

	_trail_mesh.top_level = true
	_trail_mesh.global_position = Vector3.ZERO
	_trail_mesh.mesh = _trail_imm

	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mesh.material_override = _trail_mat

	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.emission_enabled = true
	for m: MeshInstance3D in [_rear_wheel, _front_wheel, _frame_mesh, _body_mesh, _head_mesh]:
		m.material_override = _ghost_mat

	_ghost_helmet_mount = _head_mesh
	_setup_cc0_ghost_rig()

	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hazard_ring.material_override = _ring_mat
	_telegraph_ring.material_override = _ring_mat


func _setup_cc0_ghost_rig() -> void:
	var bike_parts: Dictionary = ModelLibrary.build_courier_bicycle(_ghost_mat, _ghost_mat, _ghost_mat)
	var bike_root: Node3D = bike_parts["root"] as Node3D
	_visual_pivot.add_child(bike_root)
	_ghost_bike_rear = bike_parts["rear_wheel"] as Node3D
	_ghost_bike_front = bike_parts["front_wheel"] as Node3D
	_ghost_bike_crank = bike_parts["crank_pivot"] as Node3D
	ModelLibrary.apply_material_override_recursive(bike_root, _ghost_mat)

	var rider: Node3D = ModelLibrary.instantiate_glb("res://assets/models/rider/character-skate-girl.glb")
	if rider == null:
		rider = ModelLibrary.instantiate_glb("res://assets/models/rider/character-skate-boy.glb")
	if rider != null:
		for m: MeshInstance3D in [_rear_wheel, _front_wheel, _frame_mesh, _body_mesh, _head_mesh]:
			m.visible = false
		rider.position = Vector3(0.0, 0.69, -0.24)
		rider.scale = Vector3.ONE * 1.52
		ModelLibrary.apply_material_override_recursive(rider, _ghost_mat)
		_visual_pivot.add_child(rider)

		var ap: AnimationPlayer = ModelLibrary.find_animation_player(rider)
		if ap != null:
			ap.stop()
		_ghost_rider_skel = ModelLibrary.find_skeleton(rider)
		if _ghost_rider_skel != null:
			var b_torso: int = _ghost_rider_skel.find_bone("torso")
			var b_arm_l: int = _ghost_rider_skel.find_bone("arm-left")
			var b_arm_r: int = _ghost_rider_skel.find_bone("arm-right")
			var b_head: int = _ghost_rider_skel.find_bone("head")
			if b_torso >= 0:
				_ghost_rider_skel.set_bone_pose_rotation(b_torso, Quaternion.from_euler(Vector3(0.38, 0.0, 0.0)))
			if b_arm_l >= 0:
				_ghost_rider_skel.set_bone_pose_rotation(b_arm_l, Quaternion.from_euler(Vector3(0.10, -1.08, -0.36)))
			if b_arm_r >= 0:
				_ghost_rider_skel.set_bone_pose_rotation(b_arm_r, Quaternion.from_euler(Vector3(0.10, 1.08, 0.36)))
			if b_head >= 0:
				_ghost_rider_skel.set_bone_pose_rotation(b_head, Quaternion.from_euler(Vector3(-0.24, 0.0, 0.0)))
				var h_attach := BoneAttachment3D.new()
				h_attach.bone_idx = b_head
				_ghost_rider_skel.add_child(h_attach)
				var mount := Node3D.new()
				mount.position = Vector3(0.0, 0.24, 0.01)
				mount.scale = Vector3.ONE * 0.72
				h_attach.add_child(mount)
				_ghost_helmet_mount = mount


func setup(p_recording: EchoRecording, p_index: int, p_player: Player3D, p_is_boss: bool = false) -> void:
	recording = p_recording
	echo_index = p_index
	is_boss = p_is_boss
	_target_player = p_player
	_duration = maxf(0.3, recording.get_duration())
	_is_interceptor = false
	_tag_label.text = "GOLDEN BOSS RIVAL!" if is_boss else ("ECHO #%d" % (p_index + 1))
	_tag_label.modulate = Color(1.0, 0.86, 0.24, 1.0) if is_boss else Color(1.0, 0.45, 0.72, 1.0)
	scale = Vector3.ONE * (1.16 if is_boss else 1.0)
	_apply_ghost_style()

	var initial_dist: float = 9.0 + float(p_index) * 3.8
	_spawn_ahead(initial_dist, 0.40)


func stun(duration: float) -> void:
	_stun_timer = maxf(_stun_timer, duration)
	_dash_burst_timer = 0.0
	_set_hazards_enabled(false)
	_update_visual_state()


func is_stunned() -> bool:
	return _stun_timer > 0.0


func apply_overdrive(duration: float) -> void:
	_overdrive_timer = maxf(_overdrive_timer, duration)
	_dash_cooldown = minf(_dash_cooldown, 1.4)


func apply_magnet(duration: float) -> void:
	_magnet_timer = maxf(_magnet_timer, duration)
	if not is_in_group("echo_magnet_active"):
		add_to_group("echo_magnet_active")


func has_magnet() -> bool:
	return _magnet_timer > 0.0


func add_stolen_coins(amount: int) -> void:
	_stolen_coins += amount


func pop_stolen_coins() -> int:
	var c: int = _stolen_coins
	_stolen_coins = 0
	return c


func _spawn_ahead(distance_ahead: float, telegraph_duration: float) -> void:
	_active = false
	_telegraph_timer = telegraph_duration
	_player_in_near_zone = false
	_hit_during_pass = false
	_x_locked = false
	_dash_burst_timer = 0.0
	_dash_cooldown = randf_range(4.8, 7.2)
	_trail_points.clear()
	_trail_imm.clear_surfaces()
	_set_hazards_enabled(false)

	var sample: Dictionary = recording.sample_at(fposmod(_playback_time, _duration))
	var px: float = float(sample["x"])
	_prev_x = px
	_locked_x = px
	var base_z: float = _target_player.global_position.z if is_instance_valid(_target_player) else 0.0
	global_position = Vector3(px, 0.0, base_z - distance_ahead)
	_visual_yaw = 0.0 if _is_interceptor else PI
	_visual_pivot.rotation.y = _visual_yaw
	_update_visual_state()


func _set_hazards_enabled(enabled: bool) -> void:
	_hit_area.set_deferred("monitoring", enabled)
	_hit_area.set_deferred("monitorable", enabled)
	_near_miss_area.set_deferred("monitoring", enabled)


func _process(delta: float) -> void:
	if recording == null:
		return

	_race_time += delta
	_near_miss_cooldown = maxf(0.0, _near_miss_cooldown - delta)
	_overdrive_timer = maxf(0.0, _overdrive_timer - delta)
	if _magnet_timer > 0.0:
		_magnet_timer = maxf(0.0, _magnet_timer - delta)
		if _magnet_timer <= 0.0 and is_in_group("echo_magnet_active"):
			remove_from_group("echo_magnet_active")

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		# Stunned Echo slows down sharply; racers stay out of instant re-hit
		if not _is_interceptor:
			global_position.z -= 4.0 * delta
		if _stun_timer <= 0.0 and _telegraph_timer <= 0.0:
			_active = true
			_set_hazards_enabled(true)
		_update_visual_state()
		return

	if _telegraph_timer > 0.0:
		_telegraph_timer = maxf(0.0, _telegraph_timer - delta)
		var t: float = clampf(_telegraph_timer / 0.5, 0.0, 1.0)
		var s: float = 0.75 + t * 1.2
		_telegraph_ring.scale = Vector3(s, 1.0, s)
		if _telegraph_timer <= 0.0:
			_active = true
			_set_hazards_enabled(true)
		_update_visual_state()
		return

	_playback_time = fposmod(_playback_time + delta * 0.72, _duration)
	var sample: Dictionary = recording.sample_at(_playback_time)
	var rec_x: float = float(sample["x"])
	var rec_dash: bool = bool(sample["dashing"])

	var target_x: float = rec_x
	var dz: float = 0.0

	if _is_interceptor:
		# Rides toward the player and steers toward player's lane until 12m out, then locks fairly
		var dist_ahead: float = (_target_player.global_position.z - global_position.z) if is_instance_valid(_target_player) else 20.0
		if is_instance_valid(_target_player) and dist_ahead > 12.0 and not _x_locked:
			var hunt_x: float = lerpf(rec_x, _target_player.global_position.x, 0.55)
			target_x = lerpf(global_position.x, hunt_x, clampf(delta * 3.2, 0.0, 1.0))
			_locked_x = target_x
		else:
			_x_locked = true
			target_x = _locked_x
		dz = 5.4 * delta
	else:
		# Active Shadow Racer: smooth, readable pace in front of player; subtly contests nearby power-ups
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
		if ((rec_dash and not _was_rec_dashing) or _dash_cooldown <= 0.0) and _dash_burst_timer <= 0.0:
			_dash_burst_timer = 0.24
			_dash_cooldown = randf_range(1.8, 2.8) if _overdrive_timer > 0.0 else randf_range(5.2, 7.5)
			dash_wake_spawned.emit(global_position)
		_was_rec_dashing = rec_dash

		var pace_mult: float = _target_player.speed_multiplier if is_instance_valid(_target_player) else 1.0
		var carry_mult: float = GameConfig.CYCLIST_CARRY_SPEED_MULT if (is_instance_valid(_target_player) and _target_player.carrying_package) else 1.0
		var player_fwd: float = GameConfig.CYCLIST_FORWARD_SPEED * pace_mult * carry_mult
		var base_fwd: float = player_fwd * (1.06 if _overdrive_timer > 0.0 else 0.88)
		if is_instance_valid(_target_player):
			var dist_ahead: float = _target_player.global_position.z - global_position.z
			# Without manual W/S throttle, echoes cycle between riding ahead in sight and coasting
			# right back to the player so you regularly catch up for Close Calls & Echo Disrupts.
			var cycle_phase: float = fposmod(_race_time * 0.28 + float(echo_index) * 0.42, 1.0)
			if cycle_phase < 0.45:
				# Coast phase: slower than player so you smoothly overtake them
				base_fwd = player_fwd * 0.62
			else:
				# Cruise phase: hold a visible, reachable gap in front (3.5m..8.5m)
				var target_gap: float = 4.2 + float(echo_index % 3) * 1.8
				var correction: float = clampf((target_gap - dist_ahead) * 0.65, -3.8, 1.8)
				base_fwd = player_fwd + correction
				if _overdrive_timer > 0.0:
					base_fwd *= 1.06

			# Hard cap so echoes never run away off-screen when player has no throttle
			if dist_ahead > 10.5:
				base_fwd = minf(base_fwd, player_fwd * 0.52)

			if dist_ahead < -6.5:
				_spawn_ahead(11.5 + float(echo_index % 2) * 3.0, 0.35)
				return

		if _dash_burst_timer > 0.0:
			_dash_burst_timer = maxf(0.0, _dash_burst_timer - delta)
			if is_instance_valid(_target_player) and (_target_player.global_position.z - global_position.z) < 5.5:
				base_fwd += 1.6

		# Nudge gently toward a PowerUp3D directly ahead in the street so ghosts race for power-ups
		var steered_target_x: float = rec_x
		for pu: Node in get_tree().get_nodes_in_group("powerup_pickup"):
			if pu is Node3D:
				var dz_pu: float = global_position.z - (pu as Node3D).global_position.z
				if dz_pu > 0.5 and dz_pu < 13.0:
					steered_target_x = lerpf(rec_x, (pu as Node3D).global_position.x, 0.72)
					break

		dz = -base_fwd * delta
		target_x = move_toward(global_position.x, steered_target_x, (7.4 if _overdrive_timer > 0.0 else 5.8) * delta)

	target_x = clampf(target_x, -GameConfig.PLAYABLE_HALF_X + 0.3, GameConfig.PLAYABLE_HALF_X - 0.3)
	var dx: float = target_x - _prev_x
	_prev_x = target_x

	global_position.x = target_x
	global_position.z += dz

	var vel_vec := Vector2(dx / maxf(delta, 0.001), dz / maxf(delta, 0.001))
	if vel_vec.length_squared() > 0.1:
		var target_yaw: float = atan2(vel_vec.x, vel_vec.y)
		_visual_yaw = lerp_angle(_visual_yaw, target_yaw, clampf(delta * 10.0, 0.0, 1.0))
	_visual_pivot.rotation.y = _visual_yaw
	_visual_pivot.rotation.z = clampf(-vel_vec.x * 0.04, -0.32, 0.32)

	var spin: float = absf(dz) / 0.31
	_rear_wheel.rotate_x(spin)
	_front_wheel.rotate_x(spin)
	if is_instance_valid(_ghost_bike_rear):
		_ghost_bike_rear.rotate_x(spin)
	if is_instance_valid(_ghost_bike_front):
		_ghost_bike_front.rotate_x(spin)
	_ghost_pedal_phase += spin * 0.42
	if is_instance_valid(_ghost_bike_crank):
		_ghost_bike_crank.rotation.x = _ghost_pedal_phase
	if _ghost_rider_skel != null:
		var bl: int = _ghost_rider_skel.find_bone("leg-left")
		var br: int = _ghost_rider_skel.find_bone("leg-right")
		if bl >= 0:
			_ghost_rider_skel.set_bone_pose_rotation(bl, Quaternion.from_euler(Vector3(-0.74 + sin(_ghost_pedal_phase) * 0.44, 0.0, 0.0)))
		if br >= 0:
			_ghost_rider_skel.set_bone_pose_rotation(br, Quaternion.from_euler(Vector3(-0.74 + sin(_ghost_pedal_phase + PI) * 0.44, 0.0, 0.0)))

	if _is_interceptor and is_instance_valid(_target_player) and global_position.z > _target_player.global_position.z + 10.5:
		_spawn_ahead(randf_range(34.0, 44.0), 0.35)
		return

	_update_trail()
	_update_visual_state()


func _update_visual_state() -> void:
	var in_telegraph: bool = _telegraph_timer > 0.0
	_telegraph_ring.visible = in_telegraph
	_visual_pivot.visible = not in_telegraph
	_tag_label.visible = not in_telegraph

	if is_stunned():
		_ghost_mat.albedo_color = Color(0.45, 0.92, 1.0, 0.72)
		_ghost_mat.emission = Color(0.45, 0.92, 1.0, 1.0)
		_ring_mat.albedo_color = Color(0.45, 0.95, 1.0, 0.9)
		_near_ring.visible = false
	elif _overdrive_timer > 0.0:
		_ghost_mat.albedo_color = Color(0.28, 0.98, 0.58, 0.85)
		_ghost_mat.emission = Color(0.28, 0.98, 0.58, 1.0)
		_ring_mat.albedo_color = Color(0.28, 0.98, 0.58, 0.95)
		_near_ring.visible = true
	elif _magnet_timer > 0.0:
		_ghost_mat.albedo_color = Color(1.0, 0.84, 0.24, 0.85)
		_ghost_mat.emission = Color(1.0, 0.84, 0.24, 1.0)
		_ring_mat.albedo_color = Color(1.0, 0.84, 0.24, 0.95)
		_near_ring.visible = true
	elif _dash_burst_timer > 0.0:
		_ghost_mat.albedo_color = Color(1.0, 0.95, 1.0, 0.9)
		_ghost_mat.emission = Color.WHITE
		_ring_mat.albedo_color = Color(1.0, 0.85, 0.3, 0.95)
		_near_ring.visible = true
	else:
		var base_col: Color = Color(1.0, 0.82, 0.20, 1.0) if is_boss else (recording.body_color if recording != null else Color(1.0, 0.3, 0.55, 1.0))
		var tint: Color = base_col if is_boss else base_col.lerp(Color(1.0, 0.28, 0.62, 1.0), 0.45)
		_ghost_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.88 if is_boss else 0.78)
		_ghost_mat.emission = tint
		_ring_mat.albedo_color = Color(1.0, 0.86, 0.24, 0.96) if is_boss else Color(1.0, 0.25, 0.58, 0.9)
		_near_ring.visible = true


func _apply_ghost_style() -> void:
	var base_col: Color = recording.body_color if recording != null else Color(1.0, 0.3, 0.55, 1.0)
	var tint: Color = base_col.lerp(Color(1.0, 0.28, 0.62, 1.0), 0.45)
	_ghost_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.78)
	_ghost_mat.emission = tint
	_ghost_mat.emission_energy_multiplier = 1.45
	_build_ghost_helmet()


func _build_ghost_helmet() -> void:
	var mount: Node3D = _ghost_helmet_mount if is_instance_valid(_ghost_helmet_mount) else _head_mesh
	for c: Node in mount.get_children():
		c.queue_free()
	var hid: String = recording.helmet_id if recording != null else "classic"
	var acc := MeshInstance3D.new()
	acc.material_override = _ghost_mat
	match hid:
		"aero_racer":
			var m := PrismMesh.new()
			m.size = Vector3(0.10, 0.14, 0.28)
			acc.mesh = m
			acc.position = Vector3(0.0, 0.12, -0.14)
			acc.rotation = Vector3(-0.35, 0.0, 0.0)
			mount.add_child(acc)
		"cyber_visor":
			var m := BoxMesh.new()
			m.size = Vector3(0.32, 0.10, 0.22)
			acc.mesh = m
			acc.position = Vector3(0.0, 0.02, 0.12)
			mount.add_child(acc)
		"gold_crown":
			var m := CylinderMesh.new()
			m.top_radius = 0.17
			m.bottom_radius = 0.14
			m.height = 0.12
			acc.mesh = m
			acc.position = Vector3(0.0, 0.20, 0.0)
			mount.add_child(acc)
		"twin_fin":
			for side: float in [-1.0, 1.0]:
				var fin := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(0.05, 0.18, 0.22)
				fin.mesh = pm
				fin.material_override = _ghost_mat
				fin.position = Vector3(side * 0.12, 0.14, -0.06)
				fin.rotation = Vector3(-0.25, 0.0, -side * 0.22)
				mount.add_child(fin)
		"halo_ring":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.18
			tm.outer_radius = 0.23
			acc.mesh = tm
			acc.position = Vector3(0.0, 0.30, 0.0)
			mount.add_child(acc)


func _update_trail() -> void:
	_trail_points.append(global_position + Vector3(0.0, 0.14, 0.0))
	while _trail_points.size() > 10:
		_trail_points.remove_at(0)

	_trail_imm.clear_surfaces()
	if _trail_points.size() < 2:
		return

	var rainbow: bool = recording != null and recording.is_rainbow_trail
	var base_col: Color = recording.trail_color if recording != null else Color(1.0, 0.28, 0.55, 0.55)
	_trail_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(_trail_points.size()):
		var t: float = float(i) / float(_trail_points.size() - 1)
		var p: Vector3 = _trail_points[i]
		var fwd: Vector3 = (_trail_points[mini(i + 1, _trail_points.size() - 1)] - _trail_points[maxi(i - 1, 0)])
		fwd.y = 0.0
		if fwd.length_squared() < 0.0001:
			fwd = Vector3.FORWARD
		else:
			fwd = fwd.normalized()
		var side: Vector3 = Vector3(-fwd.z, 0.0, fwd.x) * (0.16 * t)
		var col: Color
		if rainbow:
			var hue: float = fposmod(_race_time * 0.85 + t * 0.65, 1.0)
			col = Color.from_hsv(hue, 0.88, 1.0, 0.58 * t)
		else:
			col = Color(base_col.r, base_col.g, base_col.b, 0.55 * t)
		_trail_imm.surface_set_color(col)
		_trail_imm.surface_add_vertex(p - side)
		_trail_imm.surface_set_color(col)
		_trail_imm.surface_add_vertex(p + side)
	_trail_imm.surface_end()


func _on_hit_area_entered(area: Area3D) -> void:
	if not _active or is_stunned():
		return
	if area.is_in_group("player_hurtbox"):
		_hit_during_pass = true
		hit_player.emit(self)


func _on_near_miss_entered(area: Area3D) -> void:
	if not _active or is_stunned():
		return
	if area.is_in_group("player_hurtbox"):
		_player_in_near_zone = true
		_hit_during_pass = false


func _on_near_miss_exited(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		if _active and not is_stunned() and _player_in_near_zone and not _hit_during_pass and _near_miss_cooldown <= 0.0:
			_near_miss_cooldown = GameConfig.ECHO_NEAR_MISS_COOLDOWN
			near_miss_triggered.emit(self, global_position)
		_player_in_near_zone = false
