package com.godotengine.plugin.android.petal

import android.app.Activity
import android.util.Log
import android.view.Gravity
import android.view.ViewGroup
import android.widget.FrameLayout
import com.huawei.hms.ads.AdListener
import com.huawei.hms.ads.AdParam
import com.huawei.hms.ads.BannerAdSize
import com.huawei.hms.ads.HwAds
import com.huawei.hms.ads.InterstitialAd
import com.huawei.hms.ads.reward.Reward
import com.huawei.hms.ads.reward.RewardAd
import com.huawei.hms.ads.reward.RewardAdLoadListener
import com.huawei.hms.ads.reward.RewardAdStatusListener
import com.huawei.hms.ads.banner.BannerView

class PetalAdsController(private val emit: (String, Array<Any?>) -> Unit) {
    @Volatile
    private var initialized = false
    private var bannerView: BannerView? = null
    private var bannerContainer: FrameLayout? = null
    private var interstitialAd: InterstitialAd? = null
    private var rewardedAd: RewardAd? = null
    private var rewardedUnitId = ""

    fun initialize(activity: Activity) {
        guard("init") {
            if (!initialized) {
                HwAds.init(activity)
                initialized = true
            }
        }
    }

    fun isInitialized(): Boolean = initialized

    fun loadBanner(activity: Activity, unitId: String) {
        if (!ensureInitialized(activity)) {
            return
        }
        guard("banner") {
            removeBanner()
            val view = BannerView(activity)
            view.adId = unitId
            view.bannerAdSize = BannerAdSize.BANNER_SIZE_360_57
            view.setBannerRefresh(60)
            view.adListener = adListener("banner")
            val container = FrameLayout(activity)
            container.isClickable = false
            val root = activity.window.decorView.findViewById<ViewGroup>(android.R.id.content)
            root.addView(
                container,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT
                )
            )
            container.addView(
                view,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
                )
            )
            bannerContainer = container
            bannerView = view
            view.loadAd(AdParam.Builder().build())
        }
    }

    fun showBanner(activity: Activity) {
        guard("banner") {
            bannerContainer?.visibility = ViewGroup.VISIBLE
            bannerView?.visibility = ViewGroup.VISIBLE
        }
    }

    fun hideBanner(activity: Activity) {
        guard("banner") {
            bannerContainer?.visibility = ViewGroup.GONE
        }
    }

    fun destroyBanner(activity: Activity) {
        guard("banner") {
            removeBanner()
        }
    }

    fun loadInterstitial(activity: Activity, unitId: String) {
        if (!ensureInitialized(activity)) {
            return
        }
        guard("interstitial") {
            val ad = InterstitialAd(activity)
            ad.adId = unitId
            ad.adListener = adListener("interstitial")
            interstitialAd = ad
            ad.loadAd(AdParam.Builder().build())
        }
    }

    fun showInterstitial(activity: Activity) {
        guard("interstitial") {
            val ad = interstitialAd
            if (ad != null && ad.isLoaded) {
                ad.show(activity)
            } else {
                failure("interstitial", -2)
            }
        }
    }

    fun isInterstitialLoaded(): Boolean = interstitialAd?.isLoaded == true

    fun loadRewarded(activity: Activity, unitId: String) {
        if (!ensureInitialized(activity)) {
            return
        }
        guard("rewarded") {
            val ad = RewardAd(activity, unitId)
            rewardedUnitId = unitId
            ad.loadAd(AdParam.Builder().build(), rewardLoadListener())
            rewardedAd = ad
        }
    }

    fun showRewarded(activity: Activity) {
        guard("rewarded") {
            val ad = rewardedAd
            if (ad == null || !ad.isLoaded) {
                failure("rewarded", -2)
                return@guard
            }
            ad.show(activity, object : RewardAdStatusListener() {
                override fun onRewardAdOpened() {
                }

                override fun onRewardAdFailedToShow(errorCode: Int) {
                    failure("rewarded", errorCode)
                }

                override fun onRewardAdClosed() {
                    if (rewardedUnitId.isNotEmpty()) {
                        loadRewarded(activity, rewardedUnitId)
                    }
                }

                override fun onRewarded(reward: Reward) {
                    emit("reward_earned", arrayOf("rewarded", reward.amount))
                }
            })
        }
    }

    fun isRewardedLoaded(): Boolean = rewardedAd?.isLoaded == true

    private fun ensureInitialized(activity: Activity): Boolean {
        if (!initialized) {
            initialize(activity)
        }
        return initialized
    }

    private fun adListener(type: String): AdListener = object : AdListener() {
        override fun onAdLoaded() {
            emit("ad_loaded", arrayOf(type))
        }

        override fun onAdFailed(errorCode: Int) {
            failure(type, errorCode)
        }
    }

    private fun rewardLoadListener(): RewardAdLoadListener = object : RewardAdLoadListener() {
        override fun onRewardedLoaded() {
            emit("ad_loaded", arrayOf("rewarded"))
        }

        override fun onRewardAdFailedToLoad(errorCode: Int) {
            failure("rewarded", errorCode)
        }
    }

    private fun removeBanner() {
        bannerView?.destroy()
        val container = bannerContainer
        if (container != null) {
            (container.parent as? ViewGroup)?.removeView(container)
            container.removeAllViews()
        }
        bannerView = null
        bannerContainer = null
    }

    private fun failure(type: String, code: Int) {
        emit("ad_failed", arrayOf(type, code))
    }

    private fun guard(type: String, block: () -> Unit) {
        try {
            block()
        } catch (throwable: Throwable) {
            Log.e(TAG, "$type failed", throwable)
            failure(type, -1)
        }
    }

    companion object {
        private const val TAG = "GodotPetalAds"
    }
}
