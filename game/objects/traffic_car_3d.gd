class_name TrafficCar3D
extends Node3D
## Stylized 3D city vehicle powered by CC0 Kenney Car Kit GLB models (Taxi, Sedan, Sports,
## Hatchback, SUV, Van, Delivery Truck, Police) with spinning 3D wheel nodes.

const ModelLibrary = preload("res://core/model_library.gd")

signal hit_player(car: TrafficCar3D)
signal near_miss_triggered(car: TrafficCar3D, world_pos: Vector3)

const CC0_VEHICLES: Array[String] = [
	"res://assets/models/car/taxi.glb",
	"res://assets/models/car/sedan.glb",
	"res://assets/models/car/sedan-sports.glb",
	"res://assets/models/car/hatchback-sports.glb",
	"res://assets/models/car/suv.glb",
	"res://assets/models/car/van.glb",
	"res://assets/models/car/delivery.glb",
	"res://assets/models/car/police.glb",
]

const CAR_COLORS: Array[Color] = [
	Color(0.90, 0.32, 0.28, 1.0),
	Color(0.24, 0.56, 0.88, 1.0),
	Color(0.96, 0.74, 0.16, 1.0), # Taxi yellow
	Color(0.28, 0.72, 0.54, 1.0),
	Color(0.90, 0.88, 0.84, 1.0),
]

var direction_z: float = 1.0
var move_speed: float = 8.0
var _stun_timer: float = 0.0
var _near_miss_cooldown: float = 0.0
var _player_in_near: bool = false
var _hit_during_pass: bool = false
var _bob_phase: float = 0.0
var _cc0_car: Node3D
var _cc0_wheels: Array[Node3D] = []

@onready var _visual_root: Node3D = $VisualRoot
@onready var _body_mesh: MeshInstance3D = $VisualRoot/BodyMesh
@onready var _cabin_mesh: MeshInstance3D = $VisualRoot/CabinMesh
@onready var _glass_mesh: MeshInstance3D = $VisualRoot/GlassMesh
@onready var _taxi_sign: MeshInstance3D = $VisualRoot/TaxiSign
@onready var _hit_area: Area3D = $HitArea
@onready var _near_miss_area: Area3D = $NearMissArea


func _ready() -> void:
	_hit_area.area_entered.connect(_on_hit_entered)
	_near_miss_area.area_entered.connect(_on_near_entered)
	_near_miss_area.area_exited.connect(_on_near_exited)


func setup(spawn_pos: Vector3, p_dir_z: float, p_speed: float) -> void:
	global_position = spawn_pos
	direction_z = signf(p_dir_z)
	move_speed = p_speed
	_stun_timer = 0.0
	_near_miss_cooldown = 0.0
	_player_in_near = false
	_hit_during_pass = false
	_bob_phase = randf() * TAU

	_visual_root.rotation.y = 0.0 if direction_z > 0.0 else PI

	if is_instance_valid(_cc0_car):
		_cc0_car.queue_free()
		_cc0_car = null
	_cc0_wheels.clear()

	var glb_path: String = CC0_VEHICLES[randi() % CC0_VEHICLES.size()]
	_cc0_car = ModelLibrary.instantiate_glb(glb_path)
	if _cc0_car != null:
		for child: Node in _visual_root.get_children():
			if child is Node3D:
				(child as Node3D).visible = false
		_cc0_car.scale = Vector3.ONE * 1.12
		_visual_root.add_child(_cc0_car)
		_collect_wheel_nodes(_cc0_car)
		return

	var style: int = randi() % 3 # 0 = Sedan, 1 = City Taxi, 2 = Delivery Van
	var col: Color = CAR_COLORS[2] if style == 1 else CAR_COLORS[randi() % CAR_COLORS.size()]
	_taxi_sign.visible = (style == 1)

	if style == 2:
		# Taller Van silhouette
		_cabin_mesh.scale = Vector3(1.1, 1.35, 1.45)
		_cabin_mesh.position = Vector3(0.0, 1.02, -0.25)
		_glass_mesh.scale = Vector3(1.08, 1.1, 0.55)
		_glass_mesh.position = Vector3(0.0, 0.96, 0.55)
	else:
		_cabin_mesh.scale = Vector3.ONE
		_cabin_mesh.position = Vector3(0.0, 0.92, -0.15)
		_glass_mesh.scale = Vector3.ONE
		_glass_mesh.position = Vector3(0.0, 0.9, -0.15)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.42
	_body_mesh.material_override = mat

	var cab_mat := StandardMaterial3D.new()
	cab_mat.albedo_color = col.lightened(0.14)
	cab_mat.roughness = 0.35
	_cabin_mesh.material_override = cab_mat


func stun(duration: float) -> void:
	_stun_timer = maxf(_stun_timer, duration)


func update_car(delta: float, focus_z: float) -> void:
	_near_miss_cooldown = maxf(0.0, _near_miss_cooldown - delta)
	_bob_phase += delta * 14.0
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
	else:
		global_position.z += direction_z * move_speed * delta
		_visual_root.position.y = absf(sin(_bob_phase)) * 0.025
		var wheel_rot: float = (move_speed * delta) / 0.34
		for w: Node3D in _cc0_wheels:
			if is_instance_valid(w):
				w.rotate_x(wheel_rot)

	if global_position.z > focus_z + 18.0 or global_position.z < focus_z - 95.0:
		queue_free()


func _collect_wheel_nodes(node: Node) -> void:
	for c: Node in node.get_children():
		if c is Node3D and c.name.to_lower().begins_with("wheel"):
			_cc0_wheels.append(c as Node3D)
		else:
			_collect_wheel_nodes(c)


func _on_hit_entered(area: Area3D) -> void:
	if _stun_timer > 0.0:
		return
	if area.is_in_group("player_hurtbox"):
		_hit_during_pass = true
		hit_player.emit(self)


func _on_near_entered(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		_player_in_near = true
		_hit_during_pass = false


func _on_near_exited(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		if _player_in_near and not _hit_during_pass and _near_miss_cooldown <= 0.0 and _stun_timer <= 0.0:
			_near_miss_cooldown = 1.4
			near_miss_triggered.emit(self, global_position)
		_player_in_near = false
