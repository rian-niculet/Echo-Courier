class_name EndlessStreet3D
extends Node3D
## Living 3D city street with CC0 Kenney Commercial & Suburban 3D buildings, curved streetlights,
## swaying trees, animated 3D sidewalk pedestrians, and dynamic Day/Sunset/Night + Rain/Fog/Wind weather.

const ModelLibrary = preload("res://core/model_library.gd")

signal weather_changed(status_text: String)

const CC0_BUILDINGS: Array[Dictionary] = [
	{"path": "res://assets/models/city_commercial/building-a.glb", "scale": Vector3(5.6, 4.5, 4.6), "win_y": 2.1},
	{"path": "res://assets/models/city_commercial/building-b.glb", "scale": Vector3(5.6, 4.5, 4.6), "win_y": 2.2},
	{"path": "res://assets/models/city_commercial/building-c.glb", "scale": Vector3(5.6, 4.4, 4.6), "win_y": 2.1},
	{"path": "res://assets/models/city_commercial/building-d.glb", "scale": Vector3(5.6, 4.4, 4.6), "win_y": 2.3},
	{"path": "res://assets/models/city_commercial/building-f.glb", "scale": Vector3(5.6, 4.3, 4.6), "win_y": 2.2},
	{"path": "res://assets/models/city_commercial/building-g.glb", "scale": Vector3(5.6, 4.3, 4.6), "win_y": 2.2},
	{"path": "res://assets/models/city_suburban/building-type-a.glb", "scale": Vector3(4.2, 4.5, 4.2), "win_y": 1.6},
	{"path": "res://assets/models/city_suburban/building-type-b.glb", "scale": Vector3(4.2, 4.5, 4.2), "win_y": 1.6},
	{"path": "res://assets/models/city_suburban/building-type-c.glb", "scale": Vector3(4.2, 4.5, 4.2), "win_y": 1.6},
	{"path": "res://assets/models/city_suburban/building-type-d.glb", "scale": Vector3(4.2, 4.5, 4.2), "win_y": 1.7},
	{"path": "res://assets/models/city_suburban/building-type-g.glb", "scale": Vector3(4.2, 4.5, 4.2), "win_y": 1.7},
	{"path": "res://assets/models/city_suburban/building-type-j.glb", "scale": Vector3(4.2, 4.5, 4.2), "win_y": 1.7},
]

const CC0_PEDESTRIANS: Array[String] = [
	"res://assets/models/pedestrians/character-male-a.glb",
	"res://assets/models/pedestrians/character-female-a.glb",
	"res://assets/models/pedestrians/character-male-c.glb",
	"res://assets/models/pedestrians/character-female-d.glb",
]

enum WeatherType {
	CLEAR,
	RAIN,
	WINDY,
	FOGGY,
}

const CHUNK_LEN: float = 14.0
const CHUNK_COUNT: int = 7
const DAY_CYCLE_SECONDS: float = 72.0
const WEATHER_CHANGE_INTERVAL: float = 18.0

const WALL_PALETTE: Array[Color] = [
	Color(0.84, 0.72, 0.60, 1.0),
	Color(0.76, 0.42, 0.34, 1.0),
	Color(0.42, 0.56, 0.64, 1.0),
	Color(0.88, 0.80, 0.68, 1.0),
	Color(0.56, 0.48, 0.58, 1.0),
]
const AWNING_PALETTE: Array[Color] = [
	Color(0.95, 0.46, 0.22, 1.0),
	Color(0.22, 0.66, 0.78, 1.0),
	Color(0.24, 0.72, 0.50, 1.0),
	Color(0.92, 0.32, 0.44, 1.0),
]

var _chunks: Array[Node3D] = []
var _trees: Array[Node3D] = []
var _walkers: Array[Dictionary] = []
var _anim_time: float = 0.0

var _tod: float = 0.28 # Starts late afternoon drifting into Sunset -> Night -> Dawn -> Day
var _weather: WeatherType = WeatherType.CLEAR
var _weather_timer: float = 12.0
var _rain_particles: CPUParticles3D
var _rain_splash_particles: CPUParticles3D
var _leaf_particles: CPUParticles3D
var _night_factor: float = 0.05
var _fever_glow: bool = false
var _district_idx: int = 0
var _atmosphere_mode: String = "auto"

