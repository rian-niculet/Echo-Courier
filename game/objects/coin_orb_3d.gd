class_name CoinOrb3D
extends Area3D
## 3D spinning bonus coin using CC0 Kenney gold coin GLB; pulled by Player or Magnetized Echoes.

const ModelLibrary = preload("res://core/model_library.gd")

signal collected(orb: CoinOrb3D, value: int)

var value: int = GameConfig.COIN_ORB_VALUE
var target_player: Player3D
var _life_timer: float = 8.5
var _collected: bool = false
var _vel: Vector3 = Vector3.ZERO

@onready var _mesh: MeshInstance3D = $CoinMesh
var _spin_pivot: Node3D


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	var cc0_coin: Node3D = ModelLibrary.instantiate_glb("res://assets/models/props/coin-gold.glb")
	if cc0_coin != null:
		_mesh.visible = false
		_spin_pivot = Node3D.new()
		add_child(_spin_pivot)
		cc0_coin.scale = Vector3.ONE * 1.75
		cc0_coin.position = Vector3(0.0, -0.32, 0.0)
		_spin_pivot.add_child(cc0_coin)


func setup(pos: Vector3, p_player: Player3D, p_value: int = GameConfig.COIN_ORB_VALUE) -> void:
	global_position = Vector3(pos.x, 0.45, pos.z)
	target_player = p_player
	value = p_value
	var ang: float = randf() * TAU
	_vel = Vector3(cos(ang), 0.0, sin(ang)) * randf_range(2.2, 3.8)
	_collected = false
	_life_timer = 8.5


func _process(delta: float) -> void:
	_life_timer -= delta
	if _life_timer <= 0.0:
		queue_free()
		return

	_mesh.rotation.y += delta * 5.0
	if is_instance_valid(_spin_pivot):
		_spin_pivot.rotation.y += delta * 5.0

	if _vel.length_squared() > 0.05:
		global_position += _vel * delta
		_vel = _vel.move_toward(Vector3.ZERO, 9.0 * delta)

	var pulled: bool = false
	if is_instance_valid(target_player):
		var target := Vector3(target_player.global_position.x, 0.45, target_player.global_position.z)
		var dist: float = global_position.distance_to(target)
		var bonus_r: float = SaveManager.get_magnet_radius_bonus()
		var pull_r: float = (GameConfig.MAGNET_PULL_RADIUS + bonus_r) if target_player.has_magnet() else (1.8 + bonus_r * 0.4)
		if dist <= pull_r:
			var pull_speed: float = 16.0 if target_player.has_magnet() else 9.0
			global_position = global_position.move_toward(target, pull_speed * delta)
			pulled = true

	if not pulled:
		for node: Node in get_tree().get_nodes_in_group("echo_magnet_active"):
			if node is EchoGhost3D:
				var echo := node as EchoGhost3D
				var e_target := Vector3(echo.global_position.x, 0.45, echo.global_position.z)
				if global_position.distance_to(e_target) <= GameConfig.MAGNET_PULL_RADIUS:
					global_position = global_position.move_toward(e_target, 14.0 * delta)
					break

	if _life_timer < 2.0:
		visible = int(_life_timer * 10.0) % 2 == 0


func _on_area_entered(area: Area3D) -> void:
	if _collected:
		return
	if area.is_in_group("player_hurtbox"):
		_collected = true
		collected.emit(self, value)
		queue_free()
	elif area.is_in_group("echo_collector"):
		var echo: EchoGhost3D = area.get_parent() as EchoGhost3D
		if echo != null and echo.has_magnet():
			_collected = true
			echo.add_stolen_coins(value)
			queue_free()
