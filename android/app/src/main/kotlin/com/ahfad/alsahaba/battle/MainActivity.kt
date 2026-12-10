package com.ahfad.alsahaba.battle

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.WindowManager
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.ahfad.alsahaba.battle.notifications.NotificationDiagnosticsHelper
import com.ahfad.alsahaba.battle.overlay.FloatingZikrConfig
import com.ahfad.alsahaba.battle.overlay.FloatingZikrOverlayController
import com.ahfad.alsahaba.battle.widget.DailyWisdomWidgetProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val HAPTICS_CHANNEL = "com.ahfad.alsahaba.battle/haptics"
        private const val WIDGET_CHANNEL = "com.ahfad.alsahaba.battle/widget"
        private const val OVERLAY_CHANNEL = "com.ahfad.alsahaba.battle/overlay"
        private const val NOTIFICATIONS_CHANNEL = "com.ahfad.alsahaba.battle/notifications"
    }

    private var widgetChannel: MethodChannel? = null
    private var pendingDeepLinkUri: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            enableEdgeToEdge(
                statusBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
                navigationBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
            )
        } else {
            WindowCompat.setDecorFitsSystemWindows(window, false)
        }
        super.onCreate(savedInstanceState)
        // Re-apply after FlutterFragmentActivity.onCreate because Flutter embedding
        // sets legacy status bar flags/scrim inside private configureStatusBarForFullscreenFlutterExperience.
        configureEdgeToEdge()
        captureDeepLinkFromIntent(intent, dispatchLive = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureDeepLinkFromIntent(intent, dispatchLive = true)
    }

    override fun getInitialRoute(): String? {
        // Prevent Flutter's default Navigator deep-linking from pushing raw
        // `sahaba://...` URIs before SplashScreen finishes local-first boot;
        // ViralGrowthService handles the captured URI cleanly via WIDGET_CHANNEL.
        val scheme = intent?.data?.scheme
        if (scheme != null && scheme.equals("sahaba", ignoreCase = true)) {
            return "/"
        }
        return super.getInitialRoute()
    }

    private fun captureDeepLinkFromIntent(intent: Intent?, dispatchLive: Boolean) {
        val uri = intent?.data ?: return
        if (!uri.scheme.equals("sahaba", ignoreCase = true)) return
        val raw = uri.toString()
        if (dispatchLive && widgetChannel != null) {
            widgetChannel?.invokeMethod("onDeepLink", raw)
        } else {
            pendingDeepLinkUri = raw
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HAPTICS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "vibrate" -> {
                        val rawTimings = call.argument<List<Number>>("timings")
                        val rawAmplitudes = call.argument<List<Number>>("amplitudes")
                        val handled = triggerVibrationWaveform(rawTimings, rawAmplitudes)
                        result.success(handled)
                    }
                    "cancel" -> {
                        cancelVibration()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
        widgetChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidget" -> {
                    val updated = DailyWisdomWidgetProvider.triggerUpdateAll(applicationContext)
                    result.success(updated)
                }
                "requestPinWidget" -> {
                    result.success(requestPinDailyWisdomWidget())
                }
                "getInitialDeepLink" -> {
                    val uri = pendingDeepLinkUri
                    pendingDeepLinkUri = null
                    result.success(uri)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OVERLAY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canDrawOverlays" -> {
                        result.success(FloatingZikrConfig.canDrawOverlays(applicationContext))
                    }
                    "openOverlaySettings" -> {
                        result.success(openOverlayPermissionSettings())
                    }
                    "syncSchedule" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val interval = call.argument<Number>("intervalMinutes")?.toInt() ?: 60
                        FloatingZikrConfig.saveConfig(applicationContext, enabled, interval)
                        if (enabled && FloatingZikrConfig.canDrawOverlays(applicationContext)) {
                            FloatingZikrConfig.scheduleNext(applicationContext)
                            result.success(true)
                        } else {
                            FloatingZikrConfig.cancelAll(applicationContext)
                            result.success(false)
                        }
                    }
                    "previewOverlay" -> {
                        val shown = FloatingZikrOverlayController.showCapsule(
                            context = applicationContext,
                            forcePreview = true,
                        )
                        result.success(shown)
                    }
                    "ensureArmed" -> {
                        val adminAllowed = call.argument<Boolean>("adminAllowed") ?: true
                        val enabled = FloatingZikrConfig.isEnabled(applicationContext)
                        val canDraw = FloatingZikrConfig.canDrawOverlays(applicationContext)
                        if (!adminAllowed || !enabled || !canDraw) {
                            FloatingZikrConfig.cancelAll(applicationContext)
                            result.success(false)
                        } else {
                            if (!FloatingZikrConfig.hasPendingAlarm(applicationContext)) {
                                FloatingZikrConfig.scheduleNext(applicationContext)
                            }
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIFICATIONS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceTimeZoneId" -> {
                        result.success(NotificationDiagnosticsHelper.getDeviceTimeZoneId())
                    }
                    "getRealPendingAlarmIds" -> {
                        val rawIds = call.argument<List<Number>>("ids") ?: emptyList()
                        val ids = rawIds.map { it.toInt() }
                        result.success(
                            NotificationDiagnosticsHelper.getRealPendingAlarmIds(
                                applicationContext,
                                ids,
                            ),
                        )
                    }
                    "openAppNotificationSettings" -> {
                        result.success(
                            NotificationDiagnosticsHelper.openAppNotificationSettings(
                                applicationContext,
                            ),
                        )
                    }
                    "getNotificationHealth" -> {
                        val rawIds = call.argument<List<Number>>("ids") ?: emptyList()
                        val ids = rawIds.map { it.toInt() }
                        result.success(
                            NotificationDiagnosticsHelper.getNotificationHealth(
                                applicationContext,
                                ids,
                            ),
                        )
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openOverlayPermissionSettings(): Boolean {
        return try {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName"),
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun requestPinDailyWisdomWidget(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            val manager = getSystemService(AppWidgetManager::class.java) ?: return false
            if (!manager.isRequestPinAppWidgetSupported) return false
            val provider = ComponentName(this, DailyWisdomWidgetProvider::class.java)
            manager.requestPinAppWidget(provider, null, null)
        } catch (_: Exception) {
            false
        }
    }

    private fun resolveVibrator(): Vibrator? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                manager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun triggerVibrationWaveform(
        rawTimings: List<Number>?,
        rawAmplitudes: List<Number>?,
    ): Boolean {
        if (rawTimings.isNullOrEmpty()) return false
        return try {
            val vibrator = resolveVibrator() ?: return false
            if (!vibrator.hasVibrator()) return false

            val timings = LongArray(rawTimings.size) { index ->
                rawTimings[index].toLong().coerceAtLeast(0L)
            }
            val amplitudes = if (rawAmplitudes != null && rawAmplitudes.size == timings.size) {
                IntArray(rawAmplitudes.size) { index ->
                    rawAmplitudes[index].toInt().coerceIn(0, 255)
                }
            } else {
                null
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (timings.size == 1) {
                    val durationMs = timings[0].coerceAtLeast(1L)
                    val amp = if (amplitudes != null && vibrator.hasAmplitudeControl()) {
                        amplitudes[0].coerceIn(1, 255)
                    } else {
                        VibrationEffect.DEFAULT_AMPLITUDE
                    }
                    vibrator.vibrate(VibrationEffect.createOneShot(durationMs, amp))
                } else {
                    val effect = if (amplitudes != null && vibrator.hasAmplitudeControl()) {
                        VibrationEffect.createWaveform(timings, amplitudes, -1)
                    } else {
                        VibrationEffect.createWaveform(timings, -1)
                    }
                    vibrator.vibrate(effect)
                }
            } else {
                @Suppress("DEPRECATION")
                if (timings.size == 1) {
                    vibrator.vibrate(timings[0].coerceAtLeast(1L))
                } else {
                    vibrator.vibrate(timings, -1)
                }
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun cancelVibration() {
        try {
            val vibrator = resolveVibrator()
            if (vibrator != null && vibrator.hasVibrator()) {
                vibrator.cancel()
            }
        } catch (_: Exception) {
            // Ignore hardware cancel errors safely
        }
    }

    private fun configureEdgeToEdge() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            // Avoid calling activity-ktx 1.10.1 EdgeToEdgeApi29 deprecated bar color setters on API 35+.
            WindowCompat.setDecorFitsSystemWindows(window, false)
            window.isNavigationBarContrastEnforced = false
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            }
            WindowInsetsControllerCompat(window, window.decorView).apply {
                isAppearanceLightStatusBars = false
                isAppearanceLightNavigationBars = false
            }
        } else {
            enableEdgeToEdge(
                statusBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
                navigationBarStyle = SystemBarStyle.dark(Color.TRANSPARENT),
            )
        }
    }
}

