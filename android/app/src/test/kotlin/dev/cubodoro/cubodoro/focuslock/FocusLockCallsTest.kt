package dev.cubodoro.cubodoro.focuslock

import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * What crosses the Focus lock channel, as literals: the Kotlin counterpart
 * of `test/data/services/channel_focus_lock_test.dart`.
 */
class FocusLockCallsTest {
    private val pinning = FakePinning()
    private var time = 0L
    private val calls = FocusLockCalls(pinning, now = { time }).apply { tracker.inFront = true }
    private val sent = mutableListOf<Any?>()

    /** Everything answered: values, `"error"` and `"notImplemented"`. */
    private val answers = mutableListOf<Any?>()

    private fun call(method: String, arguments: Any? = null) =
        calls.onMethodCall(
            MethodCall(method, arguments),
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    answers += result
                }

                override fun error(code: String, message: String?, details: Any?) {
                    answers += "error"
                }

                override fun notImplemented() {
                    answers += "notImplemented"
                }
            },
        )

    private fun listen() = calls.onListen(
        null,
        object : EventChannel.EventSink {
            override fun success(event: Any?) {
                sent += event
            }

            override fun error(code: String, message: String?, details: Any?) = Unit

            override fun endOfStream() = Unit
        },
    )

    private fun accept() {
        pinning.isPinned = true
        calls.tracker.check()
    }

    @Test
    fun `every phone can lock, and there is no permission to ask for`() {
        call("isSupported")
        call("requestPermission")

        assertEquals(listOf(true, true), answers)
        assertEquals(0, pinning.prompts)
    }

    @Test
    fun `lock answers null once pinned, and ends at untilMillis`() {
        call("lock", mapOf("untilMillis" to 1797071460000L))
        assertEquals(emptyList<Any?>(), answers)
        accept()
        assertEquals(listOf(null), answers)

        time = 1797071459999L
        calls.tracker.check()
        assertEquals(true, pinning.isPinned)
        time++
        calls.tracker.check()
        assertEquals(false, pinning.isPinned)
    }

    @Test
    fun `lock takes an end small enough to arrive as an Int`() {
        call("lock", mapOf("untilMillis" to 5))
        accept()

        assertEquals(listOf(null), answers)
    }

    @Test
    fun `a declined lock answers an error as it is lifted, and unlock null`() {
        call("lock", mapOf("untilMillis" to 5L))
        call("unlock")

        assertEquals(listOf("error", null), answers)
    }

    @Test
    fun `a lock with no end answers an error and asks nothing`() {
        call("lock")

        assertEquals(listOf("error"), answers)
        assertEquals(0, pinning.prompts)
    }

    @Test
    fun `an unknown method is not implemented`() {
        call("pin")

        assertEquals(listOf("notImplemented"), answers)
    }

    @Test
    fun `an unpin by the user sends unpinned, and an unlock nothing`() {
        listen()
        call("lock", mapOf("untilMillis" to 5L))
        accept()
        call("unlock")
        calls.tracker.check()
        assertEquals(emptyList<Any?>(), sent)

        call("lock", mapOf("untilMillis" to 5L))
        accept()
        pinning.isPinned = false
        calls.tracker.check()

        assertEquals(listOf("unpinned"), sent)
    }

    @Test
    fun `an unpin with nobody listening is dropped`() {
        listen()
        calls.onCancel(null)
        call("lock", mapOf("untilMillis" to 5L))
        accept()
        pinning.isPinned = false
        calls.tracker.check()

        assertEquals(emptyList<Any?>(), sent)
    }
}
