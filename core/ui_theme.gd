class_name UITheme
extends RefCounted
## Handcrafted Sunset-Arcade UI styling helpers (tactile 3D pushable buttons, cards, badges, OFL fonts).

const ModelLibrary = preload("res://core/model_library.gd")

const COL_BG_DARK: Color = Color(0.09, 0.10, 0.15, 0.96)
const COL_BG_CARD: Color = Color(0.13, 0.145, 0.21, 0.97)
const COL_BG_SUBTLE: Color = Color(0.17, 0.19, 0.27, 0.95)
const COL_BORDER_WARM: Color = Color(0.98, 0.62, 0.28, 0.85)
const COL_BORDER_COOL: Color = Color(0.32, 0.40, 0.56, 0.75)

const COL_PRIMARY: Color = Color(1.0, 0.48, 0.18, 1.0)        # Sunburst Tangerine
const COL_PRIMARY_LIP: Color = Color(0.72, 0.26, 0.06, 1.0)
const COL_SECONDARY: Color = Color(0.20, 0.72, 0.96, 1.0)      # Sky Courier
const COL_SECONDARY_LIP: Color = Color(0.10, 0.44, 0.68, 1.0)
const COL_MINT: Color = Color(0.18, 0.84, 0.60, 1.0)           # Mint Boost
const COL_MINT_LIP: Color = Color(0.09, 0.52, 0.36, 1.0)
const COL_CORAL: Color = Color(0.95, 0.28, 0.42, 1.0)          # Challenge Coral
const COL_CORAL_LIP: Color = Color(0.62, 0.13, 0.24, 1.0)
const COL_SLATE: Color = Color(0.21, 0.24, 0.33, 1.0)
const COL_SLATE_LIP: Color = Color(0.12, 0.14, 0.21, 1.0)

const COL_GOLD: Color = Color(1.0, 0.82, 0.24, 1.0)
const COL_GOLD_LIP: Color = Color(0.72, 0.50, 0.06, 1.0)
const COL_CREAM: Color = Color(0.98, 0.96, 0.92, 1.0)
const COL_MUTED: Color = Color(0.68, 0.73, 0.84, 1.0)


static func style_card(panel: PanelContainer, border_col: Color = COL_BORDER_COOL, bg_col: Color = COL_BG_CARD, radius: int = 24) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 6
	sb.border_color = border_col
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.shadow_color = Color(0.02, 0.03, 0.06, 0.45)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", sb)


static func style_tactile_button(btn: Button, fill_col: Color, lip_col: Color, text_col: Color = COL_CREAM, radius: int = 16) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = fill_col
	normal.border_width_bottom = 7
	normal.border_color = lip_col
	normal.corner_radius_top_left = radius
	normal.corner_radius_top_right = radius
	normal.corner_radius_bottom_right = radius
	normal.corner_radius_bottom_left = radius
	normal.content_margin_top = 10
	normal.content_margin_bottom = 14
	normal.content_margin_left = 18
	normal.content_margin_right = 18

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill_col.lightened(0.08)

	var pressed := StyleBoxFlat.new()
	pressed.bg_color = fill_col.darkened(0.06)
	pressed.border_width_bottom = 2
	pressed.border_color = lip_col
	pressed.corner_radius_top_left = radius
	pressed.corner_radius_top_right = radius
	pressed.corner_radius_bottom_right = radius
	pressed.corner_radius_bottom_left = radius
	pressed.content_margin_top = 14
	pressed.content_margin_bottom = 10
	pressed.content_margin_left = 18
	pressed.content_margin_right = 18

	var disabled := StyleBoxFlat.new()
	disabled.bg_color = Color(0.18, 0.20, 0.26, 0.7)
	disabled.border_width_bottom = 3
	disabled.border_color = Color(0.11, 0.12, 0.16, 0.7)
	disabled.corner_radius_top_left = radius
	disabled.corner_radius_top_right = radius
	disabled.corner_radius_bottom_right = radius
	disabled.corner_radius_bottom_left = radius
	disabled.content_margin_top = 10
	disabled.content_margin_bottom = 12
	disabled.content_margin_left = 18
	disabled.content_margin_right = 18

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.66, 0.8))
	btn.focus_mode = Control.FOCUS_NONE


static func style_pill(panel: PanelContainer, bg_col: Color = COL_BG_SUBTLE, border_col: Color = COL_BORDER_COOL, radius: int = 999) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 3
	sb.border_color = border_col
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)


static func load_sprite(file_name: String) -> Texture2D:
	var path: String = "res://assets/sprites/" + file_name
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


static func set_button_icon(btn: Button, file_name: String, max_px: int = 34) -> void:
	var tex: Texture2D = load_sprite(file_name)
	if tex == null:
		return
	btn.icon = tex
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", max_px)


static func make_icon_rect(file_name: String, px: int = 28, tint: Color = COL_CREAM) -> TextureRect:
	var icon_rect := TextureRect.new()
	icon_rect.texture = load_sprite(file_name)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.custom_minimum_size = Vector2(px, px)
	icon_rect.modulate = tint
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon_rect


static func get_body_font() -> Font:
	return ModelLibrary.load_font("res://assets/fonts/Fredoka.ttf")


static func get_display_font() -> Font:
	var disp: Font = ModelLibrary.load_font("res://assets/fonts/LilitaOne-Regular.ttf")
	return disp if disp != null else get_body_font()


static func apply_arcade_fonts(canvas_layers: Array) -> void:
	var body_font: Font = get_body_font()
	if body_font == null:
		return
	var shared_theme := Theme.new()
	shared_theme.default_font = body_font
	for layer_node: Variant in canvas_layers:
		if layer_node is Node:
			for c: Node in (layer_node as Node).get_children():
				if c is Control and (c as Control).theme == null:
					(c as Control).theme = shared_theme
