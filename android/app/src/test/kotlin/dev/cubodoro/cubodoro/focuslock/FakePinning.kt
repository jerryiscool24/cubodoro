package dev.cubodoro.cubodoro.focuslock

/** Screen pinning whose user and system answer when the test says so. */
class FakePinning : ScreenPinning {
    override var isPinned = false

    /** Whether the system refuses to ask, as with the app not in front. */
    var refuses = false

    /** Whether unpinning takes effect only later, as it does on a phone. */
    var stopsLate = false

    var prompts = 0
        private set
    var stops = 0
        private set

    override fun start(): Boolean {
        if (refuses) return false
        prompts++
        return true
    }

    override fun stop() {
        stops++
        if (!stopsLate) isPinned = false
    }
}
