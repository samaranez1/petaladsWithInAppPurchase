extends Control

const GodotPetalScript = preload("res://addons/GodotPetal/GodotPetal.gd")

@onready var status_label: Label = $Layout/Status
@onready var product_input: LineEdit = $Layout/ProductId

var petal: Node
var last_purchase_token := ""

func _ready() -> void:
	petal = GodotPetalScript.new()
	add_child(petal)
	petal.ad_loaded.connect(_on_ad_loaded)
	petal.ad_failed.connect(_on_ad_failed)
	petal.reward_earned.connect(_on_reward_earned)
	petal.products_loaded.connect(_on_products_loaded)
	petal.purchase_success.connect(_on_purchase_success)
	petal.purchase_failed.connect(_on_purchase_failed)
	petal.purchase_restored.connect(_on_purchase_restored)
	petal.purchase_canceled.connect(_on_purchase_canceled)
	petal.purchase_consumed.connect(_on_purchase_consumed)
	$Layout/InitButton.pressed.connect(_on_init_pressed)
	$Layout/BannerButton.pressed.connect(_on_banner_pressed)
	$Layout/InterstitialButton.pressed.connect(_on_interstitial_pressed)
	$Layout/RewardedButton.pressed.connect(_on_rewarded_pressed)
	$Layout/QueryProductsButton.pressed.connect(_on_query_products_pressed)
	$Layout/PurchaseButton.pressed.connect(_on_purchase_pressed)
	$Layout/RestoreButton.pressed.connect(_on_restore_pressed)
	$Layout/ConsumeButton.pressed.connect(_on_consume_pressed)
	if petal.is_available():
		status_label.text = "Ready on Android"
	else:
		status_label.text = "Plugin unavailable outside Android exports"

func _set_status(text: String) -> void:
	status_label.text = text

func _product_id() -> String:
	var value := product_input.text.strip_edges()
	return value if not value.is_empty() else "Consumable_1"

func _on_init_pressed() -> void:
	if petal.init():
		_set_status("Initialized")

func _on_banner_pressed() -> void:
	if petal.is_available():
		petal.load_banner()
		_set_status("Loading banner")

func _on_interstitial_pressed() -> void:
	if petal.show_interstitial():
		_set_status("Loading interstitial")

func _on_rewarded_pressed() -> void:
	if petal.show_rewarded():
		_set_status("Loading rewarded ad")

func _on_query_products_pressed() -> void:
	petal.query_products(PackedStringArray([_product_id()]))
	_set_status("Querying product: %s" % _product_id())

func _on_purchase_pressed() -> void:
	petal.purchase(_product_id())
	_set_status("Purchasing: %s" % _product_id())

func _on_restore_pressed() -> void:
	petal.restore_purchases()
	_set_status("Restoring purchases")

func _on_consume_pressed() -> void:
	if last_purchase_token.is_empty():
		_set_status("No purchase token available")
		return
	petal.consume(last_purchase_token)
	_set_status("Consuming token: %s" % last_purchase_token.substr(0, 12))

func _on_ad_loaded(type: String) -> void:
	_set_status("Loaded: %s" % type)

func _on_ad_failed(type: String, code: int) -> void:
	_set_status("Failed: %s (%d)" % [type, code])

func _on_reward_earned(_type: String, amount: int) -> void:
	_set_status("Reward earned: %d" % amount)

func _on_products_loaded(products: Array) -> void:
	var ids: Array[String] = []
	for product in products:
		if product is Dictionary:
			ids.append(str(product.get("productId", "")))
	_set_status("Products: %s" % ", ".join(PackedStringArray(ids)))

func _on_purchase_success(data: Dictionary) -> void:
	last_purchase_token = str(data.get("purchaseToken", ""))
	_set_status("Purchase received: %s (verify before delivery)" % str(data.get("productId", "")))

func _on_purchase_failed(code: int) -> void:
	_set_status("Purchase failed (%d)" % code)

func _on_purchase_restored(data: Dictionary) -> void:
	var token := str(data.get("purchaseToken", ""))
	if not token.is_empty() and last_purchase_token.is_empty():
		last_purchase_token = token
	_set_status("Restored: %s" % str(data.get("productId", "")))

func _on_purchase_canceled() -> void:
	_set_status("Purchase canceled")

func _on_purchase_consumed(_token: String) -> void:
	last_purchase_token = ""
	_set_status("Purchase consumed")