var _road_mat := StandardMaterial3D.new()
var _lamp_mat := StandardMaterial3D.new()
var _window_mat := StandardMaterial3D.new()
var _sky_mat: ProceduralSkyMaterial
var _env: Environment

@onready var _chunks_root: Node3D = $Chunks
@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _sun_light: DirectionalLight3D = $DirectionalLight3D


func _ready() -> void:
	_env = _world_env.environment
	if _env != null and _env.sky != null:
		_sky_mat = _env.sky.sky_material as ProceduralSkyMaterial

	_road_mat.albedo_color = Color(0.17, 0.18, 0.22, 1.0)
	_road_mat.roughness = 0.82

	_lamp_mat.albedo_color = Color(1.0, 0.88, 0.56, 1.0)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.84, 0.46, 1.0)
	_lamp_mat.emission_energy_multiplier = 1.2

	_window_mat.albedo_color = Color(1.0, 0.88, 0.58, 1.0)
	_window_mat.emission_enabled = true
	_window_mat.emission = Color(1.0, 0.84, 0.50, 1.0)
	_window_mat.emission_energy_multiplier = 0.6

	_setup_weather_particles()
	reset_chunks(0.0)
	_apply_atmosphere(0.016)


func _setup_weather_particles() -> void:
	# Rain streaks
	_rain_particles = CPUParticles3D.new()
	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.035, 0.95, 0.035)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.74, 0.88, 1.0, 0.45)
	drop_mesh.material = drop_mat
	_rain_particles.mesh = drop_mesh
	_rain_particles.amount = 220
	_rain_particles.lifetime = 0.72
	_rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_particles.emission_box_extents = Vector3(11.0, 0.5, 22.0)
	_rain_particles.direction = Vector3(-0.12, -1.0, 0.22)
	_rain_particles.spread = 4.0
	_rain_particles.initial_velocity_min = 20.0
	_rain_particles.initial_velocity_max = 26.0
	_rain_particles.gravity = Vector3.ZERO
	_rain_particles.emitting = false
	add_child(_rain_particles)

	# Asphalt rain splash droplets
	_rain_splash_particles = CPUParticles3D.new()
	var splash_mesh := BoxMesh.new()
	splash_mesh.size = Vector3(0.18, 0.03, 0.18)
	var splash_mat := StandardMaterial3D.new()
	splash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	splash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	splash_mat.albedo_color = Color(0.80, 0.92, 1.0, 0.36)
	splash_mesh.material = splash_mat
	_rain_splash_particles.mesh = splash_mesh
	_rain_splash_particles.amount = 64
	_rain_splash_particles.lifetime = 0.28
	_rain_splash_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_splash_particles.emission_box_extents = Vector3(5.2, 0.05, 18.0)
	_rain_splash_particles.direction = Vector3(0.0, 1.0, 0.0)
	_rain_splash_particles.spread = 35.0
	_rain_splash_particles.initial_velocity_min = 0.6
	_rain_splash_particles.initial_velocity_max = 1.4
	_rain_splash_particles.gravity = Vector3(0.0, -5.0, 0.0)
	_rain_splash_particles.emitting = false
	add_child(_rain_splash_particles)

	# Swirling wind leaves
	_leaf_particles = CPUParticles3D.new()
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.22, 0.04, 0.16)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	leaf_mat.albedo_color = Color(0.96, 0.58, 0.22, 0.92)
	leaf_mesh.material = leaf_mat
	_leaf_particles.mesh = leaf_mesh
	_leaf_particles.amount = 55
	_leaf_particles.lifetime = 2.6
	_leaf_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaf_particles.emission_box_extents = Vector3(9.5, 3.0, 18.0)
	_leaf_particles.direction = Vector3(1.0, -0.25, 0.35)
	_leaf_particles.spread = 22.0
	_leaf_particles.initial_velocity_min = 5.5
	_leaf_particles.initial_velocity_max = 9.0
	_leaf_particles.gravity = Vector3(0.0, -1.4, 0.0)
	_leaf_particles.angular_velocity_min = -180.0
	_leaf_particles.angular_velocity_max = 180.0
	_leaf_particles.emitting = false
	add_child(_leaf_particles)


