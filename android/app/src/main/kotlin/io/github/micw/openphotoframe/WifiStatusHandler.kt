package io.github.micw.openphotoframe

import android.content.Context
import android.net.ConnectivityManager
import android.net.wifi.WifiManager
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Settings → Android → Wi-Fi: whether the frame is on Wi-Fi, and which network (fork).
 *
 * Asks for the Wi-Fi network itself, not the active network: with an always-on VPN
 * (Tailscale) the active network is the VPN.
 *
 * The network's name needs no location permission up to Android 8.1, where it is the
 * Wi-Fi NetworkInfo's extraInfo. Newer versions hide it from apps without that
 * permission, so there the name is null while connected.
 */
class WifiStatusHandler(private val context: Context) {
    companion object {
        private const val TAG = "WifiStatusHandler"
        private const val CHANNEL = "io.github.micw.openphotoframe/wifi_status"
        private const val UNKNOWN_SSID = "<unknown ssid>"
    }

    fun configureChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> try {
                    result.success(status())
                } catch (e: Exception) {
                    Log.w(TAG, "Could not read the Wi-Fi status", e)
                    result.error("wifi_status", e.message, null)
                }
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun status(): Map<String, Any?> {
        val app = context.applicationContext
        val wifi = app.getSystemService(Context.WIFI_SERVICE) as WifiManager
        val connectivity = app.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val info = connectivity.getNetworkInfo(ConnectivityManager.TYPE_WIFI)
        val connected = info?.isConnected == true
        return mapOf(
            "enabled" to wifi.isWifiEnabled,
            "connected" to connected,
            "ssid" to if (connected) {
                cleanSsid(wifi.connectionInfo?.ssid) ?: cleanSsid(info?.extraInfo)
            } else {
                null
            },
        )
    }

    /** Android puts the name in quotes, and uses a placeholder when it won't say. */
    private fun cleanSsid(raw: String?): String? {
        if (raw.isNullOrEmpty() || raw == UNKNOWN_SSID) return null
        val name = if (raw.length >= 2 && raw.startsWith("\"") && raw.endsWith("\"")) {
            raw.substring(1, raw.length - 1)
        } else {
            raw
        }
        return name.ifBlank { null }
    }
}
