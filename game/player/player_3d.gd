class_name Player3D
extends CharacterBody3D
## Auto-scrolling 3D bicycle courier controller (Subway-Surfers-style forward progression).
## Uses CC0 Kenney 3D character rig + sculpted tubular road bicycle, live bone pedaling, and trails.

const ModelLibrary = preload("res://core/model_library.gd")

signal dashed
signal carry_state_changed(carrying: bool)
signal wall_hit(hit_pos: Vector3)

@export var forward_speed: float = GameConfig.CYCLIST_FORWARD_SPEED
@export var lateral_speed: float = GameConfig.CYCLIST_LATERAL_SPEED
@export var dash_duration: float = GameConfig.PLAYER_DASH_DURATION
@export var dash_cooldown: float = GameConfig.PLAYER_DASH_COOLDOWN

var skin_id: String = "default_courier"
var body_color: Color = Color(0.22, 0.92, 1.0, 1.0)
var trail_color: Color = Color(0.22, 0.92, 1.0, 0.72)
var is_rainbow_trail: bool = false
var helmet_id: String = "classic"
var helmet_color: Color = Color(0.98, 0.96, 0.92, 1.0)
var helmet_accent: Color = Color(0.22, 0.74, 0.96, 1.0)

var is_active: bool = false
var dash_enabled: bool = true
var dash_cooldown_multiplier: float = 1.0
var speed_multiplier: float = 1.0
var carrying_package: bool = false:
	set(value):
		if carrying_package != value:
			carrying_package = value
			carry_state_changed.emit(carrying_package)
			if is_instance_valid(_package_mesh) and _rider_model == null:
				_package_mesh.visible = carrying_package
			if is_instance_valid(_bike_parcel_holder):
				_bike_parcel_holder.visible = carrying_package

var joystick_vector: Vector2 = Vector2.ZERO
var overdrive_timer: float = 0.0
var magnet_timer: float = 0.0
var invuln_timer: float = 0.0
var emp_jam_timer: float = 0.0
var run_start_z: float = 0.0

var _visual_yaw: float = PI
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_buffer_timer: float = 0.0
var _dash_lateral_dir: float = 0.0
var _startup_grace: float = 0.0
var _pedal_phase: float = 0.0

var _recording: EchoRecording
var _sample_accum: float = 0.0
var _trail_points: PackedVector3Array = PackedVector3Array()
var _trail_imm := ImmediateMesh.new()
var _scarf_imm := ImmediateMesh.new()
var _scarf_mesh: MeshInstance3D
var _dust_particles: CPUParticles3D
var _headlight_mesh: MeshInstance3D
var _headlight_mat := StandardMaterial3D.new()
var _headlight_beam: MeshInstance3D
var _headlight_beam_mat := StandardMaterial3D.new()
var _headlight_spot: SpotLight3D
var _hop_timer: float = 0.0
var _stunt_timer: float = 0.0
var _super_flip_active: bool = false
var _super_flip_progress: float = 0.0
var _shield_active: bool = false
var _shield_mesh: MeshInstance3D
var _wobble_timer: float = 0.0
var _torso_base_rot_x: float = 0.384
var _death_tween: Tween
var _helmet_addon_root: Node3D
var _rider_model: Node3D
var _active_rider_id: String = ""
var _rider_skel: Skeleton3D
var _rider_anim: AnimationPlayer
var _bone_torso: int = -1
var _bone_head: int = -1
var _bone_arm_l: int = -1
var _bone_arm_r: int = -1
var _bone_leg_l: int = -1
var _bone_leg_r: int = -1
var _bike_rear_wheel: Node3D
var _bike_front_wheel: Node3D
var _bike_steer_pivot: Node3D
var _bike_crank_pivot: Node3D
var _bike_parcel_holder: Node3D
var _cutscene_crate: Node3D
var _cutscene_stage: int = 0
const RIDER_SADDLE_POS: Vector3 = Vector3(0.0, 0.69, -0.24)
var _helmet_mat := StandardMaterial3D.new()
var _body_mat := StandardMaterial3D.new()
var _trail_mat := StandardMaterial3D.new()
var _scarf_mat := StandardMaterial3D.new()
var _guide_mat := StandardMaterial3D.new()

var _guide_active: bool = false
var _guide_target: Vector3 = Vector3.ZERO

@onready var _guide_pivot: Node3D = $GuidePivot
@onready var _arrow_mesh: MeshInstance3D = $GuidePivot/ArrowMesh
@onready var _visual_pivot: Node3D = $VisualPivot
@onready var _rear_wheel: Node3D = $VisualPivot/RearWheelPivot
@onready var _front_wheel: Node3D = $VisualPivot/FrontWheelPivot
@onready var _handlebar: MeshInstance3D = $VisualPivot/Handlebar
@onready var _left_leg: Node3D = $VisualPivot/LeftLeg
@onready var _right_leg: Node3D = $VisualPivot/RightLeg
@onready var _torso_mesh: MeshInstance3D = $VisualPivot/TorsoMesh
@onready var _helmet_mesh: MeshInstance3D = $VisualPivot/HelmetMesh
@onready var _bike_frame: MeshInstance3D = $VisualPivot/BikeFrame
@onready var _package_mesh: MeshInstance3D = $VisualPivot/PackageMesh
@onready var _magnet_ring: MeshInstance3D = $VisualPivot/MagnetRing
@onready var _overdrive_ring: MeshInstance3D = $VisualPivot/OverdriveRing
@onready var _trail_mesh: MeshInstance3D = $TrailMesh
@onready var _hurtbox: Area3D = $Hurtbox


func _ready() -> void:
	_hurtbox.add_to_group("player_hurtbox")
	_trail_mesh.top_level = true
	_trail_mesh.global_position = Vector3.ZERO
	_trail_mesh.mesh = _trail_imm

	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mesh.material_override = _trail_mat

	_torso_mesh.material_override = _body_mat
	_bike_frame.material_override = _body_mat
	_helmet_mesh.material_override = _helmet_mat
	_torso_base_rot_x = _torso_mesh.rotation.x
	_helmet_addon_root = Node3D.new()
	_helmet_mesh.add_child(_helmet_addon_root)
	_guide_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_mesh.material_override = _guide_mat
	_setup_cc0_cyclist_and_bike()
	_setup_live_details()
	_apply_skin_colors()


