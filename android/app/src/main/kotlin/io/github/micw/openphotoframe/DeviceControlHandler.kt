package io.github.micw.openphotoframe

import android.app.Activity
import android.app.ActivityManager
import android.app.AlarmManager
import android.app.PendingIntent
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.system.exitProcess

/**
 * Settings → Android → Device: reboot the frame, restart the app, and tell the
 * settings screen what Android itself already does for the app (fork).
 *
 * - "launchInfo": whether this app is the default Home app (then Android opens it
 *   at start-up and reopens it straight away if it closes, so "Start on boot" and
 *   "Keep app running" aren't needed), whether it is the device owner, and whether
 *   the keep-alive service is running.
 * - "reboot": as device owner (Android 7+) via DevicePolicyManager.reboot(), else
 *   via root if the device allows it. Returns false if neither works.
 * - "restartApp": schedules the app to start again in a moment, then ends the
 *   process.
 */
class DeviceControlHandler(private val activity: Activity) {
    companion object {
        private const val TAG = "DeviceControlHandler"
        private const val CHANNEL = "io.github.micw.openphotoframe/device_control"
        private const val RESTART_DELAY_MS = 1500L
        private const val RESTART_REQUEST_CODE = 4711
        private val SU_PATHS = listOf("/system/xbin/su", "/system/bin/su", "/sbin/su", "/su/bin/su")
    }

    private val context: Context get() = activity.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())

    private val devicePolicyManager: DevicePolicyManager by lazy {
        context.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
    }

    private val adminComponent: ComponentName by lazy {
        ComponentName(context, ScreenAdminReceiver::class.java)
    }

    fun configureChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "launchInfo" -> result.success(launchInfo())
                "reboot" -> {
                    // su can take a moment; keep it off the main thread.
                    Thread {
                        val ok = reboot()
                        mainHandler.post { result.success(ok) }
                    }.start()
                }
                "restartApp" -> {
                    result.success(true)
                    // Give Flutter a moment to receive the answer first.
                    mainHandler.postDelayed({ restartApp() }, 300)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isDeviceOwner(): Boolean = try {
        devicePolicyManager.isDeviceOwnerApp(context.packageName)
    } catch (e: Exception) {
        false
    }

    /** True when Android would open this app for the Home button (and so at start-up). */
    private fun isDefaultHomeApp(): Boolean = try {
        val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val resolved = context.packageManager.resolveActivity(home, PackageManager.MATCH_DEFAULT_ONLY)
        // With several Home apps and no default, this resolves to Android's chooser.
        resolved?.activityInfo?.packageName == context.packageName
    } catch (e: Exception) {
        Log.w(TAG, "Could not check the Home app", e)
        false
    }

    private fun suPath(): String? = SU_PATHS.firstOrNull { File(it).exists() }

    private fun launchInfo(): Map<String, Any> {
        val owner = isDeviceOwner()
        return mapOf(
            "isHomeApp" to isDefaultHomeApp(),
            "isDeviceOwner" to owner,
            "keepAliveRunning" to isKeepAliveRunning(context),
            "canReboot" to ((owner && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) || suPath() != null),
        )
    }

    private fun reboot(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && isDeviceOwner()) {
            try {
                Log.i(TAG, "Rebooting as device owner")
                devicePolicyManager.reboot(adminComponent)
                return true
            } catch (e: Exception) {
                Log.w(TAG, "Device owner reboot failed", e)
            }
        }
        val su = suPath() ?: return false
        return try {
            Log.i(TAG, "Rebooting with $su")
            val process = Runtime.getRuntime().exec(arrayOf(su, "0", "reboot"))
            // If it works the device goes down before this returns.
            process.waitFor() == 0
        } catch (e: Exception) {
            Log.w(TAG, "Root reboot failed", e)
            false
        }
    }

    private fun restartApp() {
        try {
            val intent = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                RESTART_REQUEST_CODE,
                intent,
                PendingIntent.FLAG_CANCEL_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarmManager.set(AlarmManager.RTC, System.currentTimeMillis() + RESTART_DELAY_MS, pendingIntent)
            Log.i(TAG, "Restarting the app")
        } catch (e: Exception) {
            // Still restart: as the Home app (or with keep-alive on) Android brings it back anyway.
            Log.w(TAG, "Could not schedule the restart", e)
        }
        activity.finishAffinity()
        android.os.Process.killProcess(android.os.Process.myPid())
        exitProcess(0)
    }
}

/** Whether this app's KeepAliveService is running (getRunningServices still lists the app's own services). */
fun isKeepAliveRunning(context: Context): Boolean = try {
    val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
    @Suppress("DEPRECATION")
    am.getRunningServices(Int.MAX_VALUE).any {
        it.service.packageName == context.packageName &&
            it.service.className == KeepAliveService::class.java.name
    }
} catch (e: Exception) {
    false
}