func reset_chunks(start_z: float) -> void:
	for c: Node in _chunks_root.get_children():
		c.queue_free()
	_chunks.clear()
	_trees.clear()
	_walkers.clear()

	for i: int in range(CHUNK_COUNT):
		var chunk_z: float = start_z + float(1 - i) * CHUNK_LEN
		var chunk := _build_chunk(i, chunk_z)
		_chunks_root.add_child(chunk)
		_chunks.append(chunk)


func set_weather(w: WeatherType) -> void:
	_weather = w
	_rain_particles.emitting = (w == WeatherType.RAIN)
	if is_instance_valid(_rain_splash_particles):
		_rain_splash_particles.emitting = (w == WeatherType.RAIN)
	_leaf_particles.emitting = (w == WeatherType.WINDY)
	weather_changed.emit(get_atmosphere_label())


func get_night_factor() -> float:
	return _night_factor


func set_fever_glow(active: bool) -> void:
	_fever_glow = active


func set_district(idx: int) -> void:
	_district_idx = clampi(idx, 0, 2)


func set_atmosphere_mode(mode: String) -> void:
	_atmosphere_mode = mode if mode in ["auto", "day", "sunset", "night", "rain"] else "auto"
	match _atmosphere_mode:
		"day":
			_tod = 0.05
			set_weather(WeatherType.CLEAR)
		"sunset":
			_tod = 0.34
			set_weather(WeatherType.CLEAR)
		"night":
			_tod = 0.62
			set_weather(WeatherType.CLEAR)
		"rain":
			_tod = 0.56
			set_weather(WeatherType.RAIN)


func get_atmosphere_label() -> String:
	var tod_name: String = "DAYLIGHT"
	if _tod >= 0.26 and _tod < 0.46:
		tod_name = "SUNSET"
	elif _tod >= 0.46 and _tod < 0.80:
		tod_name = "NIGHT"
	elif _tod >= 0.80:
		tod_name = "DAWN"

	var w_name: String = "CLEAR"
	match _weather:
		WeatherType.RAIN:
			w_name = "RAIN"
		WeatherType.WINDY:
			w_name = "BREEZE"
		WeatherType.FOGGY:
			w_name = "MIST"
	return "%s • %s" % [tod_name, w_name]


func update_scroll(focus_z: float, delta: float) -> void:
	_anim_time += delta
	if _atmosphere_mode == "auto":
		_tod = fposmod(_tod + delta / DAY_CYCLE_SECONDS, 1.0)
		_weather_timer -= delta
		if _weather_timer <= 0.0:
			_weather_timer = randf_range(14.0, WEATHER_CHANGE_INTERVAL)
			var next_w: WeatherType = ((_weather as int + 1 + (randi() % 2)) % 4) as WeatherType
			set_weather(next_w)

	_rain_particles.global_position = Vector3(0.0, 12.0, focus_z - 14.0)
	if is_instance_valid(_rain_splash_particles):
		_rain_splash_particles.global_position = Vector3(0.0, 0.06, focus_z - 12.0)
	_leaf_particles.global_position = Vector3(-4.0, 4.2, focus_z - 14.0)
	_apply_atmosphere(delta)

	var total_span: float = float(CHUNK_COUNT) * CHUNK_LEN
	for chunk: Node3D in _chunks:
		if chunk.position.z > focus_z + CHUNK_LEN * 1.45:
			chunk.position.z -= total_span

	var wind_amp: float = 0.095 if _weather == WeatherType.WINDY else 0.04
	var wind_spd: float = 3.4 if _weather == WeatherType.WINDY else 1.9
	for i: int in range(_trees.size()):
		var tree: Node3D = _trees[i]
		if is_instance_valid(tree):
			tree.rotation.z = sin(_anim_time * wind_spd + float(i)) * wind_amp

	for w: Dictionary in _walkers:
		var node: Node3D = w["node"]
		if not is_instance_valid(node):
			continue
		var dir: float = float(w["dir"])
		var speed: float = float(w["speed"])
		var phase: float = float(w["phase"])
		node.position.z += dir * speed * delta
		if node.position.z > CHUNK_LEN * 0.45:
			w["dir"] = -1.0
			node.rotation.y = PI
		elif node.position.z < -CHUNK_LEN * 0.45:
			w["dir"] = 1.0
			node.rotation.y = 0.0
		node.position.y = absf(sin(_anim_time * 8.0 + phase)) * 0.07


