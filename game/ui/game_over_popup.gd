class_name GameOverPopup
extends CanvasLayer
## Tactile Sunset-Arcade Run Summary with animated score count-up,
## rewarded Revive / 2x Coins, and instant Retry.

signal retry_requested
signal menu_requested
signal revive_ad_requested
signal double_coins_ad_requested
signal clear_echoes_requested

@onready var _panel: PanelContainer = $Root/CenterContainer/Card
@onready var _stats_panel: PanelContainer = $Root/CenterContainer/Card/Margin/VBox/StatsPanel
@onready var _title: Label = $Root/CenterContainer/Card/Margin/VBox/Title
@onready var _mode_label: Label = $Root/CenterContainer/Card/Margin/VBox/ModeLabel
@onready var _best_badge: Label = $Root/CenterContainer/Card/Margin/VBox/BestBadge
@onready var _score_value: Label = $Root/CenterContainer/Card/Margin/VBox/StatsPanel/StatsGrid/ScoreValue
@onready var _best_value: Label = $Root/CenterContainer/Card/Margin/VBox/StatsPanel/StatsGrid/BestValue
@onready var _deliveries_value: Label = $Root/CenterContainer/Card/Margin/VBox/StatsPanel/StatsGrid/DeliveriesValue
@onready var _near_miss_value: Label = $Root/CenterContainer/Card/Margin/VBox/StatsPanel/StatsGrid/NearMissValue
@onready var _coins_value: Label = $Root/CenterContainer/Card/Margin/VBox/StatsPanel/StatsGrid/CoinsValue
@onready var _revive_button: Button = $Root/CenterContainer/Card/Margin/VBox/AdRow/ReviveButton
@onready var _double_button: Button = $Root/CenterContainer/Card/Margin/VBox/AdRow/DoubleCoinsButton
@onready var _retry_button: Button = $Root/CenterContainer/Card/Margin/VBox/RetryButton
@onready var _menu_button: Button = $Root/CenterContainer/Card/Margin/VBox/MenuButton

var _display_score: int = 0
var _reset_echoes_btn: Button
var _echo_count: int = 0
var _confirm_clear_armed: bool = false
var _confirm_timer: float = 0.0


func _ready() -> void:
	visible = false
	UITheme.style_card(_panel, UITheme.COL_BORDER_WARM, UITheme.COL_BG_CARD, 26)
	UITheme.style_card(_stats_panel, UITheme.COL_BORDER_COOL, UITheme.COL_BG_SUBTLE, 18)
	UITheme.style_tactile_button(_revive_button, UITheme.COL_MINT, UITheme.COL_MINT_LIP, UITheme.COL_BG_DARK, 14)
	UITheme.style_tactile_button(_double_button, UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, UITheme.COL_CREAM, 14)
	UITheme.style_tactile_button(_retry_button, UITheme.COL_PRIMARY, UITheme.COL_PRIMARY_LIP, UITheme.COL_CREAM, 18)
	UITheme.style_tactile_button(_menu_button, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 16)
	UITheme.set_button_icon(_revive_button, "video_ad.png", 26)
	UITheme.set_button_icon(_double_button, "coin.png", 26)
	UITheme.set_button_icon(_retry_button, "retry.png", 36)
	UITheme.set_button_icon(_menu_button, "home.png", 30)

	_revive_button.pressed.connect(func() -> void:
		_revive_button.disabled = true
		revive_ad_requested.emit()
	)
	_double_button.pressed.connect(func() -> void:
		_double_button.disabled = true
		double_coins_ad_requested.emit()
	)
	_retry_button.pressed.connect(func() -> void: retry_requested.emit())
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())
	_build_reset_echoes_button()


