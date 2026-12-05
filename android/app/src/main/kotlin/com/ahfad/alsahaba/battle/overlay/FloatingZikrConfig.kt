package com.ahfad.alsahaba.battle.overlay

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.util.Log
import org.json.JSONArray

data class FloatingZikrItem(
    val badge: String,
    val text: String,
    val source: String,
)

/**
 * Shared configuration & lightweight AlarmManager scheduler for the Opt-In
 * Right-Edge Floating Zikr & Salaf Quote Capsule (Android 8..16, Zero-FGS).
 */
object FloatingZikrConfig {
    const val ACTION_SHOW_FLOATING_ZIKR =
        "com.ahfad.alsahaba.battle.ACTION_SHOW_FLOATING_ZIKR"
    const val RETRY_LOCKED_SCREEN_MINUTES = 12

    private const val PREFS_NAME = "FlutterSharedPreferences"
    private const val KEY_ENABLED = "flutter.floating_zikr_enabled"
    private const val KEY_INTERVAL_MIN = "flutter.floating_zikr_interval_minutes"
    private const val KEY_POOL_JSON = "flutter.floating_zikr_pool_json"
    private const val KEY_CURSOR = "native_floating_zikr_cursor"
    private const val KEY_NEXT_TRIGGER_AT = "native_floating_zikr_next_trigger_at"
    private const val ALARM_REQUEST_CODE = 42071

    private val BUILTIN_ITEMS = listOf(
        FloatingZikrItem(
            badge = "✨ ذكر وطمأنينة",
            text = "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ",
            source = "متفق عليه • كلمتان حبيبتان إلى الرحمن",
        ),
        FloatingZikrItem(
            badge = "✨ صلاة على النبي ﷺ",
            text = "اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ وَعَلَى آلِهِ وَصَحْبِهِ أَجْمَعِينَ",
            source = "صحيح مسلم • من صلى عليَّ واحدة صلى الله عليه بها عشراً",
        ),
        FloatingZikrItem(
            badge = "✨ استغفار",
            text = "أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ الَّذِي لَا إِلَهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ وَأَتُوبُ إِلَيْهِ",
            source = "سنن أبي داود والترمذي",
        ),
        FloatingZikrItem(
            badge = "✨ كنز من الجنة",
            text = "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ الْعَلِيِّ الْعَظِيمِ",
            source = "متفق عليه • كنز من كنوز الجنة",
        ),
        FloatingZikrItem(
            badge = "✨ قَبَس السلف",
            text = "حَاسِبُوا أَنْفُسَكُمْ قَبْلَ أَنْ تُحَاسَبُوا، وَزِنُوا أَعْمَالَكُمْ قَبْلَ أَنْ تُوزَنَ عَلَيْكُمْ.",
            source = "عمر بن الخطاب رضي الله عنه",
        ),
        FloatingZikrItem(
            badge = "✨ توحيد وذكر",
            text = "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
            source = "متفق عليه",
        ),
        FloatingZikrItem(
            badge = "✨ قَبَس السلف",
            text = "الصَّدْقُ أَمَانَةٌ وَالْكَذِبُ خِيَانَةٌ، وَلَا يَدَعُ قَوْمٌ الْجِهَادَ فِي سَبِيلِ اللَّهِ إِلَّا ضَرَبَهُمُ اللَّهُ بِالذُّلِّ.",
            source = "أبو بكر الصديق رضي الله عنه",
        ),
        FloatingZikrItem(
            badge = "✨ دعاء جامع",
            text = "رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ",
            source = "سورة البقرة: 201",
        ),
    )

    fun canDrawOverlays(context: Context): Boolean {
        return try {
            Settings.canDrawOverlays(context)
        } catch (_: Exception) {
            false
        }
    }

    fun isEnabled(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getBoolean(KEY_ENABLED, false)
    }

    fun getIntervalMinutes(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        // Flutter SharedPreferences stores Dart int as Long in Android SharedPreferences
        val raw = try {
            prefs.getLong(KEY_INTERVAL_MIN, 60L).toInt()
        } catch (_: ClassCastException) {
            prefs.getInt(KEY_INTERVAL_MIN, 60)
        }
        return raw.coerceIn(15, 360)
    }

