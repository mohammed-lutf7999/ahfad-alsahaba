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
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                if (FloatingZikrConfig.isEnabled(context)) {
                    FloatingZikrConfig.scheduleNext(context)
                }
            }

            FloatingZikrConfig.ACTION_SHOW_FLOATING_ZIKR -> {
                if (!FloatingZikrConfig.isEnabled(context)) {
                    FloatingZikrConfig.cancelAll(context)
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
