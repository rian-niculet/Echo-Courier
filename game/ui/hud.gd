class_name HUD
extends CanvasLayer
## Handcrafted responsive HUD with floating Sunset-Arcade pill badges,
## Portrait/Landscape thumb controls, and cinematic cutscene letterbox.

signal joystick_moved(direction: Vector2)
signal dash_requested
signal skip_cutscene_requested
signal pause_toggled
signal pause_restart_requested
signal pause_menu_requested

@onready var _top_bg: ColorRect = $TopBg
@onready var _top_bar: HBoxContainer = $TopBar
@onready var _score_pill: PanelContainer = $TopBar/ScorePill
@onready var _timer_pill: PanelContainer = $TopBar/TimerPill
@onready var _stats_pill: PanelContainer = $TopBar/StatsPill

@onready var _score_label: Label = $TopBar/ScorePill/VBox/ScoreLabel
@onready var _combo_label: Label = $TopBar/ScorePill/VBox/ComboLabel
@onready var _timer_label: Label = $TopBar/TimerPill/VBox/TimerLabel
@onready var _objective_label: Label = $TopBar/TimerPill/VBox/ObjectiveLabel
@onready var _coins_label: Label = $TopBar/StatsPill/VBox/CoinsLabel
@onready var _echoes_label: Label = $TopBar/StatsPill/VBox/EchoesLabel
@onready var _buffs_label: Label = $BuffsLabel

@onready var _bottom_controls: Control = $BottomControls
@onready var _bottom_bg: ColorRect = $BottomControls/BottomBg
@onready var _dash_button: Button = $BottomControls/DashButton
@onready var _dash_cooldown_bar: ProgressBar = $BottomControls/DashButton/CooldownBar

@onready var _cutscene_overlay: Control = $CutsceneOverlay
@onready var _cutscene_title: Label = $CutsceneOverlay/Banner/VBox/Title
@onready var _cutscene_sub: Label = $CutsceneOverlay/Banner/VBox/Subtitle
@onready var _skip_button: Button = $CutsceneOverlay/SkipButton

var _pause_btn: Button
var _pause_overlay: Control
var _rush_fx: _ScreenRushOverlay
var _mini_radar: _MiniRadarStrip
var _steer_enabled: bool = false
var _fast_swipe: bool = true
var _active_touch_idx: int = -1
var _drag_origin_x: float = 0.0
var _swipe_hint_label: Label
var _swipe_hint_timer: float = 0.0
var _swipe_hint_done: bool = false


func _ready() -> void:
	_rush_fx = _ScreenRushOverlay.new()
	_rush_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rush_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rush_fx)
	move_child(_rush_fx, 0)

	UITheme.style_pill(_score_pill, Color(0.09, 0.11, 0.17, 0.72), UITheme.COL_BORDER_COOL, 20)
	UITheme.style_pill(_timer_pill, Color(0.09, 0.11, 0.17, 0.78), UITheme.COL_BORDER_WARM, 24)
	UITheme.style_pill(_stats_pill, Color(0.09, 0.11, 0.17, 0.72), UITheme.COL_BORDER_COOL, 20)
	UITheme.style_tactile_button(_skip_button, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
	UITheme.set_button_icon(_dash_button, "fast_forward.png", 34)
	UITheme.set_button_icon(_skip_button, "fast_forward.png", 26)

	_attach_pill_icon(_score_pill, "trophy.png", UITheme.COL_GOLD)
	_attach_pill_icon(_timer_pill, "hourglass.png", UITheme.COL_CREAM)
	_attach_pill_icon(_stats_pill, "coin.png", UITheme.COL_GOLD)

	_dash_button.button_down.connect(func() -> void: dash_requested.emit())
	_skip_button.pressed.connect(func() -> void: skip_cutscene_requested.emit())
	_cutscene_overlay.visible = false
	_build_pause_ui()
	_build_swipe_hint()
	_build_mini_radar()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()


func _build_mini_radar() -> void:
	_mini_radar = _MiniRadarStrip.new()
	_mini_radar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mini_radar.offset_left = -210.0
	_mini_radar.offset_right = 210.0
	_mini_radar.offset_top = 148.0
	_mini_radar.offset_bottom = 166.0
	_mini_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mini_radar)


