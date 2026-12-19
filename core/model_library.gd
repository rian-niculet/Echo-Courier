extends RefCounted
## Central loader and cache for CC0 3D GLB assets, OFL arcade fonts,
## character Skeleton3D/AnimationPlayer helpers, and sculpted Courier Road Bike builder.
## Preload via `const ModelLibrary = preload("res://core/model_library.gd")` to avoid class-cache lag.

static var _packed_cache: Dictionary = {}
static var _font_cache: Dictionary = {}


static func instantiate_glb(res_path: String) -> Node3D:
	if _packed_cache.has(res_path):
		var cached: PackedScene = _packed_cache[res_path] as PackedScene
		if cached != null:
			return cached.instantiate() as Node3D

	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is PackedScene:
			_packed_cache[res_path] = loaded
			return (loaded as PackedScene).instantiate() as Node3D

	# Live pre-import fallback using Godot's built-in GLTFDocument so running F5
	# before the Editor finishes scanning new .glb files still renders textures & rigs cleanly.
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		state.base_path = abs_path.get_base_dir()
		if doc.append_from_file(abs_path, state) == OK:
			var generated: Node = doc.generate_scene(state)
			if generated is Node3D:
				_assign_owner_recursive(generated, generated)
				var ps := PackedScene.new()
				if ps.pack(generated) == OK:
					_packed_cache[res_path] = ps
				return generated as Node3D

	return null


static func load_font(res_path: String) -> Font:
	if _font_cache.has(res_path):
		return _font_cache[res_path] as Font

	if ResourceLoader.exists(res_path):
		var f: Resource = load(res_path)
		if f is Font:
			_font_cache[res_path] = f
			return f as Font

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var ff := FontFile.new()
		if ff.load_dynamic_font(abs_path) == OK:
			_font_cache[res_path] = ff
			return ff

	return null


static func _assign_owner_recursive(node: Node, root_owner: Node) -> void:
	for child: Node in node.get_children():
		child.owner = root_owner
		_assign_owner_recursive(child, root_owner)


