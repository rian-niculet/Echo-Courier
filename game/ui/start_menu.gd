class_name StartMenu
extends CanvasLayer
## Brand-new full-bleed open Sunset-Arcade Start Menu.
## Zero heavy central box: floating top status pills, bold title logo over live 3D sky,
## open 3D Alex/Maya hero showcase planted on real 3D asphalt, and crisp bottom action dock.

signal start_standard_requested
signal challenge_requested(mode: GameConfig.ChallengeMode)
signal shop_requested
signal settings_requested
signal ui_click_requested

var _root: Control
var _main_view: Control
var _challenge_view: Control

var _rank_label: Label
var _rank_bar: ProgressBar
var _best_val: Label
var _coins_val: Label
var _banner: Control

var _play_btn: Button
var _garage_btn: Button
var _modes_btn: Button
var _settings_btn: Button

var _storm_best: Label
var _blitz_best: Label
var _nodash_best: Label
var _pulse_time: float = 0.0


func _ready() -> void:
	_build_new_menu_ui()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()


func _build_new_menu_ui() -> void:
	# Hide legacy scene layout if present so we render the brand-new open design cleanly
	for c: Node in get_children():
		if c is Control:
			(c as Control).visible = false

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# Very subtle atmospheric gradient scrim (keeps live 3D city bright & crisp)
	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.05, 0.06, 0.12, 0.28)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(scrim)

	_main_view = Control.new()
	_main_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_main_view)

	# --- TOP FLOATING BAR (Rank + Coins + Best + Gear) ---
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 28.0
	top_bar.offset_right = -28.0
	top_bar.offset_top = 26.0
	top_bar.offset_bottom = 112.0
	top_bar.add_theme_constant_override("separation", 14)
	_main_view.add_child(top_bar)

	# Rank badge pill
	var rank_pill := PanelContainer.new()
	rank_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_pill(rank_pill, Color(0.09, 0.11, 0.18, 0.80), UITheme.COL_GOLD, 20)
	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 4)
	_rank_label = Label.new()
	_rank_label.text = "RANK 1 • ROOKIE"
	_rank_label.add_theme_font_size_override("font_size", 20)
	_rank_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_rank_bar = ProgressBar.new()
	_rank_bar.custom_minimum_size = Vector2(0, 10)
	_rank_bar.max_value = 100.0
	_rank_bar.show_percentage = false
	r_vb.add_child(_rank_label)
	r_vb.add_child(_rank_bar)
	rank_pill.add_child(r_vb)
	top_bar.add_child(rank_pill)

	# Best Score pill
	var best_pill := PanelContainer.new()
	UITheme.style_pill(best_pill, Color(0.09, 0.11, 0.18, 0.80), UITheme.COL_BORDER_COOL, 20)
	var b_hb := HBoxContainer.new()
	b_hb.add_theme_constant_override("separation", 8)
	b_hb.add_child(UITheme.make_icon_rect("trophy.png", 26, UITheme.COL_GOLD))
	_best_val = Label.new()
	_best_val.text = "0"
	_best_val.add_theme_font_size_override("font_size", 26)
	_best_val.add_theme_color_override("font_color", UITheme.COL_CREAM)
	b_hb.add_child(_best_val)
	best_pill.add_child(b_hb)
	top_bar.add_child(best_pill)

	# Coins pill
	var coin_pill := PanelContainer.new()
	UITheme.style_pill(coin_pill, Color(0.09, 0.11, 0.18, 0.80), UITheme.COL_GOLD, 20)
	var c_hb := HBoxContainer.new()
	c_hb.add_theme_constant_override("separation", 8)
	c_hb.add_child(UITheme.make_icon_rect("coin.png", 26, UITheme.COL_GOLD))
	_coins_val = Label.new()
	_coins_val.text = "0"
	_coins_val.add_theme_font_size_override("font_size", 26)
	_coins_val.add_theme_color_override("font_color", UITheme.COL_GOLD)
	c_hb.add_child(_coins_val)
	coin_pill.add_child(c_hb)
	top_bar.add_child(coin_pill)

	# Settings gear icon button
	_settings_btn = Button.new()
	_settings_btn.custom_minimum_size = Vector2(78.0, 78.0)
	_settings_btn.text = ""
	UITheme.style_tactile_button(_settings_btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 22)
	UITheme.set_button_icon(_settings_btn, "gear.png", 36)
	_settings_btn.pressed.connect(func() -> void:
		ui_click_requested.emit()
		settings_requested.emit()
	)
	top_bar.add_child(_settings_btn)

	# --- OPEN HERO LOGO ---
	var logo_vb := VBoxContainer.new()
	logo_vb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	logo_vb.offset_top = 128.0
	logo_vb.offset_bottom = 278.0
	logo_vb.add_theme_constant_override("separation", 4)
	logo_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_view.add_child(logo_vb)

	var title := Label.new()
	title.text = "ECHO COURIER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var disp_font: Font = UITheme.get_display_font()
	if disp_font != null:
		title.add_theme_font_override("font", disp_font)
	title.add_theme_font_size_override("font_size", 86)
	title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.11, 0.96))
	title.add_theme_constant_override("outline_size", 14)
	logo_vb.add_child(title)

	var tag := Label.new()
	tag.text = "SUNSET EXPRESS  •  RACE YOUR ECHOES"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 24)
	tag.add_theme_color_override("font_color", UITheme.COL_CREAM)
	tag.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.11, 0.90))
	tag.add_theme_constant_override("outline_size", 7)
	logo_vb.add_child(tag)

	# --- FULL-WIDTH OPEN 3D HERO STAGE (Real 3D asphalt under tires!) ---
	var banner_scene: PackedScene = load("res://game/ui/animated_bike_banner.tscn") as PackedScene
	_banner = banner_scene.instantiate() as Control
	_banner.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_banner.anchor_top = 0.25
	_banner.anchor_bottom = 0.66
	_banner.offset_left = 0.0
	_banner.offset_right = 0.0
	_banner.offset_top = 0.0
	_banner.offset_bottom = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_view.add_child(_banner)

	# --- BOTTOM FLOATING ACTION DOCK ---
	var dock := VBoxContainer.new()
	dock.name = "ActionDock"
	dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 48.0
	dock.offset_right = -48.0
	dock.offset_top = -310.0
	dock.offset_bottom = -52.0
	dock.add_theme_constant_override("separation", 18)
	_main_view.add_child(dock)

	_play_btn = Button.new()
	_play_btn.text = "  RIDE NOW!"
	_play_btn.custom_minimum_size = Vector2(0.0, 118.0)
	_play_btn.add_theme_font_size_override("font_size", 46)
	UITheme.style_tactile_button(_play_btn, UITheme.COL_PRIMARY, UITheme.COL_PRIMARY_LIP, UITheme.COL_CREAM, 28)
	UITheme.set_button_icon(_play_btn, "play.png", 44)
	_play_btn.pressed.connect(func() -> void:
		ui_click_requested.emit()
		start_standard_requested.emit()
	)
	dock.add_child(_play_btn)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 16)
	dock.add_child(sub_row)

	_garage_btn = Button.new()
	_garage_btn.text = "GARAGE"
	_garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_garage_btn.custom_minimum_size = Vector2(0.0, 92.0)
	_garage_btn.add_theme_font_size_override("font_size", 30)
	UITheme.style_tactile_button(_garage_btn, UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, UITheme.COL_CREAM, 22)
	UITheme.set_button_icon(_garage_btn, "wrench.png", 34)
	_garage_btn.pressed.connect(func() -> void:
		ui_click_requested.emit()
		shop_requested.emit()
	)
	sub_row.add_child(_garage_btn)

	_modes_btn = Button.new()
	_modes_btn.text = "MODES"
	_modes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modes_btn.custom_minimum_size = Vector2(0.0, 92.0)
	_modes_btn.add_theme_font_size_override("font_size", 30)
	UITheme.style_tactile_button(_modes_btn, UITheme.COL_CORAL, UITheme.COL_CORAL_LIP, UITheme.COL_CREAM, 22)
	UITheme.set_button_icon(_modes_btn, "warning.png", 34)
	_modes_btn.pressed.connect(func() -> void:
		ui_click_requested.emit()
		_show_challenges()
	)
	sub_row.add_child(_modes_btn)

	# --- CHALLENGE PICKER OVERLAY ---
	_build_challenge_view()