func _apply_atmosphere(delta: float) -> void:
	if _env == null:
		return

	# Keyframes: 0.0 Day, 0.35 Sunset, 0.62 Night, 0.88 Dawn -> 1.0 Day
	var sky_top: Color
	var sky_hor: Color
	var amb_col: Color
	var sun_col: Color
	var sun_energy: float
	var amb_energy: float
	var night_factor: float

	if _tod < 0.35:
		var t: float = _tod / 0.35
		sky_top = Color(0.24, 0.56, 0.92).lerp(Color(0.18, 0.22, 0.44), t)
		sky_hor = Color(0.76, 0.88, 0.98).lerp(Color(0.96, 0.54, 0.34), t)
		amb_col = Color(0.86, 0.90, 0.96).lerp(Color(0.86, 0.70, 0.64), t)
		sun_col = Color(1.0, 0.96, 0.86).lerp(Color(1.0, 0.76, 0.48), t)
		sun_energy = lerpf(1.45, 1.15, t)
		amb_energy = lerpf(0.82, 0.70, t)
		night_factor = lerpf(0.05, 0.45, t)
	elif _tod < 0.62:
		var t: float = (_tod - 0.35) / 0.27
		sky_top = Color(0.18, 0.22, 0.44).lerp(Color(0.04, 0.06, 0.14), t)
		sky_hor = Color(0.96, 0.54, 0.34).lerp(Color(0.11, 0.14, 0.28), t)
		amb_col = Color(0.86, 0.70, 0.64).lerp(Color(0.32, 0.40, 0.64), t)
		sun_col = Color(1.0, 0.76, 0.48).lerp(Color(0.55, 0.70, 1.0), t)
		sun_energy = lerpf(1.15, 0.48, t)
		amb_energy = lerpf(0.70, 0.46, t)
		night_factor = lerpf(0.45, 1.0, t)
	elif _tod < 0.88:
		var t: float = (_tod - 0.62) / 0.26
		sky_top = Color(0.04, 0.06, 0.14).lerp(Color(0.28, 0.40, 0.72), t)
		sky_hor = Color(0.11, 0.14, 0.28).lerp(Color(0.98, 0.68, 0.52), t)
		amb_col = Color(0.32, 0.40, 0.64).lerp(Color(0.90, 0.78, 0.76), t)
		sun_col = Color(0.55, 0.70, 1.0).lerp(Color(1.0, 0.84, 0.66), t)
		sun_energy = lerpf(0.48, 1.15, t)
		amb_energy = lerpf(0.46, 0.74, t)
		night_factor = lerpf(1.0, 0.3, t)
	else:
		var t: float = (_tod - 0.88) / 0.12
		sky_top = Color(0.28, 0.40, 0.72).lerp(Color(0.24, 0.56, 0.92), t)
		sky_hor = Color(0.98, 0.68, 0.52).lerp(Color(0.76, 0.88, 0.98), t)
		amb_col = Color(0.90, 0.78, 0.76).lerp(Color(0.86, 0.90, 0.96), t)
		sun_col = Color(1.0, 0.84, 0.66).lerp(Color(1.0, 0.96, 0.86), t)
		sun_energy = lerpf(1.15, 1.45, t)
		amb_energy = lerpf(0.74, 0.82, t)
		night_factor = lerpf(0.3, 0.05, t)

	# Weather atmospheric overrides
	var target_fog: float = 0.0065
	var target_roughness: float = 0.82
	if _weather == WeatherType.RAIN:
		sky_top = sky_top.lerp(Color(0.16, 0.20, 0.28), 0.55)
		sky_hor = sky_hor.lerp(Color(0.36, 0.42, 0.52), 0.55)
		sun_energy *= 0.68
		target_fog = 0.014
		target_roughness = 0.22
	elif _weather == WeatherType.FOGGY:
		sky_hor = sky_hor.lerp(Color(0.68, 0.70, 0.78), 0.5)
		target_fog = 0.023

	if _sky_mat != null:
		_sky_mat.sky_top_color = sky_top
		_sky_mat.sky_horizon_color = sky_hor
		_sky_mat.ground_horizon_color = sky_hor.darkened(0.22)

	_env.ambient_light_color = amb_col
	_env.ambient_light_energy = amb_energy
	_env.fog_light_color = sky_hor.lerp(amb_col, 0.35)
	_env.fog_density = lerpf(_env.fog_density, target_fog, clampf(delta * 1.8, 0.0, 1.0))

	if is_instance_valid(_sun_light):
		_sun_light.light_color = sun_col
		_sun_light.light_energy = sun_energy
		_sun_light.rotation_degrees.x = lerpf(-58.0, -28.0, absf(sin(_tod * PI)))

	_night_factor = night_factor
	_road_mat.roughness = lerpf(_road_mat.roughness, target_roughness, clampf(delta * 2.0, 0.0, 1.0))
	if _fever_glow:
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 9.0)
		_lamp_mat.emission = Color(1.0, 0.45 + 0.35 * pulse, 0.25, 1.0)
		_lamp_mat.emission_energy_multiplier = 2.6 + pulse * 1.1
		_window_mat.emission = Color(1.0, 0.42, 0.72, 1.0).lerp(Color(1.0, 0.80, 0.28, 1.0), pulse)
		_window_mat.emission_energy_multiplier = 1.65 + pulse * 0.6
	else:
		_lamp_mat.emission = Color(1.0, 0.84, 0.46, 1.0)
		_lamp_mat.emission_energy_multiplier = lerpf(0.2, 2.4, night_factor)
		_window_mat.emission = Color(1.0, 0.84, 0.50, 1.0)
		_window_mat.emission_energy_multiplier = lerpf(0.15, 1.45, night_factor)


