package io.github.torakushi.makago

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// hands "Open with MakaGO" files to the dart side
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "makago/pack"
        )
        channel?.setMethodCallHandler { call, result ->
            if (call.method == "takePendingPack") {
                result.success(pendingBytes)
                pendingBytes = null
            } else {
                result.notImplemented()
            }
        }
        readIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        readIntent(intent)
        pendingBytes?.let {
            channel?.invokeMethod("packOpened", it)
            pendingBytes = null
        }
    }

    private fun readIntent(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return
        pendingBytes = try {
            contentResolver.openInputStream(uri)?.use { it.readBytes() }
        } catch (_: Exception) {
            null
        }
    }
}
