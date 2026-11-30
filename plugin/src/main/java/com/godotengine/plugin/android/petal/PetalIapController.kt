package com.godotengine.plugin.android.petal

import android.app.Activity
import android.content.Intent
import android.content.IntentSender.SendIntentException
import android.util.Log
import com.huawei.hms.iap.Iap
import com.huawei.hms.iap.IapApiException
import com.huawei.hms.iap.IapClient
import com.huawei.hms.iap.entity.ConsumeOwnedPurchaseReq
import com.huawei.hms.iap.entity.InAppPurchaseData
import com.huawei.hms.iap.entity.OrderStatusCode
import com.huawei.hms.iap.entity.OwnedPurchasesReq
import com.huawei.hms.iap.entity.ProductInfo
import com.huawei.hms.iap.entity.ProductInfoReq
import com.huawei.hms.iap.entity.PurchaseIntentReq
import com.huawei.hms.iap.util.IapClientHelper
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

class PetalIapController(private val emit: (String, Array<Any?>) -> Unit) {
    private var pendingProductId = ""
    private var pendingPriceType = IapClient.PriceType.IN_APP_CONSUMABLE
    private var retryPurchaseAfterLogin = false

    fun queryProducts(activity: Activity, productIds: Array<String>, priceType: Int) {
        guard("products") {
            val req = ProductInfoReq().apply {
                this.priceType = priceType
                this.productIds = productIds.toMutableList()
            }
            Iap.getIapClient(activity).obtainProductInfo(req)
                .addOnSuccessListener { result ->
                    guard("products") {
                        val products = JSONArray()
                        result?.productInfoList?.forEach { product ->
                            products.put(productJson(product))
                        }
                        emit("products_loaded", arrayOf(products.toString()))
                    }
                }
                .addOnFailureListener { throwable -> failure(codeOf(throwable)) }
        }
    }

    fun purchase(activity: Activity, productId: String, priceType: Int) {
        guard("purchase") {
            pendingProductId = productId
            pendingPriceType = priceType
            val req = PurchaseIntentReq().apply {
                this.productId = productId
                this.priceType = priceType
                developerPayload = "GodotPetal"
            }
            Iap.getIapClient(activity).createPurchaseIntent(req)
                .addOnSuccessListener { result ->
                    guard("purchase") {
                        val status = result?.status
                        if (status != null && status.hasResolution()) {
                            status.startResolutionForResult(activity, REQUEST_PURCHASE)
                        } else {
                            failure(-1)
                        }
                    }
                }
                .addOnFailureListener { throwable ->
                    val code = codeOf(throwable)
                    if (needsLoginResolution(code) && throwable is IapApiException) {
                        val status = throwable.status
                        if (status != null && status.hasResolution()) {
                            retryPurchaseAfterLogin = true
                            try {
                                status.startResolutionForResult(activity, REQUEST_LOGIN)
                            } catch (exception: SendIntentException) {
                                failure(-1)
                            }
                            return@addOnFailureListener
                        }
                    }
                    failure(code)
                }
        }
    }

    fun consume(activity: Activity, token: String) {
        guard("consume") {
            val req = ConsumeOwnedPurchaseReq().apply {
                purchaseToken = token
            }
            Iap.getIapClient(activity).consumeOwnedPurchase(req)
                .addOnSuccessListener {
                    emit("purchase_consumed", arrayOf(token))
                }
                .addOnFailureListener { throwable -> failure(codeOf(throwable)) }
        }
    }

    fun restorePurchases(activity: Activity) {
        guard("restore") {
            val client = Iap.getIapClient(activity)
            val priceTypes = intArrayOf(
                IapClient.PriceType.IN_APP_CONSUMABLE,
                IapClient.PriceType.IN_APP_NONCONSUMABLE,
                IapClient.PriceType.IN_APP_SUBSCRIPTION
            )
            for (type in priceTypes) {
                val priceType = type
                val req = OwnedPurchasesReq().apply {
                    this.priceType = priceType
                }
                client.obtainOwnedPurchases(req)
                    .addOnSuccessListener { result ->
                        guard("restore") {
                            val dataList = result?.inAppPurchaseDataList ?: emptyList<String>()
                            val signatureList = result?.inAppSignature ?: emptyList<String>()
                            for (index in dataList.indices) {
                                val data = dataList[index]
                                val signature = signatureList.getOrElse(index) { "" }
                                val json = JSONObject().apply {
                                    put("verified", false)
                                    put("priceType", priceType)
                                    put("productId", parsePurchaseData(data)?.productId.orEmpty())
                                    put("inAppPurchaseData", data)
                                    put("inAppDataSignature", signature)
                                    put("purchaseToken", tokenOf(data))
                                }
                                emit("purchase_restored", arrayOf(json.toString()))
                            }
                        }
                    }
                    .addOnFailureListener { throwable -> failure(codeOf(throwable)) }
            }
        }
    }

