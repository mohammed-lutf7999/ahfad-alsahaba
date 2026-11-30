package com.ahfad.alsahaba.battle.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import com.ahfad.alsahaba.battle.MainActivity
import com.ahfad.alsahaba.battle.R
import org.json.JSONArray

class DailyWisdomWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_NEXT_QUOTE = "com.ahfad.alsahaba.battle.ACTION_NEXT_QUOTE"
        private const val PREFS_NAME = "FlutterSharedPreferences"
        private const val KEY_TITLE = "flutter.cached_daily_quote_title"
        private const val KEY_TEXT = "flutter.cached_daily_quote_text"
        private const val KEY_AUTHOR = "flutter.cached_daily_quote_author"
        private const val KEY_REF = "flutter.cached_daily_quote_ref"
        private const val KEY_POOL = "flutter.cached_daily_quotes_pool"
        private const val KEY_POOL_INDEX = "native_widget_quote_index"

        private const val DEFAULT_TITLE = "مخطوطة اليوم"
        private const val DEFAULT_TEXT = "سيروا على بركة الله، وتواصوا بالحق وتواصوا بالصبر، فإنما النصر صبر ساعة."
        private const val DEFAULT_AUTHOR = "مأثورات السلف الصالح"

        fun triggerUpdateAll(context: Context): Boolean {
            return try {
                val manager = AppWidgetManager.getInstance(context)
                val component = ComponentName(context, DailyWisdomWidgetProvider::class.java)
                val ids = manager.getAppWidgetIds(component)
                if (ids.isEmpty()) return false
                for (id in ids) {
                    updateSingleWidget(context, manager, id)
                }
                true
            } catch (_: Exception) {
                false
            }
        }

        private fun updateSingleWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = prefs.getString(KEY_TITLE, null)?.takeIf { it.isNotBlank() } ?: DEFAULT_TITLE
            val quoteText = prefs.getString(KEY_TEXT, null)?.takeIf { it.isNotBlank() } ?: DEFAULT_TEXT
            val author = prefs.getString(KEY_AUTHOR, null)?.takeIf { it.isNotBlank() } ?: DEFAULT_AUTHOR
            val reference = prefs.getString(KEY_REF, null)?.trim().orEmpty()

            val authorLine = if (reference.isNotEmpty()) "— $author • $reference" else "— $author"
            val views = RemoteViews(context.packageName, R.layout.daily_wisdom_widget_layout)
            views.setTextViewText(R.id.widget_title_text, "✨ $title")
            views.setTextViewText(R.id.widget_quote_text, "« $quoteText »")
            views.setTextViewText(R.id.widget_quote_author, authorLine)

            // Primary CTA: Open Quick Challenge via Deep Link
            val challengeIntent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                data = Uri.parse("sahaba://quick-challenge")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val challengePending = PendingIntent.getActivity(
                context,
                1001,
                challengeIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_action_button, challengePending)

            // Tapping the quote body opens the Islamic Library
            val libraryIntent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                data = Uri.parse("sahaba://library")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val libraryPending = PendingIntent.getActivity(
                context,
                1002,
                libraryIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_quote_container, libraryPending)

            // Refresh button cycles to next quote natively (zero Flutter engine wake-up)
            val nextIntent = Intent(context, DailyWisdomWidgetProvider::class.java).apply {
                action = ACTION_NEXT_QUOTE
            }
            val nextPending = PendingIntent.getBroadcast(
                context,
                1003,
                nextIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_refresh_button, nextPending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_NEXT_QUOTE) {
            advanceCachedQuote(context)
            triggerUpdateAll(context)
        }
    }

    private fun advanceCachedQuote(context: Context) {
        try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val rawPool = prefs.getString(KEY_POOL, null) ?: return
            val arr = JSONArray(rawPool)
            if (arr.length() <= 1) return

            val nextIndex = (prefs.getInt(KEY_POOL_INDEX, 0) + 1) % arr.length()
            val item = arr.optJSONObject(nextIndex) ?: return
            val nextText = item.optString("text", "").trim()
            if (nextText.isEmpty()) return

            prefs.edit()
                .putInt(KEY_POOL_INDEX, nextIndex)
                .putString(KEY_TITLE, item.optString("title", DEFAULT_TITLE).trim())
                .putString(KEY_TEXT, nextText)
                .putString(KEY_AUTHOR, item.optString("author", DEFAULT_AUTHOR).trim())
                .putString(KEY_REF, item.optString("reference", "").trim())
                .apply()
        } catch (_: Exception) {
            // Keep existing quote safely on malformed cache
        }
    }
}
