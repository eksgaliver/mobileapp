package com.stars.raihanrivana

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import com.google.android.play.core.appupdate.AppUpdateManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.net.NetworkInterface

/**
 * Hosts the `com.stars.raihanrivana/system_notice` channel so Dart can post real
 * notification-tray alerts. Deliberately plain platform APIs: no plugin, no
 * extra Gradle dependency.
 */
class MainActivity : FlutterActivity() {

    private companion object {
        const val CHANNEL = "com.stars.raihanrivana/system_notice"
        const val DEVICE_CHANNEL = "com.stars.raihanrivana/device_info"
        const val UPDATE_CHANNEL = "com.stars.raihanrivana/app_update"
        const val NOTIFICATION_CHANNEL_ID = "stars_maintenance"
        const val NOTIFICATION_ID = 7001
        const val POST_NOTIFICATIONS_REQUEST = 7101
        const val UPDATE_REQUEST = 7102
        const val API_TIRAMISU = 33
        const val API_OREO = 26
    }

    private var pendingNotice: Pair<String, String>? = null
    private var updateManager: AppUpdateManager? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "showMaintenance" -> {
                        val title = call.argument<String>("title").orEmpty()
                            .ifBlank { "S.T.A.R.S sedang maintenance" }
                        val body = call.argument<String>("body").orEmpty()
                            .ifBlank { "Mohon coba beberapa saat lagi." }
                        result.success(deliver(title, body))
                    }
                    else -> result.notImplemented()
                }
            }

        // MAC perangkat untuk halaman dev/tesnotifikasi. Android 10+ membatasi
        // akses ini; hasil null berarti "tidak tersedia", bukan error.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "wifiMac" -> result.success(hardwareMac())
                    else -> result.notImplemented()
                }
            }

        // Deteksi versi terbaru lewat Play Store (in-app update). `info` -> versi
        // terpasang, `check` -> ada update atau tidak, `start` -> alur update
        // resmi Play. Build sideload akan dibalas "unavailable".
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "info" -> result.success(packageVersion())
                    "check" -> checkForUpdate(result)
                    "start" -> startUpdateFlow(result)
                    else -> result.notImplemented()
                }
            }
    }

    /** Versi terpasang dari PackageManager (versionName + versionCode). */
    private fun packageVersion(): Map<String, Any?> {
        return try {
            val info = if (Build.VERSION.SDK_INT >= API_TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            val code = if (Build.VERSION.SDK_INT >= 28) {
                info.longVersionCode.toInt()
            } else {
                @Suppress("DEPRECATION")
                info.versionCode
            }
            mapOf("versionName" to info.versionName, "versionCode" to code)
        } catch (error: Exception) {
            mapOf("versionName" to null, "versionCode" to 0)
        }
    }

    private fun updateManager(): AppUpdateManager {
        return updateManager ?: AppUpdateManagerFactory.create(this).also {
            updateManager = it
        }
    }

    /** Play Core: available / upToDate / downloading / unavailable. */
    private fun checkForUpdate(result: MethodChannel.Result) {
        try {
            updateManager().appUpdateInfo.addOnCompleteListener { task ->
                if (!task.isSuccessful) {
                    result.success(
                        mapOf(
                            "status" to "unavailable",
                            "message" to (task.exception?.localizedMessage
                                ?: "Play update tidak tersedia."),
                        ),
                    )
                    return@addOnCompleteListener
                }
                val info = task.result
                val status = when (info.updateAvailability()) {
                    UpdateAvailability.UPDATE_AVAILABLE -> "available"
                    UpdateAvailability.UPDATE_NOT_AVAILABLE -> "upToDate"
                    UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS ->
                        "downloading"
                    else -> "unknown"
                }
                result.success(
                    mapOf(
                        "status" to status,
                        "availableVersionCode" to info.availableVersionCode(),
                    ),
                )
            }
        } catch (error: Exception) {
            result.success(
                mapOf(
                    "status" to "unavailable",
                    "message" to (error.localizedMessage ?: "Play update tidak tersedia."),
                ),
            )
        }
    }

    /** Alur update langsung (immediate): aplikasi restart setelah terpasang. */
    private fun startUpdateFlow(result: MethodChannel.Result) {
        try {
            updateManager().appUpdateInfo.addOnCompleteListener { task ->
                if (!task.isSuccessful ||
                    task.result.updateAvailability() != UpdateAvailability.UPDATE_AVAILABLE
                ) {
                    result.success(mapOf("status" to "unavailable"))
                    return@addOnCompleteListener
                }
                try {
                    @Suppress("DEPRECATION")
                    updateManager().startUpdateFlowForResult(
                        task.result,
                        AppUpdateType.IMMEDIATE,
                        this,
                        UPDATE_REQUEST,
                    )
                    result.success(mapOf("status" to "started"))
                } catch (error: Exception) {
                    result.success(
                        mapOf(
                            "status" to "error",
                            "message" to (error.localizedMessage ?: "Update gagal dimulai."),
                        ),
                    )
                }
            }
        } catch (error: Exception) {
            result.success(
                mapOf(
                    "status" to "unavailable",
                    "message" to (error.localizedMessage ?: "Play update tidak tersedia."),
                ),
            )
        }
    }

    /** Best-effort hardware MAC; null bila sistem menyembunyikannya. */
    private fun hardwareMac(): String? {
        return try {
            NetworkInterface.getNetworkInterfaces().toList()
                .filter { !it.isLoopback && it.hardwareAddress != null }
                .map { iface ->
                    iface.hardwareAddress!!.joinToString(":") { byte ->
                        "%02X".format(byte)
                    }
                }
                .firstOrNull { mac ->
                    mac.isNotEmpty() &&
                        !mac.startsWith("00:00") &&
                        !mac.startsWith("02:00")
                }
        } catch (_: Exception) {
            null
        }
    }

    /** Returns "shown", "permission_requested" or "denied" for the Dart side. */
    private fun deliver(title: String, body: String): String {
        if (canPostNotifications()) {
            post(title, body)
            return "shown"
        }
        // Android 13+: POST_NOTIFICATIONS is a runtime permission. Ask once, then
        // post the notice as soon as the user answers.
        if (Build.VERSION.SDK_INT >= API_TIRAMISU) {
            pendingNotice = title to body
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                POST_NOTIFICATIONS_REQUEST,
            )
            return "permission_requested"
        }
        return "denied"
    }

    private fun canPostNotifications(): Boolean {
        if (Build.VERSION.SDK_INT < API_TIRAMISU) return true
        return checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun post(title: String, body: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (Build.VERSION.SDK_INT >= API_OREO) {
            val channel = NotificationChannel(
                NOTIFICATION_CHANNEL_ID,
                "Status layanan",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Pemberitahuan pemeliharaan dan gangguan layanan S.T.A.R.S."
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }

        val builder = if (Build.VERSION.SDK_INT >= API_OREO) {
            Notification.Builder(this, NOTIFICATION_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_stars)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(openAppIntent())

        manager.notify(NOTIFICATION_ID, builder.build())
    }

    private fun openAppIntent(): PendingIntent? {
        val intent = packageManager.getLaunchIntentForPackage(packageName) ?: return null
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getActivity(this, NOTIFICATION_ID, intent, flags)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == POST_NOTIFICATIONS_REQUEST) {
            val notice = pendingNotice
            pendingNotice = null
            if (notice != null &&
                grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            ) {
                post(notice.first, notice.second)
            }
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}