func _build_swipe_hint() -> void:
	_swipe_hint_label = Label.new()
	_swipe_hint_label.text = "←  SWIPE TO STEER  →"
	_swipe_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_swipe_hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_swipe_hint_label.offset_top = -310.0
	_swipe_hint_label.offset_bottom = -258.0
	_swipe_hint_label.add_theme_font_size_override("font_size", 26)
	_swipe_hint_label.add_theme_color_override("font_color", UITheme.COL_CREAM)
	_swipe_hint_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.10, 0.92))
	_swipe_hint_label.add_theme_constant_override("outline_size", 8)
	_swipe_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swipe_hint_label.visible = false
	add_child(_swipe_hint_label)


func show_swipe_hint_once() -> void:
	if _swipe_hint_done or _swipe_hint_label == null:
		return
	_swipe_hint_timer = 3.5
	_swipe_hint_label.visible = true
	_swipe_hint_label.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _process(delta: float) -> void:
	if _swipe_hint_timer > 0.0 and _swipe_hint_label != null and _swipe_hint_label.visible:
		_swipe_hint_timer = maxf(0.0, _swipe_hint_timer - delta)
		var pulse: float = 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.008)
		var fade: float = clampf(_swipe_hint_timer / 0.8, 0.0, 1.0)
		_swipe_hint_label.modulate.a = pulse * fade
		if _swipe_hint_timer <= 0.0:
			_swipe_hint_label.visible = false
			_swipe_hint_done = true


func _build_pause_ui() -> void:
	_pause_btn = Button.new()
	_pause_btn.text = "||"
	_pause_btn.custom_minimum_size = Vector2(78.0, 78.0)
	_pause_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pause_btn.add_theme_font_size_override("font_size", 28)
	UITheme.style_tactile_button(_pause_btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 18)
	_pause_btn.pressed.connect(func() -> void: pause_toggled.emit())
	_top_bar.add_child(_pause_btn)

	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.05, 0.09, 0.82)
	_pause_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560.0, 0.0)
	UITheme.style_card(card, UITheme.COL_BORDER_WARM, UITheme.COL_BG_CARD, 26)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "SHIFT PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	vb.add_child(title)

	var btn_resume := Button.new()
	btn_resume.text = "RESUME"
	btn_resume.custom_minimum_size = Vector2(0.0, 78.0)
	btn_resume.add_theme_font_size_override("font_size", 28)
	UITheme.style_tactile_button(btn_resume, UITheme.COL_MINT, UITheme.COL_MINT_LIP, UITheme.COL_BG_DARK, 16)
	UITheme.set_button_icon(btn_resume, "play.png", 30)
	btn_resume.pressed.connect(func() -> void: pause_toggled.emit())
	vb.add_child(btn_resume)

	var btn_restart := Button.new()
	btn_restart.text = "RESTART SHIFT"
	btn_restart.custom_minimum_size = Vector2(0.0, 74.0)
	btn_restart.add_theme_font_size_override("font_size", 26)
	UITheme.style_tactile_button(btn_restart, UITheme.COL_PRIMARY, UITheme.COL_PRIMARY_LIP, UITheme.COL_CREAM, 16)
	UITheme.set_button_icon(btn_restart, "retry.png", 30)
	btn_restart.pressed.connect(func() -> void: pause_restart_requested.emit())
	vb.add_child(btn_restart)

	var btn_menu := Button.new()
	btn_menu.text = "MAIN MENU"
	btn_menu.custom_minimum_size = Vector2(0.0, 72.0)
	btn_menu.add_theme_font_size_override("font_size", 25)
	UITheme.style_tactile_button(btn_menu, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 16)
	UITheme.set_button_icon(btn_menu, "home.png", 28)
	btn_menu.pressed.connect(func() -> void: pause_menu_requested.emit())
	vb.add_child(btn_menu)


func set_paused_state(paused: bool) -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = paused