func _setup_cc0_cyclist_and_bike() -> void:
	# Upgrade 3D objective guide arrow with CC0 arrow model if available
	var cc0_arrow: Node3D = ModelLibrary.instantiate_glb("res://assets/models/props/arrow.glb")
	if cc0_arrow != null:
		_arrow_mesh.visible = false
		cc0_arrow.position = Vector3(0.0, 0.18, 1.45)
		cc0_arrow.scale = Vector3.ONE * 0.85
		ModelLibrary.apply_material_override_recursive(cc0_arrow, _guide_mat)
		_guide_pivot.add_child(cc0_arrow)

	# Build sculpted tubular road bicycle with CC0 racing wheel hubs & rear cargo crate
	var bike_parts: Dictionary = ModelLibrary.build_courier_bicycle(_body_mat)
	var bike_root: Node3D = bike_parts["root"] as Node3D
	_visual_pivot.add_child(bike_root)
	_bike_rear_wheel = bike_parts["rear_wheel"] as Node3D
	_bike_front_wheel = bike_parts["front_wheel"] as Node3D
	_bike_steer_pivot = bike_parts["steer_pivot"] as Node3D
	_bike_crank_pivot = bike_parts["crank_pivot"] as Node3D
	_bike_parcel_holder = bike_parts["parcel_holder"] as Node3D
	_bike_parcel_holder.visible = carrying_package

	# Hide legacy primitive box-bike meshes
	for legacy_name: String in ["RearWheelPivot", "FrontWheelPivot", "BikeFrame", "Fork", "SeatPost", "Handlebar", "TailLight", "PackageMesh"]:
		var n: Node = _visual_pivot.get_node_or_null(legacy_name)
		if n is Node3D:
			(n as Node3D).visible = false

	# Instantiate CC0 Kenney 3D courier cyclist character with articulated Skeleton3D
	var initial_rider: String = SaveManager.get_rider_id() if SaveManager != null else "boy"
	refresh_rider_model(initial_rider)


func refresh_rider_model(rider_id: String) -> void:
	var target_id: String = rider_id if rider_id in ["boy", "girl"] else "boy"
	if _active_rider_id == target_id and is_instance_valid(_rider_model):
		return
	_active_rider_id = target_id

	# Detach customizable helmet root safely before freeing previous character skeleton
	if _helmet_addon_root != null and _helmet_addon_root.get_parent() != null:
		_helmet_addon_root.get_parent().remove_child(_helmet_addon_root)

	if is_instance_valid(_rider_model):
		_rider_model.queue_free()
		_rider_model = null
	_rider_skel = null
	_rider_anim = null
	_bone_torso = -1
	_bone_head = -1
	_bone_arm_l = -1
	_bone_arm_r = -1
	_bone_leg_l = -1
	_bone_leg_r = -1

	var glb_path: String = "res://assets/models/rider/character-skate-girl.glb" if target_id == "girl" else "res://assets/models/rider/character-skate-boy.glb"
	_rider_model = ModelLibrary.instantiate_glb(glb_path)
	if _rider_model != null:
		_torso_mesh.visible = false
		_helmet_mesh.visible = false
		_left_leg.visible = false
		_right_leg.visible = false

		_rider_model.position = RIDER_SADDLE_POS
		_rider_model.scale = Vector3.ONE * 1.52
		_visual_pivot.add_child(_rider_model)

		_rider_skel = ModelLibrary.find_skeleton(_rider_model)
		_rider_anim = ModelLibrary.find_animation_player(_rider_model)
		if _rider_anim != null:
			_rider_anim.stop()

		if _rider_skel != null:
			_bone_torso = _rider_skel.find_bone("torso")
			_bone_head = _rider_skel.find_bone("head")
			_bone_arm_l = _rider_skel.find_bone("arm-left")
			_bone_arm_r = _rider_skel.find_bone("arm-right")
			_bone_leg_l = _rider_skel.find_bone("leg-left")
			_bone_leg_r = _rider_skel.find_bone("leg-right")

			if _bone_torso >= 0:
				var back_attach := BoneAttachment3D.new()
				back_attach.bone_idx = _bone_torso
				_rider_skel.add_child(back_attach)
				var bag := MeshInstance3D.new()
				var bag_box := BoxMesh.new()
				bag_box.size = Vector3(0.18, 0.20, 0.10)
				bag.mesh = bag_box
				bag.position = Vector3(0.0, 0.11, -0.10)
				bag.material_override = _body_mat
				back_attach.add_child(bag)

			if _bone_head >= 0:
				var head_attach := BoneAttachment3D.new()
				head_attach.bone_idx = _bone_head
				_rider_skel.add_child(head_attach)
				_helmet_addon_root.position = Vector3(0.0, 0.24, 0.01)
				_helmet_addon_root.scale = Vector3.ONE * 0.72
				head_attach.add_child(_helmet_addon_root)

		_pose_rider_bones(_pedal_phase, 0.0)
	elif _helmet_addon_root != null:
		_helmet_mesh.add_child(_helmet_addon_root)


