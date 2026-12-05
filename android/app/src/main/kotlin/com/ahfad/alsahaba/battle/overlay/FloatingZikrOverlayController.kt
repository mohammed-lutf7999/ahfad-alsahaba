package com.ahfad.alsahaba.battle.overlay

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ObjectAnimator
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import android.view.ContextThemeWrapper
import android.view.Display
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.WindowManager
import android.view.animation.AccelerateInterpolator
import android.view.animation.DecelerateInterpolator
import android.widget.TextView
import com.ahfad.alsahaba.battle.MainActivity
import com.ahfad.alsahaba.battle.R
import java.lang.ref.WeakReference

/**
 * Displays a non-intrusive Royal Andalusian capsule sliding smoothly from the
 * RIGHT edge of the screen for ~6.5s, then auto-dismissing and releasing the
 * WindowManager view cleanly. Zero ForegroundService, zero focus theft.
 */
object FloatingZikrOverlayController {
    private const val ENTER_DURATION_MS = 340L
    private const val HOLD_DURATION_MS = 5800L
    private const val EXIT_DURATION_MS = 300L
    private const val SAFETY_FINISH_MS = 8200L

    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeViewRef: WeakReference<View>? = null
    private var activeDismissRunnable: Runnable? = null
    private var activeSafetyRunnable: Runnable? = null
    private var activeOnComplete: (() -> Unit)? = null

    fun showCapsule(
        context: Context,
        forcePreview: Boolean = false,
        onComplete: (() -> Unit)? = null,
    ): Boolean {
        val appCtx = context.applicationContext
        if (!FloatingZikrConfig.canDrawOverlays(appCtx)) {
            onComplete?.invoke()
            return false
        }
        if (!forcePreview && !isScreenUnlockedAndInteractive(appCtx)) {
            onComplete?.invoke()
            return false
        }

        val item = FloatingZikrConfig.nextItem(appCtx)
        mainHandler.post {
            presentOnMainThread(appCtx, item, onComplete)
        }
        return true
    }