func _attach_pill_icon(pill: PanelContainer, sprite_name: String, tint: Color) -> void:
	if pill.get_child_count() == 0:
		return
	var inner: Control = pill.get_child(0) as Control
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.remove_child(inner)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(UITheme.make_icon_rect(sprite_name, 34, tint))
	hbox.add_child(inner)
	pill.add_child(hbox)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _steer_enabled or _cutscene_overlay.visible or (_pause_overlay != null and _pause_overlay.visible):
		return
	var max_drag: float = 82.0 if _fast_swipe else 125.0
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _active_touch_idx == -1:
				_active_touch_idx = st.index
				_drag_origin_x = st.position.x
		elif st.index == _active_touch_idx:
			_active_touch_idx = -1
			joystick_moved.emit(Vector2.ZERO)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _active_touch_idx:
			var dx: float = sd.position.x - _drag_origin_x
			if absf(dx) > max_drag:
				_drag_origin_x = sd.position.x - signf(dx) * max_drag
				dx = signf(dx) * max_drag
			var steer_x: float = clampf(dx / max_drag, -1.0, 1.0)
			if absf(steer_x) < 0.04:
				steer_x = 0.0
			elif not _swipe_hint_done and _swipe_hint_label != null:
				_swipe_hint_done = true
				_swipe_hint_timer = 0.0
				_swipe_hint_label.visible = false
			joystick_moved.emit(Vector2(steer_x, 0.0))


func _update_responsive_layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var is_landscape: bool = vp.x > vp.y
	var safe_top: float = 0.0
	var safe_bottom: float = 0.0
	var win_sz: Vector2i = DisplayServer.window_get_size()
	if win_sz.x > 0 and win_sz.y > 0:
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0:
			var scale_y: float = vp.y / float(win_sz.y)
			safe_top = maxf(0.0, float(safe.position.y) * scale_y)
			var raw_bottom: float = float(win_sz.y - (safe.position.y + safe.size.y)) * scale_y
			safe_bottom = clampf(raw_bottom, 0.0, 120.0)
	_top_bg.visible = false
	_bottom_bg.visible = false
	if is_landscape:
		_top_bar.offset_top = 18.0 + safe_top
		_top_bar.offset_bottom = _top_bar.offset_top + 162.0
		_bottom_controls.offset_top = -220.0 - safe_bottom
		_bottom_controls.offset_bottom = -safe_bottom
		_dash_button.offset_left = -210.0
		_dash_button.offset_right = -54.0
		_dash_button.offset_top = -78.0
		_dash_button.offset_bottom = 78.0
		if _mini_radar != null:
			_mini_radar.offset_top = _top_bar.offset_bottom + 8.0
			_mini_radar.offset_bottom = _mini_radar.offset_top + 16.0
			_buffs_label.offset_top = _mini_radar.offset_bottom + 8.0
			_buffs_label.offset_bottom = _buffs_label.offset_top + 36.0
	else:
		_top_bar.offset_top = 24.0 + safe_top
		_top_bar.offset_bottom = _top_bar.offset_top + 162.0
		_bottom_controls.offset_top = -250.0 - safe_bottom
		_bottom_controls.offset_bottom = -safe_bottom
		_dash_button.offset_left = -216.0
		_dash_button.offset_right = -52.0
		_dash_button.offset_top = -82.0
		_dash_button.offset_bottom = 82.0
		if _mini_radar != null:
			_mini_radar.offset_top = _top_bar.offset_bottom + 8.0
			_mini_radar.offset_bottom = _mini_radar.offset_top + 18.0
			_buffs_label.offset_top = _mini_radar.offset_bottom + 8.0
			_buffs_label.offset_bottom = _buffs_label.offset_top + 36.0


func set_controls_enabled(enabled: bool) -> void:
	_steer_enabled = enabled
	if not enabled and _active_touch_idx != -1:
		_active_touch_idx = -1
		joystick_moved.emit(Vector2.ZERO)
	_dash_button.disabled = not enabled


func set_dash_enabled(dash_on: bool) -> void:
	_dash_button.visible = dash_on


func set_joystick_dynamic(dynamic_on: bool) -> void:
	_fast_swipe = dynamic_on


func set_joystick_keyboard_preview(_kb_vec: Vector2) -> void:
	pass


func set_hud_visible(is_shown: bool) -> void:
	visible = is_shown


func set_cutscene_mode(active: bool, title: String = "SHIFT START", subtitle: String = "Tangerine Express on the road!") -> void:
	_cutscene_overlay.visible = active
	_top_bar.visible = not active
	_bottom_controls.visible = not active
	if _mini_radar != null:
		_mini_radar.visible = not active
	if active:
		_top_bg.visible = false
		_buffs_label.visible = false
		_cutscene_title.text = title
		_cutscene_sub.text = subtitle
	else:
		_update_responsive_layout()


