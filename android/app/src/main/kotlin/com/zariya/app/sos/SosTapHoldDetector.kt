package com.zariya.app.sos

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.view.MotionEvent
import kotlin.math.hypot

/**
 * The hidden SOS gesture on native screens (the camera scanner): three quick taps with one
 * finger, then a fourth touch held still. Same rules as lib/core/gesture/sos_gesture_detector.dart,
 * which covers the Flutter screens. It only watches touches; it never consumes them.
 */
class SosTapHoldDetector(context: Context, private val onSos: () -> Unit) {

    private companion object {
        const val TAPS_BEFORE_HOLD = 3
        const val MAX_TAP_DURATION_MS = 300L
        const val MAX_TAP_GAP_MS = 500L
        const val MAX_TAP_MOVEMENT_DP = 24f
        const val MAX_HOLD_MOVEMENT_DP = 40f
        const val SOS_HOLD_MS = 1500L
    }

    private val density = context.resources.displayMetrics.density
    private val handler = Handler(Looper.getMainLooper())

    private var taps = 0
    private var lastTapUpAt = 0L
    private var downX = 0f
    private var downY = 0f
    private var downAt = 0L
    private var spoiled = false
    private var fired = false

    private val hold = Runnable {
        if (!spoiled) {
            fired = true
            taps = 0
            onSos()
        }
    }

    fun onTouchEvent(event: MotionEvent) {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                if (event.eventTime - lastTapUpAt > MAX_TAP_GAP_MS) taps = 0
                downX = event.x
                downY = event.y
                downAt = event.eventTime
                spoiled = false
                fired = false
                handler.removeCallbacks(hold)
                if (taps >= TAPS_BEFORE_HOLD) handler.postDelayed(hold, SOS_HOLD_MS)
            }
            MotionEvent.ACTION_POINTER_DOWN -> spoil()
            MotionEvent.ACTION_MOVE -> {
                if (!spoiled && moved(event) > MAX_HOLD_MOVEMENT_DP * density) spoil()
            }
            MotionEvent.ACTION_UP -> {
                handler.removeCallbacks(hold)
                val isTap = !spoiled && !fired &&
                    event.eventTime - downAt <= MAX_TAP_DURATION_MS &&
                    moved(event) <= MAX_TAP_MOVEMENT_DP * density
                if (isTap) {
                    taps++
                    lastTapUpAt = event.eventTime
                } else {
                    taps = 0
                }
            }
            MotionEvent.ACTION_CANCEL -> spoil()
        }
    }

    fun cancel() = handler.removeCallbacks(hold)

    private fun moved(event: MotionEvent) = hypot(event.x - downX, event.y - downY)

    private fun spoil() {
        handler.removeCallbacks(hold)
        spoiled = true
        taps = 0
    }
}
