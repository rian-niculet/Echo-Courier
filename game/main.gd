class_name Main
extends Node3D
## Core 3D endless street orchestrator for Echo Courier.
## Integrates SaveManager (tamper-resistant save), AdManager (safe rewarded/interstitials),
## IAPManager, MetaShopUI, wall collision penalties, and active Echo/Traffic gameplay.

const EchoGhostScene: PackedScene = preload("res://game/echo/echo_ghost_3d.tscn")
const EchoGlitchScene: PackedScene = preload("res://game/echo/echo_glitch_3d.tscn")
const TrafficCarScene: PackedScene = preload("res://game/objects/traffic_car_3d.tscn")
const PowerUpScene: PackedScene = preload("res://game/objects/power_up_3d.tscn")
const CoinOrbScene: PackedScene = preload("res://game/objects/coin_orb_3d.tscn")
const FloatingTextScene: PackedScene = preload("res://game/ui/floating_text_3d.tscn")
const StuntRampScript = preload("res://game/objects/stunt_ramp_3d.gd")
const SpeedPadScript = preload("res://game/objects/speed_pad_3d.gd")
const ConeClusterScript = preload("res://game/objects/cone_cluster_3d.gd")
const PlayGamesScript = preload("res://core/play_games_manager.gd")
const MusicSynthScript = preload("res://core/music_synth.gd")
const CAM_OFFSET_PORTRAIT: Vector3 = Vector3(0.0, 8.2, 10.5)
const CAM_OFFSET_LANDSCAPE: Vector3 = Vector3(0.0, 6.4, 8.8)
const CUTSCENE_DURATION: float = 2.75

var _recorded_runs: Array[EchoRecording] = []
var _settings: Dictionary = {}

var _active_challenge: GameConfig.ChallengeMode = GameConfig.ChallengeMode.NONE
var _running: bool = false
var _paused: bool = false
var _dying_in_progress: bool = false
var _in_menu: bool = true
var _in_cutscene: bool = false
var _cutscene_timer: float = 0.0
var _menu_scroll_z: float = 0.0
var _is_landscape: bool = false

var _time_left: float = GameConfig.INITIAL_TIME
var _score: int = 0
var _combo: int = 0
var _combo_timer: float = 0.0
var _run_coins: int = 0
var _coins_banked_this_run: int = 0
var _deliveries: int = 0
var _near_misses: int = 0
var _logged_deliveries: int = 0
var _logged_near_misses: int = 0
var _revived_this_run: bool = false
var _run_counted_today: bool = false

var _emp_timer: float = 0.0
var _fever_timer: float = 0.0
var _powerup_spawn_timer: float = 4.0
var _coin_line_timer: float = 3.2
var _shortcut_timer: float = 8.5
var _green_wave_timer: float = 19.0
var _active_district: int = 0
var _ramp_spawn_timer: float = 6.5
var _speed_pad_timer: float = 5.2
var _cone_spawn_timer: float = 7.4
var _bell_cooldown: float = 0.0
var _vip_delivery_timer: float = 0.0
var _carrying_vip_order: bool = false
var _consecutive_vip: int = 0
var _run_vip_deliveries: int = 0
var _run_stunts: int = 0
var _run_max_streak: int = 0
var _run_start_z: float = 0.0
var _pickup_counter: int = 0
var _run_elapsed: float = 0.0
var _speed_mult: float = GameConfig.RUN_START_SPEED_MULT
var _speed_tier: int = 0
var _car_spawn_timer: float = 0.8
var _last_car_lane: int = -1
var _shake_amount: float = 0.0
var _hitstop_active: bool = false
var _music: Node
var _play_games: Node
var _rate_popup: Control

@onready var _street: EndlessStreet3D = $EndlessStreet3D
@onready var _player: Player3D = $Player3D
@onready var _pickup_zone: PickupZone3D = $PickupZone3D
@onready var _dropoff_zone: DropoffZone3D = $DropoffZone3D
@onready var _traffic_root: Node3D = $Traffic
@onready var _echoes_root: Node3D = $Echoes
@onready var _objects_root: Node3D = $Objects
@onready var _camera: Camera3D = $Camera3D
@onready var _hud: HUD = $HUD
@onready var _start_menu: StartMenu = $StartMenu
@onready var _game_over_popup: GameOverPopup = $GameOverPopup
@onready var _shop_ui: MetaShopUI = $MetaShopUI
@onready var _settings_ui: SettingsUI = $SettingsUI
@onready var _consent_popup: ConsentPopup = $ConsentPopup
@onready var _sfx: SfxSynth = $SfxSynth


func _ready() -> void:
	UITheme.apply_arcade_fonts([_hud, _start_menu, _game_over_popup, _shop_ui, _settings_ui, _consent_popup])
	_music = MusicSynthScript.new()
	add_child(_music)
	_play_games = PlayGamesScript.new()
	add_child(_play_games)
	_play_games.connect("status_message", func(msg: String) -> void:
		if _running:
			_spawn_floating_text(msg, Color(0.75, 0.94, 1.0, 1.0), _player.global_position + Vector3(0.0, 2.8, -3.0), 40)
	)

	_pickup_zone.picked_up.connect(_on_pickup_collected)
	_dropoff_zone.delivered.connect(_on_dropoff_delivered)
	_player.dashed.connect(func() -> void:
		_sfx.play("dash", 0.06, -8.0)
		_haptic(18)
		if _running and _player.try_trigger_super_flip():
			_run_stunts += 1
			_time_left = minf(GameConfig.MAX_TIME_CAP, _time_left + 1.5)
			_score += 250 * maxi(1, _combo)
			_sfx.play("vip_delivery", 0.04, -3.0)
			_trigger_hitstop(0.045)
			_spawn_burst_particles(_player.global_position + Vector3(0.0, 1.8, 0.0), Color(1.0, 0.84, 0.24, 1.0), 22)
			_spawn_floating_text("SUPER FLIP! +1.5s", Color(1.0, 0.86, 0.28, 1.0), _player.global_position + Vector3(0.0, 2.7, -1.0), 62)
		if _running and SaveManager.get_equipped_gadget_id() == "sonic_horn":
			var hit_any: bool = false
			for e: Node in _echoes_root.get_children():
				if e is EchoGhost3D and not (e as EchoGhost3D).is_stunned():
					if _player.global_position.distance_to((e as EchoGhost3D).global_position) <= 7.5:
						(e as EchoGhost3D).stun(1.6)
						hit_any = true
			if hit_any:
				_sfx.play("bell", 0.08, -3.0)
				_spawn_floating_text("SONIC HORN!", Color(0.32, 0.96, 1.0, 1.0), _player.global_position + Vector3(0.0, 2.4, -1.5), 52)
	)
	_player.wall_hit.connect(_on_wall_hit)
	_hud.joystick_moved.connect(func(dir: Vector2) -> void: _player.joystick_vector = dir)
	_hud.dash_requested.connect(_player.request_dash)
	_hud.skip_cutscene_requested.connect(_finish_cutscene)
	_hud.pause_toggled.connect(_toggle_pause)
	_hud.pause_restart_requested.connect(func() -> void:
		_set_paused(false)
		start_run(_active_challenge, false)
	)
	_hud.pause_menu_requested.connect(func() -> void:
		_set_paused(false)
		_open_start_menu()
	)

	_start_menu.start_standard_requested.connect(func() -> void: start_run(GameConfig.ChallengeMode.NONE, true))
	_start_menu.challenge_requested.connect(func(mode: GameConfig.ChallengeMode) -> void: start_run(mode, true))
	_start_menu.shop_requested.connect(func() -> void: _shop_ui.open_shop("upgrades"))
	_start_menu.settings_requested.connect(_on_open_settings)
	_start_menu.ui_click_requested.connect(func() -> void: _sfx.play("ui_click", 0.04, -8.0))

	_shop_ui.closed.connect(_refresh_menu_if_open)
	_shop_ui.coin_sfx_requested.connect(func() -> void: _sfx.play("ui_buy", 0.04, -6.0))
	_shop_ui.crate_tick_sfx_requested.connect(func() -> void: _sfx.play("case_tick", 0.06, -8.0))
	_shop_ui.crate_win_sfx_requested.connect(func() -> void: _sfx.play("case_win", 0.02, -4.0))

	_settings_ui.settings_changed.connect(_on_settings_changed)
	_settings_ui.clear_echoes_requested.connect(_on_clear_echoes)
	_settings_ui.privacy_popup_requested.connect(func() -> void: _consent_popup.open_consent())
	_consent_popup.consent_finished.connect(func(_p: bool) -> void: _settings_ui.refresh_privacy_label())

	_game_over_popup.retry_requested.connect(func() -> void: start_run(_active_challenge, false))
	_game_over_popup.clear_echoes_requested.connect(_on_clear_echoes)
	_game_over_popup.menu_requested.connect(_open_start_menu)
	_game_over_popup.revive_ad_requested.connect(func() -> void: AdManager.show_rewarded("revive"))
	_game_over_popup.double_coins_ad_requested.connect(func() -> void: AdManager.show_rewarded("double_coins"))

	AdManager.rewarded_completed.connect(_on_rewarded_completed)
	_street.weather_changed.connect(_on_weather_changed)
	get_viewport().size_changed.connect(_update_responsive_camera)
	_update_responsive_camera()

	_settings = SaveManager.get_settings()
	_apply_settings()
	_open_start_menu()
	if AdManager.needs_consent_prompt():
		_consent_popup.open_consent()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F9:
			var win_sz: Vector2i = DisplayServer.window_get_size()
			if win_sz.y >= win_sz.x:
				DisplayServer.window_set_size(Vector2i(960, 540))
			else:
				DisplayServer.window_set_size(Vector2i(540, 960))
		elif _in_cutscene and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			_finish_cutscene()
		elif (_running or _paused) and not _in_menu and not _dying_in_progress and key.keycode in [KEY_ESCAPE, KEY_P]:
			_toggle_pause()
			get_viewport().set_input_as_handled()


