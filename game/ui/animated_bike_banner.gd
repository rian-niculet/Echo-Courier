class_name AnimatedBikeBanner
extends Control
## Seamless Sunset-Arcade Hero Stage combining a live transparent 3D SubViewport
## (Alex/Maya character, sculpted road bike, Bike Paint, 3D Helmet, REAL 3D asphalt road
## directly under the tires so wheels never float!) with a sleek sunset glow backdrop.

const ModelLibrary = preload("res://core/model_library.gd")

var _time: float = 0.0
var _body_color: Color = Color(1.0, 0.48, 0.18, 1.0)
var _trail_color: Color = Color(1.0, 0.58, 0.24, 0.78)
var _is_rainbow_trail: bool = false
var _helmet_id: String = "classic"
var _helmet_color: Color = Color(0.98, 0.96, 0.92, 1.0)
var _helmet_accent: Color = Color(0.22, 0.74, 0.96, 1.0)
var _rider_id: String = "boy"

var _sub_container: SubViewportContainer
var _sub_vp: SubViewport
var _cam: Camera3D
var _bike_pivot: Node3D
var _rear_wheel: Node3D
var _front_wheel: Node3D
var _crank_pivot: Node3D
var _rider_model: Node3D
var _rider_skel: Skeleton3D
var _helmet_mount: Node3D
var _road_dashes: Array[MeshInstance3D] = []
var _body_mat := StandardMaterial3D.new()
var _badge_label: Label
var _pedal_phase: float = 0.0
var _built_rider_id: String = ""


func _ready() -> void:
	clip_contents = true
	_setup_3d_viewport()
	_refresh_skin()
	if SaveManager != null:
		SaveManager.data_changed.connect(_refresh_skin)


func _setup_3d_viewport() -> void:
	_sub_container = SubViewportContainer.new()
	_sub_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sub_container.stretch = true
	_sub_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sub_container)

	_sub_vp = SubViewport.new()
	_sub_vp.own_world_3d = true
	_sub_vp.transparent_bg = true
	_sub_vp.msaa_3d = Viewport.MSAA_DISABLED
	_sub_vp.size = Vector2i(880, 360)
	_sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub_container.add_child(_sub_vp)

	# Warm sunset lighting + subtle cool sky rim light
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.96, 0.80, 0.70, 1.0)
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	_sub_vp.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.68, 1.0)
	sun.light_energy = 1.6
	sun.rotation_degrees = Vector3(-30.0, 38.0, 0.0)
	_sub_vp.add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.45, 0.85, 1.0, 1.0)
	rim.light_energy = 0.72
	rim.rotation_degrees = Vector3(-16.0, -140.0, 0.0)
	_sub_vp.add_child(rim)

	# Low hero 3/4 camera looking gently across the 3D asphalt at Y = 0
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.position = Vector3(1.1, 0.92, 3.85)
	_sub_vp.add_child(_cam)
	_cam.look_at(Vector3(0.0, 0.68, 0.0), Vector3.UP)

	# REAL 3D asphalt road directly at Y = 0.0 so both bicycle tires sit firmly planted!
	var road_mesh := MeshInstance3D.new()
	var road_box := BoxMesh.new()
	road_box.size = Vector3(14.0, 0.16, 2.4)
	road_mesh.mesh = road_box
	road_mesh.position = Vector3(0.0, -0.08, 0.0)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.14, 0.15, 0.20, 1.0)
	road_mat.roughness = 0.80
	road_mesh.material_override = road_mat
	_sub_vp.add_child(road_mesh)

	# Warm curb trim along the back edge of the road
	var curb := MeshInstance3D.new()
	var curb_box := BoxMesh.new()
	curb_box.size = Vector3(14.0, 0.12, 0.18)
	curb.mesh = curb_box
	curb.position = Vector3(0.0, 0.02, -1.18)
	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.76, 0.66, 0.56, 1.0)
	curb.material_override = curb_mat
	_sub_vp.add_child(curb)

	# Scrolling 3D golden center-lane dashes
	var dash_mat := StandardMaterial3D.new()
	dash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dash_mat.albedo_color = Color(1.0, 0.80, 0.26, 1.0)
	for i: int in range(7):
		var d := MeshInstance3D.new()
		var dbox := BoxMesh.new()
		dbox.size = Vector3(0.85, 0.015, 0.14)
		d.mesh = dbox
		d.position = Vector3(-4.5 + float(i) * 1.65, 0.008, 0.25)
		d.material_override = dash_mat
		_sub_vp.add_child(d)
		_road_dashes.append(d)

	# Dark soft contact shadow directly under the tires
	var shadow_disc := MeshInstance3D.new()
	var s_cyl := CylinderMesh.new()
	s_cyl.top_radius = 1.02
	s_cyl.bottom_radius = 1.02
	s_cyl.height = 0.01
	shadow_disc.mesh = s_cyl
	shadow_disc.scale = Vector3(1.12, 1.0, 0.28)
	shadow_disc.position = Vector3(0.0, 0.006, 0.0)
	var sh_mat := StandardMaterial3D.new()
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.albedo_color = Color(0.02, 0.02, 0.05, 0.52)
	shadow_disc.material_override = sh_mat
	_sub_vp.add_child(shadow_disc)

	# Bike pivot anchored directly on the asphalt (Y = 0.0)
	_bike_pivot = Node3D.new()
	_bike_pivot.position = Vector3(0.0, 0.0, 0.0)
	_bike_pivot.rotation.y = PI * 0.5 # Side-hero profile facing right
	_sub_vp.add_child(_bike_pivot)

	var parts: Dictionary = ModelLibrary.build_courier_bicycle(_body_mat)
	var bike_root: Node3D = parts["root"] as Node3D
	_bike_pivot.add_child(bike_root)
	_rear_wheel = parts["rear_wheel"] as Node3D
	_front_wheel = parts["front_wheel"] as Node3D
	_crank_pivot = parts["crank_pivot"] as Node3D
	var parcel: Node3D = parts["parcel_holder"] as Node3D
	if parcel != null:
		parcel.visible = true

	_helmet_mount = Node3D.new()

	# Floating rider & skin badge pill
	_badge_label = Label.new()
	_badge_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_badge_label.offset_left = 18.0
	_badge_label.offset_top = 12.0
	_badge_label.add_theme_font_size_override("font_size", 20)
	_badge_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_badge_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.10, 0.94))
	_badge_label.add_theme_constant_override("outline_size", 6)
	_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_badge_label)


