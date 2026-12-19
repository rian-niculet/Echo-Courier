class_name MetaShopUI
extends CanvasLayer
## Handcrafted Courier Garage: segmented upgrade pip cards, bike skin swatches,
## progress-bar Daily Contracts, and Google Play IAP store.

const SupplyCrateOverlayClass = preload("res://game/ui/supply_crate_overlay.gd")

signal closed
signal coin_sfx_requested
signal crate_tick_sfx_requested
signal crate_win_sfx_requested

@onready var _card: PanelContainer = $Root/CenterContainer/Card
@onready var _coins_pill: PanelContainer = $Root/CenterContainer/Card/Margin/VBox/Header/CoinsPill
@onready var _streak_pill: PanelContainer = $Root/CenterContainer/Card/Margin/VBox/Header/StreakPill
@onready var _coins_label: Label = $Root/CenterContainer/Card/Margin/VBox/Header/CoinsPill/CoinsLabel
@onready var _streak_label: Label = $Root/CenterContainer/Card/Margin/VBox/Header/StreakPill/StreakLabel
@onready var _status_label: Label = $Root/CenterContainer/Card/Margin/VBox/StatusLabel
@onready var _list_box: VBoxContainer = $Root/CenterContainer/Card/Margin/VBox/Scroll/ListBox

@onready var _tab_upgrades: Button = $Root/CenterContainer/Card/Margin/VBox/Tabs/UpgradesTab
@onready var _tab_skins: Button = $Root/CenterContainer/Card/Margin/VBox/Tabs/SkinsTab
@onready var _tab_missions: Button = $Root/CenterContainer/Card/Margin/VBox/Tabs/MissionsTab
@onready var _close_btn: Button = $Root/CenterContainer/Card/Margin/VBox/CloseButton

var _active_tab: String = "upgrades"
var _active_customize_group: String = "paints"
var _crate_overlay: SupplyCrateOverlayClass


func _ready() -> void:
	visible = false
	UITheme.style_card(_card, UITheme.COL_BORDER_WARM, UITheme.COL_BG_CARD, 26)
	UITheme.style_pill(_coins_pill, UITheme.COL_BG_SUBTLE, UITheme.COL_GOLD)
	UITheme.style_pill(_streak_pill, UITheme.COL_BG_SUBTLE, UITheme.COL_MINT)
	UITheme.style_tactile_button(_close_btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 16)
	UITheme.set_button_icon(_tab_upgrades, "wrench.png", 28)
	UITheme.set_button_icon(_tab_skins, "star.png", 28)
	UITheme.set_button_icon(_tab_missions, "award.png", 28)
	UITheme.set_button_icon(_close_btn, "home.png", 30)

	_tab_upgrades.pressed.connect(func() -> void: _switch_tab("upgrades"))
	_tab_skins.pressed.connect(func() -> void: _switch_tab("skins"))
	_tab_missions.pressed.connect(func() -> void: _switch_tab("missions"))
	_close_btn.pressed.connect(_on_close)

	_crate_overlay = SupplyCrateOverlayClass.new()
	$Root.add_child(_crate_overlay)
	_crate_overlay.tick_sfx_requested.connect(func() -> void: crate_tick_sfx_requested.emit())
	_crate_overlay.win_sfx_requested.connect(func() -> void: crate_win_sfx_requested.emit())
	_crate_overlay.closed.connect(_on_crate_overlay_closed)

	SaveManager.data_changed.connect(_refresh_if_visible)
	AdManager.rewarded_completed.connect(_on_rewarded_completed)
	IAPManager.purchase_completed.connect(_on_iap_completed)
	IAPManager.purchases_restored.connect(_on_iap_restored)
	get_viewport().size_changed.connect(_update_responsive_size)
	_update_responsive_size()


func _update_responsive_size() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x > vp.y:
		_card.custom_minimum_size = Vector2(1380.0, 1240.0)
	else:
		_card.custom_minimum_size = Vector2(920.0, 1300.0)