func _update_responsive_camera() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_is_landscape = vp.x > vp.y
	if _is_landscape:
		_camera.keep_aspect = Camera3D.KEEP_HEIGHT
		_camera.fov = 56.0
	else:
		_camera.keep_aspect = Camera3D.KEEP_WIDTH
		_camera.fov = 62.0


func _get_cam_offset() -> Vector3:
	return CAM_OFFSET_LANDSCAPE if _is_landscape else CAM_OFFSET_PORTRAIT


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AdManager.set_run_active(false)


func _refresh_menu_if_open() -> void:
	if _in_menu:
		_sync_menu_showcase_cyclist()
		_start_menu.show_menu(
			SaveManager.get_best_score(GameConfig.ChallengeMode.NONE),
			SaveManager.get_best_deliveries(),
			SaveManager.get_coins(),
			SaveManager.get_challenge_bests()
		)


func _sync_menu_showcase_cyclist() -> void:
	var skin: SkinData = SaveManager.get_equipped_skin()
	var trail_info: Dictionary = SaveManager.get_equipped_trail()
	var trail_col: Color = skin.trail_color if str(trail_info.get("id", "classic")) == "classic" else (trail_info.get("color", skin.trail_color) as Color)
	var is_rainbow: bool = bool(trail_info.get("rainbow", false))
	var helmet_info: Dictionary = SaveManager.get_equipped_helmet()
	var hid: String = str(helmet_info.get("id", "classic"))
	var helmet_col: Color = skin.helmet_color if hid == "classic" else (helmet_info.get("color", skin.helmet_color) as Color)
	var helmet_acc: Color = skin.body_color if hid == "classic" else (helmet_info.get("accent", skin.body_color) as Color)
	_player.start_new_run(Vector3(1.6, 0.0, _menu_scroll_z - 3.2), skin.skin_id, skin.body_color, trail_col, is_rainbow, hid, helmet_col, helmet_acc)
	_player.is_active = false
	_player.visible = true


func _open_start_menu() -> void:
	_running = false
	_in_cutscene = false
	_in_menu = true
	_set_paused(false)
	AdManager.set_run_active(false)
	_menu_scroll_z = 0.0
	Engine.time_scale = 1.0
	_street.reset_chunks(0.0)
	var cam_off: Vector3 = _get_cam_offset()
	_camera.position = cam_off
	_camera.look_at(Vector3(0.0, 0.8, -7.5), Vector3.UP)
	_camera.h_offset = 0.0
	_camera.v_offset = 0.0
	_pickup_zone.set_zone_active(false)
	_dropoff_zone.set_zone_active(false)
	_clear_children(_traffic_root)
	_clear_children(_echoes_root)
	_clear_children(_objects_root)
	_game_over_popup.hide_popup()
	_hud.set_cutscene_mode(false)
	_hud.set_controls_enabled(false)
	_hud.set_hud_visible(false)
	_refresh_menu_if_open()


func start_run(mode: GameConfig.ChallengeMode = GameConfig.ChallengeMode.NONE, play_cutscene: bool = true) -> void:
	Engine.time_scale = 1.0
	_active_challenge = mode
	_in_menu = false
	_hitstop_active = false
	_shake_amount = 0.0
	AdManager.set_run_active(true)

	_clear_children(_traffic_root)
	_clear_children(_echoes_root)
	_clear_children(_objects_root)
	_street.reset_chunks(0.0)

	var cam_off: Vector3 = _get_cam_offset()
	_camera.position = cam_off
	_camera.look_at(Vector3(0.0, 0.8, -7.5), Vector3.UP)
	_camera.h_offset = 0.0
	_camera.v_offset = 0.0

	_time_left = _get_initial_time_for_mode(mode)
	_score = 0
	_combo = 0
	_combo_timer = 0.0
	_run_coins = 0
	_coins_banked_this_run = 0
	_deliveries = 0
	_near_misses = 0
	_logged_deliveries = 0
	_logged_near_misses = 0
	_revived_this_run = false
	_run_counted_today = false
	_dying_in_progress = false
	_set_paused(false)
	_emp_timer = 0.0
	_fever_timer = 0.0
	_powerup_spawn_timer = 4.0
	_coin_line_timer = 2.8
	_shortcut_timer = 8.0
	_green_wave_timer = 18.0
	_active_district = 0
	_street.set_district(0)
	_ramp_spawn_timer = 6.0
	_speed_pad_timer = 4.6
	_cone_spawn_timer = 7.0
	_bell_cooldown = 0.0
	_vip_delivery_timer = 0.0
	_carrying_vip_order = false
	_consecutive_vip = 0
	_run_vip_deliveries = 0
	_run_stunts = 0
	_run_max_streak = 0
	_run_start_z = 0.0
	_pickup_counter = 0
	_run_elapsed = 0.0
	_speed_mult = GameConfig.RUN_START_SPEED_MULT
	_speed_tier = 0
	_player.speed_multiplier = _speed_mult
	_car_spawn_timer = 0.7
	_last_car_lane = -1

	_start_menu.hide_menu()
	_game_over_popup.hide_popup()
	_hud.set_hud_visible(true)

	var dash_allowed: bool = mode != GameConfig.ChallengeMode.NO_DASH_RUSH
	var base_cd_mult: float = 0.65 if mode == GameConfig.ChallengeMode.ONE_HIT_BLITZ else 1.0
	_player.dash_enabled = dash_allowed
	_player.dash_cooldown_multiplier = base_cd_mult * SaveManager.get_dash_cooldown_bonus_mult()
	_hud.set_dash_enabled(dash_allowed)

	var skin: SkinData = SaveManager.get_equipped_skin()
	var trail_info: Dictionary = SaveManager.get_equipped_trail()
	var trail_col: Color = skin.trail_color if str(trail_info.get("id", "classic")) == "classic" else (trail_info.get("color", skin.trail_color) as Color)
	var is_rainbow: bool = bool(trail_info.get("rainbow", false))
	var helmet_info: Dictionary = SaveManager.get_equipped_helmet()
	var hid: String = str(helmet_info.get("id", "classic"))
	var helmet_col: Color = skin.helmet_color if hid == "classic" else (helmet_info.get("color", skin.helmet_color) as Color)
	var helmet_acc: Color = skin.body_color if hid == "classic" else (helmet_info.get("accent", skin.body_color) as Color)
	_player.visible = true

	if play_cutscene:
		_running = false
		_in_cutscene = true
		_cutscene_timer = 0.0
		_hud.set_controls_enabled(false)
		_hud.set_cutscene_mode(true, _get_mode_title(mode), "%s — Ready to ride!" % skin.display_name)
		_player.prepare_cutscene(Vector3(1.3, 0.0, 0.0), skin.skin_id, skin.body_color, trail_col, is_rainbow, hid, helmet_col, helmet_acc)
		_pickup_zone.set_zone_active(false)
		_dropoff_zone.set_zone_active(false)
		_sfx.play("pickup", 0.02, -6.0)
	else:
		_in_cutscene = false
		_hud.set_cutscene_mode(false)
		_hud.set_controls_enabled(true)
		_player.start_new_run(Vector3(1.3, 0.0, 0.0), skin.skin_id, skin.body_color, trail_col, is_rainbow, hid, helmet_col, helmet_acc)
		_begin_active_gameplay()


