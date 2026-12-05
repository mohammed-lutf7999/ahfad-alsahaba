package com.ahfad.alsahaba.battle.overlay

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Receives lightweight AlarmManager triggers and device boot broadcasts for
 * the Opt-In Right-Edge Floating Zikr Capsule (zero permanent background service).
 */
class FloatingZikrReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        when (action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON" -> {
                if (FloatingZikrConfig.isEnabled(context)) {
                    FloatingZikrConfig.scheduleNext(context)
                }
            }

            FloatingZikrConfig.ACTION_SHOW_FLOATING_ZIKR -> {
                if (!FloatingZikrConfig.isEnabled(context) ||
                    !FloatingZikrConfig.canDrawOverlays(context)
                ) {
                    FloatingZikrConfig.cancelAll(context)
                    return
                }

                // If screen is off/locked, schedule a short retry instead of wasting a full 60-180m cycle
                if (!FloatingZikrOverlayController.isScreenUnlockedAndInteractive(context)) {
                    FloatingZikrConfig.scheduleNext(
                        context = context,
                        delayMinutesOverride = FloatingZikrConfig.RETRY_LOCKED_SCREEN_MINUTES,
                    )
                    return
                }

                // Always chain the next lightweight alarm first
                FloatingZikrConfig.scheduleNext(context)

                val pendingResult = goAsync()
                FloatingZikrOverlayController.showCapsule(
                    context = context,
                    forcePreview = false,
                    onComplete = {
                        try {
                            pendingResult.finish()
                        } catch (_: Exception) {
                            // Already finished safely
                        }
                    },
                )
            }
        }
    }
}