func open_shop(tab: String = "upgrades") -> void:
	_status_label.text = ""
	visible = true
	_update_responsive_size()
	_switch_tab(tab)
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2(0.94, 0.94)
	create_tween().tween_property(_card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_if_visible() -> void:
	if visible:
		_render()


func _switch_tab(tab: String) -> void:
	_active_tab = tab
	_style_tabs()
	_render()


func _style_tabs() -> void:
	UITheme.style_tactile_button(_tab_upgrades, UITheme.COL_PRIMARY if _active_tab == "upgrades" else UITheme.COL_SLATE, UITheme.COL_PRIMARY_LIP if _active_tab == "upgrades" else UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
	UITheme.style_tactile_button(_tab_skins, UITheme.COL_SECONDARY if _active_tab == "skins" else UITheme.COL_SLATE, UITheme.COL_SECONDARY_LIP if _active_tab == "skins" else UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
	UITheme.style_tactile_button(_tab_missions, UITheme.COL_MINT if _active_tab == "missions" else UITheme.COL_SLATE, UITheme.COL_MINT_LIP if _active_tab == "missions" else UITheme.COL_SLATE_LIP, UITheme.COL_BG_DARK if _active_tab == "missions" else UITheme.COL_CREAM, 14)


func _render() -> void:
	_coins_label.text = "COINS: %d" % SaveManager.get_coins()
	var daily: Dictionary = SaveManager.get_daily_summary()
	_streak_label.text = "DAY %d STREAK" % int(daily.get("streak", 1))

	for c: Node in _list_box.get_children():
		c.queue_free()

	match _active_tab:
		"upgrades":
			_render_upgrades()
		"skins":
			_render_skins()
		"missions":
			_render_missions_and_iap()


func _render_upgrades() -> void:
	# Equippable Active Gadget selector inside Upgrades tab
	var g_header := Label.new()
	g_header.text = "ACTIVE GADGET (1 SLOT)"
	g_header.add_theme_font_size_override("font_size", 22)
	g_header.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_list_box.add_child(g_header)

	var eq_g: String = SaveManager.get_equipped_gadget_id()
	var gadgets: Array[Dictionary] = [
		{"id": "shield", "name": "Aegis Shield", "desc": "Absorbs 1 collision hit per run", "cost": 0, "col": UITheme.COL_SECONDARY},
		{"id": "mini_magnet", "name": "Pocket Magnet", "desc": "Starts every run with 6s Coin Magnet", "cost": 220, "col": UITheme.COL_GOLD},
		{"id": "sonic_horn", "name": "Sonic Horn", "desc": "Dash stuns nearby Echoes (7.5m)", "cost": 360, "col": UITheme.COL_MINT},
	]
	for gd: Dictionary in gadgets:
		var gid: String = str(gd["id"])
		var gname: String = str(gd["name"])
		var gcost: int = int(gd["cost"])
		var gcol: Color = gd["col"] as Color
		var unlocked: bool = SaveManager.is_gadget_unlocked(gid)
		var is_eq: bool = eq_g == gid
		var gcard := _make_item_card(gcol)
		var grow := HBoxContainer.new()
		grow.add_theme_constant_override("separation", 18)
		var ginfo := VBoxContainer.new()
		ginfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var glt := Label.new()
		glt.text = gname
		glt.add_theme_font_size_override("font_size", 26)
		var gld := Label.new()
		gld.text = str(gd["desc"])
		gld.add_theme_font_size_override("font_size", 20)
		gld.add_theme_color_override("font_color", UITheme.COL_MUTED)
		ginfo.add_child(glt)
		ginfo.add_child(gld)

		var gbtn := Button.new()
		gbtn.custom_minimum_size = Vector2(210, 68)
		gbtn.add_theme_font_size_override("font_size", 23)
		if is_eq:
			gbtn.text = "EQUIPPED"
			gbtn.disabled = true
			UITheme.style_tactile_button(gbtn, UITheme.COL_MINT, UITheme.COL_MINT_LIP, UITheme.COL_BG_DARK, 14)
		elif unlocked:
			gbtn.text = "EQUIP"
			UITheme.style_tactile_button(gbtn, UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, UITheme.COL_CREAM, 14)
		else:
			var aff: bool = SaveManager.get_coins() >= gcost
			gbtn.text = "%d COINS" % gcost
			gbtn.disabled = not aff
			UITheme.style_tactile_button(gbtn, UITheme.COL_GOLD if aff else UITheme.COL_SLATE, UITheme.COL_GOLD_LIP if aff else UITheme.COL_SLATE_LIP, UITheme.COL_BG_DARK if aff else UITheme.COL_CREAM, 14)
		gbtn.pressed.connect(func() -> void:
			if SaveManager.is_gadget_unlocked(gid):
				SaveManager.equip_gadget(gid)
				_status_label.text = "Gadget equipped: %s!" % gname
				coin_sfx_requested.emit()
			elif SaveManager.spend_coins(gcost):
				SaveManager.unlock_gadget(gid)
				SaveManager.equip_gadget(gid)
				_status_label.text = "Unlocked %s!" % gname
				coin_sfx_requested.emit()
		)
		grow.add_child(UITheme.make_icon_rect("star.png", 40, gcol))
		grow.add_child(ginfo)
		grow.add_child(gbtn)
		gcard.get_child(0).add_child(grow)
		_list_box.add_child(gcard)

	var defs: Array[Dictionary] = [
		{"id": "dash_cd", "name": "Turbo Dash", "desc": "-7% recharge time per pip", "accent": UITheme.COL_SECONDARY, "icon": "fast_forward.png"},
		{"id": "delivery_time", "name": "Express Clock", "desc": "+0.35s added per dropoff", "accent": UITheme.COL_PRIMARY, "icon": "hourglass.png"},
		{"id": "magnet_radius", "name": "Coin Magnet", "desc": "+1.1m vacuum reach per pip", "accent": UITheme.COL_GOLD, "icon": "coin.png"},
		{"id": "near_miss_coins", "name": "Close Call Bonus", "desc": "+1 coin on every graze", "accent": UITheme.COL_MINT, "icon": "target.png"},
		{"id": "top_speed", "name": "Pro Drivetrain", "desc": "+3% cruising speed per pip", "accent": UITheme.COL_SECONDARY, "icon": "play.png"},
		{"id": "powerup_duration", "name": "Hyper Battery", "desc": "+0.7s on EMP, Overdrive & Magnet", "accent": UITheme.COL_MINT, "icon": "star.png"},
		{"id": "combo_window", "name": "Combo Keeper", "desc": "+1.0s streak timer window per pip", "accent": UITheme.COL_PRIMARY, "icon": "fire.png"},
		{"id": "vip_bonus", "name": "VIP Express", "desc": "+1 coin & +15% score on VIP drops", "accent": UITheme.COL_GOLD, "icon": "crown.png"},
	]
	for d: Dictionary in defs:
		var uid: String = str(d["id"])
		var lvl: int = SaveManager.get_upgrade_level(uid)
		var maxed: bool = lvl >= GameConfig.MAX_UPGRADE_LEVEL
		var cost: int = SaveManager.get_upgrade_cost(uid)
		var accent: Color = d["accent"]
		var can_buy: bool = not maxed and SaveManager.get_coins() >= cost

		var card := _make_item_card(accent)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 8)

		var t := Label.new()
		t.text = str(d["name"])
		t.add_theme_font_size_override("font_size", 28)
		t.add_theme_color_override("font_color", UITheme.COL_CREAM)
		info.add_child(t)

		var s := Label.new()
		s.text = str(d["desc"])
		s.add_theme_font_size_override("font_size", 20)
		s.add_theme_color_override("font_color", UITheme.COL_MUTED)
		info.add_child(s)

		# 5 segmented upgrade pips
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 8)
		for i: int in range(GameConfig.MAX_UPGRADE_LEVEL):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(44, 14)
			pip.color = accent if i < lvl else Color(0.24, 0.27, 0.36, 1.0)
			pips.add_child(pip)
		info.add_child(pips)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 74)
		btn.text = "MAXED" if maxed else "%d COINS" % cost
		btn.disabled = not can_buy
		btn.add_theme_font_size_override("font_size", 24)
		UITheme.style_tactile_button(btn, UITheme.COL_PRIMARY if can_buy else UITheme.COL_SLATE, UITheme.COL_PRIMARY_LIP if can_buy else UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
		btn.pressed.connect(func() -> void:
			if SaveManager.try_buy_upgrade(uid):
				_status_label.text = "%s upgraded to Lv.%d!" % [str(d["name"]), lvl + 1]
				coin_sfx_requested.emit()
		)

		row.add_child(UITheme.make_icon_rect(str(d["icon"]), 46, accent))
		row.add_child(info)
		row.add_child(btn)
		card.get_child(0).add_child(row)
		_list_box.add_child(card)


func _render_skins() -> void:
	# Supply Crate card (1 free crate/day, then rewarded ad)
	var free_avail: bool = SaveManager.is_free_daily_crate_available()
	var drop_card := _make_item_card(UITheme.COL_MINT if free_avail else UITheme.COL_GOLD)
	var drop_row := HBoxContainer.new()
	drop_row.add_theme_constant_override("separation", 18)
	var drop_info := VBoxContainer.new()
	drop_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dt := Label.new()
	dt.text = "Supply Crate (1 Free / Day)" if free_avail else "Supply Crate (Ad Spin)"
	dt.add_theme_font_size_override("font_size", 28)
	var ds := Label.new()
	ds.text = "FREE daily drop! Win paints, trails, helmets or coins" if free_avail else "Daily free claimed — watch an ad for another spin"
	ds.add_theme_font_size_override("font_size", 20)
	ds.add_theme_color_override("font_color", UITheme.COL_MINT if free_avail else UITheme.COL_MUTED)
	drop_info.add_child(dt)
	drop_info.add_child(ds)
	var drop_btn := Button.new()
	drop_btn.custom_minimum_size = Vector2(236, 72)
	drop_btn.add_theme_font_size_override("font_size", 24)
	if free_avail:
		drop_btn.text = "OPEN FREE"
		UITheme.style_tactile_button(drop_btn, UITheme.COL_MINT, UITheme.COL_MINT_LIP, UITheme.COL_BG_DARK, 14)
		UITheme.set_button_icon(drop_btn, "star.png", 26)
		drop_btn.pressed.connect(func() -> void:
			if SaveManager.consume_free_daily_crate():
				_trigger_crate_spin("DAILY FREE CRATE")
		)
	else:
		drop_btn.text = "OPEN (AD)"
		UITheme.style_tactile_button(drop_btn, UITheme.COL_PRIMARY, UITheme.COL_PRIMARY_LIP, UITheme.COL_CREAM, 14)
		UITheme.set_button_icon(drop_btn, "video_ad.png", 26)
		drop_btn.pressed.connect(func() -> void:
			_status_label.text = "Loading Supply Crate ad..."
			AdManager.show_rewarded("mystery_box")
		)
	drop_row.add_child(UITheme.make_icon_rect("star.png" if free_avail else "coin.png", 46, UITheme.COL_MINT if free_avail else UITheme.COL_GOLD))
	drop_row.add_child(drop_info)
	drop_row.add_child(drop_btn)
	drop_card.get_child(0).add_child(drop_row)
	_list_box.add_child(drop_card)

	# Rider Character Switch (Boy / Girl)
	var rider_row := HBoxContainer.new()
	rider_row.add_theme_constant_override("separation", 12)
	var cur_rider: String = SaveManager.get_rider_id()
	for rdef: Array in [["boy", "RIDER: ALEX (BOY)"], ["girl", "RIDER: MAYA (GIRL)"]]:
		var rid: String = str(rdef[0])
		var rbtn := Button.new()
		rbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rbtn.custom_minimum_size = Vector2(0, 56)
		rbtn.text = str(rdef[1])
		rbtn.add_theme_font_size_override("font_size", 21)
		var is_cur_r: bool = cur_rider == rid
		UITheme.style_tactile_button(
			rbtn,
			UITheme.COL_MINT if is_cur_r else UITheme.COL_SLATE,
			UITheme.COL_MINT_LIP if is_cur_r else UITheme.COL_SLATE_LIP,
			UITheme.COL_BG_DARK if is_cur_r else UITheme.COL_CREAM,
			14
		)
		rbtn.pressed.connect(func() -> void:
			SaveManager.set_rider_id(rid)
			_status_label.text = "Rider changed to %s!" % ("Maya" if rid == "girl" else "Alex")
			coin_sfx_requested.emit()
		)
		rider_row.add_child(rbtn)
	_list_box.add_child(rider_row)

	# Sub-tabs: Bike Paints / Trails / Helmets
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 12)
	var sub_defs: Array[Array] = [
		["paints", "BIKE PAINTS"],
		["trails", "TRAILS"],
		["helmets", "HELMETS"],
	]
	for sd: Array in sub_defs:
		var gid: String = str(sd[0])
		var gbtn := Button.new()
		gbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gbtn.custom_minimum_size = Vector2(0, 62)
		gbtn.text = str(sd[1])
		gbtn.add_theme_font_size_override("font_size", 22)
		var is_sel: bool = _active_customize_group == gid
		UITheme.style_tactile_button(
			gbtn,
			UITheme.COL_SECONDARY if is_sel else UITheme.COL_SLATE,
			UITheme.COL_SECONDARY_LIP if is_sel else UITheme.COL_SLATE_LIP,
			UITheme.COL_BG_DARK if is_sel else UITheme.COL_CREAM,
			14
		)
		gbtn.pressed.connect(func() -> void:
			_active_customize_group = gid
			_render()
		)
		sub_row.add_child(gbtn)
	_list_box.add_child(sub_row)

	match _active_customize_group:
		"paints":
			var equipped: String = SaveManager.get_equipped_skin_id()
			for s: SkinData in SkinCatalog.get_all_skins():
				var unlocked: bool = SaveManager.is_skin_unlocked(s.skin_id)
				var is_eq: bool = equipped == s.skin_id
				var card := _make_item_card(s.body_color)
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 18)

				var swatch := PanelContainer.new()
				swatch.custom_minimum_size = Vector2(68, 68)
				UITheme.style_card(swatch, s.helmet_color, s.body_color, 16)

				var info := VBoxContainer.new()
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var lbl_t := Label.new()
				lbl_t.text = s.display_name
				lbl_t.add_theme_font_size_override("font_size", 28)
				var lbl_s := Label.new()
				lbl_s.text = "Paint persists onto your recorded Echo cyclists"
				lbl_s.add_theme_font_size_override("font_size", 20)
				lbl_s.add_theme_color_override("font_color", UITheme.COL_MUTED)
				info.add_child(lbl_t)
				info.add_child(lbl_s)

				var btn := Button.new()
				btn.custom_minimum_size = Vector2(220, 72)
				btn.add_theme_font_size_override("font_size", 24)
				if is_eq:
					btn.text = "RIDING"
					btn.disabled = true
					UITheme.style_tactile_button(btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_MINT, 14)
					UITheme.set_button_icon(btn, "checkmark.png", 26)
				elif unlocked:
					btn.text = "EQUIP"
					UITheme.style_tactile_button(btn, UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, UITheme.COL_CREAM, 14)
					UITheme.set_button_icon(btn, "unlocked.png", 26)
				elif s.starter_pack_only:
					btn.text = "STARTER VIP"
					btn.disabled = true
					UITheme.style_tactile_button(btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_MUTED, 14)
					UITheme.set_button_icon(btn, "crown.png", 26)
				else:
					var afford: bool = SaveManager.get_coins() >= s.cost_coins
					btn.text = "%d COINS" % s.cost_coins
					btn.disabled = not afford
					UITheme.style_tactile_button(btn, UITheme.COL_PRIMARY if afford else UITheme.COL_SLATE, UITheme.COL_PRIMARY_LIP if afford else UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
					UITheme.set_button_icon(btn, "locked.png", 24)

				var skin_ref: SkinData = s
				btn.pressed.connect(func() -> void:
					if SaveManager.is_skin_unlocked(skin_ref.skin_id):
						SaveManager.equip_skin(skin_ref.skin_id)
						_status_label.text = "Now riding %s!" % skin_ref.display_name
						coin_sfx_requested.emit()
					elif SaveManager.spend_coins(skin_ref.cost_coins):
						SaveManager.unlock_skin(skin_ref.skin_id)
						SaveManager.equip_skin(skin_ref.skin_id)
						_status_label.text = "Unlocked %s!" % skin_ref.display_name
						coin_sfx_requested.emit()
				)

				row.add_child(swatch)
				row.add_child(info)
				row.add_child(btn)
				card.get_child(0).add_child(row)
				_list_box.add_child(card)
		"trails":
			var eq_trail: String = SaveManager.get_equipped_trail_id()
			for trail_item: Dictionary in SkinCatalog.get_all_trails():
				var tid: String = str(trail_item["id"])
				var tname: String = str(trail_item["name"])
				var tdesc: String = str(trail_item["desc"])
				var tcost: int = int(trail_item["cost"])
				var tcol: Color = trail_item["color"] as Color
				var is_rb: bool = bool(trail_item["rainbow"])
				var unlocked: bool = SaveManager.is_trail_unlocked(tid)
				var is_eq: bool = eq_trail == tid

				var card := _make_item_card(tcol)
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 18)

				var swatch := PanelContainer.new()
				swatch.custom_minimum_size = Vector2(68, 68)
				UITheme.style_card(swatch, Color(0.24, 0.92, 1.0, 1.0) if is_rb else UITheme.COL_CREAM, Color(0.95, 0.35, 0.72, 1.0) if is_rb else Color(tcol.r, tcol.g, tcol.b, 1.0), 34)

				var info := VBoxContainer.new()
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var lbl_t := Label.new()
				lbl_t.text = tname
				lbl_t.add_theme_font_size_override("font_size", 28)
				var lbl_s := Label.new()
				lbl_s.text = tdesc
				lbl_s.add_theme_font_size_override("font_size", 20)
				lbl_s.add_theme_color_override("font_color", UITheme.COL_MUTED)
				info.add_child(lbl_t)
				info.add_child(lbl_s)

				var btn := Button.new()
				btn.custom_minimum_size = Vector2(220, 72)
				btn.add_theme_font_size_override("font_size", 24)
				if is_eq:
					btn.text = "RIDING"
					btn.disabled = true
					UITheme.style_tactile_button(btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_MINT, 14)
					UITheme.set_button_icon(btn, "checkmark.png", 26)
				elif unlocked:
					btn.text = "EQUIP"
					UITheme.style_tactile_button(btn, UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, UITheme.COL_CREAM, 14)
					UITheme.set_button_icon(btn, "unlocked.png", 26)
				else:
					var afford: bool = SaveManager.get_coins() >= tcost
					btn.text = "%d COINS" % tcost
					btn.disabled = not afford
					UITheme.style_tactile_button(btn, UITheme.COL_PRIMARY if afford else UITheme.COL_SLATE, UITheme.COL_PRIMARY_LIP if afford else UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
					UITheme.set_button_icon(btn, "locked.png", 24)

				btn.pressed.connect(func() -> void:
					if SaveManager.is_trail_unlocked(tid):
						SaveManager.equip_trail(tid)
						_status_label.text = "Equipped trail: %s!" % tname
						coin_sfx_requested.emit()
					elif SaveManager.spend_coins(tcost):
						SaveManager.unlock_trail(tid)
						SaveManager.equip_trail(tid)
						_status_label.text = "Unlocked trail: %s!" % tname
						coin_sfx_requested.emit()
				)

				row.add_child(swatch)
				row.add_child(info)
				row.add_child(btn)
				card.get_child(0).add_child(row)
				_list_box.add_child(card)
		"helmets":
			var eq_helmet: String = SaveManager.get_equipped_helmet_id()
			for hl: Dictionary in SkinCatalog.get_all_helmets():
				var hid: String = str(hl["id"])
				var hname: String = str(hl["name"])
				var hdesc: String = str(hl["desc"])
				var hcost: int = int(hl["cost"])
				var hcol: Color = hl["color"] as Color
				var hacc: Color = hl["accent"] as Color
				var unlocked: bool = SaveManager.is_helmet_unlocked(hid)
				var is_eq: bool = eq_helmet == hid

				var card := _make_item_card(hacc)
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 18)

				var swatch := PanelContainer.new()
				swatch.custom_minimum_size = Vector2(68, 68)
				UITheme.style_card(swatch, hacc, hcol, 24)

				var info := VBoxContainer.new()
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var lbl_t := Label.new()
				lbl_t.text = hname
				lbl_t.add_theme_font_size_override("font_size", 28)
				var lbl_s := Label.new()
				lbl_s.text = hdesc
				lbl_s.add_theme_font_size_override("font_size", 20)
				lbl_s.add_theme_color_override("font_color", UITheme.COL_MUTED)
				info.add_child(lbl_t)
				info.add_child(lbl_s)

				var btn := Button.new()
				btn.custom_minimum_size = Vector2(220, 72)
				btn.add_theme_font_size_override("font_size", 24)
				if is_eq:
					btn.text = "WEARING"
					btn.disabled = true
					UITheme.style_tactile_button(btn, UITheme.COL_SLATE, UITheme.COL_SLATE_LIP, UITheme.COL_MINT, 14)
					UITheme.set_button_icon(btn, "checkmark.png", 26)
				elif unlocked:
					btn.text = "EQUIP"
					UITheme.style_tactile_button(btn, UITheme.COL_SECONDARY, UITheme.COL_SECONDARY_LIP, UITheme.COL_CREAM, 14)
					UITheme.set_button_icon(btn, "unlocked.png", 26)
				else:
					var afford: bool = SaveManager.get_coins() >= hcost
					btn.text = "%d COINS" % hcost
					btn.disabled = not afford
					UITheme.style_tactile_button(btn, UITheme.COL_PRIMARY if afford else UITheme.COL_SLATE, UITheme.COL_PRIMARY_LIP if afford else UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
					UITheme.set_button_icon(btn, "locked.png", 24)

				btn.pressed.connect(func() -> void:
					if SaveManager.is_helmet_unlocked(hid):
						SaveManager.equip_helmet(hid)
						_status_label.text = "Equipped helmet: %s!" % hname
						coin_sfx_requested.emit()
					elif SaveManager.spend_coins(hcost):
						SaveManager.unlock_helmet(hid)
						SaveManager.equip_helmet(hid)
						_status_label.text = "Unlocked helmet: %s!" % hname
						coin_sfx_requested.emit()
				)

				row.add_child(swatch)
				row.add_child(info)
				row.add_child(btn)
				card.get_child(0).add_child(row)
				_list_box.add_child(card)


func _render_missions_and_iap() -> void:
	var daily: Dictionary = SaveManager.get_daily_summary()
	var claimed: Array = daily.get("claimed_ids", [])
	var missions: Array[Dictionary] = [
		{"id": "d_deliv_5", "title": "Complete 5 Deliveries", "prog": int(daily.get("deliveries_today", 0)), "goal": 5, "reward": 45},
		{"id": "d_near_4", "title": "Pull 4 Close Calls", "prog": int(daily.get("near_miss_today", 0)), "goal": 4, "reward": 50},
		{"id": "d_runs_3", "title": "Finish 3 Shifts Today", "prog": int(daily.get("runs_today", 0)), "goal": 3, "reward": 40},
	]
	for m: Dictionary in missions:
		var mid: String = str(m["id"])
		var prog: int = mini(int(m["prog"]), int(m["goal"]))
		var goal: int = int(m["goal"])
		var rew: int = int(m["reward"])
		var is_claimed: bool = mid in claimed
		var done: bool = prog >= goal

		var card := _make_item_card(UITheme.COL_MINT if done else UITheme.COL_BORDER_COOL)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 8)

		var lbl_t := Label.new()
		lbl_t.text = str(m["title"])
		lbl_t.add_theme_font_size_override("font_size", 26)
		info.add_child(lbl_t)

		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 18)
		bar.max_value = float(goal)
		bar.value = float(prog)
		bar.show_percentage = false
		info.add_child(bar)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(210, 70)
		btn.text = "CLAIMED" if is_claimed else ("CLAIM +%d" % rew if done else "%d / %d" % [prog, goal])
		btn.disabled = not (done and not is_claimed)
		btn.add_theme_font_size_override("font_size", 24)
		UITheme.style_tactile_button(btn, UITheme.COL_MINT if (done and not is_claimed) else UITheme.COL_SLATE, UITheme.COL_MINT_LIP if (done and not is_claimed) else UITheme.COL_SLATE_LIP, UITheme.COL_BG_DARK if (done and not is_claimed) else UITheme.COL_CREAM, 14)
		btn.pressed.connect(func() -> void:
			if SaveManager.claim_daily_mission(mid, rew):
				_status_label.text = "Contract complete: +%d coins!" % rew
				coin_sfx_requested.emit()
		)

		row.add_child(UITheme.make_icon_rect("checkmark.png" if is_claimed else "award.png", 44, UITheme.COL_MINT if done else UITheme.COL_MUTED))
		row.add_child(info)
		row.add_child(btn)
		card.get_child(0).add_child(row)
		_list_box.add_child(card)

	# Lifetime Career Stats Card
	var stats: Dictionary = SaveManager.get_career_stats()
	var km: float = float(int(stats.get("distance_m", 0))) / 1000.0
	var stats_card := _make_item_card(UITheme.COL_BORDER_WARM)
	var st_vb := VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 6)
	var st_title := Label.new()
	st_title.text = "CAREER STATS"
	st_title.add_theme_font_size_override("font_size", 24)
	st_title.add_theme_color_override("font_color", UITheme.COL_GOLD)
	var st_body := Label.new()
	st_body.text = "Distance: %.2f km  •  Close Calls: %d  •  VIPs: %d  •  Best Streak: x%d" % [
		km,
		int(stats.get("total_close_calls", 0)),
		int(stats.get("total_vip_deliveries", 0)),
		int(stats.get("best_streak", 0)),
	]
	st_body.add_theme_font_size_override("font_size", 20)
	st_body.add_theme_color_override("font_color", UITheme.COL_CREAM)
	st_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_vb.add_child(st_title)
	st_vb.add_child(st_body)
	stats_card.get_child(0).add_child(st_vb)
	_list_box.add_child(stats_card)

	# Claimable Achievements / Trophies
	for ach: Dictionary in SaveManager.get_achievements_status():
		var aid: String = str(ach["id"])
		var apro: int = int(ach["prog"])
		var agoal: int = int(ach["goal"])
		var arew: int = int(ach["reward"])
		var adone: bool = bool(ach["done"])
		var aclaimed: bool = bool(ach["claimed"])

		var acard := _make_item_card(UITheme.COL_GOLD if (adone and not aclaimed) else (UITheme.COL_MINT if aclaimed else UITheme.COL_BORDER_COOL))
		var arow := HBoxContainer.new()
		arow.add_theme_constant_override("separation", 16)
		var ainfo := VBoxContainer.new()
		ainfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var al_t := Label.new()
		al_t.text = "%s — %s" % [str(ach["title"]), str(ach["desc"])]
		al_t.add_theme_font_size_override("font_size", 23)
		var abar := ProgressBar.new()
		abar.custom_minimum_size = Vector2(0, 14)
		abar.max_value = float(agoal)
		abar.value = float(apro)
		abar.show_percentage = false
		ainfo.add_child(al_t)
		ainfo.add_child(abar)

		var abtn := Button.new()
		abtn.custom_minimum_size = Vector2(200, 64)
		abtn.text = "CLAIMED" if aclaimed else ("CLAIM +%d" % arew if adone else "%d/%d" % [apro, agoal])
		abtn.disabled = not (adone and not aclaimed)
		abtn.add_theme_font_size_override("font_size", 22)
		UITheme.style_tactile_button(
			abtn,
			UITheme.COL_GOLD if (adone and not aclaimed) else UITheme.COL_SLATE,
			UITheme.COL_GOLD_LIP if (adone and not aclaimed) else UITheme.COL_SLATE_LIP,
			UITheme.COL_BG_DARK if (adone and not aclaimed) else UITheme.COL_CREAM,
			14
		)
		abtn.pressed.connect(func() -> void:
			var got: int = SaveManager.claim_achievement(aid)
			if got > 0:
				_status_label.text = "Trophy unlocked: +%d coins!" % got
				coin_sfx_requested.emit()
		)
		arow.add_child(UITheme.make_icon_rect("trophy.png", 40, UITheme.COL_GOLD if adone else UITheme.COL_MUTED))
		arow.add_child(ainfo)
		arow.add_child(abtn)
		acard.get_child(0).add_child(arow)
		_list_box.add_child(acard)

	# Google Play Store Packs
	var no_ads: bool = SaveManager.has_no_forced_ads()
	_add_store_card("Remove Forced Ads", "Permanently disables Game Over interstitial ads", "OWNED" if no_ads else "BUY (MOCK)", not no_ads, UITheme.COL_SECONDARY, func() -> void: IAPManager.buy_product(IAPManager.PRODUCT_REMOVE_ADS))

	var starter_owned: bool = SaveManager.is_starter_pack_owned()
	_add_store_card("Courier Starter Pack", "No Forced Ads + VIP Skin, Flame Trail, Crown + 400 Coins", "OWNED" if starter_owned else "BUY (MOCK)", not starter_owned, UITheme.COL_PRIMARY, func() -> void: IAPManager.buy_product(IAPManager.PRODUCT_STARTER_PACK))

	_add_store_card("Coin Pouch (+500)", "Optional coin boost", "BUY (MOCK)", true, UITheme.COL_GOLD, func() -> void: IAPManager.buy_product(IAPManager.PRODUCT_COIN_SMALL))
	_add_store_card("Restore Purchases", "Sync Google Play entitlements", "RESTORE", true, UITheme.COL_BORDER_COOL, func() -> void: IAPManager.restore_purchases())


