extends Node
## Reusable tamper-resistant SaveManager Autoload.
## Uses salted SHA-256 integrity verification, atomic writes, backup fallback,
## runtime bounds clamping, anti-clock-rollback checks, and M1 prefs migration.

signal data_changed
signal integrity_warning(reason: String)

const SAVE_PATH: String = "user://echo_courier_save.dat"
const BACKUP_PATH: String = "user://echo_courier_save.bak"
const TEMP_PATH: String = "user://echo_courier_save.tmp"
const M1_LEGACY_PATH: String = "user://echo_courier_m1.cfg"
const SAVE_VERSION: int = 2
const COURIER_RANKS: Array[Dictionary] = [
	{"level": 1, "title": "ROOKIE PEDAL", "goal": 0, "reward": 0},
	{"level": 2, "title": "STREET SPRINTER", "goal": 15, "reward": 100},
	{"level": 3, "title": "SUNSET EXPRESS", "goal": 40, "reward": 180},
	{"level": 4, "title": "NEON DRIFT PRO", "goal": 80, "reward": 280},
	{"level": 5, "title": "PHANTOM RIDER", "goal": 140, "reward": 400},
	{"level": 6, "title": "APEX LEGEND", "goal": 220, "reward": 600},
]

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "ach_first_run", "title": "First Shift", "desc": "Complete 1 run", "stat": "total_runs", "goal": 1, "reward": 40},
	{"id": "ach_close_10", "title": "Fearless Grazer", "desc": "Pull 10 lifetime Close Calls", "stat": "total_close_calls", "goal": 10, "reward": 70},
	{"id": "ach_stunts_5", "title": "Air Acrobat", "desc": "Land 5 ramp stunts", "stat": "total_stunts", "goal": 5, "reward": 80},
	{"id": "ach_vip_5", "title": "VIP Express", "desc": "Deliver 5 HOT VIP orders", "stat": "total_vip_deliveries", "goal": 5, "reward": 95},
	{"id": "ach_streak_5", "title": "On Fire!", "desc": "Hit a x5 delivery streak", "stat": "best_streak", "goal": 5, "reward": 110},
	{"id": "ach_dist_5k", "title": "City Explorer", "desc": "Ride 5.0 km total", "stat": "distance_m", "goal": 5000, "reward": 150},
]

var _recent_rankup_banner: String = ""

# Client-side obfuscated salt segments (prevents casual user:// JSON tampering)
const _SALT_PARTS: PackedStringArray = ["EC_2026", "v2_sec", "9f4a_c81b", "courier_salt"]

var _data: Dictionary = {}


func _ready() -> void:
	load_or_init()


func load_or_init() -> void:
	var loaded: Dictionary = _try_load_verified(SAVE_PATH)
	if loaded.is_empty():
		loaded = _try_load_verified(BACKUP_PATH)
		if not loaded.is_empty():
			integrity_warning.emit("Primary save failed integrity check; restored from backup.")

	if loaded.is_empty():
		_data = _make_default_data()
		_migrate_legacy_m1()
		save_data()
	else:
		_data = _sanitize_and_migrate(loaded)

	_check_daily_refresh()
	data_changed.emit()


func save_data() -> void:
	_data["version"] = SAVE_VERSION
	_data["revision"] = int(_data.get("revision", 0)) + 1

	var canonical_payload: String = JSON.stringify(_data, "", true)
	var envelope: Dictionary = {
		"payload": canonical_payload,
		"sig": _compute_signature(canonical_payload),
	}
	var raw_json: String = JSON.stringify(envelope)

	# Atomic write: write temp -> rename over primary -> refresh backup
	var f: FileAccess = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: Could not open temp save file for writing.")
		return
	f.store_string(raw_json)
	f.flush()
	f.close()

	var abs_temp: String = ProjectSettings.globalize_path(TEMP_PATH)
	var abs_save: String = ProjectSettings.globalize_path(SAVE_PATH)
	var abs_bak: String = ProjectSettings.globalize_path(BACKUP_PATH)

	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(abs_save, abs_bak)
	var err: Error = DirAccess.rename_absolute(abs_temp, abs_save)
	if err != OK:
		# Fallback direct write if OS blocks rename
		var direct: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if direct != null:
			direct.store_string(raw_json)
			direct.close()