func _pose_rider_bones(pedal_angle: float, steer_vel_x: float) -> void:
	if _rider_skel == null:
		return
	if _bone_torso >= 0:
		var lean_fwd: float = 0.36 + (0.12 if is_dashing() else 0.0) + sin(pedal_angle * 2.0) * 0.03
		var sway_z: float = sin(pedal_angle) * 0.055
		_rider_skel.set_bone_pose_rotation(_bone_torso, Quaternion.from_euler(Vector3(lean_fwd, 0.0, sway_z)))
	if _bone_head >= 0:
		var look_y: float = clampf(-steer_vel_x * 0.035, -0.35, 0.35)
		_rider_skel.set_bone_pose_rotation(_bone_head, Quaternion.from_euler(Vector3(-0.26, look_y, 0.0)))
	if _bone_arm_l >= 0:
		# Reach forward from T-pose onto left bullhorn handlebar grip
		_rider_skel.set_bone_pose_rotation(_bone_arm_l, Quaternion.from_euler(Vector3(0.10, -1.08, -0.36)))
	if _bone_arm_r >= 0:
		# Reach forward from T-pose onto right bullhorn handlebar grip
		_rider_skel.set_bone_pose_rotation(_bone_arm_r, Quaternion.from_euler(Vector3(0.10, 1.08, 0.36)))
	if _bone_leg_l >= 0:
		var hip_l: float = -0.74 + sin(pedal_angle) * 0.44
		_rider_skel.set_bone_pose_rotation(_bone_leg_l, Quaternion.from_euler(Vector3(hip_l, 0.0, 0.0)))
	if _bone_leg_r >= 0:
		var hip_r: float = -0.74 + sin(pedal_angle + PI) * 0.44
		_rider_skel.set_bone_pose_rotation(_bone_leg_r, Quaternion.from_euler(Vector3(hip_r, 0.0, 0.0)))


func _setup_live_details() -> void:
	# Flowing courier scarf attached behind rider collar
	_scarf_mesh = MeshInstance3D.new()
	_scarf_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scarf_mesh.mesh = _scarf_imm
	_scarf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_scarf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scarf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_scarf_mat.vertex_color_use_as_albedo = true
	_scarf_mesh.material_override = _scarf_mat
	_visual_pivot.add_child(_scarf_mesh)

	# Glowing bicycle front headlight
	_headlight_mesh = MeshInstance3D.new()
	var hl := SphereMesh.new()
	hl.radius = 0.1
	hl.height = 0.2
	_headlight_mesh.mesh = hl
	_headlight_mesh.position = Vector3(0.0, 0.90, 0.44)
	_headlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_headlight_mat.albedo_color = Color(0.55, 0.56, 0.58, 1.0)
	_headlight_mesh.material_override = _headlight_mat
	_visual_pivot.add_child(_headlight_mesh)

	# Real SpotLight3D casting warm headlight illumination onto the asphalt & cars at night
	_headlight_spot = SpotLight3D.new()
	_headlight_spot.position = Vector3(0.0, 0.92, 0.58)
	_headlight_spot.rotation_degrees = Vector3(-14.0, 180.0, 0.0) # Shines along +Z local forward
	_headlight_spot.light_color = Color(1.0, 0.92, 0.68, 1.0)
	_headlight_spot.light_energy = 0.0
	_headlight_spot.spot_range = 16.0
	_headlight_spot.spot_angle = 36.0
	_headlight_spot.spot_attenuation = 1.25
	_headlight_spot.visible = false
	_visual_pivot.add_child(_headlight_spot)

	# Conical ground headlight beam (brightens automatically at Sunset & Night)
	_headlight_beam = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.14
	cone.bottom_radius = 1.65
	cone.height = 6.2
	cone.radial_segments = 16
	_headlight_beam.mesh = cone
	_headlight_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_headlight_beam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_headlight_beam.position = Vector3(0.0, 0.38, 3.55)
	_headlight_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_headlight_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_headlight_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_headlight_beam_mat.albedo_color = Color(1.0, 0.94, 0.68, 0.05)
	_headlight_beam.material_override = _headlight_beam_mat
	_visual_pivot.add_child(_headlight_beam)

	# Tire wind/dust puffs
	_dust_particles = CPUParticles3D.new()
	var puff := BoxMesh.new()
	puff.size = Vector3(0.11, 0.11, 0.11)
	var p_mat := StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.albedo_color = Color(0.95, 0.88, 0.78, 0.55)
	puff.material = p_mat
	_dust_particles.mesh = puff
	_dust_particles.position = Vector3(0.0, 0.12, -0.75)
	_dust_particles.amount = 14
	_dust_particles.lifetime = 0.35
	_dust_particles.direction = Vector3(0.0, 0.4, -1.0)
	_dust_particles.spread = 28.0
	_dust_particles.initial_velocity_min = 1.4
	_dust_particles.initial_velocity_max = 3.2
	_dust_particles.gravity = Vector3(0.0, 0.6, 0.0)
	_dust_particles.emitting = false
	_visual_pivot.add_child(_dust_particles)

	# Translucent cyan Aegis Shield bubble (Gadget)
	_shield_mesh = MeshInstance3D.new()
	var sh_sph := SphereMesh.new()
	sh_sph.radius = 0.98
	sh_sph.height = 1.96
	_shield_mesh.mesh = sh_sph
	_shield_mesh.position = Vector3(0.0, 0.88, 0.0)
	_shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh_mat := StandardMaterial3D.new()
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.albedo_color = Color(0.24, 0.90, 1.0, 0.18)
	_shield_mesh.material_override = sh_mat
	_shield_mesh.visible = false
	_visual_pivot.add_child(_shield_mesh)


func set_night_factor(night_f: float) -> void:
	var nf: float = clampf(night_f, 0.0, 1.0)
	var lights_on: bool = nf >= 0.35
	var intensity: float = clampf((nf - 0.30) / 0.55, 0.0, 1.0)

	_headlight_mat.albedo_color = Color(1.0, 0.95, 0.68, 1.0) if lights_on else Color(0.55, 0.56, 0.58, 1.0)
	if _headlight_beam != null:
		_headlight_beam.visible = lights_on
		_headlight_beam_mat.albedo_color = Color(1.0, 0.94, 0.68, 0.24 * intensity)
	if _headlight_spot != null:
		_headlight_spot.visible = lights_on
		_headlight_spot.light_energy = 4.2 * intensity


func trigger_hop() -> void:
	_hop_timer = 0.34


func trigger_stunt_jump() -> void:
	_stunt_timer = 0.72
	_super_flip_active = false
	_super_flip_progress = 0.0
	_hop_timer = 0.0


