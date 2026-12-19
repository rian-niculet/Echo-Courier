class_name ConsentPopup
extends CanvasLayer
## Google UMP-style GDPR / Privacy & Save Security consent dialog.
## Appears automatically on first launch and can be reopened from Settings & Privacy.

signal consent_finished(personalized: bool)

@onready var _main_view: VBoxContainer = $Root/CenterContainer/Card/Margin/VBox/MainView
@onready var _options_view: VBoxContainer = $Root/CenterContainer/Card/Margin/VBox/OptionsView

@onready var _consent_btn: Button = $Root/CenterContainer/Card/Margin/VBox/MainView/ConsentButton
@onready var _do_not_btn: Button = $Root/CenterContainer/Card/Margin/VBox/MainView/DoNotConsentButton
@onready var _manage_btn: Button = $Root/CenterContainer/Card/Margin/VBox/MainView/ManageButton

@onready var _personalized_toggle: CheckButton = $Root/CenterContainer/Card/Margin/VBox/OptionsView/PersonalizedRow/PersonalizedToggle
@onready var _save_choices_btn: Button = $Root/CenterContainer/Card/Margin/VBox/OptionsView/SaveChoicesButton
@onready var _back_options_btn: Button = $Root/CenterContainer/Card/Margin/VBox/OptionsView/BackOptionsButton


func _ready() -> void:
	visible = false
	_consent_btn.pressed.connect(func() -> void: _commit(true))
	_do_not_btn.pressed.connect(func() -> void: _commit(false))
	_manage_btn.pressed.connect(_show_options)
	_save_choices_btn.pressed.connect(func() -> void: _commit(_personalized_toggle.button_pressed))
	_back_options_btn.pressed.connect(_show_main)
	_personalized_toggle.toggled.connect(func(on: bool) -> void:
		_personalized_toggle.text = "ON" if on else "OFF"
	)


func open_consent() -> void:
	var privacy: Dictionary = SaveManager.get_privacy_settings()
	var is_pers: bool = bool(privacy.get("personalized_ads", false))
	_personalized_toggle.button_pressed = is_pers
	_personalized_toggle.text = "ON" if is_pers else "OFF"
	_show_main()
	visible = true


func _show_main() -> void:
	_main_view.visible = true
	_options_view.visible = false


func _show_options() -> void:
	_main_view.visible = false
	_options_view.visible = true


func _commit(personalized: bool) -> void:
	AdManager.set_personalized_ads(personalized)
	visible = false
	consent_finished.emit(personalized)
