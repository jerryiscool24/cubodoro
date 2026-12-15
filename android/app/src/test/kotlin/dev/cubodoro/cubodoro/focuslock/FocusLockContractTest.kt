package dev.cubodoro.cubodoro.focuslock

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * The Focus lock channel contract: the Kotlin names against the Dart file
 * that declares them (`lib/data/services/focus_lock_channel.dart`).
 * What is sent under those names is tested in [FocusLockCallsTest].
 */
class FocusLockContractTest {
    @Test
    fun `every name is the one Dart declares`() {
        assertEquals(
            declaredInDart() - iosOnly,
            mapOf(
                "methods" to FocusLockChannel.METHODS,
                "events" to FocusLockChannel.EVENTS,
                "isSupported" to FocusLockChannel.IS_SUPPORTED,
                "requestPermission" to FocusLockChannel.REQUEST_PERMISSION,
                "lock" to FocusLockChannel.LOCK,
                "unlock" to FocusLockChannel.UNLOCK,
                "untilMillis" to FocusLockChannel.UNTIL_MILLIS,
                "unpinned" to FocusLockChannel.UNPINNED,
                "permissionRevoked" to FocusLockChannel.PERMISSION_REVOKED,
            ),
        )
    }

    /** The allow list's names, which Android has no use for. */
    private val iosOnly = setOf("pickAllowedApps", "allowApps", "selection", "count")

    /** Each constant of the Dart contract, by name. Gradle runs tests in `android/app`. */
    private fun declaredInDart(): Map<String, String> {
        val source = File("../../lib/data/services/focus_lock_channel.dart").readText()
        return Regex("""static const String (\w+) =\s*'([^']*)';""")
            .findAll(source)
            .associate { it.groupValues[1] to it.groupValues[2] }
    }
}