func _begin_active_gameplay() -> void:
	_run_start_z = _player.global_position.z
	_spawn_echoes_for_mode(_active_challenge)
	_spawn_initial_traffic()
	_activate_next_pickup()
	_dropoff_zone.set_zone_active(false)
	var eq_g: String = SaveManager.get_equipped_gadget_id()
	if eq_g == "shield":
		_player.set_shield_active(true)
	elif eq_g == "mini_magnet":
		_player.apply_magnet(6.0)
	_running = true
	_hud.show_swipe_hint_once()
	_sync_hud()


func _finish_cutscene() -> void:
	if not _in_cutscene:
		return
	_in_cutscene = false
	_hud.set_cutscene_mode(false)
	_hud.set_controls_enabled(true)
	_player.activate_from_cutscene()
	_begin_active_gameplay()
	_sfx.play("powerup", 0.04, -7.0)
	_spawn_floating_text("GO! DELIVER!", Color(0.28, 0.96, 1.0, 1.0), _player.global_position + Vector3(0.0, 2.1, -2.0), 64)


func _process(delta: float) -> void:
	if _in_menu:
		var cam_off: Vector3 = _get_cam_offset()
		_menu_scroll_z -= 7.2 * delta
		_street.update_scroll(_menu_scroll_z, delta)
		_player.set_night_factor(_street.get_night_factor())
		var menu_t: float = Time.get_ticks_msec() * 0.001
		var showcase_x: float = 1.5 + sin(menu_t * 1.15) * 1.35
		_player.step_menu_showcase(delta, showcase_x, _menu_scroll_z - 3.2, 7.2)
		_camera.position = Vector3(showcase_x * 0.25, cam_off.y * 0.86, _menu_scroll_z + cam_off.z * 0.88)
		_camera.look_at(Vector3(showcase_x * 0.5, 0.9, _menu_scroll_z - 7.0), Vector3.UP)
		return

	if _in_cutscene:
		_cutscene_timer += delta
		var frac: float = clampf(_cutscene_timer / CUTSCENE_DURATION, 0.0, 1.0)
		var beat: int = _player.step_cutscene(delta, frac)
		_street.update_scroll(_player.global_position.z, delta)
		_player.set_night_factor(_street.get_night_factor())

		if beat == 1:
			_sfx.play("pickup", 0.03, -6.0)
			_hud.set_cutscene_mode(true, _get_mode_title(_active_challenge), "Hopping onto the saddle...")
		elif beat == 2:
			_sfx.play("stunt_jump", 0.03, -5.0)
			_spawn_burst_particles(_player.global_position + Vector3(0.0, 0.25, 0.4), Color(1.0, 0.82, 0.30, 1.0), 16)
			_hud.set_cutscene_mode(true, _get_mode_title(_active_challenge), "Wheelie launch — FULL THROTTLE!")
			_hud.set_screen_fx(true, false)

		# 3-Stage Cinematic Camera: close front-left hero shot -> mount track -> chase sweep
		var cam_off: Vector3 = _get_cam_offset()
		var p: Vector3 = _player.global_position
		var orbit_t: float = smoothstep(0.18, 1.0, frac)
		var arc_angle: float = lerpf(-0.74 * PI, 0.0, orbit_t)
		var radius: float = lerpf(3.55, cam_off.z, smoothstep(0.12, 1.0, frac))
		var cam_h: float = lerpf(1.48, cam_off.y, smoothstep(0.22, 1.0, frac))
		var cam_pos := Vector3(
			p.x + sin(arc_angle) * radius * 0.82,
			cam_h,
			p.z + cos(arc_angle) * radius
		)
		_camera.position = cam_pos
		var look_z: float = lerpf(p.z - 0.15, p.z - 7.5, smoothstep(0.45, 1.0, frac))
		var look_y: float = lerpf(1.06, 0.8, orbit_t)
		_camera.look_at(Vector3(lerpf(p.x - 0.2, p.x * 0.65, orbit_t), look_y, look_z), Vector3.UP)
		var base_fov: float = 56.0 if _is_landscape else 62.0
		_camera.fov = lerpf(base_fov - 5.0, base_fov + 6.0, smoothstep(0.55, 0.92, frac))

		if _cutscene_timer >= CUTSCENE_DURATION:
			_finish_cutscene()
		return

	_update_camera(delta)
	if _music != null:
		_music.call("set_intensity", _running and not _paused, _running and (_time_left <= 5.5 or _player.has_overdrive() or _fever_timer > 0.0))

	if not _running or _paused:
		return

	var pz: float = _player.global_position.z
	_update_run_speed(delta)
	_hud.set_joystick_keyboard_preview(Vector2(Input.get_axis("move_left", "move_right"), 0.0))
	_street.set_fever_glow(_fever_timer > 0.0)
	_street.update_scroll(pz, delta)
	_player.set_night_factor(_street.get_night_factor())
	_update_traffic(delta, pz)
	_check_missed_objectives(pz)
	_cleanup_passed_objects(pz)

	_bell_cooldown = maxf(0.0, _bell_cooldown - delta)
	if _bell_cooldown <= 0.0:
		for e: Node in _echoes_root.get_children():
			if e is Node3D and not (e as EchoGhost3D).is_stunned():
				var d: float = _player.global_position.distance_to((e as Node3D).global_position)
				if d < 6.2 and d > 2.2:
					_bell_cooldown = 2.6
					_sfx.play("bell", 0.04, -7.0)
					break

	var prev_sec: int = int(ceil(_time_left))
	_time_left = maxf(0.0, _time_left - delta)
	var new_sec: int = int(ceil(_time_left))
	if _time_left > 0.0 and _time_left <= 5.0 and new_sec < prev_sec:
		_sfx.play("tick", 0.01, -9.0)

	if _combo > 0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo = 0

	_emp_timer = maxf(0.0, _emp_timer - delta)
	_fever_timer = maxf(0.0, _fever_timer - delta)
	if _carrying_vip_order and _vip_delivery_timer > 0.0:
		_vip_delivery_timer = maxf(0.0, _vip_delivery_timer - delta)

	_powerup_spawn_timer -= delta
	if _powerup_spawn_timer <= 0.0:
		_powerup_spawn_timer = GameConfig.POWERUP_SPAWN_INTERVAL
		_try_spawn_powerup()

	_coin_line_timer -= delta
	if _coin_line_timer <= 0.0:
		_coin_line_timer = randf_range(4.6, 6.4)
		_spawn_street_coin_line(pz)

	_ramp_spawn_timer -= delta
	if _ramp_spawn_timer <= 0.0:
		_ramp_spawn_timer = randf_range(7.5, 10.5)
		_spawn_stunt_ramp(pz)

	_speed_pad_timer -= delta
	if _speed_pad_timer <= 0.0:
		_speed_pad_timer = randf_range(5.8, 8.2)
		_spawn_speed_pad(pz)

	_cone_spawn_timer -= delta
	if _cone_spawn_timer <= 0.0:
		_cone_spawn_timer = randf_range(7.2, 10.8)
		_spawn_cone_cluster(pz)

	_shortcut_timer -= delta
	if _shortcut_timer <= 0.0:
		_shortcut_timer = randf_range(10.0, 14.0)
		_spawn_sidewalk_shortcut(pz)

	_green_wave_timer -= delta
	if _green_wave_timer <= 0.0:
		_green_wave_timer = randf_range(22.0, 28.0)
		_trigger_green_wave(pz)

	var dist_now: float = absf(pz - _run_start_z)
	var desired_district: int = 0 if dist_now < 350.0 else (1 if dist_now < 700.0 else 2)
	if desired_district != _active_district:
		_active_district = desired_district
		_street.set_district(_active_district)
		var d_name: String = "DOWNTOWN CORE" if _active_district == 1 else "METRO EXPRESS"
		_sfx.play("powerup", 0.02, -5.0)
		_spawn_floating_text("ENTERING %s!" % d_name, Color(0.98, 0.86, 0.32, 1.0), _player.global_position + Vector3(0.0, 2.8, -4.0), 56)

	_sync_hud()

	if _time_left <= 0.0:
		_end_run("TIME'S UP!")


