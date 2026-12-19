class_name SupplyCrateOverlay
extends Control
## CS:GO-style horizontal roulette crate opener with rarity tiers, mechanical
## tick cadence, slight off-center suspense landing, and equip/collect actions.

signal tick_sfx_requested
signal win_sfx_requested
signal closed(equipped_change: bool)

const CARD_W: float = 164.0
const CARD_H: float = 196.0
const CARD_GAP: float = 14.0
const CARD_STEP: float = CARD_W + CARD_GAP
const REEL_COUNT: int = 48
const WIN_INDEX: int = 38

var _card: PanelContainer
var _title_label: Label
var _sub_label: Label
var _viewport_box: PanelContainer
var _strip: Control
var _needle_overlay: _CrateNeedleOverlay
var _result_label: Label
var _result_sub: Label
var _equip_btn: Button
var _collect_btn: Button

var _spin_tween: Tween
var _spinning: bool = false
var _last_tick_idx: int = -1
var _win_item: Dictionary = {}
var _grant_result: Dictionary = {}
var _win_card_node: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.05, 0.09, 0.90)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	UITheme.style_card(_card, UITheme.COL_GOLD, UITheme.COL_BG_CARD, 28)
	center.add_child(_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	_card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "SUPPLY CRATE"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 40)
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	vbox.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.text = "Rolling courier drop..."
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.add_theme_font_size_override("font_size", 22)
	_sub_label.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vbox.add_child(_sub_label)

	# Clipped CS:GO roulette window
	_viewport_box = PanelContainer.new()
	_viewport_box.clip_contents = true
	_viewport_box.custom_minimum_size = Vector2(780.0, 232.0)
	UITheme.style_card(_viewport_box, UITheme.COL_BORDER_COOL, UITheme.COL_BG_DARK, 20)
	vbox.add_child(_viewport_box)

	var track_holder := Control.new()
	track_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track_holder.clip_contents = true
	_viewport_box.add_child(track_holder)

	_strip = Control.new()
	_strip.position = Vector2(0.0, 18.0)
	track_holder.add_child(_strip)

	_needle_overlay = _CrateNeedleOverlay.new()
	_needle_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_needle_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_holder.add_child(_needle_overlay)

	_result_label = Label.new()
	_result_label.text = ""
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_label.add_theme_font_size_override("font_size", 32)
	_result_label.add_theme_color_override("font_color", UITheme.COL_CREAM)
	vbox.add_child(_result_label)

	_result_sub = Label.new()
	_result_sub.text = ""
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.add_theme_font_size_override("font_size", 21)
	_result_sub.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vbox.add_child(_result_sub)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)
	vbox.add_child(btn_row)

	_equip_btn = Button.new()
	_equip_btn.custom_minimum_size = Vector2(280.0, 76.0)
	_equip_btn.text = "EQUIP & COLLECT"
	_equip_btn.add_theme_font_size_override("font_size", 24)
	_equip_btn.visible = false
	UITheme.style_tactile_button(_equip_btn, UITheme.COL_MINT, UITheme.COL_MINT_LIP, UITheme.COL_BG_DARK, 16)
	_equip_btn.pressed.connect(_on_equip_and_collect)
	btn_row.add_child(_equip_btn)

	_collect_btn = Button.new()
	_collect_btn.custom_minimum_size = Vector2(240.0, 76.0)
	_collect_btn.text = "COLLECT"
	_collect_btn.add_theme_font_size_override("font_size", 24)
	_collect_btn.visible = false
	UITheme.style_tactile_button(_collect_btn, UITheme.COL_PRIMARY, UITheme.COL_PRIMARY_LIP, UITheme.COL_CREAM, 16)
	_collect_btn.pressed.connect(_on_collect_only)
	btn_row.add_child(_collect_btn)


func _update_responsive_layout() -> void:
	if _card == null or _viewport_box == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x > vp.y:
		_card.custom_minimum_size = Vector2(1040.0, 560.0)
		_viewport_box.custom_minimum_size = Vector2(960.0, 232.0)
	else:
		_card.custom_minimum_size = Vector2(880.0, 580.0)
		_viewport_box.custom_minimum_size = Vector2(810.0, 232.0)


