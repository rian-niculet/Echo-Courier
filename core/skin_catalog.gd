class_name SkinCatalog
extends RefCounted
## Central registry of unlockable Bike Paints, Trails, Helmet Styles, and Supply Crate loot.


static func get_all_skins() -> Array[SkinData]:
	return [
		_make("default_courier", "Tangerine Express", Color(1.0, 0.48, 0.18, 1.0), Color(1.0, 0.58, 0.24, 0.78), Color(0.98, 0.96, 0.92, 1.0), 0, false),
		_make("crimson_rush", "Coral Racer", Color(0.96, 0.26, 0.42, 1.0), Color(1.0, 0.36, 0.50, 0.78), Color(1.0, 0.92, 0.94, 1.0), 220, false),
		_make("berry_fizz", "Berry Fizz", Color(0.84, 0.24, 0.72, 1.0), Color(0.96, 0.40, 0.86, 0.78), Color(1.0, 0.92, 0.98, 1.0), 280, false),
		_make("emerald_glide", "Mint Velo", Color(0.18, 0.88, 0.60, 1.0), Color(0.24, 0.96, 0.68, 0.78), Color(0.90, 1.0, 0.96, 1.0), 360, false),
		_make("solar_gold", "Azure Sprint", Color(0.20, 0.74, 0.98, 1.0), Color(0.26, 0.84, 1.0, 0.78), Color(0.92, 0.98, 1.0, 1.0), 520, false),
		_make("crimson_carbon", "Crimson Carbon", Color(0.76, 0.12, 0.22, 1.0), Color(0.95, 0.22, 0.28, 0.78), Color(0.16, 0.16, 0.20, 1.0), 720, false),
		_make("royal_cobalt", "Royal Cobalt", Color(0.24, 0.38, 0.96, 1.0), Color(0.38, 0.54, 1.0, 0.78), Color(0.92, 0.94, 1.0, 1.0), 950, false),
		_make("obsidian_phantom", "Obsidian Phantom", Color(0.18, 0.20, 0.28, 1.0), Color(0.72, 0.34, 1.0, 0.82), Color(0.14, 0.15, 0.22, 1.0), 1250, false),
		_make("neon_volt", "Sunset Gold (VIP)", Color(1.0, 0.80, 0.22, 1.0), Color(1.0, 0.85, 0.32, 0.82), Color(0.20, 0.22, 0.30, 1.0), 0, true),
	]


static func get_skin(skin_id: String) -> SkinData:
	for s: SkinData in get_all_skins():
		if s.skin_id == skin_id:
			return s
	return get_all_skins()[0]


static func get_all_trails() -> Array[Dictionary]:
	return [
		{"id": "classic", "name": "Match Bike", "desc": "Matches your bike paint", "color": Color(1.0, 0.62, 0.28, 0.78), "rainbow": false, "cost": 0},
		{"id": "solar_flame", "name": "Solar Flame", "desc": "Blazing sunset amber wake", "color": Color(1.0, 0.42, 0.12, 0.86), "rainbow": false, "cost": 180},
		{"id": "amber_spark", "name": "Amber Spark", "desc": "Bright golden rush ribbon", "color": Color(1.0, 0.78, 0.20, 0.86), "rainbow": false, "cost": 240},
		{"id": "electric_volt", "name": "Electric Volt", "desc": "High-voltage sky surge", "color": Color(0.24, 0.90, 1.0, 0.88), "rainbow": false, "cost": 320},
		{"id": "neon_plasma", "name": "Neon Plasma", "desc": "Electric violet-pink slipstream", "color": Color(0.86, 0.28, 1.0, 0.88), "rainbow": false, "cost": 480},
		{"id": "emerald_wind", "name": "Emerald Breeze", "desc": "Crisp mint aero ribbon", "color": Color(0.18, 0.96, 0.62, 0.86), "rainbow": false, "cost": 650},
		{"id": "rainbow_prism", "name": "Prismatic Rainbow", "desc": "Animated full-spectrum ribbon!", "color": Color(1.0, 0.35, 0.65, 0.92), "rainbow": true, "cost": 980},
	]


static func get_trail(trail_id: String) -> Dictionary:
	for t: Dictionary in get_all_trails():
		if str(t["id"]) == trail_id:
			return t
	return get_all_trails()[0]


static func get_all_helmets() -> Array[Dictionary]:
	return [
		{"id": "classic", "name": "Street Classic", "desc": "Standard rounded courier shell", "color": Color(0.98, 0.96, 0.92, 1.0), "accent": Color(0.22, 0.74, 0.96, 1.0), "cost": 0},
		{"id": "aero_racer", "name": "Aero Tail", "desc": "Swept-back racing tail fin", "color": Color(0.95, 0.95, 0.98, 1.0), "accent": Color(1.0, 0.44, 0.18, 1.0), "cost": 160},
		{"id": "cyber_visor", "name": "Cyber Visor", "desc": "Full wrap-around glowing visor", "color": Color(0.16, 0.18, 0.25, 1.0), "accent": Color(0.22, 0.94, 1.0, 1.0), "cost": 310},
		{"id": "gold_crown", "name": "King Crown", "desc": "Golden courier crown crest", "color": Color(0.22, 0.22, 0.28, 1.0), "accent": Color(1.0, 0.82, 0.22, 1.0), "cost": 500},
		{"id": "twin_fin", "name": "Mecha Twin-Fin", "desc": "Dual aerodynamic V-crest fins", "color": Color(0.92, 0.94, 0.98, 1.0), "accent": Color(0.96, 0.26, 0.48, 1.0), "cost": 700},
		{"id": "halo_ring", "name": "Solar Halo", "desc": "Floating glowing halo ring", "color": Color(0.98, 0.96, 0.92, 1.0), "accent": Color(1.0, 0.86, 0.30, 1.0), "cost": 940},
	]