func _update_run_speed(delta: float) -> void:
	_run_elapsed += delta
	# Smooth launch from a relaxed start up to cruising pace, then ramp with deliveries & survival time
	var launch_t: float = clampf(_run_elapsed / GameConfig.RUN_LAUNCH_RAMP_TIME, 0.0, 1.0)
	var launch_mult: float = lerpf(GameConfig.RUN_START_SPEED_MULT, GameConfig.RUN_BASE_SPEED_MULT, smoothstep(0.0, 1.0, launch_t))
	var progress_bonus: float = float(_deliveries) * GameConfig.RUN_SPEED_PER_DELIVERY + _run_elapsed * GameConfig.RUN_SPEED_PER_SECOND
	var target: float = minf(GameConfig.RUN_MAX_SPEED_MULT * SaveManager.get_top_speed_bonus_mult(), (launch_mult + progress_bonus) * SaveManager.get_top_speed_bonus_mult())
	_speed_mult = move_toward(_speed_mult, target, 0.12 * delta)
	_player.speed_multiplier = _speed_mult

	var tier: int = int(floor((_speed_mult - GameConfig.RUN_BASE_SPEED_MULT) / GameConfig.RUN_SPEED_TIER_STEP))
	if tier > _speed_tier and tier > 0:
		_speed_tier = tier
		_sfx.play("powerup", 0.03, -9.0)
		_spawn_floating_text("SPEED UP! x%.1f" % _speed_mult, Color(0.55, 0.92, 1.0, 1.0), _player.global_position + Vector3(0.0, 2.4, -4.0), 50)


func _get_echo_reward_mult() -> float:
	return 1.0 + float(_echoes_root.get_child_count()) * 0.20


func _sync_hud() -> void:
	var echo_count: int = _echoes_root.get_child_count()
	_hud.update_stats(
		_time_left,
		_score,
		_combo,
		_run_coins,
		echo_count,
		GameConfig.MAX_ACTIVE_ECHOES,
		_player.carrying_package,
		_vip_delivery_timer if _carrying_vip_order else 0.0,
		_get_echo_reward_mult()
	)
	_hud.update_dash_cooldown(_player.get_dash_cooldown_ratio())
	_hud.update_buffs(_emp_timer, _player.overdrive_timer, _player.magnet_timer, _player.emp_jam_timer, _fever_timer)
	_hud.set_screen_fx(
		_running and (_player.is_dashing() or _player.has_overdrive() or _player.is_airborne() or _fever_timer > 0.0),
		_running and _time_left > 0.0 and _time_left <= 6.0
	)
	var echo_dots: Array = []
	for e: Node in _echoes_root.get_children():
		if e is EchoGhost3D:
			var eg := e as EchoGhost3D
			echo_dots.append(Vector2(eg.global_position.x, 1.0 if eg.is_boss else 0.0))
	var has_target: bool = _dropoff_zone.is_zone_active or _pickup_zone.is_zone_active
	var target_gold: bool = _dropoff_zone.is_zone_active
	var target_x: float = _dropoff_zone.global_position.x if target_gold else _pickup_zone.global_position.x
	_hud.update_radar(_player.global_position.x, target_x, has_target, target_gold, echo_dots)


func _spawn_initial_traffic() -> void:
	var pz: float = _player.global_position.z
	for i: int in range(4):
		var lane: int = i % 4
		_spawn_car_in_lane(lane, pz - 28.0 - float(i) * 11.0)


func _update_traffic(delta: float, focus_z: float) -> void:
	for c: Node in _traffic_root.get_children():
		if c is TrafficCar3D:
			(c as TrafficCar3D).update_car(delta, focus_z)

	_car_spawn_timer -= delta
	if _car_spawn_timer <= 0.0:
		_car_spawn_timer = randf_range(0.95, GameConfig.CAR_SPAWN_INTERVAL)
		var lane: int = randi() % 4
		if lane == _last_car_lane:
			lane = (lane + 1 + (randi() % 2)) % 4
		_last_car_lane = lane
		var ahead_dist: float = -58.0 if lane < 2 else -48.0
		_spawn_car_in_lane(lane, focus_z + ahead_dist)


func _spawn_car_in_lane(lane_idx: int, spawn_z: float) -> void:
	var lanes: Array[float] = [
		GameConfig.LANE_X_ONCOMING_OUTER,
		GameConfig.LANE_X_ONCOMING_INNER,
		GameConfig.LANE_X_SAME_INNER,
		GameConfig.LANE_X_SAME_OUTER,
	]
	var lane_x: float = lanes[lane_idx % 4]
	var is_oncoming: bool = lane_idx < 2
	var dir_z: float = 1.0 if is_oncoming else -1.0
	var spd: float = GameConfig.CAR_ONCOMING_SPEED if is_oncoming else GameConfig.CAR_SAME_DIR_SPEED

	for c: Node in _traffic_root.get_children():
		if c is TrafficCar3D:
			var existing := c as TrafficCar3D
			if absf(existing.global_position.x - lane_x) < 0.8 and absf(existing.global_position.z - spawn_z) < 9.5:
				return

	var car: TrafficCar3D = TrafficCarScene.instantiate() as TrafficCar3D
	_traffic_root.add_child(car)
	car.setup(Vector3(lane_x, 0.0, spawn_z), dir_z, spd)
	if _emp_timer > 0.0:
		car.stun(_emp_timer)
	car.hit_player.connect(_on_hazard_hit_player)
	car.near_miss_triggered.connect(_on_hazard_near_miss)


func _spawn_echoes_for_mode(mode: GameConfig.ChallengeMode) -> void:
	var to_spawn: Array[EchoRecording] = _recorded_runs.duplicate()

	var min_echoes: int = 0
	match mode:
		GameConfig.ChallengeMode.ECHO_STORM:
			min_echoes = 4
		GameConfig.ChallengeMode.ONE_HIT_BLITZ, GameConfig.ChallengeMode.NO_DASH_RUSH:
			min_echoes = 2

	if to_spawn.size() < min_echoes:
		var patrols: Array[EchoRecording] = _build_synthetic_runners()
		var idx: int = 0
		while to_spawn.size() < min_echoes and idx < patrols.size():
			to_spawn.append(patrols[idx])
			idx += 1

	for i: int in range(mini(to_spawn.size(), GameConfig.MAX_ACTIVE_ECHOES)):
		var ghost: EchoGhost3D = EchoGhostScene.instantiate() as EchoGhost3D
		_echoes_root.add_child(ghost)
		ghost.setup(to_spawn[i], i, _player)
		ghost.hit_player.connect(_on_hazard_hit_player)
		ghost.near_miss_triggered.connect(_on_hazard_near_miss)
		ghost.dash_wake_spawned.connect(_on_echo_dash_wake)


func _on_echo_dash_wake(world_pos: Vector3) -> void:
	if not _running:
		return
	var glitch: EchoGlitch3D = EchoGlitchScene.instantiate() as EchoGlitch3D
	_objects_root.add_child(glitch)
	glitch.setup(world_pos)
	glitch.hit_player.connect(_on_hazard_hit_player)
	glitch.near_miss_triggered.connect(_on_hazard_near_miss)


func _build_synthetic_runners() -> Array[EchoRecording]:
	return [
		EchoRecording.create_synthetic_runner(-2.2, 2.8, 1.4, 11.0, 26.0, Color(1.0, 0.34, 0.62, 1.0)),
		EchoRecording.create_synthetic_runner(2.2, 2.8, 1.7, 11.4, 26.0, Color(0.75, 0.42, 1.0, 1.0)),
		EchoRecording.create_synthetic_runner(0.0, 4.8, 1.1, 10.8, 26.0, Color(1.0, 0.56, 0.24, 1.0)),
		EchoRecording.create_synthetic_runner(-4.2, 1.8, 2.1, 11.6, 26.0, Color(0.32, 0.96, 0.72, 1.0)),
	]


func _pick_sidewalk_or_curb_x(prefer_opposite_of: float = 0.0) -> float:
	var side: float = -1.0 if randf() < 0.5 else 1.0
	if absf(prefer_opposite_of) > 1.0:
		side = -signf(prefer_opposite_of) if randf() < 0.75 else signf(prefer_opposite_of)
	return side * randf_range(4.8, 5.7)


func _activate_next_pickup() -> void:
	_pickup_counter += 1
	var is_vip: bool = (_pickup_counter >= 2 and (_pickup_counter % 3 == 0 or randf() < 0.25))
	var x: float = _pick_sidewalk_or_curb_x(_player.global_position.x)
	var z: float = _player.global_position.z - randf_range(20.0, 27.0)
	var pos := Vector3(x, 0.0, z)
	_pickup_zone.set_zone_active(true, pos, is_vip)
	_player.set_objective_target(pos, false, true)


func _check_missed_objectives(pz: float) -> void:
	if _pickup_zone.is_zone_active and _pickup_zone.global_position.z > pz + 7.5:
		_activate_next_pickup()
	elif _dropoff_zone.is_zone_active and _dropoff_zone.global_position.z > pz + 7.5:
		var x: float = _pick_sidewalk_or_curb_x(_player.global_position.x)
		var pos := Vector3(x, 0.0, pz - randf_range(22.0, 28.0))
		_dropoff_zone.set_zone_active(true, pos)
		_player.set_objective_target(pos, true, true)