func _build_chunk(idx: int, z_pos: float) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0.0, 0.0, z_pos)

	# Road uses shared _road_mat for wet rain sheen
	var road_mi := MeshInstance3D.new()
	var road_box := BoxMesh.new()
	road_box.size = Vector3(GameConfig.ROAD_HALF_WIDTH * 2.0, 0.3, CHUNK_LEN + 0.05)
	road_mi.mesh = road_box
	road_mi.position = Vector3(0.0, -0.15, 0.0)
	road_mi.material_override = _road_mat
	root.add_child(road_mi)

	# Warm sandstone sidewalks
	var sw_width: float = 4.6
	_add_box(root, Vector3(-(GameConfig.ROAD_HALF_WIDTH + sw_width * 0.5), -0.09, 0.0), Vector3(sw_width, 0.3, CHUNK_LEN + 0.05), Color(0.46, 0.43, 0.42, 1.0))
	_add_box(root, Vector3(GameConfig.ROAD_HALF_WIDTH + sw_width * 0.5, -0.09, 0.0), Vector3(sw_width, 0.3, CHUNK_LEN + 0.05), Color(0.46, 0.43, 0.42, 1.0))

	_add_box(root, Vector3(-GameConfig.ROAD_HALF_WIDTH + 0.08, 0.015, 0.0), Vector3(0.18, 0.04, CHUNK_LEN), Color(0.62, 0.58, 0.56, 1.0))
	_add_box(root, Vector3(GameConfig.ROAD_HALF_WIDTH - 0.08, 0.015, 0.0), Vector3(0.18, 0.04, CHUNK_LEN), Color(0.62, 0.58, 0.56, 1.0))

	for stripe: int in range(-3, 4):
		var sz: float = float(stripe) * 2.0
		var col := Color(0.92, 0.34, 0.26, 1.0) if (stripe + idx) % 2 == 0 else Color(0.92, 0.88, 0.80, 1.0)
		_add_box(root, Vector3(-7.0, 0.14, sz), Vector3(0.18, 0.22, 1.9), col)
		_add_box(root, Vector3(7.0, 0.14, sz), Vector3(0.18, 0.22, 1.9), col)

	_add_box(root, Vector3(-0.1, 0.012, 0.0), Vector3(0.09, 0.02, CHUNK_LEN), Color(0.98, 0.76, 0.24, 1.0))
	_add_box(root, Vector3(0.1, 0.012, 0.0), Vector3(0.09, 0.02, CHUNK_LEN), Color(0.98, 0.76, 0.24, 1.0))

	for dz: float in [-4.5, 0.0, 4.5]:
		_add_box(root, Vector3(-2.35, 0.012, dz), Vector3(0.11, 0.02, 2.2), Color(0.86, 0.84, 0.78, 0.8))
		_add_box(root, Vector3(2.35, 0.012, dz), Vector3(0.11, 0.02, 2.2), Color(0.86, 0.84, 0.78, 0.8))

	if idx % 2 == 0:
		for s: int in range(-3, 4):
			_add_box(root, Vector3(float(s) * 1.15, 0.014, 0.0), Vector3(0.55, 0.02, 1.4), Color(0.94, 0.92, 0.86, 0.92))

	for b: int in range(2):
		var bz: float = -3.5 + float(b) * 7.0
		if (idx + b) % 5 == 4:
			_add_pocket_park(root, -1, bz)
		else:
			_add_building(root, -1, bz, idx * 2 + b)

		if (idx + b + 2) % 5 == 4:
			_add_pocket_park(root, 1, bz)
		else:
			_add_building(root, 1, bz, idx * 3 + b + 1)

	_create_streetlamp(root, -4.85, -3.5)
	_create_streetlamp(root, 4.85, 3.5)
	_create_tree(root, -6.85, 0.0)
	_create_tree(root, 6.85, -5.8 if idx % 2 == 0 else 0.0)
	_create_walker(root, -6.4 if idx % 2 == 0 else 6.4, idx)

	return root


