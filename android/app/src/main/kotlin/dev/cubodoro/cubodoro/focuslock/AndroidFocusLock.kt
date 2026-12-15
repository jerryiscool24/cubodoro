package dev.cubodoro.cubodoro.focuslock

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Focus lock on Android: pins [activity] to the screen, as the app asks
 * over the [FocusLockChannel].
 *
 * The activity creates this with its Flutter engine and passes on
 * [onResume], [onPause] and [dispose]. No session outlives the process, so
 * a pin found on creation was left by a killed one and is lifted.
 */
class AndroidFocusLock(private val activity: Activity, messenger: BinaryMessenger) {
    private val calls = FocusLockCalls(ActivityPinning(activity), System::currentTimeMillis)
    private val methods = MethodChannel(messenger, FocusLockChannel.METHODS)
    private val events = EventChannel(messenger, FocusLockChannel.EVENTS)
    private val main = Handler(Looper.getMainLooper())
    private val check = Runnable { track { calls.tracker.check() } }

    init {
        methods.setMethodCallHandler { call, result -> track { calls.onMethodCall(call, result) } }
        events.setStreamHandler(calls)
        track { calls.tracker.unlock() }
    }

    fun onResume() = track {
        calls.tracker.inFront = true
        calls.tracker.check()
    }

    fun onPause() = track { calls.tracker.inFront = false }

    /** The engine is going away, and any session with it. */
    fun dispose() {
        calls.tracker.unlock()
        main.removeCallbacks(check)
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
    }

    /** Does [action], then keeps checking for as long as there is a need. */
    private fun track(action: () -> Unit) {
        action()
        main.removeCallbacks(check)
        if (calls.tracker.needsCheck) main.postDelayed(check, CHECK_EVERY_MILLIS)
    }

    private companion object {
        const val CHECK_EVERY_MILLIS = 500L
    }
}

/** [ScreenPinning] of [activity]. What the system throws is logged. */
private class ActivityPinning(private val activity: Activity) : ScreenPinning {
    private val manager =
        activity.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager

    override val isPinned: Boolean
        get() = manager.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE

    override fun start() = attempt("pin") { activity.startLockTask() }

    override fun stop() {
        attempt("unpin") { activity.stopLockTask() }
    }

    /** Runs [call]; false if the system refused, as it may at any time. */
    private fun attempt(what: String, call: () -> Unit): Boolean = try {
        call()
        true
    } catch (error: RuntimeException) {
        Log.w("AndroidFocusLock", "Could not $what the app", error)
        false
    }
}
