package com.godotengine.plugin.android.petal

import android.app.Activity
import android.content.Intent
import com.huawei.hms.iap.IapClient
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

class GodotPetalPlugin(godot: Godot) : GodotPlugin(godot) {
    private val emit: (String, Array<Any?>) -> Unit = { name, args -> emitSignal(name, *args) }
    private val ads = PetalAdsController(emit)
    private val iap = PetalIapController(emit)

    override fun getPluginName(): String = BuildConfig.GODOT_PLUGIN_NAME

    override fun getPluginSignals(): MutableSet<SignalInfo> = mutableSetOf(
        SignalInfo("ad_loaded", String::class.java),
        SignalInfo("ad_failed", String::class.java, Integer::class.java),
        SignalInfo("reward_earned", String::class.java, Integer::class.java),
        SignalInfo("products_loaded", String::class.java),
        SignalInfo("purchase_success", String::class.java),
        SignalInfo("purchase_failed", Integer::class.java),
        SignalInfo("purchase_restored", String::class.java),
        SignalInfo("purchase_canceled"),
        SignalInfo("purchase_consumed", String::class.java)
    )

    @UsedByGodot
    fun initialize() {
        withActivity { ads.initialize(it) }
    }

    @UsedByGodot
    fun isInitialized(): Boolean = ads.isInitialized()

    @UsedByGodot
    fun loadBanner(unitId: String) {
        withActivity { ads.loadBanner(it, unitId) }
    }

    @UsedByGodot
    fun showBanner() {
        withActivity { ads.showBanner(it) }
    }

    @UsedByGodot
    fun hideBanner() {
        withActivity { ads.hideBanner(it) }
    }

    @UsedByGodot
    fun destroyBanner() {
        withActivity { ads.destroyBanner(it) }
    }

    @UsedByGodot
    fun loadInterstitial(unitId: String) {
        withActivity { ads.loadInterstitial(it, unitId) }
    }

    @UsedByGodot
    fun showInterstitial() {
        withActivity { ads.showInterstitial(it) }
    }

    @UsedByGodot
    fun isInterstitialLoaded(): Boolean = ads.isInterstitialLoaded()

    @UsedByGodot
    fun loadRewarded(unitId: String) {
        withActivity { ads.loadRewarded(it, unitId) }
    }

    @UsedByGodot
    fun showRewarded() {
        withActivity { ads.showRewarded(it) }
    }

    @UsedByGodot
    fun isRewardedLoaded(): Boolean = ads.isRewardedLoaded()

    @UsedByGodot
    fun queryProducts(productIds: Array<String>) {
        withActivity(
            { iap.queryProducts(it, productIds, IapClient.PriceType.IN_APP_CONSUMABLE) },
            { emitSignal("purchase_failed", -1) }
        )
    }

    @UsedByGodot
    fun queryProductsWithType(productIds: Array<String>, priceType: Int) {
        withActivity(
            { iap.queryProducts(it, productIds, priceType) },
            { emitSignal("purchase_failed", -1) }
        )
    }

    @UsedByGodot
    fun purchase(productId: String) {
        withActivity(
            { iap.purchase(it, productId, IapClient.PriceType.IN_APP_CONSUMABLE) },
            { emitSignal("purchase_failed", -1) }
        )
    }

    @UsedByGodot
    fun purchaseWithType(productId: String, priceType: Int) {
        withActivity(
            { iap.purchase(it, productId, priceType) },
            { emitSignal("purchase_failed", -1) }
        )
    }

    @UsedByGodot
    fun consume(purchaseToken: String) {
        withActivity(
            { iap.consume(it, purchaseToken) },
            { emitSignal("purchase_failed", -1) }
        )
    }

    @UsedByGodot
    fun restorePurchases() {
        withActivity(
            { iap.restorePurchases(it) },
            { emitSignal("purchase_failed", -1) }
        )
    }

    override fun onMainActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onMainActivityResult(requestCode, resultCode, data)
        val currentActivity = activity ?: return
        iap.onActivityResult(currentActivity, requestCode, resultCode, data)
    }

    private fun withActivity(action: (Activity) -> Unit) {
        withActivity(action, { emitSignal("ad_failed", "plugin", -1) })
    }

    private fun withActivity(action: (Activity) -> Unit, onUnavailable: () -> Unit) {
        runOnUiThread {
            val currentActivity = activity
            if (currentActivity == null) {
                onUnavailable()
            } else {
                action(currentActivity)
            }
        }
    }
}