func _add_pocket_park(parent: Node3D, side: int, z_pos: float) -> void:
	var dir_x: float = float(side)
	_add_box(parent, Vector3(dir_x * 9.5, 0.08, z_pos), Vector3(4.4, 0.16, 6.0), Color(0.24, 0.54, 0.34, 1.0))

	var fence: Node3D = ModelLibrary.instantiate_glb("res://assets/models/city_suburban/fence.glb")
	if fence != null:
		fence.position = Vector3(dir_x * 7.45, 0.06, z_pos)
		fence.scale = Vector3(3.8, 3.2, 3.8)
		fence.rotation_degrees.y = 90.0 if side < 0 else -90.0
		parent.add_child(fence)
	else:
		_add_box(parent, Vector3(dir_x * 7.55, 0.32, z_pos), Vector3(0.35, 0.42, 5.4), Color(0.18, 0.42, 0.26, 1.0))

	var parasol: Node3D = ModelLibrary.instantiate_glb("res://assets/models/city_commercial/detail-parasol-a.glb")
	if parasol != null:
		parasol.position = Vector3(dir_x * 8.6, 0.14, z_pos)
		parasol.scale = Vector3.ONE * 3.2
		parent.add_child(parasol)

	var planter: Node3D = ModelLibrary.instantiate_glb("res://assets/models/city_suburban/planter.glb")
	if planter != null:
		planter.position = Vector3(dir_x * 7.6, 0.08, z_pos + 1.8)
		planter.scale = Vector3.ONE * 3.0
		parent.add_child(planter)

	for tz: float in [-1.8, 1.8]:
		_create_tree(parent, dir_x * 9.6, z_pos + tz, 1.2)