static func find_animation_player(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for c: Node in root.get_children():
		var found: AnimationPlayer = find_animation_player(c)
		if found != null:
			return found
	return null


static func find_skeleton(root: Node) -> Skeleton3D:
	if root == null:
		return null
	if root is Skeleton3D:
		return root as Skeleton3D
	for c: Node in root.get_children():
		var found: Skeleton3D = find_skeleton(c)
		if found != null:
			return found
	return null


static func play_character_anim(root: Node, anim_name: String, speed: float = 1.0, force_loop: bool = true) -> AnimationPlayer:
	var ap: AnimationPlayer = find_animation_player(root)
	if ap == null:
		return null
	var target: String = anim_name
	if not ap.has_animation(target):
		for candidate: String in ap.get_animation_list():
			if candidate.to_lower().ends_with(anim_name.to_lower()):
				target = candidate
				break
	if ap.has_animation(target):
		var anim: Animation = ap.get_animation(target)
		if anim != null and force_loop:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.speed_scale = speed
		ap.play(target)
	return ap


static func apply_material_override_recursive(root: Node, mat: Material) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		(root as MeshInstance3D).material_override = mat
	for c: Node in root.get_children():
		apply_material_override_recursive(c, mat)


## Builds a detailed sculpted 3D Courier Road Bicycle (+Z local forward) using CC0 racing wheels,
## tubular diamond road-frame, twin fork/stays, rotating crankset & pedals, curved handlebars,
## contoured saddle, rear cargo rack, and CC0 courier delivery crate.
static func build_courier_bicycle(frame_mat: Material, dark_mat: Material = null, chrome_mat: Material = null) -> Dictionary:
	var root := Node3D.new()
	root.name = "SculptedCourierBike"

	var d_mat: StandardMaterial3D
	if dark_mat is StandardMaterial3D:
		d_mat = dark_mat
	else:
		d_mat = StandardMaterial3D.new()
		d_mat.albedo_color = Color(0.14, 0.16, 0.21, 1.0)
		d_mat.roughness = 0.55

	var c_mat: StandardMaterial3D
	if chrome_mat is StandardMaterial3D:
		c_mat = chrome_mat
	else:
		c_mat = StandardMaterial3D.new()
		c_mat.albedo_color = Color(0.86, 0.90, 0.96, 1.0)
		c_mat.metallic = 0.65
		c_mat.roughness = 0.25

	# Key bicycle geometry anchors (+Z forward, ground at Y = 0)
	var rear_axle := Vector3(0.0, 0.34, -0.56)
	var front_axle := Vector3(0.0, 0.34, 0.58)
	var bb_pos := Vector3(0.0, 0.33, -0.08) # Bottom bracket / crank center
	var seat_cluster := Vector3(0.0, 0.78, -0.26)
	var head_top := Vector3(0.0, 0.84, 0.40)
	var head_bot := Vector3(0.0, 0.66, 0.45)

	var rear_wheel := _build_bike_wheel(frame_mat, d_mat, c_mat)
	rear_wheel.position = rear_axle
	root.add_child(rear_wheel)

	var front_wheel := _build_bike_wheel(frame_mat, d_mat, c_mat)
	front_wheel.position = front_axle
	root.add_child(front_wheel)

	# Diamond road frame tubes
	_add_tube_between(root, bb_pos, seat_cluster, 0.030, frame_mat) # Seat tube
	_add_tube_between(root, bb_pos, head_bot, 0.034, frame_mat) # Down tube
	_add_tube_between(root, seat_cluster, head_top, 0.029, frame_mat) # Top tube
	_add_tube_between(root, head_bot + Vector3(0.0, -0.04, 0.01), head_top + Vector3(0.0, 0.03, -0.01), 0.036, frame_mat) # Head tube

	# Twin rear chainstays & seatstays
	for side: float in [-1.0, 1.0]:
		var dropout := rear_axle + Vector3(side * 0.065, 0.0, 0.0)
		_add_tube_between(root, bb_pos + Vector3(side * 0.045, 0.0, 0.0), dropout, 0.019, frame_mat)
		_add_tube_between(root, seat_cluster + Vector3(side * 0.03, -0.02, 0.0), dropout, 0.017, frame_mat)

	# Seatpost & contoured racing saddle
	_add_tube_between(root, seat_cluster, seat_cluster + Vector3(0.0, 0.13, -0.03), 0.021, c_mat)
	var saddle := MeshInstance3D.new()
	var sad_box := BoxMesh.new()
	sad_box.size = Vector3(0.16, 0.055, 0.28)
	saddle.mesh = sad_box
	saddle.position = seat_cluster + Vector3(0.0, 0.15, -0.04)
	saddle.rotation.x = -0.06
	saddle.material_override = d_mat
	root.add_child(saddle)

	# Rear courier cargo rack + taillight + CC0 delivery parcel
	var rack_top := Vector3(0.0, 0.71, -0.55)
	var rack_deck := MeshInstance3D.new()
	var deck_box := BoxMesh.new()
	deck_box.size = Vector3(0.26, 0.03, 0.36)
	rack_deck.mesh = deck_box
	rack_deck.position = rack_top
	rack_deck.material_override = c_mat
	root.add_child(rack_deck)
	for side: float in [-1.0, 1.0]:
		_add_tube_between(root, rear_axle + Vector3(side * 0.07, 0.03, 0.0), rack_top + Vector3(side * 0.11, 0.0, -0.10), 0.013, c_mat)
		_add_tube_between(root, seat_cluster + Vector3(side * 0.03, -0.05, 0.0), rack_top + Vector3(side * 0.11, 0.0, 0.14), 0.013, c_mat)

	var tail_mat := StandardMaterial3D.new()
	tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tail_mat.albedo_color = Color(1.0, 0.18, 0.26, 1.0)
	var tail := MeshInstance3D.new()
	var tail_box := BoxMesh.new()
	tail_box.size = Vector3(0.14, 0.06, 0.04)
	tail.mesh = tail_box
	tail.position = rack_top + Vector3(0.0, -0.01, -0.19)
	tail.material_override = tail_mat
	root.add_child(tail)

	var parcel_holder := Node3D.new()
	parcel_holder.position = rack_top + Vector3(0.0, 0.02, -0.02)
	root.add_child(parcel_holder)
	var crate_inst: Node3D = instantiate_glb("res://assets/models/props/crate-item.glb")
	if crate_inst != null:
		crate_inst.scale = Vector3.ONE * 0.78
		parcel_holder.add_child(crate_inst)
	else:
		var fallback_pkg := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.36, 0.34, 0.34)
		fallback_pkg.mesh = pbox
		fallback_pkg.position.y = 0.17
		parcel_holder.add_child(fallback_pkg)
	parcel_holder.visible = false

	# Steerable front fork + handlebars + headlamp
	var steer_pivot := Node3D.new()
	steer_pivot.position = head_top
	root.add_child(steer_pivot)

	for side: float in [-1.0, 1.0]:
		var crown := Vector3(side * 0.055, -0.18, 0.05)
		var f_drop := (front_axle - head_top) + Vector3(side * 0.065, 0.0, 0.0)
		_add_tube_between(steer_pivot, Vector3(0.0, -0.16, 0.04), crown, 0.020, frame_mat)
		_add_tube_between(steer_pivot, crown, f_drop, 0.021, frame_mat)

	var stem_tip := Vector3(0.0, 0.11, 0.08)
	_add_tube_between(steer_pivot, Vector3.ZERO, Vector3(0.0, 0.09, 0.0), 0.022, c_mat)
	_add_tube_between(steer_pivot, Vector3(0.0, 0.09, 0.0), stem_tip, 0.022, c_mat)
	# Cross handlebar + forward bullhorn grips
	_add_tube_between(steer_pivot, stem_tip + Vector3(-0.29, 0.0, 0.0), stem_tip + Vector3(0.29, 0.0, 0.0), 0.020, c_mat)
	for side: float in [-1.0, 1.0]:
		var bar_end := stem_tip + Vector3(side * 0.29, 0.0, 0.0)
		var horn_tip := bar_end + Vector3(0.0, 0.03, 0.12)
		_add_tube_between(steer_pivot, bar_end, horn_tip, 0.023, d_mat)

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.albedo_color = Color(1.0, 0.95, 0.72, 1.0)
	var lamp := MeshInstance3D.new()
	var lamp_cyl := CylinderMesh.new()
	lamp_cyl.top_radius = 0.055
	lamp_cyl.bottom_radius = 0.045
	lamp_cyl.height = 0.09
	lamp.mesh = lamp_cyl
	lamp.rotation.x = PI * 0.5
	lamp.position = Vector3(0.0, 0.04, 0.11)
	lamp.material_override = lamp_mat
	steer_pivot.add_child(lamp)

	# Rotating crankset + pedals
	var crank_pivot := Node3D.new()
	crank_pivot.position = bb_pos
	root.add_child(crank_pivot)

	var ring := MeshInstance3D.new()
	var ring_cyl := CylinderMesh.new()
	ring_cyl.top_radius = 0.11
	ring_cyl.bottom_radius = 0.11
	ring_cyl.height = 0.018
	ring.mesh = ring_cyl
	ring.rotation.z = PI * 0.5
	ring.position = Vector3(0.045, 0.0, 0.0)
	ring.material_override = c_mat
	crank_pivot.add_child(ring)

	for idx_side: int in range(2):
		var side: float = -1.0 if idx_side == 0 else 1.0
		var dir_y: float = 1.0 if idx_side == 0 else -1.0
		var arm_base := Vector3(side * 0.06, 0.0, 0.0)
		var arm_tip := Vector3(side * 0.075, dir_y * 0.14, 0.0)
		_add_tube_between(crank_pivot, arm_base, arm_tip, 0.016, c_mat)
		var pedal := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.09, 0.025, 0.07)
		pedal.mesh = p_box
		pedal.position = arm_tip + Vector3(side * 0.045, 0.0, 0.0)
		pedal.material_override = d_mat
		crank_pivot.add_child(pedal)

	return {
		"root": root,
		"rear_wheel": rear_wheel,
		"front_wheel": front_wheel,
		"steer_pivot": steer_pivot,
		"crank_pivot": crank_pivot,
		"parcel_holder": parcel_holder,
	}