func _cleanup_passed_objects(pz: float) -> void:
	for obj: Node in _objects_root.get_children():
		if obj is Node3D and not (obj is FloatingText3D):
			if (obj as Node3D).global_position.z > pz + 10.0:
				obj.queue_free()


func _on_pickup_collected(zone: PickupZone3D) -> void:
	if not _running:
		return
	var pickup_pos: Vector3 = zone.global_position
	var was_vip: bool = zone.is_vip_order
	_pickup_zone.set_zone_active(false)
	_player.carrying_package = true
	_carrying_vip_order = was_vip
	_vip_delivery_timer = 8.0 if was_vip else 0.0

	var x: float = _pick_sidewalk_or_curb_x(pickup_pos.x)
	var z: float = _player.global_position.z - randf_range(24.0, 32.0)
	var drop_pos := Vector3(x, 0.0, z)
	_dropoff_zone.set_zone_active(true, drop_pos)
	_player.set_objective_target(drop_pos, true, true)

	_sfx.play("pickup")
	_haptic(20)
	_player.trigger_hop()
	if was_vip:
		_spawn_burst_particles(pickup_pos + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.56, 0.18, 1.0), 18)
		_spawn_floating_text("HOT VIP PARCEL! 2X!", Color(1.0, 0.60, 0.20, 1.0), pickup_pos + Vector3(0.0, 1.7, 0.0), 54)
	else:
		_spawn_burst_particles(pickup_pos + Vector3(0.0, 0.6, 0.0), Color(0.25, 0.94, 1.0, 1.0), 14)
		_spawn_floating_text("PACKAGE!", Color(0.25, 0.94, 1.0, 1.0), pickup_pos + Vector3(0.0, 1.6, 0.0), 50)


func _on_dropoff_delivered(zone: DropoffZone3D) -> void:
	if not _running or not _player.carrying_package:
		return
	var drop_pos: Vector3 = zone.global_position
	var vip_success: bool = _carrying_vip_order and _vip_delivery_timer > 0.0
	_carrying_vip_order = false
	_vip_delivery_timer = 0.0
	_dropoff_zone.set_zone_active(false)
	_player.carrying_package = false

	_deliveries += 1
	if _deliveries % 5 == 0:
		call_deferred("_spawn_boss_rival_echo")
	_combo = mini(_combo + 1, GameConfig.MAX_COMBO) if _combo_timer > 0.0 else 1
	_run_max_streak = maxi(_run_max_streak, _combo)
	_combo_timer = GameConfig.COMBO_WINDOW + SaveManager.get_combo_window_bonus()
	if vip_success:
		_run_vip_deliveries += 1
		_consecutive_vip += 1
	else:
		_consecutive_vip = 0

	var base_bonus: float = 4.5 if _active_challenge == GameConfig.ChallengeMode.NO_DASH_RUSH else GameConfig.DELIVERY_BONUS_TIME
	var bonus_time: float = base_bonus + SaveManager.get_delivery_time_bonus() + (1.5 if vip_success else 0.0)
	_time_left = minf(GameConfig.MAX_TIME_CAP, _time_left + bonus_time)

	var echo_mult: float = _get_echo_reward_mult()
	var fever_mult: float = 1.5 if _fever_timer > 0.0 else 1.0
	var score_mult: float = (1.5 if _active_challenge == GameConfig.ChallengeMode.ECHO_STORM else 1.0) * echo_mult * fever_mult
	var coin_mult: float = (2.0 if _active_challenge == GameConfig.ChallengeMode.ONE_HIT_BLITZ else (1.5 if _active_challenge == GameConfig.ChallengeMode.ECHO_STORM else 1.0)) * echo_mult * fever_mult
	if vip_success:
		score_mult *= 2.0 * SaveManager.get_vip_bonus_score_mult()
		coin_mult *= 2.0

	if (_combo >= 5 or _consecutive_vip >= 2) and _fever_timer <= 0.0:
		_fever_timer = 6.5
		_spawn_floating_text("SUNSET RUSH! 1.5X!", Color(1.0, 0.72, 0.22, 1.0), _player.global_position + Vector3(0.0, 2.5, -2.0), 62)
		_sfx.play("vip_delivery", 0.02, -3.0)

	var pts: int = int(round(float(GameConfig.BASE_DELIVERY_SCORE * _combo) * score_mult))
	var vip_extra_coins: int = SaveManager.get_vip_bonus_coins() if vip_success else 0
	var coins: int = int(round(float(GameConfig.BASE_DELIVERY_COINS + (1 if _combo >= 3 else 0) + vip_extra_coins) * coin_mult))
	_score += pts
	_run_coins += coins

	call_deferred("_spawn_coin_burst", drop_pos + Vector3(0.0, 0.0, -3.5), 4 if vip_success else 2)
	_sfx.play("vip_delivery" if vip_success else "dropoff")
	_haptic(34 if vip_success else 24)
	_player.trigger_hop()
	_add_shake(0.22 if vip_success else 0.16)
	_spawn_burst_particles(drop_pos + Vector3(0.0, 0.7, 0.0), Color(1.0, 0.56, 0.18, 1.0) if vip_success else Color(1.0, 0.84, 0.24, 1.0), 26 if vip_success else 22)

	var label_txt: String = ("VIP 2X! " if vip_success else "") + "+%.1fs  +%d" % [bonus_time, pts]
	if _combo >= 2:
		label_txt += " (x%d)" % _combo
	_spawn_floating_text(label_txt, Color(1.0, 0.64, 0.20, 1.0) if vip_success else Color(1.0, 0.84, 0.24, 1.0), drop_pos + Vector3(0.0, 1.8, 0.0), 60 if vip_success else 56)

	_activate_next_pickup()


func _on_wall_hit(hit_pos: Vector3) -> void:
	if not _running or _player.is_invulnerable():
		return

	_player.trigger_hit_invulnerability(GameConfig.WALL_HIT_INVULN_TIME)
	_player.trigger_wobble()
	_time_left = maxf(0.0, _time_left - GameConfig.WALL_HIT_PENALTY_TIME)
	_sfx.play("hit", 0.06, -5.0)
	_add_shake(0.28)
	_trigger_hitstop(0.035)
	_spawn_burst_particles(hit_pos + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.45, 0.28, 1.0), 14)
	_spawn_floating_text("WALL! -%.1fs" % GameConfig.WALL_HIT_PENALTY_TIME, Color(1.0, 0.45, 0.28, 1.0), hit_pos + Vector3(0.0, 1.9, 0.0), 56)

	if _time_left <= 0.0:
		_end_run("TIME'S UP!", true)


func _on_hazard_hit_player(_hazard: Node) -> void:
	if not _running or _player.is_invulnerable():
		return

	if _player.consume_shield():
		_sfx.play("speed_pad", 0.06, -4.0)
		_haptic(28)
		_add_shake(0.22)
		_spawn_burst_particles(_player.global_position + Vector3(0.0, 0.9, 0.0), Color(0.24, 0.92, 1.0, 1.0), 22)
		_spawn_floating_text("SHIELD BLOCKED!", Color(0.28, 0.94, 1.0, 1.0), _player.global_position + Vector3(0.0, 2.1, 0.0), 58)
		return

	_player.trigger_hit_invulnerability()
	_player.trigger_wobble()
	_combo = 0
	_combo_timer = 0.0
	_sfx.play("hit", 0.05, -3.0)
	_haptic(55)
	_add_shake(0.45)
	_trigger_hitstop(0.055)
	_spawn_burst_particles(_player.global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.30, 0.38, 1.0), 20)

	if _active_challenge == GameConfig.ChallengeMode.ONE_HIT_BLITZ:
		_time_left = 0.0
		_spawn_floating_text("INSTANT KO!", Color(1.0, 0.28, 0.36, 1.0), _player.global_position + Vector3(0.0, 2.0, 0.0), 66)
		_end_run("INSTANT KO!", true)
		return

	_time_left = maxf(0.0, _time_left - GameConfig.ECHO_HIT_PENALTY_TIME)
	_spawn_floating_text("-%.1fs HIT!" % GameConfig.ECHO_HIT_PENALTY_TIME, Color(1.0, 0.3, 0.38, 1.0), _player.global_position + Vector3(0.0, 2.0, 0.0), 62)

	if _time_left <= 0.0:
		_end_run("TIME'S UP!", true)