func _add_building(parent: Node3D, side: int, z_pos: float, style_seed: int) -> void:
	var dir_x: float = float(side)
	var bdef: Dictionary
	if _district_idx == 0:
		# District 0: Sunset Suburbs (mostly suburban houses, indices 6..11)
		bdef = CC0_BUILDINGS[6 + posmod(style_seed, 6)]
	elif _district_idx == 1:
		# District 1: Downtown Core (mostly tall commercial buildings, indices 0..5)
		bdef = CC0_BUILDINGS[posmod(style_seed, 6)]
	else:
		# District 2: Metro Express (vibrant full mix)
		bdef = CC0_BUILDINGS[posmod(style_seed, CC0_BUILDINGS.size())]
	var bnode: Node3D = ModelLibrary.instantiate_glb(str(bdef["path"]))
	if bnode != null:
		bnode.position = Vector3(dir_x * 9.55, 0.04, z_pos)
		bnode.scale = bdef["scale"] as Vector3
		bnode.rotation_degrees.y = 90.0 if side < 0 else -90.0
		parent.add_child(bnode)

		# Subtle warm storefront/window night-glow strip so Night & Rain atmosphere illuminates facades
		var win_y: float = float(bdef["win_y"])
		var cc0_face_x: float = dir_x * 7.42
		_add_box_mat(parent, Vector3(cc0_face_x, 0.85, z_pos), Vector3(0.06, 1.1, 0.95), _window_mat)
		_add_box_mat(parent, Vector3(cc0_face_x, win_y, z_pos - 1.25), Vector3(0.06, 0.55, 0.65), _window_mat)
		_add_box_mat(parent, Vector3(cc0_face_x, win_y, z_pos + 1.25), Vector3(0.06, 0.55, 0.65), _window_mat)
		return

	var wall_col: Color = WALL_PALETTE[style_seed % WALL_PALETTE.size()]
	var awning_col: Color = AWNING_PALETTE[(style_seed + side + 4) % AWNING_PALETTE.size()]
	var height: float = 3.2 + float((style_seed * 5) % 4) * 0.9
	var width_x: float = 4.2
	var depth_z: float = 5.4
	var center_x: float = dir_x * 9.6
	var face_x: float = dir_x * (9.6 - width_x * 0.5 - 0.04)

	_add_box(parent, Vector3(center_x, height * 0.5, z_pos), Vector3(width_x, height, depth_z), wall_col)

	if style_seed % 2 == 0:
		var roof_mesh := PrismMesh.new()
		roof_mesh.size = Vector3(depth_z + 0.4, 1.4, width_x + 0.4)
		var roof := MeshInstance3D.new()
		roof.mesh = roof_mesh
		roof.position = Vector3(center_x, height + 0.68, z_pos)
		roof.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		roof.material_override = _make_mat(Color(0.68, 0.30, 0.22, 1.0))
		parent.add_child(roof)
		_add_box(parent, Vector3(center_x + dir_x * 0.6, height + 1.05, z_pos - 1.4), Vector3(0.5, 0.9, 0.5), Color(0.52, 0.26, 0.22, 1.0))
	else:
		_add_box(parent, Vector3(center_x, height + 0.16, z_pos), Vector3(width_x + 0.24, 0.32, depth_z + 0.24), wall_col.darkened(0.28))
		_add_box(parent, Vector3(center_x - dir_x * 0.4, height + 0.55, z_pos), Vector3(2.0, 0.45, 2.8), Color(0.32, 0.35, 0.42, 1.0))

	_add_box(parent, Vector3(dir_x * 7.22, 1.65, z_pos), Vector3(0.88, 0.16, 2.7), awning_col)
	_add_box(parent, Vector3(dir_x * 7.22, 1.67, z_pos - 0.65), Vector3(0.90, 0.16, 0.45), Color(0.98, 0.96, 0.92, 1.0))
	_add_box(parent, Vector3(dir_x * 7.22, 1.67, z_pos + 0.65), Vector3(0.90, 0.16, 0.45), Color(0.98, 0.96, 0.92, 1.0))

	# Lit doorway & upper windows using shared _window_mat so they glow brighter at Night
	_add_box_mat(parent, Vector3(face_x, 0.78, z_pos), Vector3(0.12, 1.42, 1.15), _window_mat)
	for wy: float in [2.15, 3.35]:
		if wy + 0.45 < height:
			for wz: float in [-1.5, 1.5]:
				_add_box(parent, Vector3(face_x, wy, z_pos + wz), Vector3(0.12, 0.75, 0.82), Color(0.22, 0.24, 0.30, 1.0))
				_add_box_mat(parent, Vector3(face_x - dir_x * 0.02, wy, z_pos + wz), Vector3(0.12, 0.58, 0.64), _window_mat)
				_add_box(parent, Vector3(face_x - dir_x * 0.1, wy - 0.42, z_pos + wz), Vector3(0.22, 0.14, 0.88), Color(0.26, 0.56, 0.34, 1.0))