func try_trigger_super_flip() -> bool:
	if _stunt_timer <= 0.08 or _super_flip_active:
		return false
	_super_flip_active = true
	_super_flip_progress = 0.0
	_stunt_timer = maxf(_stunt_timer, 0.62)
	return true


func set_shield_active(on: bool) -> void:
	_shield_active = on
	if is_instance_valid(_shield_mesh):
		_shield_mesh.visible = _shield_active


func has_shield() -> bool:
	return _shield_active


func consume_shield() -> bool:
	if not _shield_active:
		return false
	set_shield_active(false)
	trigger_hit_invulnerability(1.35)
	return true


func trigger_wobble() -> void:
	_wobble_timer = 0.42


func start_new_run(spawn_pos: Vector3, active_skin_id: String = "default_courier", p_body: Color = Color(0.22, 0.92, 1.0, 1.0), p_trail: Color = Color(0.22, 0.92, 1.0, 0.72), p_rainbow: bool = false, p_helmet_id: String = "classic", p_helmet_col: Color = Color(0.98, 0.96, 0.92, 1.0), p_helmet_acc: Color = Color(0.22, 0.74, 0.96, 1.0)) -> void:
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	global_position = spawn_pos
	run_start_z = spawn_pos.z
	velocity = Vector3.ZERO
	joystick_vector = Vector2.ZERO
	carrying_package = false
	overdrive_timer = 0.0
	magnet_timer = 0.0
	invuln_timer = 0.0
	emp_jam_timer = 0.0
	_hop_timer = 0.0
	_stunt_timer = 0.0
	_super_flip_active = false
	_super_flip_progress = 0.0
	set_shield_active(false)
	_wobble_timer = 0.0
	_dash_timer = 0.0
	_dash_cooldown_timer = 0.0
	_dash_buffer_timer = 0.0
	_dash_lateral_dir = 0.0
	_visual_yaw = PI
	_visual_pivot.position = Vector3.ZERO
	_visual_pivot.rotation = Vector3(0.0, _visual_yaw, 0.0)
	_torso_mesh.rotation = Vector3(_torso_base_rot_x, 0.0, 0.0)
	if is_instance_valid(_cutscene_crate):
		_cutscene_crate.visible = false
	if is_instance_valid(_rider_model):
		_rider_model.position = RIDER_SADDLE_POS
		_rider_model.rotation = Vector3.ZERO
	if _rider_anim != null:
		_rider_anim.stop()
	_pose_rider_bones(_pedal_phase, 0.0)
	_visual_pivot.visible = true
	if is_instance_valid(_dust_particles):
		_dust_particles.emitting = false

	skin_id = active_skin_id
	body_color = p_body
	trail_color = p_trail
	is_rainbow_trail = p_rainbow
	helmet_id = p_helmet_id
	helmet_color = p_helmet_col
	helmet_accent = p_helmet_acc
	if SaveManager != null:
		refresh_rider_model(SaveManager.get_rider_id())
	_apply_skin_colors()
	_build_helmet_style()

	_trail_points.clear()
	_trail_imm.clear_surfaces()

	_recording = EchoRecording.new()
	_recording.sample_interval = GameConfig.ECHO_SAMPLE_INTERVAL
	_recording.skin_id = skin_id
	_recording.body_color = body_color
	_recording.trail_color = trail_color
	_recording.is_rainbow_trail = is_rainbow_trail
	_recording.helmet_id = helmet_id
	_recording.add_sample(global_position.x, 0.0, _visual_yaw, false)
	_sample_accum = 0.0
	_startup_grace = 0.12
	is_active = true


func prepare_cutscene(spawn_pos: Vector3, active_skin_id: String, p_body: Color, p_trail: Color, p_rainbow: bool = false, p_helmet_id: String = "classic", p_helmet_col: Color = Color(0.98, 0.96, 0.92, 1.0), p_helmet_acc: Color = Color(0.22, 0.74, 0.96, 1.0)) -> void:
	start_new_run(Vector3(3.75, 0.0, spawn_pos.z), active_skin_id, p_body, p_trail, p_rainbow, p_helmet_id, p_helmet_col, p_helmet_acc)
	is_active = false
	_cutscene_stage = 0

	# Park the bike slightly angled at the sidewalk curb on its kickstand
	_visual_yaw = PI + 0.20
	_visual_pivot.rotation = Vector3(0.0, _visual_yaw, 0.09)
	_visual_pivot.position = Vector3.ZERO

	# Spawn temporary curbside dispatch crate prop
	if _cutscene_crate == null:
		_cutscene_crate = ModelLibrary.instantiate_glb("res://assets/models/props/crate-item.glb")
		if _cutscene_crate != null:
			_cutscene_crate.scale = Vector3.ONE * 0.85
			_visual_pivot.add_child(_cutscene_crate)
	if is_instance_valid(_cutscene_crate):
		_cutscene_crate.position = Vector3(0.42, 0.02, -0.34)
		_cutscene_crate.rotation = Vector3(0.0, 0.5, 0.0)
		_cutscene_crate.visible = true

	# Place the 3D courier character on the camera-facing side of the bike waving directly into the lens
	if is_instance_valid(_rider_model):
		_rider_model.position = Vector3(0.68, 0.0, 0.12)
		_rider_model.rotation = Vector3(0.0, 0.62, 0.0)
		ModelLibrary.play_character_anim(_rider_model, "emote-yes", 1.25, false)


