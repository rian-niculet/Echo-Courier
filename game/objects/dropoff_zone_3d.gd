class_name DropoffZone3D
extends Area3D
## 3D delivery pad with CC0 Kenney goal flag beacon along street sidewalks.

const ModelLibrary = preload("res://core/model_library.gd")

signal delivered(zone: DropoffZone3D)

var is_zone_active: bool = false
var _pulse_time: float = 0.0

@onready var _ring: MeshInstance3D = $RingMesh
@onready var _pillar: MeshInstance3D = $BeaconPillar
var _cc0_flag: Node3D
var _badge: Sprite3D


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	_cc0_flag = ModelLibrary.instantiate_glb("res://assets/models/props/flag.glb")
	if _cc0_flag != null:
		_cc0_flag.scale = Vector3.ONE * 2.2
		_cc0_flag.position = Vector3(0.0, 0.04, 0.0)
		add_child(_cc0_flag)
	_badge = Sprite3D.new()
	_badge.texture = UITheme.load_sprite("crown.png")
	_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge.no_depth_test = true
	_badge.pixel_size = 0.011
	_badge.modulate = Color(1.0, 0.84, 0.24, 0.98)
	_badge.position = Vector3(0.0, 2.2, 0.0)
	add_child(_badge)
	set_zone_active(false)


func set_zone_active(active: bool, pos: Vector3 = Vector3.ZERO) -> void:
	is_zone_active = active
	if active:
		global_position = pos
	visible = active
	set_deferred("monitoring", active)


func _process(delta: float) -> void:
	if not is_zone_active:
		return
	_pulse_time += delta
	var s: float = 1.0 + 0.16 * sin(_pulse_time * 6.0)
	_ring.scale = Vector3(s, 1.0, s)
	_pillar.rotation.y += delta * 2.0
	if is_instance_valid(_cc0_flag):
		_cc0_flag.rotation.y = sin(_pulse_time * 3.0) * 0.35


func _on_area_entered(area: Area3D) -> void:
	if not is_zone_active:
		return
	if area.is_in_group("player_hurtbox"):
		delivered.emit(self)