static func get_helmet(helmet_id: String) -> Dictionary:
	for h: Dictionary in get_all_helmets():
		if str(h["id"]) == helmet_id:
			return h
	return get_all_helmets()[0]


## Supply Crate loot pool: includes coin caches and entry/mid-tier skins/trails/helmets,
## keeping expensive prestige items (700+ coins) and VIP Starter Pack items shop-exclusive.
static func get_supply_crate_pool() -> Array[Dictionary]:
	var pool: Array[Dictionary] = [
		{"kind": "coins", "id": "coins_45", "name": "+45 Coins", "rarity": "common", "color": Color(1.0, 0.80, 0.24, 1.0), "accent": Color(0.98, 0.96, 0.92, 1.0), "coins": 45, "dup_coins": 45, "weight": 26.0},
		{"kind": "coins", "id": "coins_75", "name": "+75 Coins", "rarity": "common", "color": Color(1.0, 0.80, 0.24, 1.0), "accent": Color(0.98, 0.96, 0.92, 1.0), "coins": 75, "dup_coins": 75, "weight": 18.0},
		{"kind": "coins", "id": "coins_120", "name": "+120 Coins", "rarity": "uncommon", "color": Color(1.0, 0.82, 0.28, 1.0), "accent": Color(0.22, 0.86, 0.98, 1.0), "coins": 120, "dup_coins": 120, "weight": 8.0},
	]

	var crate_helmets: Dictionary = {"aero_racer": ["uncommon", 9.0, 65], "cyber_visor": ["uncommon", 7.0, 80], "gold_crown": ["rare", 3.5, 110]}
	for hl: Dictionary in get_all_helmets():
		var hid: String = str(hl["id"])
		if crate_helmets.has(hid):
			var meta: Array = crate_helmets[hid]
			pool.append({
				"kind": "helmet",
				"id": hid,
				"name": str(hl["name"]),
				"rarity": str(meta[0]),
				"color": hl["color"],
				"accent": hl["accent"],
				"coins": 0,
				"dup_coins": int(meta[2]),
				"weight": float(meta[1]),
			})

	var crate_trails: Dictionary = {"solar_flame": ["uncommon", 8.0, 65], "amber_spark": ["uncommon", 7.5, 70], "electric_volt": ["uncommon", 6.0, 80], "neon_plasma": ["rare", 3.5, 105]}
	for tr_item: Dictionary in get_all_trails():
		var tid: String = str(tr_item["id"])
		if crate_trails.has(tid):
			var meta: Array = crate_trails[tid]
			pool.append({
				"kind": "trail",
				"id": tid,
				"name": str(tr_item["name"]),
				"rarity": str(meta[0]),
				"color": tr_item["color"],
				"accent": Color(0.98, 0.96, 0.92, 1.0),
				"coins": 0,
				"dup_coins": int(meta[2]),
				"weight": float(meta[1]),
			})

	var crate_skins: Dictionary = {"crimson_rush": ["rare", 5.5, 85], "berry_fizz": ["rare", 4.5, 95], "emerald_glide": ["rare", 3.8, 105], "solar_gold": ["rare", 2.7, 120]}
	for sk: SkinData in get_all_skins():
		if crate_skins.has(sk.skin_id):
			var meta: Array = crate_skins[sk.skin_id]
			pool.append({
				"kind": "skin",
				"id": sk.skin_id,
				"name": sk.display_name,
				"rarity": str(meta[0]),
				"color": sk.body_color,
				"accent": sk.helmet_color,
				"coins": 0,
				"dup_coins": int(meta[2]),
				"weight": float(meta[1]),
			})
	return pool


static func roll_supply_crate_reward() -> Dictionary:
	var pool: Array[Dictionary] = get_supply_crate_pool()
	var total_w: float = 0.0
	for item: Dictionary in pool:
		total_w += float(item.get("weight", 1.0))
	var pick: float = randf() * total_w
	var accum: float = 0.0
	for item: Dictionary in pool:
		accum += float(item.get("weight", 1.0))
		if pick <= accum:
			return item.duplicate(true)
	return pool[0].duplicate(true)


static func _make(id: String, title: String, body: Color, trail: Color, helmet: Color, cost: int, starter_only: bool) -> SkinData:
	var s := SkinData.new()
	s.skin_id = id
	s.display_name = title
	s.body_color = body
	s.trail_color = trail
	s.helmet_color = helmet
	s.cost_coins = cost
	s.starter_pack_only = starter_only
	return s