func _add_store_card(title: String, subtitle: String, btn_text: String, enabled: bool, accent: Color, on_press: Callable) -> void:
	var card := _make_item_card(accent)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lbl_t := Label.new()
	lbl_t.text = title
	lbl_t.add_theme_font_size_override("font_size", 26)
	var lbl_s := Label.new()
	lbl_s.text = subtitle
	lbl_s.add_theme_font_size_override("font_size", 20)
	lbl_s.add_theme_color_override("font_color", UITheme.COL_MUTED)
	info.add_child(lbl_t)
	info.add_child(lbl_s)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(210, 70)
	btn.text = btn_text
	btn.disabled = not enabled
	btn.add_theme_font_size_override("font_size", 23)
	UITheme.style_tactile_button(btn, UITheme.COL_PRIMARY if enabled else UITheme.COL_SLATE, UITheme.COL_PRIMARY_LIP if enabled else UITheme.COL_SLATE_LIP, UITheme.COL_CREAM, 14)
	btn.pressed.connect(on_press)

	row.add_child(UITheme.make_icon_rect("shopping_cart.png", 40, accent))
	row.add_child(info)
	row.add_child(btn)
	card.get_child(0).add_child(row)
	_list_box.add_child(card)


func _make_item_card(border_col: Color) -> PanelContainer:
	var card := PanelContainer.new()
	UITheme.style_card(card, border_col, UITheme.COL_BG_SUBTLE, 18)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	card.add_child(margin)
	return card


func _trigger_crate_spin(source_label: String) -> void:
	var win_item: Dictionary = SkinCatalog.roll_supply_crate_reward()
	var res: Dictionary = SaveManager.grant_crate_reward(win_item)
	_crate_overlay.open_crate_roll(win_item, res, source_label)


func _on_crate_overlay_closed(equipped_change: bool) -> void:
	if equipped_change:
		_status_label.text = "Crate reward equipped!"
		coin_sfx_requested.emit()
	else:
		_status_label.text = "Crate reward collected!"
	_render()


func _on_rewarded_completed(placement: String, earned: bool) -> void:
	if placement == "mystery_box":
		if earned:
			_trigger_crate_spin("AD SUPPLY CRATE")
		else:
			_status_label.text = "Ad skipped — no crate opened."


func _on_iap_completed(_product_id: String, success: bool, msg: String) -> void:
	_status_label.text = msg
	if success:
		coin_sfx_requested.emit()


func _on_iap_restored(count: int) -> void:
	_status_label.text = "Restored %d item(s)." % count


func _on_close() -> void:
	visible = false
	closed.emit()
