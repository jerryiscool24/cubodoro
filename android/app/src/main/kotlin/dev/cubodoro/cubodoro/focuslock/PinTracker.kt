package dev.cubodoro.cubodoro.focuslock

/**
 * Pins and unpins the app, and works out what the user did about it.
 *
 * Android has no callback for an accepted prompt, a declined one or an
 * unpin: all it offers is whether the app is pinned now. So whoever owns
 * this calls [check] over and over while [needsCheck]. A declined prompt
 * looks the same as one still on screen, so the lock it was for fails only
 * as it is lifted or replaced; until then it is simply not in place.
 *
 * [onUserUnpinned] is called when the pin goes without this asking.
 */
class PinTracker(
    private val pinning: ScreenPinning,
    private val now: () -> Long,
    private val onUserUnpinned: () -> Unit,
) {
    private enum class Phase {
        /** Not pinned, and nothing can pin the app. */
        IDLE,

        /** To be asked for once the app is in front and no old pin is left. */
        WAITING,

        /** The user was asked to pin the app. */
        ASKED,

        /** The user accepted. */
        PINNED,

        /** No longer wanted, but the prompt may still be there to accept. */
        WITHDRAWN,

        /** Unpinned by this, which takes a moment. */
        LEAVING,
    }

    private var phase = Phase.IDLE
    private var untilMillis = 0L
    private var answer: ((Boolean) -> Unit)? = null

    /** Whether the app is in front, where alone it can ask to be pinned. */
    var inFront = false

    /** Whether [check] has anything to find out. */
    val needsCheck: Boolean
        get() = when (phase) {
            Phase.IDLE -> false
            Phase.PINNED, Phase.LEAVING -> true
            Phase.WAITING, Phase.ASKED, Phase.WITHDRAWN -> inFront
        }

    /**
     * Pins the app until [untilMillis], replacing any lock in place.
     * [answer] is called once, with whether the lock took hold.
     */
    fun lock(untilMillis: Long, answer: (Boolean) -> Unit) {
        follow()
        settle(held = false)
        this.untilMillis = untilMillis
        this.answer = answer
        if (phase == Phase.PINNED) {
            settle(held = true)
        } else {
            phase = Phase.WAITING
            follow()
        }
    }

    /** Unpins the app, whoever pinned it. Does nothing if it is not. */
    fun unlock() {
        follow()
        settle(held = false)
        // Before the unpin, so it is not taken for the user's.
        phase = when {
            pinning.isPinned -> Phase.LEAVING
            phase == Phase.ASKED -> Phase.WITHDRAWN
            phase == Phase.WAITING -> Phase.IDLE
            else -> phase
        }
        if (phase == Phase.LEAVING) pinning.stop()
    }

    /** Looks at whether the app is pinned, and lifts a lock whose time is up. */
    fun check() {
        follow()
        val locked = phase == Phase.WAITING || phase == Phase.ASKED || phase == Phase.PINNED
        if (locked && now() >= untilMillis) unlock()
    }

    private fun follow() {
        val pinned = pinning.isPinned
        when (phase) {
            Phase.IDLE -> Unit
            Phase.WAITING -> if (pinned) pinning.stop() else if (inFront) ask()
            Phase.ASKED -> if (pinned) {
                phase = Phase.PINNED
                settle(held = true)
            }
            Phase.PINNED -> if (!pinned) {
                phase = Phase.IDLE
                onUserUnpinned()
            }
            Phase.WITHDRAWN -> if (pinned) {
                phase = Phase.LEAVING
                pinning.stop()
            }
            Phase.LEAVING -> if (pinned) pinning.stop() else phase = Phase.IDLE
        }
    }

    private fun ask() {
        if (pinning.start()) {
            phase = Phase.ASKED
        } else {
            phase = Phase.IDLE
            settle(held = false)
        }
    }

    private fun settle(held: Boolean) {
        val waiting = answer
        answer = null
        waiting?.invoke(held)
    }
}