## Advances the 3-stage character intro cutscene (`frac` in 0..1).
## Returns milestone beat: 1 = vault jump onto saddle, 2 = wheelie turbo launch, 0 = none.
func step_cutscene(delta: float, frac: float) -> int:
	var beat: int = 0

	if frac < 0.34:
		# Stage 1: Curbside hero wave next to parked bike
		_update_scarf(delta, 2.4)
		return 0

	if frac < 0.64:
		# Stage 2: Athletic vault leap onto the bicycle saddle
		if _cutscene_stage < 1:
			_cutscene_stage = 1
			beat = 1
			if _rider_anim != null:
				_rider_anim.stop()
		var jt: float = clampf((frac - 0.34) / 0.30, 0.0, 1.0)
		var smooth_j: float = smoothstep(0.0, 1.0, jt)
		if is_instance_valid(_rider_model):
			var base_pos: Vector3 = Vector3(0.68, 0.0, 0.12).lerp(RIDER_SADDLE_POS, smooth_j)
			base_pos.y += sin(jt * PI) * 0.48
			_rider_model.position = base_pos
			_rider_model.rotation.y = lerpf(0.62, 0.0, smooth_j)
			_pose_rider_bones(jt * 2.2, 0.0)

		if is_instance_valid(_cutscene_crate):
			var crate_target := Vector3(0.0, 0.74, -0.56)
			var cpos: Vector3 = Vector3(0.42, 0.02, -0.34).lerp(crate_target, smooth_j)
			cpos.y += sin(jt * PI) * 0.55
			_cutscene_crate.position = cpos
			_cutscene_crate.rotation.y = lerpf(0.5, PI, smooth_j)

		# Suspension compress & rebound as the rider lands on the saddle
		var land_dip: float = -sin(clampf((jt - 0.72) / 0.28, 0.0, 1.0) * PI) * 0.09
		_visual_pivot.position.y = land_dip
		_visual_pivot.rotation.z = lerpf(0.09, 0.0, smooth_j)
		_update_scarf(delta, 3.5)
		return beat

	# Stage 3: Kick pedals, pop a heroic front-wheelie, and merge from curb into riding lane!
	if _cutscene_stage < 2:
		_cutscene_stage = 2
		beat = 2
		if is_instance_valid(_cutscene_crate):
			_cutscene_crate.visible = false
		if is_instance_valid(_rider_model):
			_rider_model.position = RIDER_SADDLE_POS
			_rider_model.rotation = Vector3.ZERO
		if is_instance_valid(_dust_particles):
			_dust_particles.emitting = true
			_dust_particles.initial_velocity_max = 5.8

	var wt: float = clampf((frac - 0.64) / 0.36, 0.0, 1.0)
	var cruise_speed: float = lerpf(4.5, GameConfig.CYCLIST_FORWARD_SPEED * GameConfig.RUN_START_SPEED_MULT, wt)
	var prev_x: float = global_position.x
	global_position.x = lerpf(3.75, 1.3, smoothstep(0.0, 1.0, wt))
	global_position.z -= cruise_speed * delta
	var lat_spd: float = (global_position.x - prev_x) / maxf(delta, 0.001)

	var target_yaw: float = atan2(lat_spd, -cruise_speed)
	_visual_yaw = lerp_angle(_visual_yaw, target_yaw, clampf(delta * 12.0, 0.0, 1.0))
	_visual_pivot.rotation.y = _visual_yaw
	_visual_pivot.rotation.z = clampf(-lat_spd * 0.038, -0.28, 0.28)

	# Front wheelie pop (negative X lifts +Z front wheel while rear tire stays planted)
	var wheelie_arc: float = sin(wt * PI)
	_visual_pivot.rotation.x = -0.30 * wheelie_arc
	_visual_pivot.position.y = 0.16 * wheelie_arc

	var wheel_spin: float = cruise_speed * delta / 0.33
	_rear_wheel.rotate_x(wheel_spin)
	_front_wheel.rotate_x(wheel_spin * (1.35 if wheelie_arc > 0.2 else 1.0))
	if is_instance_valid(_bike_rear_wheel):
		_bike_rear_wheel.rotate_x(wheel_spin)
	if is_instance_valid(_bike_front_wheel):
		_bike_front_wheel.rotate_x(wheel_spin * (1.35 if wheelie_arc > 0.2 else 1.0))

	_pedal_phase += cruise_speed * delta * 1.45
	if is_instance_valid(_bike_crank_pivot):
		_bike_crank_pivot.rotation.x = _pedal_phase
	if is_instance_valid(_bike_steer_pivot):
		_bike_steer_pivot.rotation.y = clampf(-lat_spd * 0.025, -0.20, 0.20)
	_pose_rider_bones(_pedal_phase, lat_spd)

	_update_scarf(delta, cruise_speed)
	_update_trail()
	return beat


func step_menu_showcase(delta: float, target_x: float, target_z: float, cruise_speed: float) -> void:
	var lat_spd: float = (target_x - global_position.x) / maxf(delta, 0.001)
	global_position = Vector3(target_x, 0.0, target_z)
	_visual_yaw = lerp_angle(_visual_yaw, atan2(lat_spd, -cruise_speed), clampf(delta * 10.0, 0.0, 1.0))
	_visual_pivot.position = Vector3.ZERO
	_visual_pivot.rotation = Vector3(0.0, _visual_yaw, clampf(-lat_spd * 0.035, -0.25, 0.25))
	var wheel_spin: float = cruise_speed * delta / 0.33
	if is_instance_valid(_bike_rear_wheel):
		_bike_rear_wheel.rotate_x(wheel_spin)
	if is_instance_valid(_bike_front_wheel):
		_bike_front_wheel.rotate_x(wheel_spin)
	_pedal_phase += cruise_speed * delta * 1.25
	if is_instance_valid(_bike_crank_pivot):
		_bike_crank_pivot.rotation.x = _pedal_phase
	if is_instance_valid(_bike_steer_pivot):
		_bike_steer_pivot.rotation.y = clampf(-lat_spd * 0.025, -0.20, 0.20)
	_pose_rider_bones(_pedal_phase, lat_spd)
	_update_scarf(delta, cruise_speed)
	_update_trail()


