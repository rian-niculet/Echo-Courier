extends Node3D
## Roadwork construction cone barrier using CC0 Kenney cone.glb props.
## Includes both a fair HitArea (penalty) and NearMissArea (Close Call reward).

const ModelLibrary = preload("res://core/model_library.gd")

signal hit_player(hazard: Node)
signal near_miss_triggered(hazard: Node, world_pos: Vector3)

var _player_in_near: bool = false
var _hit_during_pass: bool = false
var _near_miss_cd: float = 0.0


func _ready() -> void:
	_build_visuals()


func setup(pos: Vector3) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	_player_in_near = false
	_hit_during_pass = false
	_near_miss_cd = 0.0


func _build_visuals() -> void:
	# Warning base strip
	var strip := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(1.55, 0.04, 0.55)
	strip.mesh = sbox
	strip.position = Vector3(0.0, 0.02, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.96, 0.42, 0.14, 1.0)
	smat.roughness = 0.7
	strip.material_override = smat
	add_child(strip)

	# 3 CC0 traffic cones across the blocked lane slice
	for ox: float in [-0.52, 0.0, 0.52]:
		var cone: Node3D = ModelLibrary.instantiate_glb("res://assets/models/car/cone.glb")
		if cone != null:
			cone.position = Vector3(ox, 0.02, 0.0)
			cone.scale = Vector3.ONE * 1.6
			add_child(cone)

	var hit_area := Area3D.new()
	hit_area.collision_layer = 4
	hit_area.collision_mask = GameConfig.LAYER_PLAYER
	hit_area.monitoring = true
	hit_area.monitorable = false
	var h_shape := CollisionShape3D.new()
	var h_box := BoxShape3D.new()
	h_box.size = Vector3(1.38, 0.85, 0.52)
	h_shape.shape = h_box
	h_shape.position = Vector3(0.0, 0.42, 0.0)
	hit_area.add_child(h_shape)
	hit_area.area_entered.connect(_on_hit_entered)
	add_child(hit_area)

	var nm_area := Area3D.new()
	nm_area.collision_layer = 0
	nm_area.collision_mask = GameConfig.LAYER_PLAYER
	nm_area.monitoring = true
	nm_area.monitorable = false
	var nm_shape := CollisionShape3D.new()
	var nm_box := BoxShape3D.new()
	nm_box.size = Vector3(2.85, 1.25, 1.85)
	nm_shape.shape = nm_box
	nm_shape.position = Vector3(0.0, 0.6, 0.0)
	nm_area.add_child(nm_shape)
	nm_area.area_entered.connect(_on_near_entered)
	nm_area.area_exited.connect(_on_near_exited)
	add_child(nm_area)


func _process(delta: float) -> void:
	if _near_miss_cd > 0.0:
		_near_miss_cd = maxf(0.0, _near_miss_cd - delta)


func _on_hit_entered(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		_hit_during_pass = true
		hit_player.emit(self)


func _on_near_entered(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		_player_in_near = true
		_hit_during_pass = false


func _on_near_exited(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		if _player_in_near and not _hit_during_pass and _near_miss_cd <= 0.0:
			_near_miss_cd = 1.6
			near_miss_triggered.emit(self, global_position)
		_player_in_near = false
