package com.opennutritracker.ont.opennutritracker

import android.content.Context
import android.util.Log
import com.vivo.health.deviceRpcSdk.Constant
import com.vivo.health.deviceRpcSdk.DeviceRpcManager
import com.vivo.health.deviceRpcSdk.client.Callback
import com.vivo.health.deviceRpcSdk.client.RpcClient
import com.vivo.health.deviceRpcSdk.data.Notification
import com.vivo.health.deviceRpcSdk.data.Request
import com.vivo.health.deviceRpcSdk.data.Response
import com.vivo.health.deviceRpcSdk.service.IDataReceiver
import com.vivo.health.deviceRpcSdk.util.AppSignUtil
import com.vivo.health.deviceRpcSdk.util.Util
import org.json.JSONObject

/**
 * Bridges daily nutrition snapshots from Flutter ([CalorieWidgetStore]) to the
 * vivo WATCH GT BlueOS watchfaces
 * via vivo's official Smart Terminal Device RPC SDK (`device-rpc.aar`).
 *
 * Non-vivo devices or devices without `com.vivo.health` installed fail
 * gracefully without crashing the app.
 */
object VivoWatchRpcBridge {
    private const val TAG = "VivoWatchRpcBridge"
    private const val HEALTH_PACKAGE = "com.vivo.health"
    private const val ENCRY_STR = "aea82b67687b42adaa4a8196fd2e24af"
    private const val PREFS_NAME = "vivo_watch_rpc_cache"
    private const val KEY_LATEST_SNAPSHOT = "latest_diet_snapshot"

    @Volatile
    private var initialized = false

    @Volatile
    private var initInFlight = false

    @Volatile
    private var lastInitMessage: String = ""

    @Volatile
    private var receiverRegistered = false

    @Volatile
    private var appContext: Context? = null

    fun ensureInitialized(context: Context) {
        val ctx = context.applicationContext
        appContext = ctx
        if (initialized || initInFlight) return
        synchronized(this) {
            if (initialized || initInFlight) return
            initInFlight = true
            try {
                DeviceRpcManager.getInstance().init(
                    ctx,
                    HEALTH_PACKAGE,
                    ENCRY_STR,
                    object : DeviceRpcManager.InitCallBack {
                        override fun initResult(success: Boolean, msg: String?) {
                            initInFlight = false
                            initialized = success
                            lastInitMessage = msg ?: ""
                            Log.i(TAG, "initResult success=$success msg=$lastInitMessage")
                            if (success) {
                                registerReceiverIfNeeded()
                                pushCachedSnapshotIfPresent(ctx)
                            }
                        }
                    },
                )
            } catch (t: Throwable) {
                initInFlight = false
                initialized = false
                lastInitMessage = t.message ?: t.javaClass.simpleName
                Log.w(TAG, "DeviceRpcManager init skipped: $lastInitMessage")
            }
        }
    }

    private fun registerReceiverIfNeeded() {
        if (receiverRegistered) return
        receiverRegistered = true
        DeviceRpcManager.getInstance().registerDataReceiver(
            object : IDataReceiver {
                override fun onReceiveRequest(request: Request?) {
                    if (request == null) return
                    try {
                        if (request.action == Constant.Action.ACTION_DEVICE_BUSINESS_DATA) {
                            handleWatchRequest(request)
                        }
                    } catch (t: Throwable) {
                        Log.w(TAG, "onReceiveRequest error: ${t.message}")
                    }
                }

                override fun onReceiveNotification(notification: Notification?) {
                    // No-op: watchface pulls via request or receives push.
                }
            },
        )
    }

    private fun handleWatchRequest(request: Request) {
        val ctx = appContext
        val raw = request.data ?: "{}"
        val reqType = try {
            JSONObject(raw).optString("type", "")
        } catch (_: Throwable) {
            ""
        }

        val cached = if (ctx != null) readCachedSnapshot(ctx) else null
        val ackJson = JSONObject().put("code", 0).put("type", reqType).toString()
        DeviceRpcManager.getInstance().onResponse(Util.responseData(request, ackJson))

        if (reqType == "getDietSnapshot" || reqType.isEmpty()) {
            if (cached != null) {
                sendSnapshotPayload(cached)
            }
        }
    }

    fun pushDietSnapshot(context: Context, snapshotJson: String): Boolean {
        val ctx = context.applicationContext
        appContext = ctx
        saveCachedSnapshot(ctx, snapshotJson)
        ensureInitialized(ctx)
        if (!initialized) {
            return false
        }
        return sendSnapshotPayload(snapshotJson)
    }

    fun clearDietSnapshot(context: Context): Boolean {
        val ctx = context.applicationContext
        appContext = ctx
        ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_LATEST_SNAPSHOT)
            .apply()
        ensureInitialized(ctx)
        if (!initialized) {
            return false
        }
        val payload = JSONObject()
            .put("type", "clearDietSnapshot")
            .put("ts", System.currentTimeMillis())
            .toString()
        return sendRawPayload(payload)
    }

    fun getStatus(context: Context): Map<String, Any?> {
        val ctx = context.applicationContext
        val healthPkg = try {
            DeviceRpcManager.getHealthPackageName() ?: HEALTH_PACKAGE
        } catch (_: Throwable) {
            HEALTH_PACKAGE
        }
        return mapOf(
            "initialized" to initialized,
            "initInFlight" to initInFlight,
            "lastInitMessage" to lastInitMessage,
            "healthPackage" to healthPkg,
            "hasCachedSnapshot" to (readCachedSnapshot(ctx) != null),
            "signingSha256" to getSigningSha256(ctx),
        )
    }

    fun getSigningSha256(context: Context): String? {
        return try {
            val list = AppSignUtil.getSingInfo(
                context.applicationContext,
                context.packageName,
                AppSignUtil.SHA256,
            )
            list?.firstOrNull()?.replace(":", "")?.lowercase()
        } catch (_: Throwable) {
            null
        }
    }

    private fun pushCachedSnapshotIfPresent(ctx: Context) {
        val cached = readCachedSnapshot(ctx) ?: return
        sendSnapshotPayload(cached)
    }

    private fun sendSnapshotPayload(snapshotJson: String): Boolean {
        return try {
            val payload = JSONObject()
                .put("type", "dietSnapshot")
                .put("data", JSONObject(snapshotJson))
                .toString()
            sendRawPayload(payload)
        } catch (t: Throwable) {
            Log.w(TAG, "Failed to encode dietSnapshot payload: ${t.message}")
            false
        }
    }

    private fun sendRawPayload(payload: String): Boolean {
        return try {
            val healthPkg = DeviceRpcManager.getHealthPackageName() ?: HEALTH_PACKAGE
            val req = Request.Builder()
                .action(Constant.Action.ACTION_DEVICE_BUSINESS_DATA)
                .pkgName(healthPkg)
                .data(payload)
                .timeout(Constant.DEFAULT_TIMEOUT)
                .build()
            RpcClient.getInstance().callAsync(
                req,
                object : Callback {
                    override fun onResponse(response: Response?) {
                        Log.d(TAG, "callAsync response code=${response?.code} data=${response?.data}")
                    }
                },
            )
            true
        } catch (t: Throwable) {
            Log.w(TAG, "callAsync skipped: ${t.message}")
            false
        }
    }

    private fun saveCachedSnapshot(ctx: Context, json: String) {
        ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_LATEST_SNAPSHOT, json)
            .apply()
    }

    private fun readCachedSnapshot(ctx: Context): String? {
        return ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_LATEST_SNAPSHOT, null)
    }
}