func activate_from_cutscene() -> void:
	if is_instance_valid(_cutscene_crate):
		_cutscene_crate.visible = false
	if is_instance_valid(_rider_model):
		_rider_model.position = RIDER_SADDLE_POS
		_rider_model.rotation = Vector3.ZERO
	if _rider_anim != null:
		_rider_anim.stop()
	if global_position.x > 2.6:
		global_position.x = 1.3
	_visual_yaw = PI
	_visual_pivot.position = Vector3.ZERO
	_visual_pivot.rotation = Vector3(0.0, _visual_yaw, 0.0)
	_pose_rider_bones(_pedal_phase, 0.0)

	run_start_z = global_position.z
	_recording = EchoRecording.new()
	_recording.sample_interval = GameConfig.ECHO_SAMPLE_INTERVAL
	_recording.skin_id = skin_id
	_recording.body_color = body_color
	_recording.trail_color = trail_color
	_recording.is_rainbow_trail = is_rainbow_trail
	_recording.helmet_id = helmet_id
	_recording.add_sample(global_position.x, 0.0, _visual_yaw, false)
	_sample_accum = 0.0
	_startup_grace = 0.15
	is_active = true


func stop_run() -> EchoRecording:
	is_active = false
	_guide_active = false
	_guide_pivot.visible = false
	if is_instance_valid(_dust_particles):
		_dust_particles.emitting = false
	velocity = Vector3.ZERO
	_visual_pivot.visible = true
	if _recording != null:
		_recording.add_sample(global_position.x, global_position.z - run_start_z, _visual_yaw, is_dashing())
	return _recording


func resume_after_revive() -> void:
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	_visual_pivot.position = Vector3.ZERO
	_visual_pivot.rotation = Vector3(0.0, _visual_yaw, 0.0)
	_torso_mesh.rotation = Vector3(_torso_base_rot_x, 0.0, 0.0)
	if _rider_anim != null:
		_rider_anim.stop()
	_pose_rider_bones(_pedal_phase, 0.0)
	is_active = true
	_guide_active = true
	_startup_grace = 0.15
	trigger_hop()
	trigger_hit_invulnerability(2.0)