func _refresh_skin() -> void:
	if SaveManager == null:
		return
	var skin: SkinData = SaveManager.get_equipped_skin()
	_body_color = skin.body_color
	var trail_info: Dictionary = SaveManager.get_equipped_trail()
	if str(trail_info.get("id", "classic")) == "classic":
		_trail_color = skin.trail_color
		_is_rainbow_trail = false
	else:
		_trail_color = trail_info.get("color", skin.trail_color)
		_is_rainbow_trail = bool(trail_info.get("rainbow", false))
	var helmet_info: Dictionary = SaveManager.get_equipped_helmet()
	_helmet_id = str(helmet_info.get("id", "classic"))
	if _helmet_id == "classic":
		_helmet_color = skin.helmet_color
		_helmet_accent = skin.body_color
	else:
		_helmet_color = helmet_info.get("color", skin.helmet_color)
		_helmet_accent = helmet_info.get("accent", skin.body_color)
	_rider_id = SaveManager.get_rider_id()

	_body_mat.albedo_color = _body_color
	_body_mat.emission_enabled = true
	_body_mat.emission = _body_color
	_body_mat.emission_energy_multiplier = 0.42

	_rebuild_rider_if_needed()
	_rebuild_helmet_addon()
	if _badge_label != null:
		var rname: String = "MAYA" if _rider_id == "girl" else "ALEX"
		_badge_label.text = "%s  •  %s" % [rname, skin.display_name.to_upper()]
	queue_redraw()