    fun saveConfig(context: Context, enabled: Boolean, intervalMinutes: Int) {
        val safeMinutes = intervalMinutes.coerceIn(15, 360)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean(KEY_ENABLED, enabled)
            .putLong(KEY_INTERVAL_MIN, safeMinutes.toLong())
            .apply()
    }

    fun nextItem(context: Context): FloatingZikrItem {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val pool = loadPool(prefs.getString(KEY_POOL_JSON, null))
        val cursor = prefs.getInt(KEY_CURSOR, 0)
        val safeIndex = if (pool.isNotEmpty()) cursor % pool.size else 0
        val nextCursor = if (pool.isNotEmpty()) (safeIndex + 1) % pool.size else 0
        prefs.edit().putInt(KEY_CURSOR, nextCursor).apply()
        return pool.getOrElse(safeIndex) { BUILTIN_ITEMS.first() }
    }

    private fun loadPool(rawJson: String?): List<FloatingZikrItem> {
        if (rawJson.isNullOrBlank()) return BUILTIN_ITEMS
        return try {
            val arr = JSONArray(rawJson)
            if (arr.length() == 0) return BUILTIN_ITEMS
            val parsed = ArrayList<FloatingZikrItem>(arr.length())
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val text = obj.optString("text", "").trim()
                if (text.isEmpty()) continue
                val badge = obj.optString("badge", "✨ ذكر وطمأنينة").trim()
                    .ifEmpty { "✨ ذكر وطمأنينة" }
                val source = obj.optString("source", "أحفاد الصحابة").trim()
                    .ifEmpty { "أحفاد الصحابة" }
                parsed.add(FloatingZikrItem(badge = badge, text = text, source = source))
            }
            if (parsed.isEmpty()) BUILTIN_ITEMS else parsed
        } catch (_: Exception) {
            BUILTIN_ITEMS
        }
    }

    fun hasPendingAlarm(context: Context): Boolean {
        val intent = Intent(context, FloatingZikrReceiver::class.java).apply {
            action = ACTION_SHOW_FLOATING_ZIKR
        }
        val existing = PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        ) ?: return false
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val nextTriggerAt = prefs.getLong(KEY_NEXT_TRIGGER_AT, 0L)
        // Treat alarms overdue by more than 5 minutes as stale/dropped so ensureArmed self-heals
        if (nextTriggerAt <= 0L || System.currentTimeMillis() > nextTriggerAt + 300_000L) {
            return false
        }
        return true
    }

    fun scheduleNext(context: Context, delayMinutesOverride: Int? = null) {
        if (!isEnabled(context) || !canDrawOverlays(context)) {
            cancelAll(context)
            return
        }
        val alarmManager =
            context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val delayMinutes = (delayMinutesOverride ?: getIntervalMinutes(context)).coerceIn(5, 360)
        val intervalMs = delayMinutes * 60_000L
        val triggerAt = System.currentTimeMillis() + intervalMs
        val pending = buildAlarmPendingIntent(context)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pending,
                )
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAt, pending)
            }
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putLong(KEY_NEXT_TRIGGER_AT, triggerAt)
                .apply()
        } catch (e: Exception) {
            Log.e("FloatingZikr", "Failed to schedule floating zikr alarm", e)
        }
    }

    fun cancelAll(context: Context) {
        try {
            val intent = Intent(context, FloatingZikrReceiver::class.java).apply {
                action = ACTION_SHOW_FLOATING_ZIKR
            }
            val existing = PendingIntent.getBroadcast(
                context,
                ALARM_REQUEST_CODE,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            )
            if (existing != null) {
                val alarmManager =
                    context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                alarmManager?.cancel(existing)
                existing.cancel()
            }
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_NEXT_TRIGGER_AT)
                .apply()
        } catch (_: Exception) {
            // Ignore cancel errors cleanly
        }
    }

    private fun buildAlarmPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, FloatingZikrReceiver::class.java).apply {
            action = ACTION_SHOW_FLOATING_ZIKR
        }
        return PendingIntent.getBroadcast(
            context,
            ALARM_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