func play_death_animation(is_crash: bool) -> void:
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	_death_tween = create_tween()
	_death_tween.set_parallel(true)
	if is_crash:
		if _rider_model != null:
			ModelLibrary.play_character_anim(_rider_model, "die", 1.2, false)
		# Dramatic wipeout: hop, spin out, and topple onto the asphalt
		_death_tween.tween_property(self, "global_position:z", global_position.z - 3.8, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_death_tween.tween_property(_visual_pivot, "rotation:z", 1.44, 0.50).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_death_tween.tween_property(_visual_pivot, "rotation:y", _visual_yaw + 1.15, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_tween.tween_property(_visual_pivot, "position:y", 0.24, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	else:
		if _rider_model != null:
			ModelLibrary.play_character_anim(_rider_model, "emote-no", 1.0, false)
		# Time expired: brake skid and lean tiredly onto kickstand
		_death_tween.tween_property(self, "global_position:z", global_position.z - 2.2, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_tween.tween_property(_visual_pivot, "rotation:z", 0.34, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_death_tween.tween_property(_torso_mesh, "rotation:x", 0.65, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func set_objective_target(target_pos: Vector3, is_dropoff: bool, active: bool) -> void:
	_guide_active = active
	_guide_target = target_pos
	_guide_mat.albedo_color = Color(1.0, 0.82, 0.22, 0.95) if is_dropoff else Color(0.2, 0.94, 1.0, 0.95)
	if not active:
		_guide_pivot.visible = false


func request_dash() -> void:
	if not is_active or not dash_enabled or emp_jam_timer > 0.0:
		return
	_dash_buffer_timer = 0.14


func apply_emp_jam(duration: float) -> void:
	emp_jam_timer = maxf(emp_jam_timer, duration)
	_dash_buffer_timer = 0.0


func is_dashing() -> bool:
	return _dash_timer > 0.0


func is_invulnerable() -> bool:
	return invuln_timer > 0.0 or _stunt_timer > 0.0


func is_airborne() -> bool:
	return _stunt_timer > 0.0


func has_magnet() -> bool:
	return magnet_timer > 0.0


func has_overdrive() -> bool:
	return overdrive_timer > 0.0


func get_dash_cooldown_ratio() -> float:
	var max_cd: float = _get_effective_dash_cooldown()
	if max_cd <= 0.0:
		return 0.0
	return clampf(_dash_cooldown_timer / max_cd, 0.0, 1.0)


func trigger_hit_invulnerability(duration: float = GameConfig.PLAYER_HIT_INVULN_TIME) -> void:
	invuln_timer = maxf(invuln_timer, duration)


func apply_overdrive(duration: float) -> void:
	overdrive_timer = maxf(overdrive_timer, duration)


func apply_magnet(duration: float) -> void:
	magnet_timer = maxf(magnet_timer, duration)


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	if _startup_grace > 0.0:
		_startup_grace = maxf(0.0, _startup_grace - delta)
	elif Input.is_action_just_pressed("dash"):
		request_dash()

	_update_timers(delta)
	var input_2d: Vector2 = _get_combined_input()

	if _dash_buffer_timer > 0.0 and _dash_cooldown_timer <= 0.0 and _dash_timer <= 0.0:
		_execute_dash(input_2d.x)

	var fwd_spd: float = forward_speed * speed_multiplier
	if carrying_package:
		fwd_spd *= GameConfig.CYCLIST_CARRY_SPEED_MULT
	if overdrive_timer > 0.0:
		fwd_spd *= 1.25

	var lat_vel: float = 0.0
	if _dash_timer > 0.0:
		fwd_spd *= GameConfig.CYCLIST_DASH_FORWARD_MULT
		lat_vel = _dash_lateral_dir * lateral_speed * GameConfig.CYCLIST_DASH_LATERAL_MULT
	else:
		# Forward speed is fully automatic (no W/S throttle); steering scales gently with run speed so dodges stay fair
		var steer_scale: float = clampf(sqrt(maxf(speed_multiplier, 0.5)), 0.92, 1.22)
		var target_lat: float = input_2d.x * lateral_speed * steer_scale * (1.18 if overdrive_timer > 0.0 else 1.0)
		lat_vel = move_toward(velocity.x, target_lat, 76.0 * delta)

	velocity = Vector3(lat_vel, 0.0, -fwd_spd)
	move_and_slide()

	global_position.y = 0.0
	if absf(global_position.x) >= GameConfig.PLAYABLE_HALF_X:
		var side_sign: float = signf(global_position.x)
		global_position.x = side_sign * (GameConfig.PLAYABLE_HALF_X - 0.28)
		velocity.x = -side_sign * 5.2
		if not is_invulnerable():
			wall_hit.emit(global_position)

	# Visual steering yaw + bicycle lean into turns
	var target_yaw: float = atan2(velocity.x, velocity.z)
	_visual_yaw = lerp_angle(_visual_yaw, target_yaw, clampf(delta * 14.0, 0.0, 1.0))
	_visual_pivot.rotation.y = _visual_yaw
	var target_roll: float = clampf(-velocity.x * 0.042, -0.34, 0.34)
	_visual_pivot.rotation.z = lerpf(_visual_pivot.rotation.z, target_roll, clampf(delta * 12.0, 0.0, 1.0))

	# Spin bicycle wheels, animate pedaling legs, torso sway, head look, handlebar steer, hop & scarf
	var wheel_spin: float = fwd_spd * delta / 0.33
	_rear_wheel.rotate_x(wheel_spin)
	_front_wheel.rotate_x(wheel_spin)
	if is_instance_valid(_bike_rear_wheel):
		_bike_rear_wheel.rotate_x(wheel_spin)
	if is_instance_valid(_bike_front_wheel):
		_bike_front_wheel.rotate_x(wheel_spin)
	_pedal_phase += fwd_spd * delta * 1.25
	if is_instance_valid(_bike_crank_pivot):
		_bike_crank_pivot.rotation.x = _pedal_phase
	if is_instance_valid(_bike_steer_pivot):
		_bike_steer_pivot.rotation.y = clampf(-velocity.x * 0.028, -0.24, 0.24)
	_pose_rider_bones(_pedal_phase, velocity.x)

	_left_leg.position.y = 0.64 + sin(_pedal_phase) * 0.12
	_right_leg.position.y = 0.64 + sin(_pedal_phase + PI) * 0.12
	_left_leg.rotation.x = cos(_pedal_phase) * 0.32
	_right_leg.rotation.x = cos(_pedal_phase + PI) * 0.32

	_torso_mesh.position.y = 1.16 + sin(_pedal_phase * 2.0) * 0.03
	_torso_mesh.rotation.z = sin(_pedal_phase) * 0.055
	_helmet_mesh.position.y = 1.58 + sin(_pedal_phase * 2.0) * 0.028
	_helmet_mesh.rotation.y = clampf(-velocity.x * 0.032, -0.32, 0.32)
	_handlebar.rotation.y = clampf(-velocity.x * 0.025, -0.22, 0.22)

	var hop_y: float = 0.0
	var pitch_x: float = -0.14 if is_dashing() else 0.0
	if _stunt_timer > 0.0:
		_stunt_timer = maxf(0.0, _stunt_timer - delta)
		var st_prog: float = 1.0 - (_stunt_timer / 0.72)
		hop_y = sin(st_prog * PI) * (2.05 if _super_flip_active else 1.72)
		if _super_flip_active:
			_super_flip_progress = minf(1.0, _super_flip_progress + delta * 1.9)
			pitch_x = _super_flip_progress * -TAU
			_visual_pivot.rotation.x = pitch_x
		else:
			pitch_x = cos(st_prog * PI) * -0.34
		if is_instance_valid(_bike_steer_pivot):
			_bike_steer_pivot.rotation.y = sin(st_prog * PI) * TAU
		if _stunt_timer <= 0.0:
			_super_flip_active = false
	elif _hop_timer > 0.0:
		_hop_timer = maxf(0.0, _hop_timer - delta)
		var ht: float = _hop_timer / 0.34
		hop_y = sin(ht * PI) * 0.48
		pitch_x -= sin(ht * PI) * 0.22
	if _wobble_timer > 0.0:
		_wobble_timer = maxf(0.0, _wobble_timer - delta)
		_visual_pivot.rotation.z += sin(_wobble_timer * 38.0) * 0.16

	_visual_pivot.position.y = hop_y
	if not _super_flip_active:
		_visual_pivot.rotation.x = lerpf(_visual_pivot.rotation.x, pitch_x, clampf(delta * 16.0, 0.0, 1.0))

	if is_instance_valid(_dust_particles):
		_dust_particles.emitting = true
		_dust_particles.initial_velocity_max = 6.5 if is_dashing() else 3.2

	_update_scarf(delta, fwd_spd)
	_body_mat.albedo_color = Color.WHITE if is_dashing() else body_color
	_body_mat.emission = Color.WHITE if is_dashing() else body_color
	_body_mat.emission_energy_multiplier = 1.15 if is_dashing() else 0.45

	_record_sample(delta)
	_update_trail()
	_update_guide_arrow()


func _update_scarf(_delta: float, fwd_spd: float) -> void:
	_scarf_imm.clear_surfaces()
	var t_now: float = Time.get_ticks_msec() * 0.001
	var segs: int = 8
	var anchor := Vector3(0.0, 1.38, -0.14)
	_scarf_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(segs):
		var frac: float = float(i) / float(segs - 1)
		var flutter_x: float = sin(t_now * (10.0 + fwd_spd * 0.4) - frac * 4.5) * (0.04 + frac * 0.14)
		var flutter_y: float = cos(t_now * 13.0 - frac * 5.0) * (0.03 + frac * 0.07)
		var pt := anchor + Vector3(flutter_x, flutter_y - frac * 0.08, -frac * 0.85)
		var half_w: float = 0.085 * (1.0 - frac * 0.45)
		var col := Color(body_color.r, body_color.g, body_color.b, 0.92 * (1.0 - frac * 0.35))
		_scarf_imm.surface_set_color(col)
		_scarf_imm.surface_add_vertex(pt + Vector3(-half_w, 0.0, 0.0))
		_scarf_imm.surface_set_color(col)
		_scarf_imm.surface_add_vertex(pt + Vector3(half_w, 0.0, 0.0))
	_scarf_imm.surface_end()


func _update_guide_arrow() -> void:
	if not _guide_active:
		_guide_pivot.visible = false
		return
	var diff := Vector3(_guide_target.x - global_position.x, 0.0, _guide_target.z - global_position.z)
	if diff.length_squared() < 7.8:
		_guide_pivot.visible = false
		return
	_guide_pivot.visible = true
	_guide_pivot.rotation.y = atan2(diff.x, diff.z)


func _update_timers(delta: float) -> void:
	_dash_timer = maxf(0.0, _dash_timer - delta)
	emp_jam_timer = maxf(0.0, emp_jam_timer - delta)
	if emp_jam_timer <= 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)
	_dash_buffer_timer = maxf(0.0, _dash_buffer_timer - delta)
	overdrive_timer = maxf(0.0, overdrive_timer - delta)
	magnet_timer = maxf(0.0, magnet_timer - delta)

	_overdrive_ring.visible = overdrive_timer > 0.0
	_magnet_ring.visible = magnet_timer > 0.0

	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
		_visual_pivot.visible = true if _stunt_timer > 0.0 else (int(invuln_timer * 18.0) % 2 == 0)
	else:
		_visual_pivot.visible = true


func _get_combined_input() -> Vector2:
	var kb: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if kb.length_squared() >= joystick_vector.length_squared():
		return kb.limit_length(1.0)
	return joystick_vector.limit_length(1.0)


func _get_effective_dash_cooldown() -> float:
	return dash_cooldown * dash_cooldown_multiplier * (0.55 if overdrive_timer > 0.0 else 1.0)


func _execute_dash(input_x: float) -> void:
	_dash_lateral_dir = clampf(input_x * 1.4, -1.0, 1.0) if absf(input_x) > 0.12 else 0.0
	_dash_timer = dash_duration * (1.2 if overdrive_timer > 0.0 else 1.0)
	_dash_cooldown_timer = _get_effective_dash_cooldown()
	_dash_buffer_timer = 0.0
	dashed.emit()


func _record_sample(delta: float) -> void:
	if _recording == null:
		return
	_sample_accum += delta
	while _sample_accum >= _recording.sample_interval:
		_sample_accum -= _recording.sample_interval
		_recording.add_sample(global_position.x, global_position.z - run_start_z, _visual_yaw, is_dashing())


func _update_trail() -> void:
	_trail_points.append(global_position + Vector3(0.0, 0.15, 0.0))
	var max_pts: int = 16 if is_dashing() else 10
	while _trail_points.size() > max_pts:
		_trail_points.remove_at(0)

	_trail_imm.clear_surfaces()
	if _trail_points.size() < 2:
		return

	var half_w: float = 0.24 if is_dashing() else 0.14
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
		var side: Vector3 = Vector3(-fwd.z, 0.0, fwd.x) * (half_w * t)
		var col: Color
		if is_rainbow_trail:
			var hue: float = fposmod(Time.get_ticks_msec() * 0.0008 + t * 0.85, 1.0)
			col = Color.from_hsv(hue, 0.92, 1.0, 0.88 * t)
		else:
			col = Color(trail_color.r, trail_color.g, trail_color.b, trail_color.a * t)
		_trail_imm.surface_set_color(col)
		_trail_imm.surface_add_vertex(p - side)
		_trail_imm.surface_set_color(col)
		_trail_imm.surface_add_vertex(p + side)
	_trail_imm.surface_end()


func _apply_skin_colors() -> void:
	_body_mat.albedo_color = body_color
	_body_mat.emission_enabled = true
	_body_mat.emission = body_color
	_body_mat.emission_energy_multiplier = 0.45

	_helmet_mat.albedo_color = helmet_color
	_helmet_mat.emission_enabled = true
	_helmet_mat.emission = helmet_accent
	_helmet_mat.emission_energy_multiplier = 0.35


func _build_helmet_style() -> void:
	if _helmet_addon_root == null:
		return
	for c: Node in _helmet_addon_root.get_children():
		c.queue_free()

	var acc_mat := StandardMaterial3D.new()
	acc_mat.albedo_color = helmet_accent
	acc_mat.emission_enabled = true
	acc_mat.emission = helmet_accent
	acc_mat.emission_energy_multiplier = 1.0

	match helmet_id:
		"aero_racer":
			var fin := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.08, 0.14, 0.36)
			fin.mesh = b
			fin.position = Vector3(0.0, 0.15, -0.14)
			fin.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
			fin.material_override = acc_mat
			_helmet_addon_root.add_child(fin)
		"cyber_visor":
			var visor := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.42, 0.12, 0.24)
			visor.mesh = b
			visor.position = Vector3(0.0, 0.0, 0.14)
			visor.material_override = acc_mat
			_helmet_addon_root.add_child(visor)
		"gold_crown":
			for ox: float in [-0.1, 0.0, 0.1]:
				var spike := MeshInstance3D.new()
				var cone := PrismMesh.new()
				cone.size = Vector3(0.09, 0.18, 0.09)
				spike.mesh = cone
				spike.position = Vector3(ox, 0.24 if ox == 0.0 else 0.21, 0.04)
				spike.material_override = acc_mat
				_helmet_addon_root.add_child(spike)
		"twin_fin":
			for side: float in [-1.0, 1.0]:
				var ear := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.05, 0.24, 0.16)
				ear.mesh = b
				ear.position = Vector3(side * 0.21, 0.14, -0.05)
				ear.rotation_degrees = Vector3(-16.0, 0.0, -side * 22.0)
				ear.material_override = acc_mat
				_helmet_addon_root.add_child(ear)
		"halo_ring":
			var halo := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.22
			tor.outer_radius = 0.28
			halo.mesh = tor
			halo.position = Vector3(0.0, 0.34, 0.0)
			halo.material_override = acc_mat
			_helmet_addon_root.add_child(halo)
