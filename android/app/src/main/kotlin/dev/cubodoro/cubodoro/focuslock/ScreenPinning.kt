package dev.cubodoro.cubodoro.focuslock

/**
 * Android's screen pinning, as [PinTracker] needs it. Neither call throws,
 * and both take effect only some time after they return.
 */
interface ScreenPinning {
    /** Whether the app is pinned now. */
    val isPinned: Boolean

    /**
     * Has the system ask the user to pin the app. Returns false if it
     * would not. Nothing tells what the user answers but [isPinned].
     */
    fun start(): Boolean

    /** Unpins the app. */
    fun stop()
}
