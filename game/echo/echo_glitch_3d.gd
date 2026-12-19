class_name EchoGlitch3D
extends Node3D
## Short-lived neon glitch hazard dropped onto the street when an Echo dashes.

signal hit_player(glitch: EchoGlitch3D)
signal near_miss_triggered(glitch: EchoGlitch3D, world_pos: Vector3)

var _life: float = 2.2
var _arm_timer: float = 0.2
var _player_in_near: bool = false
var _hit_during_pass: bool = false
var _triggered_near: bool = false

@onready var _ring: MeshInstance3D = $RingMesh
@onready var _core: MeshInstance3D = $CoreMesh
@onready var _hit_area: Area3D = $HitArea
@onready var _near_area: Area3D = $NearMissArea


func _ready() -> void:
	_hit_area.area_entered.connect(_on_hit_entered)
	_near_area.area_entered.connect(_on_near_entered)
	_near_area.area_exited.connect(_on_near_exited)


func setup(pos: Vector3) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	_life = 2.2
	_arm_timer = 0.18
	_hit_area.set_deferred("monitoring", false)
	_near_area.set_deferred("monitoring", false)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return

	if _arm_timer > 0.0:
		_arm_timer -= delta
		if _arm_timer <= 0.0:
			_hit_area.set_deferred("monitoring", true)
			_near_area.set_deferred("monitoring", true)

	_core.rotation.y += delta * 5.0
	var s: float = 0.9 + 0.18 * sin(_life * 10.0)
	_ring.scale = Vector3(s, 1.0, s)
	if _life < 0.6:
		visible = int(_life * 16.0) % 2 == 0


func _on_hit_entered(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		_hit_during_pass = true
		hit_player.emit(self)
		queue_free()


func _on_near_entered(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		_player_in_near = true
		_hit_during_pass = false


func _on_near_exited(area: Area3D) -> void:
	if area.is_in_group("player_hurtbox"):
		if _player_in_near and not _hit_during_pass and not _triggered_near:
			_triggered_near = true
			near_miss_triggered.emit(self, global_position)
		_player_in_near = false