func _build_challenge_view() -> void:
	_challenge_view = Control.new()
	_challenge_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_challenge_view.visible = false
	_root.add_child(_challenge_view)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.05, 0.09, 0.78)
	_challenge_view.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_challenge_view.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820.0, 0.0)
	UITheme.style_card(card, UITheme.COL_CORAL, UITheme.COL_BG_CARD, 28)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	margin.add_child(vb)

	var t := Label.new()
	t.text = "CHALLENGE MODES"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", UITheme.COL_GOLD)
	vb.add_child(t)

	_storm_best = _add_mode_card(vb, "ECHO STORM", "Starts with 4 Echoes • 1.5X Score & Coins", UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, GameConfig.ChallengeMode.ECHO_STORM)
	_blitz_best = _add_mode_card(vb, "ONE-HIT BLITZ", "1 crash = KO • 2X Coins", UITheme.COL_CORAL, UITheme.COL_CORAL_LIP, GameConfig.ChallengeMode.ONE_HIT_BLITZ)
	_nodash_best = _add_mode_card(vb, "NO-DASH RUSH", "Pure steering • +4.5s per dropoff", UITheme.COL_MINT, UITheme.COL_MINT_LIP, GameConfig.ChallengeMode.NO_DASH_RUSH)

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.custom_minimum_size = Vector2(0.0, 76.0)
	back_btn.add_theme_font_size_override("font_size", 28)
	UITheme.style_tactile_button(back_btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 16)
	UITheme.set_button_icon(back_btn, "home.png", 30)
	back_btn.pressed.connect(func() -> void:
		ui_click_requested.emit()
		_show_main()
	)
	vb.add_child(back_btn)