func _create_streetlamp(parent: Node3D, x_pos: float, z_pos: float) -> void:
	var cc0_lamp: Node3D = ModelLibrary.instantiate_glb("res://assets/models/city_roads/light-curved.glb")
	if cc0_lamp != null:
		cc0_lamp.position = Vector3(x_pos, 0.04, z_pos)
		cc0_lamp.scale = Vector3.ONE * 4.7
		# light-curved overhang points along -Z locally; rotate to arch over the asphalt road
		cc0_lamp.rotation_degrees.y = -90.0 if x_pos < 0.0 else 90.0
		parent.add_child(cc0_lamp)
	else:
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.09
		cyl.height = 3.1
		pole.mesh = cyl
		pole.position = Vector3(x_pos, 1.55, z_pos)
		pole.material_override = _make_mat(Color(0.22, 0.24, 0.30, 1.0))
		parent.add_child(pole)

	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.30
	bulb.mesh = sph
	bulb.position = Vector3(x_pos + (-0.82 if x_pos > 0.0 else 0.82), 3.02, z_pos)
	bulb.material_override = _lamp_mat
	parent.add_child(bulb)


func _create_tree(parent: Node3D, x_pos: float, z_pos: float, scale_mult: float = 1.0) -> void:
	var pivot := Node3D.new()
	pivot.position = Vector3(x_pos, 0.05, z_pos)
	pivot.scale = Vector3.ONE * scale_mult
	parent.add_child(pivot)
	_trees.append(pivot)

	var tree_path: String = "res://assets/models/city_suburban/tree-large.glb" if int(absf(z_pos * 10.0)) % 2 == 0 else "res://assets/models/city_suburban/tree-small.glb"
	var cc0_tree: Node3D = ModelLibrary.instantiate_glb(tree_path)
	if cc0_tree != null:
		cc0_tree.scale = Vector3.ONE * 3.7
		cc0_tree.rotation.y = fposmod(x_pos * 1.7 + z_pos, TAU)
		pivot.add_child(cc0_tree)
		return

	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.13
	cyl.height = 1.15
	trunk.mesh = cyl
	trunk.position = Vector3(0.0, 0.58, 0.0)
	trunk.material_override = _make_mat(Color(0.42, 0.28, 0.18, 1.0))
	pivot.add_child(trunk)

	var canopy := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.72
	sph.height = 1.38
	canopy.mesh = sph
	canopy.position = Vector3(0.0, 1.58, 0.0)
	canopy.material_override = _make_mat(Color(0.24, 0.62, 0.36, 1.0))
	pivot.add_child(canopy)


func _create_walker(parent: Node3D, x_pos: float, seed_idx: int) -> void:
	var walker := Node3D.new()
	walker.position = Vector3(x_pos, 0.06, float((seed_idx % 3) - 1) * 2.5)
	parent.add_child(walker)

	var walk_speed: float = randf_range(1.15, 1.75)
	var ped_path: String = CC0_PEDESTRIANS[posmod(seed_idx, CC0_PEDESTRIANS.size())]
	var ped_model: Node3D = ModelLibrary.instantiate_glb(ped_path)
	if ped_model != null:
		ped_model.scale = Vector3.ONE * 1.85
		walker.add_child(ped_model)
		ModelLibrary.play_character_anim(ped_model, "walk", walk_speed * 0.95, true)
	else:
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.19
		cap.height = 0.85
		body.mesh = cap
		body.position = Vector3(0.0, 0.45, 0.0)
		var coat_col := Color(0.90, 0.42, 0.30, 1.0) if seed_idx % 2 == 0 else Color(0.30, 0.64, 0.88, 1.0)
		body.material_override = _make_mat(coat_col)
		walker.add_child(body)

		var head := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.17
		sph.height = 0.34
		head.mesh = sph
		head.position = Vector3(0.0, 1.02, 0.0)
		head.material_override = _make_mat(Color(0.95, 0.80, 0.68, 1.0))
		walker.add_child(head)

	var dir: float = 1.0 if seed_idx % 2 == 0 else -1.0
	walker.rotation.y = 0.0 if dir > 0.0 else PI
	_walkers.append({
		"node": walker,
		"dir": dir,
		"speed": walk_speed,
		"phase": randf() * TAU,
	})


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	_add_box_mat(parent, pos, size, _make_mat(color))


func _add_box_mat(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _make_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	return mat