func update_stats(time_left: float, score: int, combo: int, coins: int, echo_count: int, max_echoes: int, carrying: bool, vip_left: float = 0.0, echo_mult: float = 1.0) -> void:
	_score_label.text = str(score)

	if combo >= 2:
		_combo_label.visible = true
		_combo_label.text = "x%d STREAK" % combo
	else:
		_combo_label.visible = false

	_timer_label.text = "%.1fs" % maxf(0.0, time_left)
	if time_left <= 5.0:
		var flash: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)
		_timer_label.modulate = Color(1.0, 0.3 + 0.25 * flash, 0.35, 1.0)
	else:
		_timer_label.modulate = Color(0.98, 0.96, 0.92, 1.0)

	if carrying and vip_left > 0.0:
		_objective_label.text = "HOT VIP 2X! (%.1fs)" % vip_left
		_objective_label.modulate = Color(1.0, 0.52, 0.18, 1.0)
	else:
		_objective_label.text = "DELIVER TO GOLD HOUSE" if carrying else "GRAB CYAN PARCEL"
		_objective_label.modulate = UITheme.COL_GOLD if carrying else UITheme.COL_SECONDARY

	_coins_label.text = "COINS: %d" % coins
	if echo_count > 0:
		_echoes_label.text = "ECHOES: %d/%d  x%.1f" % [echo_count, max_echoes, echo_mult]
	else:
		_echoes_label.text = "ECHOES: %d/%d" % [echo_count, max_echoes]


func set_screen_fx(speed_rush: bool, low_time_danger: bool) -> void:
	if _rush_fx != null:
		_rush_fx.set_state(speed_rush, low_time_danger)


func update_radar(player_x: float, target_x: float, has_target: bool, target_gold: bool, echoes: Array) -> void:
	if _mini_radar != null:
		_mini_radar.set_data(player_x, target_x, has_target, target_gold, echoes)


func update_dash_cooldown(cooldown_ratio: float) -> void:
	_dash_cooldown_bar.value = (1.0 - cooldown_ratio) * 100.0
	_dash_button.modulate = Color(1.0, 1.0, 1.0, 1.0) if cooldown_ratio <= 0.01 else Color(0.68, 0.72, 0.80, 0.85)


func update_buffs(emp_left: float, overdrive_left: float, magnet_left: float, emp_jam_left: float = 0.0, fever_left: float = 0.0) -> void:
	var parts: PackedStringArray = PackedStringArray()
	if fever_left > 0.0:
		parts.append("SUNSET RUSH 1.5X! %.1fs" % fever_left)
	if emp_left > 0.0:
		parts.append("EMP FREEZE %.1fs" % emp_left)
	if overdrive_left > 0.0:
		parts.append("OVERDRIVE %.1fs" % overdrive_left)
	if magnet_left > 0.0:
		parts.append("MAGNET %.1fs" % magnet_left)
	if emp_jam_left > 0.0:
		parts.append("TURBO JAMMED %.1fs" % emp_jam_left)

	_buffs_label.visible = not parts.is_empty() and not _cutscene_overlay.visible
	_buffs_label.text = "  •  ".join(parts)


