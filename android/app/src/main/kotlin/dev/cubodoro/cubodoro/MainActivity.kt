package dev.cubodoro.cubodoro

import dev.cubodoro.cubodoro.focuslock.AndroidFocusLock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var focusLock: AndroidFocusLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        focusLock = AndroidFocusLock(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onResume() {
        super.onResume()
        focusLock?.onResume()
    }

    override fun onPause() {
        focusLock?.onPause()
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        focusLock?.dispose()
        focusLock = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
