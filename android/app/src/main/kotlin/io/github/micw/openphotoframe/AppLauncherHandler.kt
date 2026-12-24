package io.github.micw.openphotoframe

import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Opens other apps on the device (Tailscale, Syncthing, Android Settings) from
 * the app's own Settings screen.
 *
 * Only these targets are accepted: "settings" (Android's Settings app),
 * "wifi_settings" (its Wi-Fi page) or an installed package that has a launcher activity.
 */
class AppLauncherHandler(private val context: Context) {
    companion object {
        private const val TAG = "AppLauncherHandler"
        private const val CHANNEL = "io.github.micw.openphotoframe/app_launcher"
        const val ANDROID_SETTINGS = "settings"
        const val WIFI_SETTINGS = "wifi_settings"
    }

    fun configureChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            val target = call.argument<String>("target")
            when (call.method) {
                "isAvailable" -> result.success(target != null && intentFor(target) != null)
                "open" -> result.success(target != null && open(target))
                else -> result.notImplemented()
            }
        }
    }

    private fun intentFor(target: String): Intent? {
        val intent = when (target) {
            ANDROID_SETTINGS -> Intent(Settings.ACTION_SETTINGS)
            WIFI_SETTINGS -> Intent(Settings.ACTION_WIFI_SETTINGS)
            else -> context.packageManager.getLaunchIntentForPackage(target)
        } ?: return null
        if (intent.resolveActivity(context.packageManager) == null) return null
        return intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    private fun open(target: String): Boolean {
        return try {
            val intent = intentFor(target) ?: return false
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            Log.e(TAG, "Could not open $target", e)
            false
        }
    }
}
