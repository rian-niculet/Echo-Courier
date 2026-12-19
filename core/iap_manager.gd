extends Node
## Reusable Google Play Billing IAPManager Autoload.
## Runs in desktop mock_mode by default; ready for GodotGooglePlayBilling plugin on Android.

signal purchase_completed(product_id: String, success: bool, message: String)
signal purchases_restored(restored_count: int)

const PRODUCT_REMOVE_ADS: String = "remove_forced_ads"
const PRODUCT_STARTER_PACK: String = "starter_pack"
const PRODUCT_COIN_SMALL: String = "coin_pack_small"

@export var mock_mode: bool = true

var _purchase_in_flight: bool = false
var _billing_client: Object = null


func _ready() -> void:
	if Engine.has_singleton("GodotGooglePlayBilling") and not OS.has_feature("editor"):
		mock_mode = false
		_billing_client = Engine.get_singleton("GodotGooglePlayBilling")
	else:
		mock_mode = true


func buy_product(product_id: String) -> void:
	if _purchase_in_flight:
		return
	_purchase_in_flight = true

	if mock_mode:
		await get_tree().create_timer(0.3, true, false, true).timeout
		var ok: bool = _apply_verified_purchase(product_id)
		_purchase_in_flight = false
		purchase_completed.emit(product_id, ok, "Mock purchase complete" if ok else "Already owned")
		return

	# Production Google Play Billing hook: startConnection -> launchBillingFlow -> acknowledge/consume -> _apply_verified_purchase
	_purchase_in_flight = false
	purchase_completed.emit(product_id, false, "Billing plugin not connected")


func restore_purchases() -> void:
	if _purchase_in_flight:
		return
	if mock_mode:
		var count: int = 0
		if SaveManager.has_no_forced_ads():
			count += 1
		if SaveManager.is_starter_pack_owned():
			count += 1
		purchases_restored.emit(count)
		return

	purchases_restored.emit(0)


func _apply_verified_purchase(product_id: String) -> bool:
	match product_id:
		PRODUCT_REMOVE_ADS:
			if SaveManager.has_no_forced_ads():
				return false
			SaveManager.grant_no_forced_ads()
			return true
		PRODUCT_STARTER_PACK:
			return SaveManager.grant_starter_pack()
		PRODUCT_COIN_SMALL:
			SaveManager.add_coins(500)
			return true
		_:
			return false