class _ScreenRushOverlay extends Control:
	var _rush_alpha: float = 0.0
	var _danger_alpha: float = 0.0
	var _want_rush: bool = false
	var _want_danger: bool = false
	var _t: float = 0.0

	func set_state(rush: bool, danger: bool) -> void:
		_want_rush = rush
		_want_danger = danger

	func _process(delta: float) -> void:
		_t += delta
		var tr_a: float = 1.0 if _want_rush else 0.0
		var td_a: float = 1.0 if _want_danger else 0.0
		var changed: bool = absf(_rush_alpha - tr_a) > 0.01 or absf(_danger_alpha - td_a) > 0.01 or _rush_alpha > 0.01 or _danger_alpha > 0.01
		_rush_alpha = move_toward(_rush_alpha, tr_a, delta * 5.0)
		_danger_alpha = move_toward(_danger_alpha, td_a, delta * 4.0)
		if changed:
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 10.0 or h <= 10.0:
			return
		# Edge speed-rush lines on Dash / Overdrive / Stunt Jump
		if _rush_alpha > 0.01:
			for i: int in range(10):
				var side: float = -1.0 if (i % 2 == 0) else 1.0
				var phase: float = fposmod(_t * 7.5 + float(i) * 0.37, 1.0)
				var y_pos: float = h * (0.12 + float(i) * 0.08)
				var x_edge: float = 0.0 if side < 0.0 else w
				var len_x: float = (55.0 + 75.0 * phase) * (-side)
				var col := Color(0.75, 0.96, 1.0, 0.24 * _rush_alpha * (1.0 - phase))
				draw_line(Vector2(x_edge, y_pos), Vector2(x_edge + len_x, y_pos + 18.0), col, 3.5)

		# Low-timer police red/blue alternating strobe border (<= 6.0s)
		if _danger_alpha > 0.01:
			var strobe: float = sin(_t * 14.0)
			var red_p: float = clampf(strobe * 0.5 + 0.5, 0.12, 1.0)
			var blue_p: float = clampf(-strobe * 0.5 + 0.5, 0.12, 1.0)
			var c_red := Color(1.0, 0.16, 0.24, 0.28 * _danger_alpha * red_p)
			var c_blue := Color(0.18, 0.56, 1.0, 0.28 * _danger_alpha * blue_p)
			var bw: float = 20.0
			draw_rect(Rect2(0.0, 0.0, w * 0.5, bw), c_red, true)
			draw_rect(Rect2(w * 0.5, 0.0, w * 0.5, bw), c_blue, true)
			draw_rect(Rect2(0.0, h - bw, w * 0.5, bw), c_blue, true)
			draw_rect(Rect2(w * 0.5, h - bw, w * 0.5, bw), c_red, true)
			draw_rect(Rect2(0.0, 0.0, bw, h), c_red, true)
			draw_rect(Rect2(w - bw, 0.0, bw, h), c_blue, true)


class _MiniRadarStrip extends Control:
	var _player_x: float = 0.0
	var _target_x: float = 0.0
	var _has_target: bool = false
	var _target_gold: bool = false
	var _echoes: Array = []

	func set_data(player_x: float, target_x: float, has_target: bool, target_gold: bool, echoes: Array) -> void:
		_player_x = player_x
		_target_x = target_x
		_has_target = has_target
		_target_gold = target_gold
		_echoes = echoes
		queue_redraw()

	func _map_x(world_x: float) -> float:
		var t: float = clampf((world_x + 6.2) / 12.4, 0.0, 1.0)
		return 10.0 + t * maxf(1.0, size.x - 20.0)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 24.0 or h <= 8.0:
			return
		var bg := Rect2(0.0, 0.0, w, h)
		draw_rect(bg, Color(0.06, 0.08, 0.14, 0.62), true)
		draw_rect(bg, Color(0.55, 0.72, 0.92, 0.35), false, 1.5)
		var cy: float = h * 0.5
		for lane_x: float in [-3.4, -1.3, 1.3, 3.4]:
			var lx: float = _map_x(lane_x)
			draw_line(Vector2(lx, 3.0), Vector2(lx, h - 3.0), Color(0.9, 0.94, 1.0, 0.18), 1.0)
		if _has_target:
			var tx: float = _map_x(_target_x)
			var t_col: Color = Color(1.0, 0.84, 0.24, 1.0) if _target_gold else Color(0.24, 0.95, 1.0, 1.0)
			draw_circle(Vector2(tx, cy), 5.5, t_col)
		for entry: Variant in _echoes:
			if entry is Vector2:
				var ev := entry as Vector2
				var ex: float = _map_x(ev.x)
				var e_col: Color = Color(1.0, 0.82, 0.18, 1.0) if ev.y > 0.5 else Color(1.0, 0.34, 0.68, 0.95)
				draw_circle(Vector2(ex, cy), 4.5 if ev.y > 0.5 else 3.8, e_col)
		var px: float = _map_x(_player_x)
		draw_circle(Vector2(px, cy), 6.2, Color(0.98, 0.96, 0.90, 1.0))
		draw_circle(Vector2(px, cy), 3.6, Color(0.22, 0.96, 0.66, 1.0))
