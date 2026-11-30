extends Node
class_name GodotPetalAPIDemo

signal ad_loaded(type: String)
signal ad_failed(type: String, code: int)
signal reward_earned(type: String, amount: int)
signal products_loaded(products: Array)
signal purchase_success(data: Dictionary)
signal purchase_failed(code: int)
signal purchase_restored(data: Dictionary)
signal purchase_canceled()
signal purchase_consumed(token: String)

const PLUGIN_NAME := "GodotPetal"
const BANNER_AD_ID := "testw6vs28auh3"
const INTERSTITIAL_AD_ID := "testb4znbuh3n2"
const REWARDED_AD_ID := "testx9dtjwj8hp"
const PRICE_TYPE_CONSUMABLE := 0
const PRICE_TYPE_NONCONSUMABLE := 1
const PRICE_TYPE_SUBSCRIPTION := 2

var _plugin: Object = null
var _pending_interstitial := false
var _pending_rewarded := false

func _ready() -> void:
	if not Engine.has_singleton(PLUGIN_NAME):
		push_warning("GodotPetal is only available on Android exports with the plugin enabled.")
		return
	_plugin = Engine.get_singleton(PLUGIN_NAME)
	_plugin.connect("ad_loaded", Callable(self, "_on_ad_loaded"))
	_plugin.connect("ad_failed", Callable(self, "_on_ad_failed"))
	_plugin.connect("reward_earned", Callable(self, "_on_reward_earned"))
	_plugin.connect("products_loaded", Callable(self, "_on_products_loaded"))
	_plugin.connect("purchase_success", Callable(self, "_on_purchase_success"))
	_plugin.connect("purchase_failed", Callable(self, "_on_purchase_failed"))
	_plugin.connect("purchase_restored", Callable(self, "_on_purchase_restored"))
	_plugin.connect("purchase_canceled", Callable(self, "_on_purchase_canceled"))
	_plugin.connect("purchase_consumed", Callable(self, "_on_purchase_consumed"))

func is_available() -> bool:
	return _plugin != null

func init() -> bool:
	if _plugin == null:
		push_error("GodotPetal is unavailable.")
		return false
	_plugin.initialize()
	return true

func load_banner(unit_id: String = BANNER_AD_ID) -> void:
	if _plugin != null:
		_plugin.loadBanner(unit_id)

func show_banner() -> void:
	if _plugin != null:
		_plugin.showBanner()

func hide_banner() -> void:
	if _plugin != null:
		_plugin.hideBanner()

func destroy_banner() -> void:
	if _plugin != null:
		_plugin.destroyBanner()

func load_interstitial(unit_id: String = INTERSTITIAL_AD_ID) -> void:
	if _plugin != null:
		_plugin.loadInterstitial(unit_id)

func show_interstitial(unit_id: String = "") -> bool:
	if _plugin == null:
		return false
	if _plugin.isInterstitialLoaded():
		_plugin.showInterstitial()
	else:
		var id := unit_id if not unit_id.is_empty() else INTERSTITIAL_AD_ID
		_pending_interstitial = true
		_plugin.loadInterstitial(id)
	return true

func load_rewarded(unit_id: String = REWARDED_AD_ID) -> void:
	if _plugin != null:
		_plugin.loadRewarded(unit_id)

func show_rewarded(unit_id: String = "") -> bool:
	if _plugin == null:
		return false
	if _plugin.isRewardedLoaded():
		_plugin.showRewarded()
	else:
		var id := unit_id if not unit_id.is_empty() else REWARDED_AD_ID
		_pending_rewarded = true
		_plugin.loadRewarded(id)
	return true

func query_products(product_ids: PackedStringArray, price_type: int = PRICE_TYPE_CONSUMABLE) -> void:
	if _plugin == null:
		return
	if price_type == PRICE_TYPE_CONSUMABLE:
		_plugin.queryProducts(product_ids)
	else:
		_plugin.queryProductsWithType(product_ids, price_type)

func purchase(product_id: String, price_type: int = PRICE_TYPE_CONSUMABLE) -> void:
	if _plugin == null:
		return
	if price_type == PRICE_TYPE_CONSUMABLE:
		_plugin.purchase(product_id)
	else:
		_plugin.purchaseWithType(product_id, price_type)

func consume(token: String) -> void:
	if _plugin != null:
		_plugin.consume(token)

func restore_purchases() -> void:
	if _plugin != null:
		_plugin.restorePurchases()

func _on_ad_loaded(type: String) -> void:
	if type == "interstitial" and _pending_interstitial:
		_pending_interstitial = false
		_plugin.showInterstitial()
	if type == "rewarded" and _pending_rewarded:
		_pending_rewarded = false
		_plugin.showRewarded()
	ad_loaded.emit(type)

func _on_ad_failed(type: String, code: int) -> void:
	if type == "interstitial":
		_pending_interstitial = false
	if type == "rewarded":
		_pending_rewarded = false
	ad_failed.emit(type, code)

func _on_reward_earned(type: String, amount: int) -> void:
	reward_earned.emit(type, amount)

func _on_products_loaded(products_json: String) -> void:
	var parsed: Variant = JSON.parse_string(products_json)
	products_loaded.emit(parsed if parsed is Array else [])

func _on_purchase_success(data_json: String) -> void:
	var parsed: Variant = JSON.parse_string(data_json)
	purchase_success.emit(parsed if parsed is Dictionary else {})

func _on_purchase_failed(code: int) -> void:
	purchase_failed.emit(code)

func _on_purchase_restored(data_json: String) -> void:
	var parsed: Variant = JSON.parse_string(data_json)
	purchase_restored.emit(parsed if parsed is Dictionary else {})

func _on_purchase_canceled() -> void:
	purchase_canceled.emit()

func _on_purchase_consumed(token: String) -> void:
	purchase_consumed.emit(token)