    internal fun isScreenUnlockedAndInteractive(context: Context): Boolean {
        return try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            val km = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            val interactive = pm?.isInteractive ?: true
            val locked = km?.isKeyguardLocked ?: false
            interactive && !locked
        } catch (_: Exception) {
            true
        }
    }

    private fun resolveOverlayContext(appCtx: Context): Context {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val dm = appCtx.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager
                val display = dm?.getDisplay(Display.DEFAULT_DISPLAY)
                if (display != null) {
                    return appCtx
                        .createDisplayContext(display)
                        .createWindowContext(WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, null)
                }
            } catch (e: Exception) {
                Log.w("FloatingZikr", "WindowContext fallback to applicationContext", e)
            }
        }
        return appCtx
    }

    private fun presentOnMainThread(
        context: Context,
        item: FloatingZikrItem,
        onComplete: (() -> Unit)?,
    ) {
        val overlayCtx = resolveOverlayContext(context)
        val windowManager =
            overlayCtx.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                ?: context.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
        if (windowManager == null) {
            onComplete?.invoke()
            return
        }

        // Prevent overlapping capsules
        removeActiveImmediate(windowManager)

        var completed = false
        val finishOnce: () -> Unit = {
            if (!completed) {
                completed = true
                activeSafetyRunnable?.let { mainHandler.removeCallbacks(it) }
                activeSafetyRunnable = null
                activeOnComplete = null
                onComplete?.invoke()
            }
        }
        activeOnComplete = finishOnce

        try {
            val themedCtx = ContextThemeWrapper(overlayCtx, android.R.style.Theme_DeviceDefault)
            val view = LayoutInflater.from(themedCtx)
                .inflate(R.layout.floating_zikr_capsule_layout, null)

            view.findViewById<TextView>(R.id.floating_zikr_badge)?.text = item.badge
            view.findViewById<TextView>(R.id.floating_zikr_text)?.text = item.text
            view.findViewById<TextView>(R.id.floating_zikr_source)?.text =
                "— ${item.source} • أحفاد الصحابة"

            val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            }

            val dm = context.resources.displayMetrics
            val density = dm.density
            val capsuleWidthPx =
                (286 * density).toInt().coerceAtMost((dm.widthPixels * 0.82f).toInt())
            val params = WindowManager.LayoutParams(
                capsuleWidthPx,
                WindowManager.LayoutParams.WRAP_CONTENT,
                overlayType,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                PixelFormat.TRANSLUCENT,
            ).apply {
                gravity = Gravity.RIGHT or Gravity.TOP
                x = 0
                y = (118 * density).toInt()
            }

            val slideOffsetPx = capsuleWidthPx + (24f * density)
            view.translationX = slideOffsetPx
            view.alpha = 0f

            var dismissing = false
            fun dismissSmoothly() {
                if (dismissing) return
                dismissing = true
                activeDismissRunnable?.let { mainHandler.removeCallbacks(it) }
                activeDismissRunnable = null
                val outAnim = ObjectAnimator.ofFloat(view, View.TRANSLATION_X, view.translationX, slideOffsetPx)
                outAnim.duration = EXIT_DURATION_MS
                outAnim.interpolator = AccelerateInterpolator()
                outAnim.addListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(animation: Animator) {
                        safeRemoveView(windowManager, view)
                        finishOnce()
                    }
                })
                view.animate().alpha(0f).setDuration(EXIT_DURATION_MS).start()
                outAnim.start()
            }

            view.findViewById<View>(R.id.floating_zikr_close)?.setOnClickListener {
                dismissSmoothly()
            }
            view.setOnClickListener {
                dismissSmoothly()
                try {
                    val launch = Intent(context, MainActivity::class.java).apply {
                        action = Intent.ACTION_VIEW
                        data = Uri.parse("sahaba://library")
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    }
                    context.startActivity(launch)
                } catch (_: Exception) {
                    // Ignore launch restriction gracefully
                }
            }

            windowManager.addView(view, params)
            activeViewRef = WeakReference(view)

            ObjectAnimator.ofFloat(view, View.TRANSLATION_X, slideOffsetPx, 0f).apply {
                duration = ENTER_DURATION_MS
                interpolator = DecelerateInterpolator()
                start()
            }
            view.animate().alpha(1f).setDuration(ENTER_DURATION_MS).start()

            val dismissTask = Runnable { dismissSmoothly() }
            activeDismissRunnable = dismissTask
            mainHandler.postDelayed(dismissTask, ENTER_DURATION_MS + HOLD_DURATION_MS)

            // Hard ANR safety ceiling (<10s BroadcastReceiver.goAsync limit even if animations are disabled)
            val safetyTask = Runnable {
                safeRemoveView(windowManager, view)
                finishOnce()
            }
            activeSafetyRunnable = safetyTask
            mainHandler.postDelayed(safetyTask, SAFETY_FINISH_MS)
        } catch (e: Exception) {
            Log.e("FloatingZikr", "Failed to display floating zikr capsule", e)
            removeActiveImmediate(windowManager)
            finishOnce()
        }
    }

    private fun removeActiveImmediate(windowManager: WindowManager) {
        activeDismissRunnable?.let { mainHandler.removeCallbacks(it) }
        activeDismissRunnable = null
        activeSafetyRunnable?.let { mainHandler.removeCallbacks(it) }
        activeSafetyRunnable = null
        val prev = activeViewRef?.get()
        activeViewRef = null
        if (prev != null) {
            try {
                prev.animate().cancel()
            } catch (_: Exception) {
                // Ignore animation cancel errors
            }
            safeRemoveView(windowManager, prev)
        }
        val pendingComplete = activeOnComplete
        activeOnComplete = null
        pendingComplete?.invoke()
    }

    private fun safeRemoveView(windowManager: WindowManager, view: View) {
        try {
            if (view.isAttachedToWindow) {
                windowManager.removeViewImmediate(view)
            }
        } catch (_: Exception) {
            // View already detached cleanly
        }
        if (activeViewRef?.get() === view) {
            activeViewRef = null
        }
    }
}
