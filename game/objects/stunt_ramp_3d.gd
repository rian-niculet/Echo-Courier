extends Area3D
## 3D urban launch stunt ramp with glowing hazard chevrons and CC0 traffic cones.
## Launches the courier cyclist into an airborne bar-spin jump over oncoming cars & Echoes.

const ModelLibrary = preload("res://core/model_library.gd")

signal launched(ramp: Area3D)

var _triggered: bool = false
var _pulse: float = 0.0
var _glow_mat := StandardMaterial3D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = GameConfig.LAYER_PLAYER
	monitorable = false
	monitoring = true
	area_entered.connect(_on_area_entered)
	_build_visuals()


func setup(pos: Vector3) -> void:
	global_position = pos
	_triggered = false


func _build_visuals() -> void:
	var shape_node := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.85, 1.1, 2.4)
	shape_node.shape = box_shape
	shape_node.position = Vector3(0.0, 0.55, 0.0)
	add_child(shape_node)

	# Slanted asphalt/steel launch deck (rises toward -Z forward travel direction)
	var deck := MeshInstance3D.new()
	var deck_box := BoxMesh.new()
	deck_box.size = Vector3(1.65, 0.14, 2.35)
	deck.mesh = deck_box
	deck.position = Vector3(0.0, 0.34, 0.0)
	deck.rotation_degrees.x = 16.5
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.96, 0.52, 0.16, 1.0)
	deck_mat.roughness = 0.45
	deck.material_override = deck_mat
	add_child(deck)

	# Glowing chevron boost strips on ramp surface
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.albedo_color = Color(1.0, 0.92, 0.32, 1.0)
	for s: int in range(3):
		var strip := MeshInstance3D.new()
		var s_box := BoxMesh.new()
		s_box.size = Vector3(1.30, 0.03, 0.20)
		strip.mesh = s_box
		strip.position = Vector3(0.0, 0.09, 0.65 - float(s) * 0.65)
		strip.material_override = _glow_mat
		deck.add_child(strip)

	# Flanking CC0 traffic cones
	for side: float in [-1.0, 1.0]:
		var cone: Node3D = ModelLibrary.instantiate_glb("res://assets/models/car/cone.glb")
		if cone != null:
			cone.position = Vector3(side * 0.98, 0.02, 0.85)
			cone.scale = Vector3.ONE * 1.45
			add_child(cone)


func _process(delta: float) -> void:
	_pulse += delta * 6.0
	var b: float = 0.78 + 0.22 * sin(_pulse)
	_glow_mat.albedo_color = Color(1.0, 0.85 * b + 0.15, 0.26, 1.0)


func _on_area_entered(area: Area3D) -> void:
	if _triggered:
		return
	if area.is_in_group("player_hurtbox"):
		_triggered = true
		launched.emit(self)
