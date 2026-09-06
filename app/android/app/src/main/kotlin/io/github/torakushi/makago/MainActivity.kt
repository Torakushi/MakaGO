package io.github.torakushi.makago

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// hands "Open with MakaGO" files to the dart side, and writes the backup
// where the user picks, without going through another app
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingBytes: ByteArray? = null
    private var saveBytes: ByteArray? = null
    private var saveReply: MethodChannel.Result? = null

    companion object {
        private const val CREATE_FILE = 4711
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "makago/pack"
        )
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takePendingPack" -> {
                    result.success(pendingBytes)
                    pendingBytes = null
                }
                "saveFile" -> saveFile(call.argument("name"), call.argument("bytes"), result)
                "nativeLibDir" -> result.success(applicationInfo.nativeLibraryDir)
                else -> result.notImplemented()
            }
        }
        readIntent(intent)
    }

    private fun saveFile(name: String?, bytes: ByteArray?, result: MethodChannel.Result) {
        if (name == null || bytes == null) {
            result.success(false)
            return
        }
        saveBytes = bytes
        saveReply = result
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("application/octet-stream")
            .putExtra(Intent.EXTRA_TITLE, name)
        try {
            startActivityForResult(intent, CREATE_FILE)
        } catch (e: Exception) {
            saveBytes = null
            saveReply = null
            result.error("no_picker", e.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != CREATE_FILE) return
        val reply = saveReply
        val bytes = saveBytes
        saveReply = null
        saveBytes = null
        if (reply == null) return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || bytes == null) {
            reply.success(false)
            return
        }
        try {
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("no output stream")
            reply.success(true)
        } catch (e: Exception) {
            reply.error("write_failed", e.message, null)
        }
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
