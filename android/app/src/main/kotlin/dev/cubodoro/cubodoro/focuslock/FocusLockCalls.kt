package dev.cubodoro.cubodoro.focuslock

import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The app's calls over the [FocusLockChannel], answered with [tracker]. */
class FocusLockCalls(pinning: ScreenPinning, now: () -> Long) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {
    private var events: EventChannel.EventSink? = null

    val tracker =
        PinTracker(pinning, now, onUserUnpinned = { events?.success(FocusLockChannel.UNPINNED) })

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Every Android the app runs on can pin.
            FocusLockChannel.IS_SUPPORTED -> result.success(true)
            // The system asks at each lock instead.
            FocusLockChannel.REQUEST_PERMISSION -> result.success(true)
            FocusLockChannel.LOCK -> lock(call, result)
            FocusLockChannel.UNLOCK -> {
                tracker.unlock()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun lock(call: MethodCall, result: MethodChannel.Result) {
        // Arrives as an Int or a Long, depending on its size.
        val until = call.argument<Number>(FocusLockChannel.UNTIL_MILLIS)
            ?: return result.error("badArguments", "lock needs untilMillis", null)
        tracker.lock(until.toLong()) { held ->
            if (held) {
                result.success(null)
            } else {
                result.error("notPinned", "The app was not pinned", null)
            }
        }
    }

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        events = sink
    }

    override fun onCancel(arguments: Any?) {
        events = null
    }
}