func _rebuild_rider_if_needed() -> void:
	if _built_rider_id == _rider_id and is_instance_valid(_rider_model):
		return
	_built_rider_id = _rider_id

	if _helmet_mount != null and _helmet_mount.get_parent() != null:
		_helmet_mount.get_parent().remove_child(_helmet_mount)
	if is_instance_valid(_rider_model):
		_rider_model.queue_free()
		_rider_model = null
	_rider_skel = null

	var path: String = "res://assets/models/rider/character-skate-girl.glb" if _rider_id == "girl" else "res://assets/models/rider/character-skate-boy.glb"
	_rider_model = ModelLibrary.instantiate_glb(path)
	if _rider_model == null:
		return

	_rider_model.position = Vector3(0.0, 0.69, -0.24)
	_rider_model.scale = Vector3.ONE * 1.52
	_bike_pivot.add_child(_rider_model)

	var ap: AnimationPlayer = ModelLibrary.find_animation_player(_rider_model)
	if ap != null:
		ap.stop()
	_rider_skel = ModelLibrary.find_skeleton(_rider_model)
	if _rider_skel != null:
		var b_torso: int = _rider_skel.find_bone("torso")
		var b_head: int = _rider_skel.find_bone("head")
		var b_arm_l: int = _rider_skel.find_bone("arm-left")
		var b_arm_r: int = _rider_skel.find_bone("arm-right")
		if b_torso >= 0:
			_rider_skel.set_bone_pose_rotation(b_torso, Quaternion.from_euler(Vector3(0.36, 0.0, 0.0)))
			var back_attach := BoneAttachment3D.new()
			back_attach.bone_idx = b_torso
			_rider_skel.add_child(back_attach)
			var bag := MeshInstance3D.new()
			var bag_box := BoxMesh.new()
			bag_box.size = Vector3(0.18, 0.20, 0.10)
			bag.mesh = bag_box
			bag.position = Vector3(0.0, 0.11, -0.10)
			bag.material_override = _body_mat
			back_attach.add_child(bag)
		if b_arm_l >= 0:
			_rider_skel.set_bone_pose_rotation(b_arm_l, Quaternion.from_euler(Vector3(0.10, -1.08, -0.36)))
		if b_arm_r >= 0:
			_rider_skel.set_bone_pose_rotation(b_arm_r, Quaternion.from_euler(Vector3(0.10, 1.08, 0.36)))
		if b_head >= 0:
			_rider_skel.set_bone_pose_rotation(b_head, Quaternion.from_euler(Vector3(-0.24, 0.0, 0.0)))
			var head_attach := BoneAttachment3D.new()
			head_attach.bone_idx = b_head
			_rider_skel.add_child(head_attach)
			_helmet_mount.position = Vector3(0.0, 0.24, 0.01)
			_helmet_mount.scale = Vector3.ONE * 0.72
			head_attach.add_child(_helmet_mount)


