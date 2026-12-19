class_name SettingsUI
extends CanvasLayer
## Handcrafted Sunset-Arcade Options & Privacy modal.

signal settings_changed(settings: Dictionary)
signal clear_echoes_requested
signal privacy_popup_requested
signal closed

@onready var _card: PanelContainer = $Root/CenterContainer/Card
@onready var _sfx_toggle: CheckButton = $Root/CenterContainer/Card/Margin/VBox/SfxCard/Row/SfxToggle
@onready var _shake_toggle: CheckButton = $Root/CenterContainer/Card/Margin/VBox/ShakeCard/Row/ShakeToggle
@onready var _hitstop_toggle: CheckButton = $Root/CenterContainer/Card/Margin/VBox/HitstopCard/Row/HitstopToggle
@onready var _joystick_toggle: CheckButton = $Root/CenterContainer/Card/Margin/VBox/JoystickCard/Row/JoystickToggle
@onready var _privacy_btn: Button = $Root/CenterContainer/Card/Margin/VBox/PrivacyButton
@onready var _clear_echoes_btn: Button = $Root/CenterContainer/Card/Margin/VBox/ClearEchoesButton
@onready var _close_btn: Button = $Root/CenterContainer/Card/Margin/VBox/CloseButton

var _suppress_signals: bool = false
var _music_toggle: CheckButton
var _atmosphere_btn: Button
const ATMOSPHERE_MODES: Array[String] = ["auto", "day", "sunset", "night", "rain"]
var _atmosphere_idx: int = 0
var _echo_count: int = 0
var _confirm_clear_armed: bool = false
var _confirm_timer: float = 0.0


func _ready() -> void:
	visible = false
	UITheme.style_card(_card, UITheme.COL_BORDER_WARM, UITheme.COL_BG_CARD, 26)
	var vbox: VBoxContainer = $Root/CenterContainer/Card/Margin/VBox
	for c_name: String in ["SfxCard", "ShakeCard", "HitstopCard", "JoystickCard"]:
		var p: PanelContainer = vbox.get_node(c_name) as PanelContainer
		UITheme.style_card(p, UITheme.COL_BORDER_COOL, UITheme.COL_BG_SUBTLE, 14)

	# Build Sunset Synth Music toggle card right beneath SfxCard
	var music_card := PanelContainer.new()
	UITheme.style_card(music_card, UITheme.COL_BORDER_COOL, UITheme.COL_BG_SUBTLE, 14)
	var m_row := HBoxContainer.new()
	var m_lbl := Label.new()
	m_lbl.text = "  Synthwave Music"
	m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_lbl.add_theme_font_size_override("font_size", 26)
	_music_toggle = CheckButton.new()
	_music_toggle.button_pressed = true
	_music_toggle.text = "ON"
	_music_toggle.add_theme_font_size_override("font_size", 24)
	_music_toggle.toggled.connect(_on_any_toggled)
	m_row.add_child(m_lbl)
	m_row.add_child(_music_toggle)
	music_card.add_child(m_row)
	vbox.add_child(music_card)
	vbox.move_child(music_card, vbox.get_node("SfxCard").get_index() + 1)

	# Atmosphere lock cycle button (AUTO / DAY / SUNSET / NIGHT / RAIN)
	var atm_card := PanelContainer.new()
	UITheme.style_card(atm_card, UITheme.COL_BORDER_COOL, UITheme.COL_BG_SUBTLE, 14)
	var a_row := HBoxContainer.new()
	var a_lbl := Label.new()
	a_lbl.text = "  Sky & Weather"
	a_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_lbl.add_theme_font_size_override("font_size", 26)
	_atmosphere_btn = Button.new()
	_atmosphere_btn.custom_minimum_size = Vector2(180, 56)
	_atmosphere_btn.text = "AUTO"
	_atmosphere_btn.add_theme_font_size_override("font_size", 22)
	UITheme.style_tactile_button(_atmosphere_btn, UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, UITheme.COL_CREAM, 12)
	_atmosphere_btn.pressed.connect(func() -> void:
		_atmosphere_idx = (_atmosphere_idx + 1) % ATMOSPHERE_MODES.size()
		_atmosphere_btn.text = ATMOSPHERE_MODES[_atmosphere_idx].to_upper()
		_on_any_toggled(true)
	)
	a_row.add_child(a_lbl)
	a_row.add_child(_atmosphere_btn)
	atm_card.add_child(a_row)
	vbox.add_child(atm_card)
	vbox.move_child(atm_card, music_card.get_index() + 1)

	UITheme.style_tactile_button(_privacy_btn, UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, UITheme.COL_CREAM, 14)
	UITheme.style_tactile_button(_clear_echoes_btn, UITheme.COL_CORAL, UITheme.COL_CORAL_LIP, UITheme.COL_CREAM, 14)
	UITheme.style_tactile_button(_close_btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 16)
	UITheme.set_button_icon(_privacy_btn, "unlocked.png", 28)
	UITheme.set_button_icon(_clear_echoes_btn, "warning.png", 28)
	UITheme.set_button_icon(_close_btn, "home.png", 30)

	_sfx_toggle.toggled.connect(_on_any_toggled)
	_shake_toggle.toggled.connect(_on_any_toggled)
	_hitstop_toggle.toggled.connect(_on_any_toggled)
	_joystick_toggle.toggled.connect(_on_any_toggled)
	_privacy_btn.pressed.connect(func() -> void: privacy_popup_requested.emit())
	_clear_echoes_btn.visible = false
	_clear_echoes_btn.pressed.connect(_on_clear_echoes_pressed)
	_close_btn.pressed.connect(_on_close_pressed)


