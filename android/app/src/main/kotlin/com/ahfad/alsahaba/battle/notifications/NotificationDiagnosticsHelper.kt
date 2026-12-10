package com.ahfad.alsahaba.battle.notifications

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver
import java.util.TimeZone

/**
 * Native Android notification diagnostics & self-heal helper (API 24..36).
 *
 * Why this exists:
 * `flutter_local_notifications.pendingNotificationRequests()` reads only the
 * plugin's SharedPreferences JSON cache — it does NOT verify whether Android's
 * AlarmManager still holds real PendingIntents after an OEM kill, reboot, or
 * force-stop. This helper queries real OS PendingIntents (`FLAG_NO_CREATE`),
 * returns the exact native IANA timezone ID, inspects channel mute state, and
 * provides a 1-tap shortcut to Android's app notification settings.
 */
object NotificationDiagnosticsHelper {
    private val trackedChannelIds = listOf(
        "azkar_daily_v5",
        "salaf_quotes_v5",
        "reengagement_challenges_v5",
    )

    fun getDeviceTimeZoneId(): String {
        return try {
            TimeZone.getDefault().id.takeIf { !it.isNullOrBlank() } ?: "UTC"
        } catch (_: Exception) {
            "UTC"
        }
    }

    fun getRealPendingAlarmIds(context: Context, ids: List<Int>): List<Int> {
        val activeIds = ArrayList<Int>(ids.size)
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_NO_CREATE
        }
        for (id in ids) {
            try {
                val intent = Intent(context, ScheduledNotificationReceiver::class.java)
                val existing = PendingIntent.getBroadcast(context, id, intent, flags)
                if (existing != null) {
                    activeIds.add(id)
                }
            } catch (_: Exception) {
                // Ignore individual check error safely
            }
        }
        return activeIds
    }

    fun openAppNotificationSettings(context: Context): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:${context.packageName}")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            }
            context.startActivity(intent)
            true
        } catch (_: Exception) {
            try {
                val fallback = Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:${context.packageName}"),
                ).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(fallback)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    fun getNotificationHealth(context: Context, ids: List<Int>): Map<String, Any> {
        val appEnabled = try {
            NotificationManagerCompat.from(context).areNotificationsEnabled()
        } catch (_: Exception) {
            false
        }

        val mutedChannels = ArrayList<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                if (nm != null) {
                    for (channelId in trackedChannelIds) {
                        val channel = nm.getNotificationChannel(channelId)
                        if (channel != null && channel.importance == NotificationManager.IMPORTANCE_NONE) {
                            mutedChannels.add(channelId)
                        }
                    }
                }
            } catch (_: Exception) {
                // Ignore channel inspection failure safely
            }
        }

        val ignoringBatteryOpt = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
                pm?.isIgnoringBatteryOptimizations(context.packageName) ?: false
            } else {
                true
            }
        } catch (_: Exception) {
            false
        }

        val realPending = getRealPendingAlarmIds(context, ids)

        return hashMapOf(
            "notificationsEnabled" to appEnabled,
            "realPendingIds" to realPending,
            "deviceTimeZoneId" to getDeviceTimeZoneId(),
            "mutedChannels" to mutedChannels,
            "ignoringBatteryOptimizations" to ignoringBatteryOpt,
        )
    }
}