func _try_load_verified(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		integrity_warning.emit("Save file corrupted (invalid JSON envelope).")
		return {}

	var env: Dictionary = parsed
	if not env.has("payload") or not env.has("sig"):
		integrity_warning.emit("Save file missing integrity signature.")
		return {}

	var payload_str: String = str(env["payload"])
	var provided_sig: String = str(env["sig"])
	var expected_sig: String = _compute_signature(payload_str)
	if not _constant_time_equals(provided_sig, expected_sig):
		integrity_warning.emit("Save integrity mismatch detected; rejecting tampered data.")
		return {}

	var payload_var: Variant = JSON.parse_string(payload_str)
	if not (payload_var is Dictionary):
		return {}
	return payload_var


func _compute_signature(payload_str: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((":".join(_SALT_PARTS) + "|" + payload_str).to_utf8_buffer())
	return ctx.finish().hex_encode()


func _constant_time_equals(a: String, b: String) -> bool:
	if a.length() != b.length():
		return false
	var diff: int = 0
	for i: int in range(a.length()):
		diff |= a.unicode_at(i) ^ b.unicode_at(i)
	return diff == 0


func _make_default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"revision": 0,
		"coins": 0,
		"best_score": 0,
		"best_deliveries": 0,
		"total_deliveries": 0,
		"claimed_rank": 1,
		"rate_prompt_shown": false,
		"claimed_achievements": [],
		"stats": {
			"total_runs": 0,
			"distance_m": 0,
			"total_close_calls": 0,
			"total_vip_deliveries": 0,
			"best_streak": 0,
			"total_stunts": 0,
		},
		"challenge_bests": {
			"echo_storm": 0,
			"one_hit_blitz": 0,
			"no_dash_rush": 0,
		},
		"upgrades": {
			"dash_cd": 0,
			"delivery_time": 0,
			"magnet_radius": 0,
			"near_miss_coins": 0,
			"top_speed": 0,
			"powerup_duration": 0,
			"combo_window": 0,
			"vip_bonus": 0,
		},
		"unlocked_skins": ["default_courier"],
		"equipped_skin": "default_courier",
		"unlocked_trails": ["classic"],
		"equipped_trail": "classic",
		"unlocked_helmets": ["classic"],
		"equipped_helmet": "classic",
		"unlocked_gadgets": ["shield"],
		"equipped_gadget": "shield",
		"rider_id": "boy",
		"no_forced_ads": false,
		"starter_pack_owned": false,
		"privacy": {
			"consent_resolved": false,
			"personalized_ads": false,
		},
		"daily": {
			"last_day": "",
			"last_unix": 0,
			"streak": 0,
			"deliveries_today": 0,
			"near_miss_today": 0,
			"runs_today": 0,
			"free_crate_used": false,
			"claimed_ids": [],
		},
		"settings": {
			"sfx_enabled": true,
			"music_enabled": true,
			"shake_enabled": true,
			"hitstop_enabled": true,
			"joystick_dynamic": true,
			"atmosphere_mode": "auto",
		},
	}


func _sanitize_and_migrate(raw: Dictionary) -> Dictionary:
	var def: Dictionary = _make_default_data()
	def["revision"] = maxi(0, int(raw.get("revision", 0)))
	def["coins"] = clampi(int(raw.get("coins", 0)), 0, 9999999)
	def["best_score"] = clampi(int(raw.get("best_score", 0)), 0, 99999999)
	def["best_deliveries"] = clampi(int(raw.get("best_deliveries", 0)), 0, 99999)
	def["total_deliveries"] = clampi(int(raw.get("total_deliveries", def["best_deliveries"])), 0, 9999999)
	def["claimed_rank"] = clampi(int(raw.get("claimed_rank", 1)), 1, COURIER_RANKS.size())
	def["rate_prompt_shown"] = bool(raw.get("rate_prompt_shown", false))
	if raw.get("claimed_achievements") is Array:
		var cleaned_ach: Array[String] = []
		for item: Variant in raw["claimed_achievements"]:
			var aid: String = str(item)
			if not (aid in cleaned_ach):
				cleaned_ach.append(aid)
		def["claimed_achievements"] = cleaned_ach
	if raw.get("stats") is Dictionary:
		var st_raw: Dictionary = raw["stats"]
		for k: String in ["total_runs", "distance_m", "total_close_calls", "total_vip_deliveries", "best_streak", "total_stunts"]:
			def["stats"][k] = maxi(0, int(st_raw.get(k, 0)))

	if raw.get("challenge_bests") is Dictionary:
		var cb: Dictionary = raw["challenge_bests"]
		for k: String in ["echo_storm", "one_hit_blitz", "no_dash_rush"]:
			def["challenge_bests"][k] = clampi(int(cb.get(k, 0)), 0, 99999999)

	if raw.get("upgrades") is Dictionary:
		var up: Dictionary = raw["upgrades"]
		for k: String in ["dash_cd", "delivery_time", "magnet_radius", "near_miss_coins", "top_speed", "powerup_duration", "combo_window", "vip_bonus"]:
			def["upgrades"][k] = clampi(int(up.get(k, 0)), 0, GameConfig.MAX_UPGRADE_LEVEL)

	var valid_skins: Array[String] = []
	for s: SkinData in SkinCatalog.get_all_skins():
		valid_skins.append(s.skin_id)

	if raw.get("unlocked_skins") is Array:
		var cleaned_skins: Array[String] = ["default_courier"]
		for item: Variant in raw["unlocked_skins"]:
			var sid: String = str(item)
			if sid in valid_skins and not (sid in cleaned_skins):
				cleaned_skins.append(sid)
		def["unlocked_skins"] = cleaned_skins

	var eq: String = str(raw.get("equipped_skin", "default_courier"))
	def["equipped_skin"] = eq if eq in def["unlocked_skins"] else "default_courier"

	var valid_trails: Array[String] = []
	for t: Dictionary in SkinCatalog.get_all_trails():
		valid_trails.append(str(t["id"]))
	if raw.get("unlocked_trails") is Array:
		var cleaned_trails: Array[String] = ["classic"]
		for item: Variant in raw["unlocked_trails"]:
			var tid: String = str(item)
			if tid in valid_trails and not (tid in cleaned_trails):
				cleaned_trails.append(tid)
		def["unlocked_trails"] = cleaned_trails
	var eq_t: String = str(raw.get("equipped_trail", "classic"))
	def["equipped_trail"] = eq_t if eq_t in def["unlocked_trails"] else "classic"

	var valid_helmets: Array[String] = []
	for h: Dictionary in SkinCatalog.get_all_helmets():
		valid_helmets.append(str(h["id"]))
	if raw.get("unlocked_helmets") is Array:
		var cleaned_helmets: Array[String] = ["classic"]
		for item: Variant in raw["unlocked_helmets"]:
			var hid: String = str(item)
			if hid in valid_helmets and not (hid in cleaned_helmets):
				cleaned_helmets.append(hid)
		def["unlocked_helmets"] = cleaned_helmets
	var eq_h: String = str(raw.get("equipped_helmet", "classic"))
	def["equipped_helmet"] = eq_h if eq_h in def["unlocked_helmets"] else "classic"

	var valid_gadgets: Array[String] = ["shield", "mini_magnet", "sonic_horn"]
	if raw.get("unlocked_gadgets") is Array:
		var cleaned_g: Array[String] = ["shield"]
		for item: Variant in raw["unlocked_gadgets"]:
			var gid: String = str(item)
			if gid in valid_gadgets and not (gid in cleaned_g):
				cleaned_g.append(gid)
		def["unlocked_gadgets"] = cleaned_g
	var eq_g: String = str(raw.get("equipped_gadget", "shield"))
	def["equipped_gadget"] = eq_g if eq_g in def["unlocked_gadgets"] else "shield"

	var rid: String = str(raw.get("rider_id", "boy"))
	def["rider_id"] = rid if rid in ["boy", "girl"] else "boy"

	def["no_forced_ads"] = bool(raw.get("no_forced_ads", false))
	def["starter_pack_owned"] = bool(raw.get("starter_pack_owned", false))
	if def["starter_pack_owned"]:
		def["no_forced_ads"] = true

	if raw.get("privacy") is Dictionary:
		var pr: Dictionary = raw["privacy"]
		def["privacy"]["consent_resolved"] = bool(pr.get("consent_resolved", false))
		def["privacy"]["personalized_ads"] = bool(pr.get("personalized_ads", false))

	if raw.get("daily") is Dictionary:
		var dl: Dictionary = raw["daily"]
		def["daily"]["last_day"] = str(dl.get("last_day", ""))
		def["daily"]["last_unix"] = maxi(0, int(dl.get("last_unix", 0)))
		def["daily"]["streak"] = clampi(int(dl.get("streak", 0)), 0, 9999)
		def["daily"]["deliveries_today"] = clampi(int(dl.get("deliveries_today", 0)), 0, 99999)
		def["daily"]["near_miss_today"] = clampi(int(dl.get("near_miss_today", 0)), 0, 99999)
		def["daily"]["runs_today"] = clampi(int(dl.get("runs_today", 0)), 0, 99999)
		def["daily"]["free_crate_used"] = bool(dl.get("free_crate_used", false))
		if dl.get("claimed_ids") is Array:
			def["daily"]["claimed_ids"] = dl["claimed_ids"].duplicate()

	if raw.get("settings") is Dictionary:
		var st: Dictionary = raw["settings"]
		for k: String in ["sfx_enabled", "music_enabled", "shake_enabled", "hitstop_enabled", "joystick_dynamic"]:
			def["settings"][k] = bool(st.get(k, true))
		var am: String = str(st.get("atmosphere_mode", "auto"))
		def["settings"]["atmosphere_mode"] = am if am in ["auto", "day", "sunset", "night", "rain"] else "auto"

	return def


func _migrate_legacy_m1() -> void:
	if not FileAccess.file_exists(M1_LEGACY_PATH):
		return
	var cfg := ConfigFile.new()
	if cfg.load(M1_LEGACY_PATH) != OK:
		return
	_data["best_score"] = clampi(int(cfg.get_value("stats", "best_score", 0)), 0, 99999999)
	_data["best_deliveries"] = clampi(int(cfg.get_value("stats", "best_deliveries", 0)), 0, 99999)
	_data["coins"] = clampi(int(cfg.get_value("stats", "total_coins", 0)), 0, 9999999)
	_data["challenge_bests"]["echo_storm"] = int(cfg.get_value("challenges", "echo_storm", 0))
	_data["challenge_bests"]["one_hit_blitz"] = int(cfg.get_value("challenges", "one_hit_blitz", 0))
	_data["challenge_bests"]["no_dash_rush"] = int(cfg.get_value("challenges", "no_dash_rush", 0))
	for k: String in ["sfx_enabled", "shake_enabled", "hitstop_enabled", "joystick_dynamic"]:
		_data["settings"][k] = bool(cfg.get_value("settings", k, true))


func _check_daily_refresh() -> void:
	var now_unix: int = int(Time.get_unix_time_from_system())
	var last_unix: int = int(_data["daily"].get("last_unix", 0))
	# Anti-clock-rollback guard: ignore if system clock was moved backwards
	if now_unix < last_unix - 300:
		return

	var today: String = Time.get_date_string_from_system(true)
	var last_day: String = str(_data["daily"].get("last_day", ""))
	if today != last_day:
		var seconds_diff: int = now_unix - last_unix
		if last_day == "":
			_data["daily"]["streak"] = 1
		elif seconds_diff <= 172800: # within 48h window
			_data["daily"]["streak"] = int(_data["daily"].get("streak", 0)) + 1
		else:
			_data["daily"]["streak"] = 1
		_data["daily"]["last_day"] = today
		_data["daily"]["deliveries_today"] = 0
		_data["daily"]["near_miss_today"] = 0
		_data["daily"]["runs_today"] = 0
		_data["daily"]["free_crate_used"] = false
		_data["daily"]["claimed_ids"] = []
		_data["daily"]["last_unix"] = now_unix
		save_data()
	elif now_unix > last_unix:
		_data["daily"]["last_unix"] = now_unix


# --- Public Accessors ---

func get_coins() -> int:
	return int(_data.get("coins", 0))


func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	_data["coins"] = clampi(get_coins() + amount, 0, 9999999)
	save_data()
	data_changed.emit()


func spend_coins(amount: int) -> bool:
	if amount <= 0 or get_coins() < amount:
		return false
	_data["coins"] -= amount
	save_data()
	data_changed.emit()
	return true


func get_best_score(mode: GameConfig.ChallengeMode = GameConfig.ChallengeMode.NONE) -> int:
	match mode:
		GameConfig.ChallengeMode.ECHO_STORM:
			return int(_data["challenge_bests"].get("echo_storm", 0))
		GameConfig.ChallengeMode.ONE_HIT_BLITZ:
			return int(_data["challenge_bests"].get("one_hit_blitz", 0))
		GameConfig.ChallengeMode.NO_DASH_RUSH:
			return int(_data["challenge_bests"].get("no_dash_rush", 0))
		_:
			return int(_data.get("best_score", 0))


func get_best_deliveries() -> int:
	return int(_data.get("best_deliveries", 0))


func get_challenge_bests() -> Dictionary:
	return {
		GameConfig.ChallengeMode.ECHO_STORM: get_best_score(GameConfig.ChallengeMode.ECHO_STORM),
		GameConfig.ChallengeMode.ONE_HIT_BLITZ: get_best_score(GameConfig.ChallengeMode.ONE_HIT_BLITZ),
		GameConfig.ChallengeMode.NO_DASH_RUSH: get_best_score(GameConfig.ChallengeMode.NO_DASH_RUSH),
	}


func record_run_result(mode: GameConfig.ChallengeMode, score: int, deliveries: int, near_misses: int, coins_earned: int, count_run: bool = true, delta_deliveries: int = -1, delta_near_misses: int = -1) -> bool:
	var prev_best: int = get_best_score(mode)
	var is_new_best: bool = score > prev_best and score > 0
	if score > prev_best:
		match mode:
			GameConfig.ChallengeMode.ECHO_STORM:
				_data["challenge_bests"]["echo_storm"] = score
			GameConfig.ChallengeMode.ONE_HIT_BLITZ:
				_data["challenge_bests"]["one_hit_blitz"] = score
			GameConfig.ChallengeMode.NO_DASH_RUSH:
				_data["challenge_bests"]["no_dash_rush"] = score
			_:
				_data["best_score"] = score

	if deliveries > get_best_deliveries():
		_data["best_deliveries"] = deliveries

	var d_deliv: int = deliveries if delta_deliveries < 0 else maxi(0, delta_deliveries)
	var d_nm: int = near_misses if delta_near_misses < 0 else maxi(0, delta_near_misses)
	_data["coins"] = clampi(get_coins() + maxi(0, coins_earned), 0, 9999999)
	_data["total_deliveries"] = clampi(int(_data.get("total_deliveries", 0)) + d_deliv, 0, 9999999)

	# Check Courier Career Rank-Up milestones
	var prev_claimed: int = clampi(int(_data.get("claimed_rank", 1)), 1, COURIER_RANKS.size())
	var total_del: int = int(_data["total_deliveries"])
	for r_dict: Dictionary in COURIER_RANKS:
		var r_lvl: int = int(r_dict["level"])
		if r_lvl > prev_claimed and total_del >= int(r_dict["goal"]):
			var r_rew: int = int(r_dict["reward"])
			_data["coins"] = clampi(int(_data["coins"]) + r_rew, 0, 9999999)
			_data["claimed_rank"] = r_lvl
			prev_claimed = r_lvl
			_recent_rankup_banner = "RANK UP: %s (+%d COINS!)" % [str(r_dict["title"]), r_rew]

	_data["daily"]["deliveries_today"] = int(_data["daily"].get("deliveries_today", 0)) + d_deliv
	_data["daily"]["near_miss_today"] = int(_data["daily"].get("near_miss_today", 0)) + d_nm
	if _data.get("stats") is Dictionary:
		_data["stats"]["total_close_calls"] = int(_data["stats"].get("total_close_calls", 0)) + d_nm
		if count_run:
			_data["stats"]["total_runs"] = int(_data["stats"].get("total_runs", 0)) + 1
	if count_run:
		_data["daily"]["runs_today"] = int(_data["daily"].get("runs_today", 0)) + 1
	save_data()
	data_changed.emit()
	return is_new_best


func record_career_extras(distance_m: int, vip_deliveries: int, stunts: int, max_streak: int) -> void:
	if not (_data.get("stats") is Dictionary):
		return
	_data["stats"]["distance_m"] = int(_data["stats"].get("distance_m", 0)) + maxi(0, distance_m)
	_data["stats"]["total_vip_deliveries"] = int(_data["stats"].get("total_vip_deliveries", 0)) + maxi(0, vip_deliveries)
	_data["stats"]["total_stunts"] = int(_data["stats"].get("total_stunts", 0)) + maxi(0, stunts)
	_data["stats"]["best_streak"] = maxi(int(_data["stats"].get("best_streak", 0)), max_streak)
	save_data()
	data_changed.emit()


func get_career_stats() -> Dictionary:
	return (_data["stats"] as Dictionary).duplicate() if _data.get("stats") is Dictionary else {}


func get_achievements_status() -> Array[Dictionary]:
	var stats: Dictionary = get_career_stats()
	var claimed: Array = _data.get("claimed_achievements", [])
	var out: Array[Dictionary] = []
	for a: Dictionary in ACHIEVEMENTS:
		var aid: String = str(a["id"])
		var goal: int = int(a["goal"])
		var prog: int = mini(int(stats.get(str(a["stat"]), 0)), goal)
		out.append({
			"id": aid,
			"title": str(a["title"]),
			"desc": str(a["desc"]),
			"prog": prog,
			"goal": goal,
			"reward": int(a["reward"]),
			"done": prog >= goal,
			"claimed": aid in claimed,
		})
	return out


func claim_achievement(ach_id: String) -> int:
	var claimed: Array = _data.get("claimed_achievements", [])
	if ach_id in claimed:
		return 0
	for a: Dictionary in ACHIEVEMENTS:
		if str(a["id"]) == ach_id:
			var stats: Dictionary = get_career_stats()
			if int(stats.get(str(a["stat"]), 0)) < int(a["goal"]):
				return 0
			var rew: int = int(a["reward"])
			claimed.append(ach_id)
			_data["claimed_achievements"] = claimed
			_data["coins"] = clampi(get_coins() + rew, 0, 9999999)
			save_data()
			data_changed.emit()
			return rew
	return 0


func should_show_rate_prompt() -> bool:
	if bool(_data.get("rate_prompt_shown", false)):
		return false
	return int(get_career_stats().get("total_runs", 0)) >= 4 and get_best_score() >= 300


func mark_rate_prompt_shown() -> void:
	_data["rate_prompt_shown"] = true
	save_data()


func get_upgrade_level(upgrade_id: String) -> int:
	return clampi(int(_data["upgrades"].get(upgrade_id, 0)), 0, GameConfig.MAX_UPGRADE_LEVEL)


func get_upgrade_cost(upgrade_id: String) -> int:
	var lvl: int = get_upgrade_level(upgrade_id)
	return 60 + lvl * 85 + lvl * lvl * 35


func try_buy_upgrade(upgrade_id: String) -> bool:
	var lvl: int = get_upgrade_level(upgrade_id)
	if lvl >= GameConfig.MAX_UPGRADE_LEVEL:
		return false
	var cost: int = get_upgrade_cost(upgrade_id)
	if not spend_coins(cost):
		return false
	_data["upgrades"][upgrade_id] = lvl + 1
	save_data()
	data_changed.emit()
	return true


# Upgrade Stat Helpers
func get_dash_cooldown_bonus_mult() -> float:
	return 1.0 - float(get_upgrade_level("dash_cd")) * 0.07


func get_delivery_time_bonus() -> float:
	return float(get_upgrade_level("delivery_time")) * 0.35


func get_magnet_radius_bonus() -> float:
	return float(get_upgrade_level("magnet_radius")) * 1.1


func get_near_miss_coin_bonus() -> int:
	return get_upgrade_level("near_miss_coins")


func get_top_speed_bonus_mult() -> float:
	return 1.0 + float(get_upgrade_level("top_speed")) * 0.03


func get_powerup_duration_bonus() -> float:
	return float(get_upgrade_level("powerup_duration")) * 0.7


func get_combo_window_bonus() -> float:
	return float(get_upgrade_level("combo_window")) * 1.0


func get_vip_bonus_coins() -> int:
	return get_upgrade_level("vip_bonus")


func get_vip_bonus_score_mult() -> float:
	return 1.0 + float(get_upgrade_level("vip_bonus")) * 0.15


# Skins
func is_skin_unlocked(skin_id: String) -> bool:
	return skin_id in _data["unlocked_skins"]


func get_equipped_skin_id() -> String:
	return str(_data.get("equipped_skin", "default_courier"))


func get_equipped_skin() -> SkinData:
	return SkinCatalog.get_skin(get_equipped_skin_id())


func unlock_skin(skin_id: String) -> void:
	if not is_skin_unlocked(skin_id):
		(_data["unlocked_skins"] as Array).append(skin_id)
		save_data()
		data_changed.emit()


func equip_skin(skin_id: String) -> bool:
	if not is_skin_unlocked(skin_id):
		return false
	_data["equipped_skin"] = skin_id
	save_data()
	data_changed.emit()
	return true


# Trails
func is_trail_unlocked(trail_id: String) -> bool:
	return trail_id in _data["unlocked_trails"]


func get_equipped_trail_id() -> String:
	return str(_data.get("equipped_trail", "classic"))


func get_equipped_trail() -> Dictionary:
	return SkinCatalog.get_trail(get_equipped_trail_id())


func unlock_trail(trail_id: String) -> void:
	if not is_trail_unlocked(trail_id):
		(_data["unlocked_trails"] as Array).append(trail_id)
		save_data()
		data_changed.emit()


func equip_trail(trail_id: String) -> bool:
	if not is_trail_unlocked(trail_id):
		return false
	_data["equipped_trail"] = trail_id
	save_data()
	data_changed.emit()
	return true


# Helmets
func is_helmet_unlocked(helmet_id: String) -> bool:
	return helmet_id in _data["unlocked_helmets"]


func get_equipped_helmet_id() -> String:
	return str(_data.get("equipped_helmet", "classic"))


func get_equipped_helmet() -> Dictionary:
	return SkinCatalog.get_helmet(get_equipped_helmet_id())


func unlock_helmet(helmet_id: String) -> void:
	if not is_helmet_unlocked(helmet_id):
		(_data["unlocked_helmets"] as Array).append(helmet_id)
		save_data()
		data_changed.emit()


func equip_helmet(helmet_id: String) -> bool:
	if not is_helmet_unlocked(helmet_id):
		return false
	_data["equipped_helmet"] = helmet_id
	save_data()
	data_changed.emit()
	return true


# Rider character (boy / girl)
func get_rider_id() -> String:
	var r: String = str(_data.get("rider_id", "boy"))
	return r if r in ["boy", "girl"] else "boy"


func set_rider_id(rider_id: String) -> void:
	if not (rider_id in ["boy", "girl"]):
		return
	if get_rider_id() == rider_id:
		return
	_data["rider_id"] = rider_id
	save_data()
	data_changed.emit()


# Equippable Active Gadgets
func is_gadget_unlocked(gid: String) -> bool:
	return gid in _data.get("unlocked_gadgets", ["shield"])


func get_equipped_gadget_id() -> String:
	return str(_data.get("equipped_gadget", "shield"))


func unlock_gadget(gid: String) -> void:
	if not is_gadget_unlocked(gid):
		(_data["unlocked_gadgets"] as Array).append(gid)
		save_data()
		data_changed.emit()


func equip_gadget(gid: String) -> bool:
	if not is_gadget_unlocked(gid):
		return false
	_data["equipped_gadget"] = gid
	save_data()
	data_changed.emit()
	return true


# Entitlements & Privacy
func has_no_forced_ads() -> bool:
	return bool(_data.get("no_forced_ads", false))


func grant_no_forced_ads() -> void:
	_data["no_forced_ads"] = true
	save_data()
	data_changed.emit()


func is_starter_pack_owned() -> bool:
	return bool(_data.get("starter_pack_owned", false))


func grant_starter_pack() -> bool:
	if is_starter_pack_owned():
		return false
	_data["starter_pack_owned"] = true
	_data["no_forced_ads"] = true
	if not is_skin_unlocked("neon_volt"):
		(_data["unlocked_skins"] as Array).append("neon_volt")
	if not is_trail_unlocked("solar_flame"):
		(_data["unlocked_trails"] as Array).append("solar_flame")
	if not is_helmet_unlocked("gold_crown"):
		(_data["unlocked_helmets"] as Array).append("gold_crown")
	_data["coins"] = clampi(get_coins() + 400, 0, 9999999)
	save_data()
	data_changed.emit()
	return true


func get_privacy_settings() -> Dictionary:
	return (_data["privacy"] as Dictionary).duplicate()


func set_privacy_consent(resolved: bool, personalized: bool) -> void:
	_data["privacy"]["consent_resolved"] = resolved
	_data["privacy"]["personalized_ads"] = personalized
	save_data()
	data_changed.emit()


func get_settings() -> Dictionary:
	return (_data["settings"] as Dictionary).duplicate()


func set_settings(new_settings: Dictionary) -> void:
	for k: String in ["sfx_enabled", "music_enabled", "shake_enabled", "hitstop_enabled", "joystick_dynamic"]:
		_data["settings"][k] = bool(new_settings.get(k, true))
	var am: String = str(new_settings.get("atmosphere_mode", _data["settings"].get("atmosphere_mode", "auto")))
	_data["settings"]["atmosphere_mode"] = am if am in ["auto", "day", "sunset", "night", "rain"] else "auto"
	save_data()
	data_changed.emit()


func pop_recent_rankup() -> String:
	var msg: String = _recent_rankup_banner
	_recent_rankup_banner = ""
	return msg


func get_courier_rank_info() -> Dictionary:
	var total_del: int = int(_data.get("total_deliveries", 0))
	var cur: Dictionary = COURIER_RANKS[0]
	var nxt: Dictionary = {}
	for i: int in range(COURIER_RANKS.size()):
		if total_del >= int(COURIER_RANKS[i]["goal"]):
			cur = COURIER_RANKS[i]
			nxt = COURIER_RANKS[i + 1] if (i + 1) < COURIER_RANKS.size() else {}
	var next_goal: int = int(nxt.get("goal", int(cur["goal"])))
	var span: int = maxi(1, next_goal - int(cur["goal"]))
	var prog: float = 1.0 if nxt.is_empty() else clampf(float(total_del - int(cur["goal"])) / float(span), 0.0, 1.0)
	return {
		"level": int(cur["level"]),
		"title": str(cur["title"]),
		"total_deliveries": total_del,
		"next_goal": next_goal,
		"maxed": nxt.is_empty(),
		"progress": prog,
	}


func get_daily_summary() -> Dictionary:
	_check_daily_refresh()
	return (_data["daily"] as Dictionary).duplicate()


func is_free_daily_crate_available() -> bool:
	_check_daily_refresh()
	return not bool(_data["daily"].get("free_crate_used", false))


func consume_free_daily_crate() -> bool:
	if not is_free_daily_crate_available():
		return false
	_data["daily"]["free_crate_used"] = true
	save_data()
	data_changed.emit()
	return true


func grant_crate_reward(item: Dictionary) -> Dictionary:
	var kind: String = str(item.get("kind", "coins"))
	var item_id: String = str(item.get("id", ""))
	var res := {"unlocked_new": false, "coins_granted": 0, "kind": kind, "id": item_id}
	match kind:
		"skin":
			if not is_skin_unlocked(item_id):
				(_data["unlocked_skins"] as Array).append(item_id)
				res["unlocked_new"] = true
			else:
				var bonus: int = int(item.get("dup_coins", 80))
				_data["coins"] = clampi(get_coins() + bonus, 0, 9999999)
				res["coins_granted"] = bonus
		"trail":
			if not is_trail_unlocked(item_id):
				(_data["unlocked_trails"] as Array).append(item_id)
				res["unlocked_new"] = true
			else:
				var bonus: int = int(item.get("dup_coins", 65))
				_data["coins"] = clampi(get_coins() + bonus, 0, 9999999)
				res["coins_granted"] = bonus
		"helmet":
			if not is_helmet_unlocked(item_id):
				(_data["unlocked_helmets"] as Array).append(item_id)
				res["unlocked_new"] = true
			else:
				var bonus: int = int(item.get("dup_coins", 65))
				_data["coins"] = clampi(get_coins() + bonus, 0, 9999999)
				res["coins_granted"] = bonus
		_:
			var amt: int = maxi(10, int(item.get("coins", 50)))
			_data["coins"] = clampi(get_coins() + amt, 0, 9999999)
			res["coins_granted"] = amt
	save_data()
	data_changed.emit()
	return res


func claim_daily_mission(mission_id: String, reward_coins: int) -> bool:
	var claimed: Array = _data["daily"].get("claimed_ids", [])
	if mission_id in claimed:
		return false
	claimed.append(mission_id)
	_data["daily"]["claimed_ids"] = claimed
	_data["coins"] = clampi(get_coins() + reward_coins, 0, 9999999)
	save_data()
	data_changed.emit()
	return true