func _on_hazard_near_miss(hazard: Node, world_pos: Vector3) -> void:
	if not _running:
		return

	_near_misses += 1
	var mult: int = maxi(1, _combo)
	var echo_mult: float = _get_echo_reward_mult()
	var fever_mult: float = 1.5 if _fever_timer > 0.0 else 1.0
	var score_mult: float = (1.5 if _active_challenge == GameConfig.ChallengeMode.ECHO_STORM else 1.0) * echo_mult * fever_mult
	var coin_mult: float = (2.0 if _active_challenge == GameConfig.ChallengeMode.ONE_HIT_BLITZ else (1.5 if _active_challenge == GameConfig.ChallengeMode.NO_DASH_RUSH else 1.0)) * echo_mult * fever_mult

	var pts: int = int(round(float(GameConfig.NEAR_MISS_SCORE * mult) * score_mult))
	var base_nm_coins: int = GameConfig.NEAR_MISS_COINS + SaveManager.get_near_miss_coin_bonus()
	var bonus_coins: int = int(ceil(float(base_nm_coins) * coin_mult))
	_score += pts
	_run_coins += bonus_coins

	if hazard is EchoGhost3D and _player.is_dashing():
		var ghost := hazard as EchoGhost3D
		ghost.stun(2.4 if ghost.is_boss else 2.0)
		var stolen_orbs: int = int(ceil(float(ghost.pop_stolen_coins()) / float(GameConfig.COIN_ORB_VALUE)))
		if ghost.is_boss:
			_time_left = minf(GameConfig.MAX_TIME_CAP, _time_left + 3.0)
			_score += 350 * maxi(1, _combo)
			call_deferred("_spawn_coin_burst", _player.global_position + Vector3(0.0, 0.0, -4.5), 5 + stolen_orbs)
			_spawn_floating_text("BOSS DISRUPT! +3.0s!", Color(1.0, 0.86, 0.24, 1.0), world_pos + Vector3(0.0, 2.4, 0.0), 62)
			ghost.queue_free()
		else:
			call_deferred("_spawn_coin_burst", _player.global_position + Vector3(0.0, 0.0, -4.5), 2 + stolen_orbs)
			_spawn_floating_text("ECHO DISRUPT! +%d" % bonus_coins, Color(0.35, 0.96, 1.0, 1.0), world_pos + Vector3(0.0, 2.0, 0.0), 58)
	else:
		var graze_dist: float = world_pos.distance_to(_player.global_position)
		if graze_dist < 1.85 and not _hitstop_active:
			_score += 100
			_run_coins += 2
			call_deferred("_spawn_coin_burst", _player.global_position + Vector3(0.0, 0.0, -4.5), 2)
			_spawn_floating_text("INSANE GRAZE! +100", Color(1.0, 0.86, 0.24, 1.0), world_pos + Vector3(0.0, 2.2, 0.0), 62)
			_trigger_slowmo(0.14, 0.42)
		else:
			call_deferred("_spawn_coin_burst", _player.global_position + Vector3(0.0, 0.0, -4.5), 1)
			_spawn_floating_text("CLOSE CALL! +%d" % bonus_coins, Color(0.42, 1.0, 0.78, 1.0), world_pos + Vector3(0.0, 1.8, 0.0), 54)

	_sfx.play("near_miss", 0.06, -5.0)
	_haptic(15)
	_add_shake(0.1)
	_spawn_burst_particles(world_pos + Vector3(0.0, 0.7, 0.0), Color(0.24, 0.96, 0.68, 1.0), 12)


func _try_spawn_powerup() -> void:
	var active_count: int = 0
	for c: Node in _objects_root.get_children():
		if c is PowerUp3D:
			active_count += 1
	if active_count >= 2:
		return

	var lanes: Array[float] = [-3.4, -1.3, 1.3, 3.4]
	var pos := Vector3(lanes[randi() % lanes.size()], 0.0, _player.global_position.z - 28.0)
	var p: PowerUp3D = PowerUpScene.instantiate() as PowerUp3D
	_objects_root.add_child(p)
	var types: Array[GameConfig.PowerUpType] = [
		GameConfig.PowerUpType.EMP_FREEZE,
		GameConfig.PowerUpType.COIN_MAGNET,
	]
	if _active_challenge != GameConfig.ChallengeMode.NO_DASH_RUSH:
		types.append(GameConfig.PowerUpType.SPEED_OVERDRIVE)
	var chosen: GameConfig.PowerUpType = types[randi() % types.size()]
	p.setup(chosen, pos)
	p.collected.connect(_on_powerup_collected)
	p.collected_by_echo.connect(_on_powerup_collected_by_echo)


func _on_powerup_collected(power_up: PowerUp3D, p_type: GameConfig.PowerUpType) -> void:
	if not _running:
		return
	_sfx.play("powerup")
	var pos: Vector3 = power_up.global_position
	var dur_bonus: float = SaveManager.get_powerup_duration_bonus()
	match p_type:
		GameConfig.PowerUpType.EMP_FREEZE:
			_emp_timer = GameConfig.POWERUP_EMP_DURATION + dur_bonus
			for node: Node in _echoes_root.get_children():
				if node is EchoGhost3D:
					(node as EchoGhost3D).stun(_emp_timer)
			for c: Node in _traffic_root.get_children():
				if c is TrafficCar3D:
					(c as TrafficCar3D).stun(_emp_timer)
			_spawn_floating_text("EMP FREEZE!", Color(0.45, 0.88, 1.0, 1.0), pos + Vector3(0.0, 1.6, 0.0), 56)
		GameConfig.PowerUpType.SPEED_OVERDRIVE:
			_player.apply_overdrive(GameConfig.POWERUP_OVERDRIVE_DURATION + dur_bonus)
			_spawn_floating_text("OVERDRIVE!", Color(0.35, 1.0, 0.58, 1.0), pos + Vector3(0.0, 1.6, 0.0), 56)
		GameConfig.PowerUpType.COIN_MAGNET:
			_player.apply_magnet(GameConfig.POWERUP_MAGNET_DURATION + dur_bonus)
			_spawn_floating_text("COIN MAGNET!", Color(1.0, 0.85, 0.24, 1.0), pos + Vector3(0.0, 1.6, 0.0), 56)


func _on_powerup_collected_by_echo(power_up: PowerUp3D, p_type: GameConfig.PowerUpType, echo: EchoGhost3D) -> void:
	if not _running or not is_instance_valid(echo):
		return
	_sfx.play("hit", 0.08, -8.0)
	var pos: Vector3 = power_up.global_position
	match p_type:
		GameConfig.PowerUpType.EMP_FREEZE:
			_player.apply_emp_jam(2.5)
			call_deferred("_on_echo_dash_wake", pos)
			_spawn_burst_particles(pos + Vector3(0.0, 0.7, 0.0), Color(0.45, 0.88, 1.0, 1.0), 16)
			_spawn_floating_text("ECHO EMP! TURBO JAM!", Color(0.45, 0.88, 1.0, 1.0), pos + Vector3(0.0, 1.8, 0.0), 54)
		GameConfig.PowerUpType.SPEED_OVERDRIVE:
			echo.apply_overdrive(4.8)
			_spawn_burst_particles(pos + Vector3(0.0, 0.7, 0.0), Color(0.35, 1.0, 0.58, 1.0), 16)
			_spawn_floating_text("ECHO OVERDRIVE!", Color(0.35, 1.0, 0.58, 1.0), pos + Vector3(0.0, 1.8, 0.0), 54)
		GameConfig.PowerUpType.COIN_MAGNET:
			echo.apply_magnet(5.5)
			_spawn_burst_particles(pos + Vector3(0.0, 0.7, 0.0), Color(1.0, 0.85, 0.24, 1.0), 16)
			_spawn_floating_text("ECHO MAGNET!", Color(1.0, 0.85, 0.24, 1.0), pos + Vector3(0.0, 1.8, 0.0), 54)


func _spawn_street_coin_line(focus_z: float) -> void:
	if not _running:
		return
	var lanes: Array[float] = [-3.4, -1.3, 1.3, 3.4]
	var lx: float = lanes[randi() % lanes.size()]
	for i: int in range(4):
		var orb: CoinOrb3D = CoinOrbScene.instantiate() as CoinOrb3D
		_objects_root.add_child(orb)
		orb.setup(Vector3(lx, 0.0, focus_z - 27.0 - float(i) * 2.5), _player, GameConfig.COIN_ORB_VALUE)
		orb._vel = Vector3.ZERO
		orb.collected.connect(_on_coin_orb_collected)


func _spawn_stunt_ramp(focus_z: float) -> void:
	if not _running:
		return
	var lanes: Array[float] = [-3.4, -1.3, 1.3, 3.4]
	var lx: float = lanes[randi() % lanes.size()]
	var ramp: Area3D = StuntRampScript.new()
	_objects_root.add_child(ramp)
	ramp.call("setup", Vector3(lx, 0.0, focus_z - 34.0))
	ramp.connect("launched", _on_stunt_ramp_launched)