func open_crate_roll(win_item: Dictionary, grant_result: Dictionary, source_label: String) -> void:
	_win_item = win_item.duplicate(true)
	_grant_result = grant_result.duplicate(true)
	_title_label.text = "SUPPLY CRATE"
	_sub_label.text = source_label
	_result_label.text = "Spinning..."
	_result_label.add_theme_color_override("font_color", UITheme.COL_MUTED)
	_result_sub.text = "Win bike paints, trails, helmets, or coins"
	_equip_btn.visible = false
	_collect_btn.visible = false

	visible = true
	_update_responsive_layout()
	call_deferred("_start_roulette_spin")


func _start_roulette_spin() -> void:
	if _spin_tween != null and _spin_tween.is_valid():
		_spin_tween.kill()
	for c: Node in _strip.get_children():
		c.queue_free()
	_win_card_node = null

	var pool: Array[Dictionary] = SkinCatalog.get_supply_crate_pool()
	for i: int in range(REEL_COUNT):
		var item: Dictionary = _win_item if i == WIN_INDEX else _pick_visual_slot(pool)
		var slot := _build_reel_card(item)
		slot.position = Vector2(float(i) * CARD_STEP, 0.0)
		_strip.add_child(slot)
		if i == WIN_INDEX:
			_win_card_node = slot

	var box_w: float = maxf(680.0, _viewport_box.size.x)
	var center_x: float = box_w * 0.5
	var start_x: float = center_x - 2.2 * CARD_STEP
	# Slight off-center jitter inside the winning slot for authentic CS:GO suspense
	var jitter: float = randf_range(-0.32, 0.32) * CARD_W
	var win_center_offset: float = float(WIN_INDEX) * CARD_STEP + CARD_W * 0.5 + jitter
	var target_x: float = center_x - win_center_offset

	_strip.position = Vector2(start_x, 18.0)
	_last_tick_idx = -1
	_spinning = true

	_spin_tween = create_tween()
	_spin_tween.tween_property(_strip, "position:x", target_x, 4.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_spin_tween.finished.connect(_on_spin_finished)


func _pick_visual_slot(pool: Array[Dictionary]) -> Dictionary:
	# Biased slightly toward cosmetics on the reel so near-misses feel exciting,
	# while actual outcome probability remains governed by roll_supply_crate_reward().
	var total: float = 0.0
	for it: Dictionary in pool:
		var w: float = float(it.get("weight", 1.0))
		if str(it.get("kind", "coins")) != "coins":
			w *= 1.35
		total += w
	var pick: float = randf() * total
	var acc: float = 0.0
	for it: Dictionary in pool:
		var w: float = float(it.get("weight", 1.0))
		if str(it.get("kind", "coins")) != "coins":
			w *= 1.35
		acc += w
		if pick <= acc:
			return it
	return pool[0]


func _process(_delta: float) -> void:
	if not _spinning or not visible:
		return
	var box_w: float = maxf(680.0, _viewport_box.size.x)
	var center_x: float = box_w * 0.5
	var idx: int = int(floor((center_x - _strip.position.x) / CARD_STEP))
	if idx != _last_tick_idx:
		_last_tick_idx = idx
		tick_sfx_requested.emit()
		_needle_overlay.pulse()


func _on_spin_finished() -> void:
	_spinning = false
	win_sfx_requested.emit()

	if is_instance_valid(_win_card_node):
		_win_card_node.pivot_offset = Vector2(CARD_W * 0.5, CARD_H * 0.5)
		var pop := create_tween()
		pop.tween_property(_win_card_node, "scale", Vector2(1.08, 1.08), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var kind: String = str(_win_item.get("kind", "coins"))
	var item_name: String = str(_win_item.get("name", "Reward"))
	var unlocked_new: bool = bool(_grant_result.get("unlocked_new", false))
	var coins_gained: int = int(_grant_result.get("coins_granted", 0))
	var rarity_col: Color = _rarity_color(str(_win_item.get("rarity", "common")))

	if kind != "coins" and unlocked_new:
		_result_label.text = "UNLOCKED: %s!" % item_name.to_upper()
		_result_label.add_theme_color_override("font_color", rarity_col)
		_result_sub.text = "New %s added to your Garage!" % _kind_label(kind)
		_equip_btn.visible = true
	elif kind != "coins":
		_result_label.text = "%s (OWNED)" % item_name.to_upper()
		_result_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
		_result_sub.text = "Duplicate converted into +%d Coins!" % coins_gained
		_equip_btn.visible = false
	else:
		_result_label.text = "+%d COINS!" % coins_gained
		_result_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
		_result_sub.text = "Added to your courier bank."
		_equip_btn.visible = false

	_collect_btn.visible = true


func _on_equip_and_collect() -> void:
	var kind: String = str(_grant_result.get("kind", ""))
	var item_id: String = str(_grant_result.get("id", ""))
	match kind:
		"skin":
			SaveManager.equip_skin(item_id)
		"trail":
			SaveManager.equip_trail(item_id)
		"helmet":
			SaveManager.equip_helmet(item_id)
	visible = false
	closed.emit(true)


func _on_collect_only() -> void:
	visible = false
	closed.emit(false)


func _build_reel_card(item: Dictionary) -> PanelContainer:
	var rar_col: Color = _rarity_color(str(item.get("rarity", "common")))
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_W, CARD_H)
	card.size = Vector2(CARD_W, CARD_H)
	UITheme.style_card(card, rar_col, UITheme.COL_BG_SUBTLE, 16)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	# Rarity tag strip
	var tag := Label.new()
	tag.text = _kind_label(str(item.get("kind", "coins"))).to_upper()
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 15)
	tag.add_theme_color_override("font_color", rar_col)
	vbox.add_child(tag)

	# Center preview swatch / icon
	var preview_center := CenterContainer.new()
	vbox.add_child(preview_center)

	var kind: String = str(item.get("kind", "coins"))
	var col: Color = item.get("color", UITheme.COL_GOLD) as Color
	var acc: Color = item.get("accent", UITheme.COL_CREAM) as Color

	if kind == "coins":
		preview_center.add_child(UITheme.make_icon_rect("coin.png", 68, UITheme.COL_GOLD))
	elif kind == "trail":
		var pill := PanelContainer.new()
		pill.custom_minimum_size = Vector2(96.0, 42.0)
		UITheme.style_card(pill, acc, Color(col.r, col.g, col.b, 1.0), 20)
		preview_center.add_child(pill)
	elif kind == "helmet":
		var helm := PanelContainer.new()
		helm.custom_minimum_size = Vector2(68.0, 68.0)
		UITheme.style_card(helm, acc, col, 30)
		preview_center.add_child(helm)
	else:
		var paint := PanelContainer.new()
		paint.custom_minimum_size = Vector2(68.0, 68.0)
		UITheme.style_card(paint, acc, col, 16)
		preview_center.add_child(paint)

	var lbl := Label.new()
	lbl.text = str(item.get("name", ""))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(CARD_W - 18.0, 44.0)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", UITheme.COL_CREAM)
	vbox.add_child(lbl)

	return card


