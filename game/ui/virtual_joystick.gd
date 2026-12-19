class_name VirtualJoystick
extends Control
## Responsive multi-touch virtual joystick with floating thumb anchor inside its zone.
## Supports simultaneous Dash button presses and desktop mouse-touch emulation.

signal direction_changed(direction: Vector2)

@export var max_radius: float = 95.0
@export var deadzone: float = 0.14
@export var dynamic_anchor: bool = true
@export var base_color: Color = Color(0.25, 0.85, 1.0, 0.22)
@export var knob_color: Color = Color(0.32, 0.94, 1.0, 0.82)

var output: Vector2 = Vector2.ZERO
var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled:
			_reset_stick()

var _touch_index: int = -1
var _base_pos: Vector2 = Vector2.ZERO
var _knob_pos: Vector2 = Vector2.ZERO
var _kb_preview: Vector2 = Vector2.ZERO
var _kb_smoothed: Vector2 = Vector2.ZERO
var _pad_tex: Texture2D
var _nub_tex: Texture2D


func _ready() -> void:
	_pad_tex = UITheme.load_sprite("joy_pad.png")
	_nub_tex = UITheme.load_sprite("joy_nub.png")
	_reset_to_rest_position()
	resized.connect(_reset_to_rest_position)


func set_keyboard_preview(kb_vec: Vector2) -> void:
	_kb_preview = kb_vec.limit_length(1.0)


func _process(delta: float) -> void:
	if _touch_index != -1:
		return
	var next_v: Vector2 = _kb_smoothed.lerp(_kb_preview, clampf(delta * 18.0, 0.0, 1.0))
	if next_v.distance_squared_to(_kb_smoothed) > 0.00005 or next_v.length_squared() > 0.0001:
		_kb_smoothed = next_v
		if _kb_smoothed.length_squared() < 0.0004 and _kb_preview.length_squared() < 0.0004:
			_kb_smoothed = Vector2.ZERO
		_knob_pos = _base_pos + _kb_smoothed * max_radius
		queue_redraw()


func _reset_to_rest_position() -> void:
	_base_pos = size * 0.5
	_knob_pos = _base_pos
	queue_redraw()


func _reset_stick() -> void:
	_touch_index = -1
	output = Vector2.ZERO
	direction_changed.emit(output)
	_reset_to_rest_position()


func _input(event: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _touch_index == -1 and get_global_rect().has_point(touch.position):
				_touch_index = touch.index
				var local_pt: Vector2 = get_global_transform().affine_inverse() * touch.position
				if dynamic_anchor:
					# Clamp anchor inside control so the outer ring never clips outside bounds
					_base_pos = Vector2(
						clampf(local_pt.x, max_radius + 16.0, maxf(max_radius + 16.0, size.x - max_radius - 16.0)),
						clampf(local_pt.y, max_radius + 16.0, maxf(max_radius + 16.0, size.y - max_radius - 16.0))
					)
				else:
					_base_pos = size * 0.5
				_update_knob(local_pt)
				get_viewport().set_input_as_handled()
		elif touch.index == _touch_index:
			_reset_stick()
			get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			var local_pt: Vector2 = get_global_transform().affine_inverse() * drag.position
			_update_knob(local_pt)
			get_viewport().set_input_as_handled()


func _update_knob(local_pt: Vector2) -> void:
	var delta: Vector2 = local_pt - _base_pos
	var dist: float = delta.length()
	var clamped: Vector2 = delta.limit_length(max_radius)
	_knob_pos = _base_pos + clamped

	var strength: float = clampf(dist / max_radius, 0.0, 1.0)
	if strength <= deadzone:
		output = Vector2.ZERO
	else:
		var remapped: float = (strength - deadzone) / (1.0 - deadzone)
		output = delta.normalized() * remapped

	direction_changed.emit(output)
	queue_redraw()


func _draw() -> void:
	var ring_alpha: float = 0.72 if _touch_index != -1 else 0.38
	if _pad_tex != null:
		var pad_rect := Rect2(_base_pos - Vector2.ONE * max_radius, Vector2.ONE * (max_radius * 2.0))
		draw_texture_rect(_pad_tex, pad_rect, false, Color(base_color.r, base_color.g, base_color.b, ring_alpha))
	else:
		draw_circle(_base_pos, max_radius, base_color)
		draw_arc(_base_pos, max_radius, 0.0, TAU, 40, Color(knob_color.r, knob_color.g, knob_color.b, ring_alpha), 3.0)

	if _nub_tex != null:
		var nub_r: float = 42.0
		var nub_rect := Rect2(_knob_pos - Vector2.ONE * nub_r, Vector2.ONE * (nub_r * 2.0))
		draw_texture_rect(_nub_tex, nub_rect, false, knob_color)
	else:
		draw_circle(_knob_pos, 38.0, knob_color)
		draw_arc(_knob_pos, 38.0, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.7), 2.5)