func _on_stunt_ramp_launched(ramp: Area3D) -> void:
	if not _running or _paused:
		return
	_run_stunts += 1
	var pos: Vector3 = ramp.global_position
	_player.trigger_stunt_jump()
	_time_left = minf(GameConfig.MAX_TIME_CAP, _time_left + 1.0)
	var stunt_pts: int = 120 * maxi(1, _combo)
	_score += stunt_pts
	_sfx.play("stunt_jump", 0.03, -4.0)
	_haptic(26)
	_add_shake(0.14)
	call_deferred("_spawn_coin_burst", pos + Vector3(0.0, 0.4, -5.5), 2)
	_spawn_burst_particles(pos + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.78, 0.24, 1.0), 18)
	_spawn_floating_text("AIR STUNT! +1.0s +%d" % stunt_pts, Color(1.0, 0.84, 0.28, 1.0), pos + Vector3(0.0, 2.2, -1.5), 58)


func _spawn_speed_pad(focus_z: float) -> void:
	if not _running:
		return
	var lanes: Array[float] = [-3.4, -1.3, 1.3, 3.4]
	var lx: float = lanes[randi() % lanes.size()]
	var pad: Area3D = SpeedPadScript.new()
	_objects_root.add_child(pad)
	pad.call("setup", Vector3(lx, 0.0, focus_z - 30.0))
	pad.connect("activated", _on_speed_pad_activated)


func _on_speed_pad_activated(pad: Area3D) -> void:
	if not _running or _paused:
		return
	var pos: Vector3 = pad.global_position
	_player.apply_overdrive(maxf(_player.overdrive_timer, 2.2))
	_time_left = minf(GameConfig.MAX_TIME_CAP, _time_left + 0.5)
	_score += 55 * maxi(1, _combo)
	_sfx.play("speed_pad", 0.04, -5.0)
	_haptic(22)
	_spawn_burst_particles(pos + Vector3(0.0, 0.3, 0.0), Color(0.20, 0.94, 0.92, 1.0), 14)
	_spawn_floating_text("BOOST! +0.5s", Color(0.24, 0.96, 1.0, 1.0), pos + Vector3(0.0, 1.8, -1.0), 52)


func _spawn_sidewalk_shortcut(focus_z: float) -> void:
	if not _running:
		return
	var side_x: float = -5.45 if randf() < 0.5 else 5.45
	for i: int in range(4):
		var orb: CoinOrb3D = CoinOrbScene.instantiate() as CoinOrb3D
		_objects_root.add_child(orb)
		orb.setup(Vector3(side_x, 0.0, focus_z - 25.0 - float(i) * 2.4), _player, GameConfig.COIN_ORB_VALUE)
		orb._vel = Vector3.ZERO
		orb.collected.connect(_on_coin_orb_collected)


func _trigger_green_wave(focus_z: float) -> void:
	if not _running:
		return
	var clear_x: float = _player.global_position.x
	for c: Node in _traffic_root.get_children():
		if c is TrafficCar3D:
			var car := c as TrafficCar3D
			if car.global_position.z < focus_z and car.global_position.z > focus_z - 46.0 and absf(car.global_position.x - clear_x) < 2.2:
				car.queue_free()
	_score += 150 * maxi(1, _combo)
	_sfx.play("speed_pad", 0.03, -5.0)
	_spawn_floating_text("GREEN WAVE! CLEAR LANE!", Color(0.28, 0.98, 0.58, 1.0), _player.global_position + Vector3(0.0, 2.5, -3.0), 54)


func _spawn_boss_rival_echo() -> void:
	if not _running:
		return
	var rec: EchoRecording = EchoRecording.create_synthetic_runner(0.0, 3.6, 1.35, 11.8, 28.0, Color(1.0, 0.82, 0.20, 1.0))
	var boss: EchoGhost3D = EchoGhostScene.instantiate() as EchoGhost3D
	_echoes_root.add_child(boss)
	boss.setup(rec, 0, _player, true)
	boss.hit_player.connect(_on_hazard_hit_player)
	boss.near_miss_triggered.connect(_on_hazard_near_miss)
	_sfx.play("vip_delivery", 0.02, -4.0)
	_spawn_floating_text("GOLDEN BOSS RIVAL!", Color(1.0, 0.86, 0.24, 1.0), _player.global_position + Vector3(0.0, 2.8, -4.0), 58)


func _spawn_cone_cluster(focus_z: float) -> void:
	if not _running:
		return
	var lanes: Array[float] = [-3.4, -1.3, 1.3, 3.4]
	var lx: float = lanes[randi() % lanes.size()]
	var cones: Node3D = ConeClusterScript.new()
	_objects_root.add_child(cones)
	cones.call("setup", Vector3(lx, 0.0, focus_z - 36.0))
	cones.connect("hit_player", _on_hazard_hit_player)
	cones.connect("near_miss_triggered", _on_hazard_near_miss)


func _toggle_pause() -> void:
	if _in_menu or _in_cutscene or _dying_in_progress or not (_running or _paused):
		return
	_set_paused(not _paused)


func _set_paused(want_pause: bool) -> void:
	_paused = want_pause
	_hud.set_paused_state(_paused)
	if _running:
		_player.is_active = not _paused
		_hud.set_controls_enabled(not _paused)
	_echoes_root.process_mode = Node.PROCESS_MODE_DISABLED if _paused else Node.PROCESS_MODE_INHERIT


func _haptic(duration_ms: int) -> void:
	if OS.has_feature("mobile") and bool(_settings.get("shake_enabled", true)):
		Input.vibrate_handheld(duration_ms)


func _spawn_coin_burst(origin: Vector3, count: int) -> void:
	if not _running:
		return
	for i: int in range(count):
		var orb: CoinOrb3D = CoinOrbScene.instantiate() as CoinOrb3D
		_objects_root.add_child(orb)
		orb.setup(origin, _player, GameConfig.COIN_ORB_VALUE)
		orb.collected.connect(_on_coin_orb_collected)


func _on_coin_orb_collected(_orb: CoinOrb3D, val: int) -> void:
	if not _running:
		return
	_run_coins += val
	_sfx.play("coin", 0.08, -8.0)


func _on_weather_changed(status_text: String) -> void:
	if _running and is_instance_valid(_player):
		_spawn_floating_text(status_text, Color(0.98, 0.88, 0.62, 1.0), _player.global_position + Vector3(0.0, 2.7, -5.0), 46)


func _spawn_floating_text(txt: String, col: Color, pos: Vector3, font_size: int = 56) -> void:
	var ft: FloatingText3D = FloatingTextScene.instantiate() as FloatingText3D
	_objects_root.add_child(ft)
	ft.setup(txt, col, pos, font_size)


func _spawn_burst_particles(pos: Vector3, col: Color, amount: int = 16) -> void:
	var p := CPUParticles3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.16, 0.16)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	box.material = mat
	p.mesh = box
	p.amount = amount
	p.lifetime = 0.48
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 70.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 8.5
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	_objects_root.add_child(p)
	p.global_position = pos
	p.emitting = true
	var p_ref: WeakRef = weakref(p)
	get_tree().create_timer(0.65).timeout.connect(func() -> void:
		var node: Variant = p_ref.get_ref()
		if node is Node and is_instance_valid(node):
			(node as Node).queue_free()
	)


func _trigger_hitstop(real_seconds: float) -> void:
	if not bool(_settings.get("hitstop_enabled", true)) or _hitstop_active:
		return
	_hitstop_active = true
	Engine.time_scale = 0.05
	await get_tree().create_timer(real_seconds, true, false, true).timeout
	if is_inside_tree():
		Engine.time_scale = 1.0
	_hitstop_active = false


func _trigger_slowmo(real_seconds: float, scale_val: float = 0.42) -> void:
	if _hitstop_active:
		return
	_hitstop_active = true
	Engine.time_scale = scale_val
	await get_tree().create_timer(real_seconds, true, false, true).timeout
	if is_inside_tree():
		Engine.time_scale = 1.0
	_hitstop_active = false


func _add_shake(amount: float) -> void:
	if not bool(_settings.get("shake_enabled", true)):
		return
	_shake_amount = minf(0.55, _shake_amount + amount)


