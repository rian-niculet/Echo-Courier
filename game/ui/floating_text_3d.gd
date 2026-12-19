class_name FloatingText3D
extends Node3D
## Billboard 3D floating arcade popup for deliveries, close calls, and Echo hits.

@onready var _label: Label3D = $Label3D


func setup(text: String, color: Color, world_pos: Vector3, font_size: int = 56) -> void:
	global_position = world_pos
	var disp_font: Font = UITheme.get_display_font()
	if disp_font != null:
		_label.font = disp_font
	_label.text = text
	_label.modulate = color
	_label.font_size = font_size

	scale = Vector3(0.5, 0.5, 0.5)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector3(1.1, 1.1, 1.1), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "global_position", world_pos + Vector3(0.0, 2.2, 0.0), 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_label, "modulate:a", 0.0, 0.35).set_delay(0.4)
	tween.tween_property(_label, "outline_modulate:a", 0.0, 0.35).set_delay(0.4)
	tween.chain().tween_callback(queue_free)
