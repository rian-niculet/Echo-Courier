extends Area3D
## Glowing asphalt speed-boost chevron pad that triggers a quick surge, time bonus, and spark burst.

signal activated(pad: Area3D)

var _triggered: bool = false
var _pulse: float = 0.0
var _mat := StandardMaterial3D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = GameConfig.LAYER_PLAYER
	monitorable = false
	monitoring = true
	area_entered.connect(_on_area_entered)
	_build_visuals()


func setup(pos: Vector3) -> void:
	global_position = Vector3(pos.x, 0.02, pos.z)
	_triggered = false


func _build_visuals() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.65, 1.0, 2.8)
	col.shape = box
	col.position = Vector3(0.0, 0.45, 0.0)
	add_child(col)

	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(0.20, 0.94, 0.88, 0.92)

	for i: int in range(3):
		var z_off: float = 0.9 - float(i) * 0.9
		for side: float in [-1.0, 1.0]:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.85, 0.03, 0.22)
			bar.mesh = bm
			bar.position = Vector3(side * 0.34, 0.03, z_off)
			bar.rotation.y = side * -0.45
			bar.material_override = _mat
			add_child(bar)


func _process(delta: float) -> void:
	_pulse += delta * 9.0
	var g: float = 0.72 + 0.28 * sin(_pulse)
	_mat.albedo_color = Color(0.18, 0.92 * g + 0.08, 1.0, 0.88)


func _on_area_entered(area: Area3D) -> void:
	if _triggered:
		return
	if area.is_in_group("player_hurtbox"):
		_triggered = true
		activated.emit(self)