func _update_camera(delta: float) -> void:
	if _running:
		var cam_off: Vector3 = _get_cam_offset()
		var target_x: float = clampf(_player.global_position.x * 0.35, -2.4, 2.4)
		var target_pos := Vector3(target_x, cam_off.y, _player.global_position.z + cam_off.z)
		_camera.position.x = lerpf(_camera.position.x, target_pos.x, clampf(delta * 8.0, 0.0, 1.0))
		_camera.position.y = cam_off.y
		_camera.position.z = target_pos.z
		_camera.look_at(Vector3(target_x * 0.65, 0.8, _player.global_position.z - 7.5), Vector3.UP)
		var target_fov: float = 71.0 if (_player.is_dashing() or _player.has_overdrive() or _player.is_airborne()) else 62.0
		_camera.fov = lerpf(_camera.fov, target_fov, clampf(delta * 7.5, 0.0, 1.0))
	else:
		_camera.fov = lerpf(_camera.fov, 62.0, clampf(delta * 6.0, 0.0, 1.0))

	if _shake_amount > 0.01:
		_camera.h_offset = randf_range(-_shake_amount, _shake_amount)
		_camera.v_offset = randf_range(-_shake_amount, _shake_amount)
		_shake_amount = move_toward(_shake_amount, 0.0, 1.8 * delta)
	else:
		_shake_amount = 0.0
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


func _end_run(end_title: String = "TIME'S UP!", is_crash: bool = false) -> void:
	if _dying_in_progress or not _running:
		return
	_dying_in_progress = true
	_running = false
	Engine.time_scale = 1.0
	AdManager.set_run_active(false)
	_hud.set_controls_enabled(false)

	var rec: EchoRecording = _player.stop_run()
	_player.play_death_animation(is_crash)
	_sfx.play("game_over", 0.0, -5.0)
	if not _run_counted_today and rec != null and rec.is_valid():
		_recorded_runs.append(rec)
		while _recorded_runs.size() > GameConfig.MAX_ACTIVE_ECHOES:
			_recorded_runs.remove_at(0)

	var delta_coins: int = maxi(0, _run_coins - _coins_banked_this_run)
	var delta_deliv: int = maxi(0, _deliveries - _logged_deliveries)
	var delta_nm: int = maxi(0, _near_misses - _logged_near_misses)
	_coins_banked_this_run = _run_coins
	_logged_deliveries = _deliveries
	_logged_near_misses = _near_misses

	var is_new_best: bool = SaveManager.record_run_result(
		_active_challenge,
		_score,
		_deliveries,
		_near_misses,
		delta_coins,
		not _run_counted_today,
		delta_deliv,
		delta_nm
	)
	var milestone_banner: String = ""
	if not _run_counted_today:
		if _deliveries >= 10:
			SaveManager.add_coins(60)
			_run_coins += 60
			_coins_banked_this_run += 60
			milestone_banner = "10+ DELIVERIES: +60 COINS!"
		var dist_m: int = maxi(0, int(round(absf(_player.global_position.z - _run_start_z))))
		SaveManager.record_career_extras(dist_m, _run_vip_deliveries, _run_stunts, _run_max_streak)
		if _play_games != null:
			_play_games.call("submit_score", _active_challenge, _score)
			_play_games.call("sync_cloud_save")
	_run_counted_today = true

	await get_tree().create_timer(0.72, true, false, true).timeout
	if not is_inside_tree() or not _dying_in_progress:
		return
	_dying_in_progress = false

	var mode_best: int = SaveManager.get_best_score(_active_challenge)
	var rankup_banner: String = SaveManager.pop_recent_rankup()
	if milestone_banner != "":
		rankup_banner = milestone_banner if rankup_banner == "" else (rankup_banner + "  |  " + milestone_banner)
	_hud.set_screen_fx(false, false)
	_game_over_popup.show_summary(
		_score,
		mode_best,
		is_new_best,
		_deliveries,
		_near_misses,
		_run_coins,
		_get_mode_title(_active_challenge),
		end_title,
		not _revived_this_run,
		rankup_banner,
		_recorded_runs.size()
	)
	if SaveManager.should_show_rate_prompt():
		SaveManager.mark_rate_prompt_shown()
		_show_rate_prompt()
	AdManager.notify_game_over_and_maybe_show_interstitial()


func _show_rate_prompt() -> void:
	if is_instance_valid(_rate_popup):
		_rate_popup.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 40
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.05, 0.09, 0.72)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640.0, 0.0)
	UITheme.style_card(card, UITheme.COL_GOLD, UITheme.COL_BG_CARD, 24)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	margin.add_child(vb)

	var t := Label.new()
	t.text = "Enjoying Echo Courier?"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 36)
	t.add_theme_color_override("font_color", UITheme.COL_GOLD)
	vb.add_child(t)

	var sub := Label.new()
	sub.text = "A quick 5-star review helps indie games grow!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(sub)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	var later_btn := Button.new()
	later_btn.text = "LATER"
	later_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	later_btn.custom_minimum_size = Vector2(0.0, 68.0)
	UITheme.style_tactile_button(later_btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
	later_btn.pressed.connect(func() -> void: layer.queue_free())
	var rate_btn := Button.new()
	rate_btn.text = "RATE 5 STARS"
	rate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rate_btn.custom_minimum_size = Vector2(0.0, 68.0)
	UITheme.style_tactile_button(rate_btn, UITheme.COL_MINT, UITheme.COL_MINT_LIP, UITheme.COL_BG_DARK, 14)
	rate_btn.pressed.connect(func() -> void:
		OS.shell_open("https://play.google.com/store/apps/details?id=com.echocourier.game")
		layer.queue_free()
	)
	hb.add_child(later_btn)
	hb.add_child(rate_btn)
	vb.add_child(hb)

	add_child(layer)
	_rate_popup = root


func _on_rewarded_completed(placement: String, earned: bool) -> void:
	if not earned:
		return
	match placement:
		"revive":
			if not _revived_this_run and _game_over_popup.visible:
				_revived_this_run = true
				_game_over_popup.hide_popup()
				_hud.set_controls_enabled(true)
				_time_left = GameConfig.REVIVE_BONUS_TIME
				for c: Node in _traffic_root.get_children():
					if c is TrafficCar3D and absf((c as TrafficCar3D).global_position.z - _player.global_position.z) < 16.0:
						c.queue_free()
				for e: Node in _echoes_root.get_children():
					if e is EchoGhost3D:
						(e as EchoGhost3D).stun(2.5)
				_player.resume_after_revive()
				AdManager.set_run_active(true)
				_running = true
				_sfx.play("powerup")
				_spawn_floating_text("REVIVED! +10s", Color(0.35, 1.0, 0.65, 1.0), _player.global_position + Vector3(0.0, 2.0, 0.0), 60)
		"double_coins":
			if _game_over_popup.visible and _run_coins > 0:
				SaveManager.add_coins(_run_coins)
				_coins_banked_this_run += _run_coins
				_run_coins *= 2
				_game_over_popup.mark_coins_doubled(_run_coins)
				_sfx.play("coin", 0.05, -5.0)


func _on_open_settings() -> void:
	_settings_ui.open_settings(_settings, _recorded_runs.size())


func _on_settings_changed(new_settings: Dictionary) -> void:
	var was_muted: bool = not bool(_settings.get("sfx_enabled", true))
	_settings = new_settings.duplicate()
	SaveManager.set_settings(_settings)
	_apply_settings()
	if was_muted and bool(_settings.get("sfx_enabled", true)):
		_sfx.play("coin", 0.0, -6.0)


func _on_clear_echoes() -> void:
	_recorded_runs.clear()
	_sfx.play("pickup", 0.0, -6.0)


func _apply_settings() -> void:
	_sfx.muted = not bool(_settings.get("sfx_enabled", true))
	if _music != null:
		_music.call("set_enabled", bool(_settings.get("music_enabled", true)))
	_hud.set_joystick_dynamic(bool(_settings.get("joystick_dynamic", true)))
	_street.set_atmosphere_mode(str(_settings.get("atmosphere_mode", "auto")))


func _get_initial_time_for_mode(mode: GameConfig.ChallengeMode) -> float:
	match mode:
		GameConfig.ChallengeMode.ECHO_STORM:
			return 22.0
		GameConfig.ChallengeMode.ONE_HIT_BLITZ:
			return 16.0
		_:
			return GameConfig.INITIAL_TIME


func _get_mode_title(mode: GameConfig.ChallengeMode) -> String:
	match mode:
		GameConfig.ChallengeMode.ECHO_STORM:
			return "CHALLENGE: ECHO STORM"
		GameConfig.ChallengeMode.ONE_HIT_BLITZ:
			return "CHALLENGE: ONE-HIT BLITZ"
		GameConfig.ChallengeMode.NO_DASH_RUSH:
			return "CHALLENGE: NO-DASH RUSH"
		_:
			return "STANDARD RUN"


func _clear_children(root: Node) -> void:
	for child: Node in root.get_children():
		child.queue_free()