static func _build_bike_wheel(accent_mat: Material, tire_mat: Material, spoke_mat: Material) -> Node3D:
	var pivot := Node3D.new()

	# Use CC0 Kenney racing wheel hub at center + slim high-profile road bicycle tire & colored aero rim
	var cc0_hub: Node3D = instantiate_glb("res://assets/models/car/wheel-racing.glb")
	if cc0_hub != null:
		cc0_hub.scale = Vector3(0.28, 0.55, 0.55)
		pivot.add_child(cc0_hub)

	var tire := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.27
	torus.outer_radius = 0.34
	torus.rings = 24
	torus.ring_segments = 12
	tire.mesh = torus
	tire.rotation.z = PI * 0.5
	tire.material_override = tire_mat
	pivot.add_child(tire)

	var aero_rim := MeshInstance3D.new()
	var rim_torus := TorusMesh.new()
	rim_torus.inner_radius = 0.235
	rim_torus.outer_radius = 0.275
	rim_torus.rings = 24
	rim_torus.ring_segments = 10
	aero_rim.mesh = rim_torus
	aero_rim.rotation.z = PI * 0.5
	aero_rim.material_override = accent_mat
	pivot.add_child(aero_rim)

	for s: int in range(6):
		var ang: float = float(s) * (PI / 6.0)
		var spoke := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.008
		cyl.bottom_radius = 0.008
		cyl.height = 0.50
		spoke.mesh = cyl
		spoke.rotation.x = ang
		spoke.material_override = spoke_mat
		pivot.add_child(spoke)

	return pivot


static func _add_tube_between(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var diff: Vector3 = b - a
	var seg_len: float = diff.length()
	if seg_len < 0.001:
		return null
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = seg_len
	cyl.radial_segments = 10
	mi.mesh = cyl
	mi.material_override = mat

	var up: Vector3 = diff / seg_len
	var ref: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.92 else Vector3.FORWARD
	var x_axis: Vector3 = up.cross(ref).normalized()
	var z_axis: Vector3 = x_axis.cross(up).normalized()
	mi.transform = Transform3D(Basis(x_axis, up, z_axis), (a + b) * 0.5)
	parent.add_child(mi)
	return mi
