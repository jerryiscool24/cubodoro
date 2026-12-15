package dev.cubodoro.cubodoro.focuslock

/**
 * The Kotlin mirror of the Focus lock channel contract, which
 * `lib/data/services/focus_lock_channel.dart` declares and documents.
 * `FocusLockContractTest` fails if the two differ.
 */
object FocusLockChannel {
    const val METHODS = "cubodoro/focus_lock"
    const val EVENTS = "cubodoro/focus_lock/events"

    const val IS_SUPPORTED = "isSupported"
    const val REQUEST_PERMISSION = "requestPermission"
    const val LOCK = "lock"
    const val UNLOCK = "unlock"
    const val UNTIL_MILLIS = "untilMillis"

    const val UNPINNED = "unpinned"

    /** Never sent: pinning needs no permission to take back. */
    const val PERMISSION_REVOKED = "permissionRevoked"
}