func _add_mode_card(parent: VBoxContainer, title: String, desc: String, col: Color, lip: Color, mode: GameConfig.ChallengeMode) -> Label:
	var card := PanelContainer.new()
	UITheme.style_card(card, col, UITheme.COL_BG_SUBTLE, 18)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 22)
	m.add_theme_constant_override("margin_right", 22)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_bottom", 16)
	card.add_child(m)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	m.add_child(hb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lt := Label.new()
	lt.text = title
	lt.add_theme_font_size_override("font_size", 30)
	lt.add_theme_color_override("font_color", col)
	var ld := Label.new()
	ld.text = desc
	ld.add_theme_font_size_override("font_size", 20)
	ld.add_theme_color_override("font_color", UITheme.COL_MUTED)
	var lbest := Label.new()
	lbest.text = "RECORD: 0"
	lbest.add_theme_font_size_override("font_size", 20)
	lbest.add_theme_color_override("font_color", UITheme.COL_GOLD)
	info.add_child(lt)
	info.add_child(ld)
	info.add_child(lbest)
	hb.add_child(info)

	var btn := Button.new()
	btn.text = "PLAY"
	btn.custom_minimum_size = Vector2(180.0, 74.0)
	btn.add_theme_font_size_override("font_size", 26)
	UITheme.style_tactile_button(btn, col, lip, UITheme.COL_BG_DARK if col == UITheme.COL_MINT else UITheme.COL_CREAM, 14)
	btn.pressed.connect(func() -> void:
		ui_click_requested.emit()
		challenge_requested.emit(mode)
	)
	hb.add_child(btn)

	parent.add_child(card)
	return lbest


func _process(delta: float) -> void:
	if not visible or _main_view == null or not _main_view.visible:
		return
	_pulse_time += delta
	var s: float = 1.0 + sin(_pulse_time * 3.8) * 0.022
	_play_btn.pivot_offset = _play_btn.size * 0.5
	_play_btn.scale = Vector2(s, s)


func _update_responsive_layout() -> void:
	if _main_view == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var is_landscape: bool = vp.x > vp.y
	var dock: Control = _main_view.get_node_or_null("ActionDock") as Control
	if dock != null:
		if is_landscape:
			dock.offset_left = vp.x * 0.22
			dock.offset_right = -vp.x * 0.22
			dock.offset_top = -260.0
			dock.offset_bottom = -28.0
		else:
			dock.offset_left = 48.0
			dock.offset_right = -48.0
			dock.offset_top = -310.0
			dock.offset_bottom = -52.0


func show_menu(best_score: int, _best_deliveries: int, total_coins: int, challenge_bests: Dictionary) -> void:
	_best_val.text = str(best_score)
	_coins_val.text = str(total_coins)

	if _rank_label != null and SaveManager != null:
		var rinfo: Dictionary = SaveManager.get_courier_rank_info()
		if bool(rinfo.get("maxed", false)):
			_rank_label.text = "LVL %d • %s" % [int(rinfo["level"]), str(rinfo["title"])]
		else:
			_rank_label.text = "LVL %d • %s (%d/%d)" % [int(rinfo["level"]), str(rinfo["title"]), int(rinfo["total_deliveries"]), int(rinfo["next_goal"])]
		_rank_bar.value = float(rinfo.get("progress", 0.0)) * 100.0

	if SaveManager != null and SaveManager.is_free_daily_crate_available():
		_garage_btn.text = "GARAGE • FREE!"
	else:
		_garage_btn.text = "GARAGE"

	_storm_best.text = "RECORD: %d" % int(challenge_bests.get(GameConfig.ChallengeMode.ECHO_STORM, 0))
	_blitz_best.text = "RECORD: %d" % int(challenge_bests.get(GameConfig.ChallengeMode.ONE_HIT_BLITZ, 0))
	_nodash_best.text = "RECORD: %d" % int(challenge_bests.get(GameConfig.ChallengeMode.NO_DASH_RUSH, 0))

	_update_responsive_layout()
	_show_main()
	visible = true


func hide_menu() -> void:
	visible = false


func _show_main() -> void:
	_main_view.visible = true
	_challenge_view.visible = false


func _show_challenges() -> void:
	_main_view.visible = false
	_challenge_view.visible = true