func _build_reset_echoes_button() -> void:
	var vbox: VBoxContainer = $Root/CenterContainer/Card/Margin/VBox
	_reset_echoes_btn = Button.new()
	_reset_echoes_btn.custom_minimum_size = Vector2(0.0, 68.0)
	_reset_echoes_btn.add_theme_font_size_override("font_size", 24)
	UITheme.style_tactile_button(_reset_echoes_btn, UITheme.COL_CORAL, UITheme.COL_CORAL_LIP, UITheme.COL_CREAM, 14)
	UITheme.set_button_icon(_reset_echoes_btn, "warning.png", 26)
	_reset_echoes_btn.pressed.connect(_on_reset_echoes_pressed)
	vbox.add_child(_reset_echoes_btn)
	vbox.move_child(_reset_echoes_btn, _menu_button.get_index())


func _process(delta: float) -> void:
	if _confirm_clear_armed:
		_confirm_timer -= delta
		if _confirm_timer <= 0.0:
			_confirm_clear_armed = false
			_refresh_reset_echoes_label()


func _refresh_reset_echoes_label() -> void:
	if _reset_echoes_btn == null:
		return
	if _echo_count <= 0:
		_reset_echoes_btn.visible = false
		_reset_echoes_btn.disabled = true
	elif _confirm_clear_armed:
		var bonus: float = 1.0 + float(_echo_count) * 0.20
		_reset_echoes_btn.visible = true
		_reset_echoes_btn.disabled = false
		_reset_echoes_btn.text = "TAP AGAIN TO RESET (LOSES x%.1f!)" % bonus
	else:
		var bonus: float = 1.0 + float(_echo_count) * 0.20
		_reset_echoes_btn.visible = true
		_reset_echoes_btn.disabled = false
		_reset_echoes_btn.text = "RESET ECHOES (%d • x%.1f BONUS)" % [_echo_count, bonus]


func _on_reset_echoes_pressed() -> void:
	if _echo_count <= 0:
		return
	if not _confirm_clear_armed:
		_confirm_clear_armed = true
		_confirm_timer = 3.5
		_refresh_reset_echoes_label()
		return
	_confirm_clear_armed = false
	_echo_count = 0
	clear_echoes_requested.emit()
	_reset_echoes_btn.text = "ECHOES CLEARED (x1.0)"
	_reset_echoes_btn.disabled = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible or AdManager.is_busy():
		return
	if event.is_action_pressed("retry") or event.is_action_pressed("dash"):
		retry_requested.emit()
		get_viewport().set_input_as_handled()


func show_summary(score: int, best_score: int, is_new_best: bool, deliveries: int, near_misses: int, coins_earned: int, mode_title: String = "STANDARD RUN", end_title: String = "SHIFT COMPLETE!", can_revive: bool = false, rankup_msg: String = "", recorded_echo_count: int = 0) -> void:
	_echo_count = maxi(0, recorded_echo_count)
	_confirm_clear_armed = false
	_refresh_reset_echoes_label()
	_title.text = end_title
	_mode_label.text = mode_title
	if rankup_msg != "":
		_best_badge.visible = true
		_best_badge.text = rankup_msg
	else:
		_best_badge.visible = is_new_best
		_best_badge.text = "NEW RECORD!"
	_score_value.text = "0"
	_best_value.text = str(best_score)
	_deliveries_value.text = str(deliveries)
	_near_miss_value.text = str(near_misses)
	_coins_value.text = "+%d" % coins_earned

	_revive_button.visible = can_revive
	_revive_button.disabled = false
	_double_button.visible = coins_earned > 0
	_double_button.disabled = false
	_double_button.text = "2X COINS (+%d)" % coins_earned

	visible = true
	var panel_sz: Vector2 = _panel.size if _panel.size.y > 0.0 else _panel.get_combined_minimum_size()
	_panel.pivot_offset = panel_sz * 0.5
	_panel.scale = Vector2(0.86, 0.86)
	var tween := create_tween()
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_display_score = 0
	var count_tween := create_tween()
	count_tween.tween_method(func(val: int) -> void: _score_value.text = str(val), 0, score, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func mark_coins_doubled(total_coins_earned: int) -> void:
	_coins_value.text = "+%d (2X!)" % total_coins_earned
	_double_button.visible = false


func hide_popup() -> void:
	visible = false