func _rarity_color(rarity: String) -> Color:
	match rarity:
		"rare":
			return UITheme.COL_PRIMARY
		"uncommon":
			return UITheme.COL_SECONDARY
		_:
			return UITheme.COL_GOLD


func _kind_label(kind: String) -> String:
	match kind:
		"skin":
			return "Bike Paint"
		"trail":
			return "Trail"
		"helmet":
			return "Helmet"
		_:
			return "Coins"


class _CrateNeedleOverlay extends Control:
	var _pulse_alpha: float = 0.0

	func pulse() -> void:
		_pulse_alpha = 1.0
		queue_redraw()

	func _process(delta: float) -> void:
		if _pulse_alpha > 0.0:
			_pulse_alpha = maxf(0.0, _pulse_alpha - delta * 6.0)
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 20.0 or h <= 20.0:
			return
		var cx: float = w * 0.5
		# Subtle side vignette shading
		draw_rect(Rect2(0.0, 0.0, 68.0, h), Color(0.04, 0.05, 0.09, 0.55), true)
		draw_rect(Rect2(w - 68.0, 0.0, 68.0, h), Color(0.04, 0.05, 0.09, 0.55), true)

		# Center needle glow & line
		var glow_col := Color(1.0, 0.78, 0.24, 0.28 + _pulse_alpha * 0.35)
		draw_line(Vector2(cx, 0.0), Vector2(cx, h), glow_col, 10.0)
		draw_line(Vector2(cx, 0.0), Vector2(cx, h), Color(1.0, 0.88, 0.34, 0.98), 3.5)

		# Top & bottom pointer triangles
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 12.0, 0.0), Vector2(cx + 12.0, 0.0), Vector2(cx, 16.0)
		]), Color(1.0, 0.78, 0.24, 1.0))
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 12.0, h), Vector2(cx + 12.0, h), Vector2(cx, h - 16.0)
		]), Color(1.0, 0.78, 0.24, 1.0))
