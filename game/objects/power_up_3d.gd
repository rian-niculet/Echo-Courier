class_name PowerUp3D
extends Area3D
## 3D street power-up pickup using CC0 Kenney 3D star/jewel/coin models, contestable by Echoes.

const ModelLibrary = preload("res://core/model_library.gd")

signal collected(power_up: PowerUp3D, type: GameConfig.PowerUpType)
signal collected_by_echo(power_up: PowerUp3D, type: GameConfig.PowerUpType, echo: EchoGhost3D)

var power_type: GameConfig.PowerUpType = GameConfig.PowerUpType.EMP_FREEZE
var _life_timer: float = 10.5
var _pulse_time: float = 0.0
var _collected: bool = false

@onready var _icon_mesh: MeshInstance3D = $IconMesh
@onready var _ring_mesh: MeshInstance3D = $RingMesh
var _badge: Sprite3D
var _cc0_prop: Node3D


func _ready() -> void:
	add_to_group("powerup_pickup")
	area_entered.connect(_on_area_entered)
	_badge = Sprite3D.new()
	_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge.no_depth_test = true
	_badge.pixel_size = 0.0085
	_badge.position = Vector3(0.0, 1.45, 0.0)
	add_child(_badge)


func setup(p_type: GameConfig.PowerUpType, pos: Vector3) -> void:
	power_type = p_type
	global_position = pos
	_life_timer = 10.5
	_collected = false
	_apply_style()


func _apply_style() -> void:
	var col: Color
	var sprite_name: String
	var prop_path: String
	match power_type:
		GameConfig.PowerUpType.EMP_FREEZE:
			col = Color(0.45, 0.88, 1.0, 1.0)
			sprite_name = "hourglass.png"
			prop_path = "res://assets/models/props/jewel.glb"
		GameConfig.PowerUpType.SPEED_OVERDRIVE:
			col = Color(0.35, 1.0, 0.58, 1.0)
			sprite_name = "fast_forward.png"
			prop_path = "res://assets/models/props/star.glb"
		_:
			col = Color(1.0, 0.84, 0.22, 1.0)
			sprite_name = "coin.png"
			prop_path = "res://assets/models/props/coin-gold.glb"

	if is_instance_valid(_cc0_prop):
		_cc0_prop.queue_free()
		_cc0_prop = null
	_cc0_prop = ModelLibrary.instantiate_glb(prop_path)
	if _cc0_prop != null:
		_icon_mesh.visible = false
		_cc0_prop.scale = Vector3.ONE * 1.65
		add_child(_cc0_prop)

	if is_instance_valid(_badge):
		_badge.texture = UITheme.load_sprite(sprite_name)
		_badge.modulate = col

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.2
	_icon_mesh.material_override = mat

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = col
	_ring_mesh.material_override = ring_mat


func _process(delta: float) -> void:
	_pulse_time += delta
	_life_timer -= delta
	if _life_timer <= 0.0:
		queue_free()
		return
	if _life_timer < 2.5:
		visible = int(_life_timer * 10.0) % 2 == 0
	_icon_mesh.position.y = 0.65 + sin(_pulse_time * 5.0) * 0.14
	_icon_mesh.rotation.y += delta * 2.8
	_icon_mesh.rotation.x = 0.45
	if is_instance_valid(_cc0_prop):
		_cc0_prop.position.y = 0.36 + sin(_pulse_time * 5.0) * 0.14
		_cc0_prop.rotation.y += delta * 2.8


func _on_area_entered(area: Area3D) -> void:
	if _collected:
		return
	if area.is_in_group("player_hurtbox"):
		_collected = true
		collected.emit(self, power_type)
		queue_free()
	elif area.is_in_group("echo_collector"):
		var echo: EchoGhost3D = area.get_parent() as EchoGhost3D
		if echo != null and not echo.is_stunned():
			_collected = true
			collected_by_echo.emit(self, power_type, echo)
			queue_free()
