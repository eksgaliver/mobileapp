package com.stars.raihanrivana

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.provider.Settings

/**
 * Creates the ringing alert channel before any Activity or background receiver
 * starts. This lets FCM notification payloads use the ringtone even when the
 * app is terminated, while the Dart-side service handles foreground and
 * data-only messages.
 */
class StarsApplication : Application() {

    override fun onCreate() {
        super.onCreate()
        createAlertChannel()
    }

    private fun createAlertChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return

        val manager = getSystemService(NotificationManager::class.java)
        val ringtoneUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ?: Settings.System.DEFAULT_NOTIFICATION_URI
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val channel = NotificationChannel(
            ALERT_CHANNEL_ID,
            "Peringatan S.T.A.R.S",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Pemberitahuan penting dengan nada dering dan getaran."
            setSound(ringtoneUri, audioAttributes)
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 350, 180, 350)
            setShowBadge(true)
        }
        manager.createNotificationChannel(channel)
    }

    private companion object {
        const val ALERT_CHANNEL_ID = "stars_alerts"
    }
}