func _rebuild_helmet_addon() -> void:
	if _helmet_mount == null:
		return
	for c: Node in _helmet_mount.get_children():
		c.queue_free()
	var acc_mat := StandardMaterial3D.new()
	acc_mat.albedo_color = _helmet_accent
	acc_mat.emission_enabled = true
	acc_mat.emission = _helmet_accent
	acc_mat.emission_energy_multiplier = 1.05
	match _helmet_id:
		"aero_racer":
			var fin := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.08, 0.14, 0.36)
			fin.mesh = b
			fin.position = Vector3(0.0, 0.15, -0.14)
			fin.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
			fin.material_override = acc_mat
			_helmet_mount.add_child(fin)
		"cyber_visor":
			var visor := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.42, 0.12, 0.24)
			visor.mesh = b
			visor.position = Vector3(0.0, 0.0, 0.14)
			visor.material_override = acc_mat
			_helmet_mount.add_child(visor)
		"gold_crown":
			for ox: float in [-0.1, 0.0, 0.1]:
				var spike := MeshInstance3D.new()
				var cone := PrismMesh.new()
				cone.size = Vector3(0.09, 0.18, 0.09)
				spike.mesh = cone
				spike.position = Vector3(ox, 0.24 if ox == 0.0 else 0.21, 0.04)
				spike.material_override = acc_mat
				_helmet_mount.add_child(spike)
		"twin_fin":
			for side: float in [-1.0, 1.0]:
				var ear := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.05, 0.24, 0.16)
				ear.mesh = b
				ear.position = Vector3(side * 0.21, 0.14, -0.05)
				ear.rotation_degrees = Vector3(-16.0, 0.0, -side * 22.0)
				ear.material_override = acc_mat
				_helmet_mount.add_child(ear)
		"halo_ring":
			var halo := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.22
			tor.outer_radius = 0.28
			halo.mesh = tor
			halo.position = Vector3(0.0, 0.34, 0.0)
			halo.material_override = acc_mat
			_helmet_mount.add_child(halo)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_pedal_phase += delta * 8.4

	# Scroll the real 3D asphalt lane dashes under the tires
	for d: MeshInstance3D in _road_dashes:
		d.position.x -= 6.5 * delta
		if d.position.x < -5.8:
			d.position.x += 7.0 * 1.65

	# Animate live 3D bicycle wheels, crankset & rider pedaling legs
	if is_instance_valid(_rear_wheel):
		_rear_wheel.rotate_x(delta * 12.0)
	if is_instance_valid(_front_wheel):
		_front_wheel.rotate_x(delta * 12.0)
	if is_instance_valid(_crank_pivot):
		_crank_pivot.rotation.x = _pedal_phase
	if _rider_skel != null:
		var bl: int = _rider_skel.find_bone("leg-left")
		var br: int = _rider_skel.find_bone("leg-right")
		var bt: int = _rider_skel.find_bone("torso")
		var bh: int = _rider_skel.find_bone("head")
		if bl >= 0:
			_rider_skel.set_bone_pose_rotation(bl, Quaternion.from_euler(Vector3(-0.74 + sin(_pedal_phase) * 0.44, 0.0, 0.0)))
		if br >= 0:
			_rider_skel.set_bone_pose_rotation(br, Quaternion.from_euler(Vector3(-0.74 + sin(_pedal_phase + PI) * 0.44, 0.0, 0.0)))
		if bt >= 0:
			_rider_skel.set_bone_pose_rotation(bt, Quaternion.from_euler(Vector3(0.36 + sin(_pedal_phase * 2.0) * 0.03, 0.0, sin(_pedal_phase) * 0.05)))
		if bh >= 0:
			_rider_skel.set_bone_pose_rotation(bh, Quaternion.from_euler(Vector3(-0.24, sin(_time * 1.4) * 0.16, 0.0)))

	# Keep rear tire planted firmly on the 3D road during playful mini-wheelie!
	var cycle_t: float = fposmod(_time, 4.4)
	var wheelie: float = sin(((cycle_t - 3.0) / 0.9) * PI) if (cycle_t > 3.0 and cycle_t < 3.9) else 0.0
	if is_instance_valid(_bike_pivot):
		_bike_pivot.rotation.x = -0.14 * wheelie
		_bike_pivot.position.y = 0.0
		_bike_pivot.rotation.y = PI * 0.5 + sin(_time * 0.8) * 0.16
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 10.0 or h <= 10.0:
		return

	# Warm sunset glow arc behind the open 3D hero bike (blends transparently!)
	var sun_pos := Vector2(w * 0.72, h * 0.50)
	draw_circle(sun_pos, h * 0.40, Color(1.0, 0.62, 0.24, 0.14))
	draw_circle(sun_pos, h * 0.26, Color(1.0, 0.78, 0.34, 0.28))

	# Glowing slipstream trail ribbon streaming behind the rear wheel
	var trail_pts := PackedVector2Array()
	for s: int in range(12):
		var t: float = float(s) / 11.0
		var tx: float = w * 0.42 - t * (w * 0.38)
		var ty: float = h * 0.54 + sin(_time * 13.5 - t * 5.2) * (3.0 + t * 9.0)
		trail_pts.append(Vector2(tx, ty))
	if _is_rainbow_trail:
		for s: int in range(trail_pts.size() - 1):
			var t_seg: float = float(s) / 11.0
			var hue: float = fposmod(_time * 0.85 + t_seg * 0.85, 1.0)
			var seg_col := Color.from_hsv(hue, 0.92, 1.0, 0.70 * (1.0 - t_seg * 0.5))
			draw_line(trail_pts[s], trail_pts[s + 1], seg_col, 9.0, true)
	else:
		draw_polyline(trail_pts, Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.62), 8.0, true)