func _process(delta: float) -> void:
	if _confirm_clear_armed:
		_confirm_timer -= delta
		if _confirm_timer <= 0.0:
			_confirm_clear_armed = false
			_refresh_clear_echoes_label()


func open_settings(current: Dictionary, recorded_echo_count: int = 0) -> void:
	_echo_count = maxi(0, recorded_echo_count)
	_confirm_clear_armed = false
	_suppress_signals = true
	_sfx_toggle.button_pressed = current.get("sfx_enabled", true)
	if _music_toggle != null:
		_music_toggle.button_pressed = current.get("music_enabled", true)
	var cur_am: String = str(current.get("atmosphere_mode", "auto"))
	_atmosphere_idx = maxi(0, ATMOSPHERE_MODES.find(cur_am))
	if _atmosphere_btn != null:
		_atmosphere_btn.text = ATMOSPHERE_MODES[_atmosphere_idx].to_upper()
	_shake_toggle.button_pressed = current.get("shake_enabled", true)
	_hitstop_toggle.button_pressed = current.get("hitstop_enabled", true)
	_joystick_toggle.button_pressed = current.get("joystick_dynamic", true)
	_sync_toggle_labels()
	refresh_privacy_label()
	_refresh_clear_echoes_label()
	_suppress_signals = false
	visible = true
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2(0.94, 0.94)
	create_tween().tween_property(_card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_clear_echoes_label() -> void:
	if _echo_count <= 0:
		_clear_echoes_btn.text = "NO RECORDED ECHOES (x1.0)"
		_clear_echoes_btn.disabled = true
	elif _confirm_clear_armed:
		var bonus: float = 1.0 + float(_echo_count) * 0.20
		_clear_echoes_btn.text = "TAP AGAIN TO RESET (LOSES x%.1f!)" % bonus
		_clear_echoes_btn.disabled = false
	else:
		var bonus: float = 1.0 + float(_echo_count) * 0.20
		_clear_echoes_btn.text = "RESET ECHOES (%d • x%.1f BONUS)" % [_echo_count, bonus]
		_clear_echoes_btn.disabled = false


func _on_clear_echoes_pressed() -> void:
	if _echo_count <= 0:
		return
	if not _confirm_clear_armed:
		_confirm_clear_armed = true
		_confirm_timer = 3.5
		_refresh_clear_echoes_label()
		return
	_confirm_clear_armed = false
	_echo_count = 0
	clear_echoes_requested.emit()
	_clear_echoes_btn.text = "ECHOES CLEARED (x1.0)"
	_clear_echoes_btn.disabled = true


func refresh_privacy_label() -> void:
	var privacy: Dictionary = SaveManager.get_privacy_settings()
	var mode_str: String = "Personalized" if bool(privacy.get("personalized_ads", false)) else "Non-Personalized"
	_privacy_btn.text = "PRIVACY & CONSENT (%s)" % mode_str


func _on_any_toggled(_pressed: bool) -> void:
	if _suppress_signals:
		return
	_sync_toggle_labels()
	settings_changed.emit({
		"sfx_enabled": _sfx_toggle.button_pressed,
		"music_enabled": _music_toggle.button_pressed if _music_toggle != null else true,
		"atmosphere_mode": ATMOSPHERE_MODES[_atmosphere_idx],
		"shake_enabled": _shake_toggle.button_pressed,
		"hitstop_enabled": _hitstop_toggle.button_pressed,
		"joystick_dynamic": _joystick_toggle.button_pressed,
	})


func _sync_toggle_labels() -> void:
	_sfx_toggle.text = "ON" if _sfx_toggle.button_pressed else "OFF"
	if _music_toggle != null:
		_music_toggle.text = "ON" if _music_toggle.button_pressed else "OFF"
	_shake_toggle.text = "ON" if _shake_toggle.button_pressed else "OFF"
	_hitstop_toggle.text = "ON" if _hitstop_toggle.button_pressed else "OFF"
	_joystick_toggle.text = "ON" if _joystick_toggle.button_pressed else "OFF"


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