    fun onActivityResult(activity: Activity, requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        when (requestCode) {
            REQUEST_PURCHASE -> {
                handlePurchaseResult(activity, data)
                return true
            }
            REQUEST_LOGIN -> {
                guard("purchase") {
                    val returnCode = if (data == null) -1 else IapClientHelper.parseRespCodeFromIntent(data)
                    if (returnCode == OrderStatusCode.ORDER_STATE_SUCCESS && retryPurchaseAfterLogin && pendingProductId.isNotEmpty()) {
                        retryPurchaseAfterLogin = false
                        purchase(activity, pendingProductId, pendingPriceType)
                    } else {
                        retryPurchaseAfterLogin = false
                        failure(returnCode)
                    }
                }
                return true
            }
            else -> return false
        }
    }

    private fun handlePurchaseResult(activity: Activity, data: Intent?) {
        guard("purchase") {
            if (data == null) {
                failure(-1)
                return@guard
            }
            val result = Iap.getIapClient(activity).parsePurchaseResultInfoFromIntent(data)
            when (result.returnCode) {
                OrderStatusCode.ORDER_STATE_SUCCESS -> {
                    val purchaseData = result.inAppPurchaseData.orEmpty()
                    val parsed = parsePurchaseData(purchaseData)
                    val json = JSONObject().apply {
                        put("verified", false)
                        put("productId", pendingProductId.ifEmpty { parsed?.productId.orEmpty() })
                        put("priceType", pendingPriceType)
                        put("inAppPurchaseData", purchaseData)
                        put("inAppDataSignature", result.inAppDataSignature.orEmpty())
                        put("purchaseToken", parsed?.purchaseToken.orEmpty())
                    }
                    emit("purchase_success", arrayOf(json.toString()))
                }
                OrderStatusCode.ORDER_STATE_CANCEL -> {
                    emit("purchase_canceled", emptyArray())
                }
                OrderStatusCode.ORDER_STATE_FAILED,
                OrderStatusCode.ORDER_STATE_DEFAULT_CODE,
                OrderStatusCode.ORDER_PRODUCT_OWNED -> {
                    failure(result.returnCode)
                    restorePurchases(activity)
                }
                else -> failure(result.returnCode)
            }
        }
    }

    private fun productJson(product: ProductInfo): JSONObject = JSONObject().apply {
        put("productId", product.productId.orEmpty())
        put("productName", product.productName.orEmpty())
        put("price", product.price.orEmpty())
    }

    private fun parsePurchaseData(data: String): InAppPurchaseData? = try {
        InAppPurchaseData(data)
    } catch (_: JSONException) {
        null
    }

    private fun tokenOf(data: String): String = parsePurchaseData(data)?.purchaseToken.orEmpty()

    private fun codeOf(throwable: Throwable): Int =
        if (throwable is IapApiException) throwable.statusCode else -1

    private fun needsLoginResolution(code: Int): Boolean =
        code == OrderStatusCode.ORDER_HWID_NOT_LOGIN ||
            code == OrderStatusCode.ORDER_NOT_ACCEPT_AGREEMENT

    private fun failure(code: Int) {
        emit("purchase_failed", arrayOf(code))
    }

    private fun guard(type: String, block: () -> Unit) {
        try {
            block()
        } catch (throwable: Throwable) {
            Log.e(TAG, "$type failed", throwable)
            failure(-1)
        }
    }

    companion object {
        private const val TAG = "GodotPetalIap"
        private const val REQUEST_PURCHASE = 6666
        private const val REQUEST_LOGIN = 8888
    }
}
