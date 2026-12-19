class_name PickupZone3D
extends Area3D
## 3D package pickup beacon using CC0 Kenney delivery crate GLB along street sidewalks.

const ModelLibrary = preload("res://core/model_library.gd")

signal picked_up(zone: PickupZone3D)

var is_zone_active: bool = false
var is_vip_order: bool = false
var _pulse_time: float = 0.0

@onready var _ring: MeshInstance3D = $RingMesh
@onready var _box: MeshInstance3D = $PackageBox
var _cc0_crate: Node3D
var _badge: Sprite3D


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	_cc0_crate = ModelLibrary.instantiate_glb("res://assets/models/props/crate-item.glb")
	if _cc0_crate != null:
		_box.visible = false
		_cc0_crate.scale = Vector3.ONE * 1.35
		_cc0_crate.position = Vector3(0.0, 0.35, 0.0)
		add_child(_cc0_crate)
	_badge = Sprite3D.new()
	_badge.texture = UITheme.load_sprite("target.png")
	_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge.no_depth_test = true
	_badge.pixel_size = 0.0085
	_badge.modulate = Color(0.28, 0.95, 1.0, 0.95)
	_badge.position = Vector3(0.0, 1.65, 0.0)
	add_child(_badge)
	set_zone_active(false)


func set_zone_active(active: bool, pos: Vector3 = Vector3.ZERO, vip_order: bool = false) -> void:
	is_zone_active = active
	is_vip_order = vip_order
	if active:
		global_position = pos
		if is_instance_valid(_badge):
			_badge.texture = UITheme.load_sprite("fire.png" if is_vip_order else "target.png")
			_badge.modulate = Color(1.0, 0.56, 0.18, 0.98) if is_vip_order else Color(0.28, 0.95, 1.0, 0.95)
	visible = active
	set_deferred("monitoring", active)


func _process(delta: float) -> void:
	if not is_zone_active:
		return
	_pulse_time += delta
	var s: float = 1.0 + 0.14 * sin(_pulse_time * 5.0)
	_ring.scale = Vector3(s, 1.0, s)
	_box.position.y = 0.65 + sin(_pulse_time * 4.5) * 0.15
	_box.rotation.y += delta * 2.4
	if is_instance_valid(_cc0_crate):
		_cc0_crate.position.y = 0.32 + sin(_pulse_time * 4.5) * 0.15
		_cc0_crate.rotation.y += delta * 2.4


func _on_area_entered(area: Area3D) -> void:
	if not is_zone_active:
		return
	if area.is_in_group("player_hurtbox"):
		picked_up.emit(self)
