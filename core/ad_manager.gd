extends Node
## Reusable, Google-Play-safe AdManager Autoload.
## Runs in desktop mock_mode by default and uses Google official Test Ad Unit IDs until release.
## Enforces GDPR/UMP consent hooks, single-flight ad locks, and frequency-capped interstitials.

signal rewarded_completed(placement: String, earned: bool)
signal interstitial_closed
signal consent_updated(personalized: bool)

# Google Official Android Test Ad Unit IDs (replace with your AdMob IDs only for production release)
@export var android_interstitial_id: String = "ca-app-pub-3940256099942544/1033173712"
@export var android_rewarded_id: String = "ca-app-pub-3940256099942544/5224354917"
@export var mock_mode: bool = true

var is_run_active: bool = false
var _ad_in_progress: bool = false
var _runs_since_interstitial: int = 0
var _last_interstitial_msec: int = -120000


func _ready() -> void:
	# Automatically enable mock_mode on desktop / editor for zero-friction testing
	var os_name: String = OS.get_name()
	if os_name in ["Windows", "macOS", "Linux"] or OS.has_feature("editor"):
		mock_mode = true
	else:
		# Real mobile device: stay in mock_mode unless native AdMob plugin singleton exists
		mock_mode = not Engine.has_singleton("PoingGodotAdMob") and not Engine.has_singleton("AdMob")


func set_run_active(active: bool) -> void:
	is_run_active = active


func is_busy() -> bool:
	return _ad_in_progress


func needs_consent_prompt() -> bool:
	var privacy: Dictionary = SaveManager.get_privacy_settings()
	return not bool(privacy.get("consent_resolved", false))


func set_personalized_ads(allowed: bool) -> void:
	SaveManager.set_privacy_consent(true, allowed)
	consent_updated.emit(allowed)


func can_show_interstitial() -> bool:
	if is_run_active or _ad_in_progress:
		return false
	if SaveManager.has_no_forced_ads():
		return false
	if _runs_since_interstitial < GameConfig.INTERSTITIAL_EVERY_N_RUNS:
		return false
	var elapsed_sec: float = float(Time.get_ticks_msec() - _last_interstitial_msec) / 1000.0
	return elapsed_sec >= GameConfig.INTERSTITIAL_COOLDOWN_SEC


func notify_game_over_and_maybe_show_interstitial() -> bool:
	if is_run_active:
		return false
	_runs_since_interstitial += 1
	if not can_show_interstitial():
		return false

	_ad_in_progress = true
	_runs_since_interstitial = 0
	_last_interstitial_msec = Time.get_ticks_msec()

	if mock_mode:
		await get_tree().create_timer(0.35, true, false, true).timeout
		_ad_in_progress = false
		interstitial_closed.emit()
		return true

	# Production Android AdMob bridge hook would present loaded interstitial here
	_ad_in_progress = false
	interstitial_closed.emit()
	return true


func show_rewarded(placement: String) -> void:
	if _ad_in_progress:
		return
	_ad_in_progress = true

	if mock_mode:
		await get_tree().create_timer(0.45, true, false, true).timeout
		_ad_in_progress = false
		# Payout is ONLY granted on explicit completion callback
		rewarded_completed.emit(placement, true)
		return

	# Production Android AdMob bridge hook: connect native reward callback -> rewarded_completed.emit(placement, true)
	_ad_in_progress = false
	rewarded_completed.emit(placement, false)
