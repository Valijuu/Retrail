package com.retrail.retrail

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.Executors

/**
 * GPX files opened with, or shared to, Retrail (#169). Each file is copied into
 * its own uniquely named file in the app cache, at most [MAX_BYTES] + 1 bytes,
 * so neither a huge file nor two files with the same name can harm the app.
 * Dart reads the copy with the same limit, says what is wrong when it is too
 * large or unreadable, and deletes it. Only `content` addresses are taken.
 */
class IncomingRouteFiles(private val activity: Activity) {
    companion object {
        const val CHANNEL = "retrail/incoming_route_files"

        /** The Dart reader's limit; one byte more marks a file as too large. */
        const val MAX_BYTES = 20L * 1024 * 1024
        private const val BUFFER_BYTES = 64 * 1024
        private const val FOLDER = "incoming_routes"
        private const val PICK_REQUEST = 7169

        /** More files than this in one pick are ignored. */
        private const val MAX_PICKED = 20
        private val PICK_TYPES = arrayOf(
            "application/gpx+xml", "application/octet-stream", "text/xml", "application/xml",
            "application/zip", "application/x-zip-compressed",
            "application/gpx", "application/x-gpx+xml", "application/x-gpx",
        )
    }

    private val pending = ArrayDeque<String>()
    // Several threads: a provider that never ends a stream ties up one, and
    // the other files still get copied.
    private val executor = Executors.newFixedThreadPool(4)
    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var listening = false

    fun attach(messenger: BinaryMessenger) {
        // A new engine (or a restarted Dart side) listens anew: until then,
        // files wait here instead of going to a channel nobody reads.
        listening = false
        channel = MethodChannel(messenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    // Dart listens: hand over what arrived before (cold start).
                    "takePending" -> {
                        listening = true
                        result.success(pending.toList())
                        pending.clear()
                    }
                    // The Import button: the system's picker; the file then comes
                    // back through `fileArrived` like an opened one.
                    "pickFile" -> {
                        pick()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    fun accept(intent: Intent) {
        when (intent.action) {
            Intent.ACTION_VIEW -> intent.data?.let { acceptUri(it) }
            Intent.ACTION_SEND -> streamOf(intent)?.let { acceptUri(it) }
            // Several files shared at once; no more than a pick takes.
            Intent.ACTION_SEND_MULTIPLE -> streamsOf(intent).take(MAX_PICKED).forEach { acceptUri(it) }
        }
    }

    private fun pick() {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, PICK_TYPES)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        }
        @Suppress("DEPRECATION")
        activity.startActivityForResult(intent, PICK_REQUEST)
    }

    /** True when [requestCode] was the picker's; the chosen file is then taken. */
    fun onPicked(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != PICK_REQUEST) return false
        if (resultCode != Activity.RESULT_OK || data == null) return true
        val clip = data.clipData
        if (clip != null) {
            for (i in 0 until minOf(clip.itemCount, MAX_PICKED)) acceptUri(clip.getItemAt(i).uri)
        } else {
            data.data?.let { acceptUri(it) }
        }
        return true
    }

    private fun acceptUri(uri: Uri) {
        if (uri.scheme != "content") return
        // Never the app's own providers (share cache, picked images): another
        // app could point Retrail at files that are Retrail's own.
        if (uri.authority?.startsWith(activity.packageName) == true) return
        executor.execute {
            val file = copyBounded(uri)
            main.post { deliver(file.path) }
        }
    }

    private fun streamsOf(intent: Intent): List<Uri> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
        } ?: emptyList()

    private fun streamOf(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra<android.os.Parcelable>(Intent.EXTRA_STREAM) as? Uri
        }

    /** A copy that ends after MAX_BYTES + 1 bytes; empty when unreadable. */
    private fun copyBounded(uri: Uri): File {
        val dir = File(activity.cacheDir, FOLDER).apply { mkdirs() }
        val file = File(dir, "${UUID.randomUUID()}.gpx")
        try {
            activity.contentResolver.openInputStream(uri)?.use { input ->
                file.outputStream().use { output -> copyAtMost(input, output, MAX_BYTES + 1) }
            } ?: file.writeBytes(ByteArray(0))
        } catch (e: Exception) {
            // An unreadable file becomes an empty one, which Dart reports as
            // not a GPX file. If even that fails, Dart finds no file and says
            // the same.
            runCatching { file.writeBytes(ByteArray(0)) }
        }
        return file
    }

    private fun copyAtMost(input: InputStream, output: OutputStream, limit: Long) {
        val buffer = ByteArray(BUFFER_BYTES)
        var left = limit
        while (left > 0) {
            val read = input.read(buffer, 0, minOf(buffer.size.toLong(), left).toInt())
            if (read < 0) break
            output.write(buffer, 0, read)
            left -= read
        }
    }

    private fun deliver(path: String) {
        val channel = channel
        if (listening && channel != null) {
            channel.invokeMethod("fileArrived", path)
        } else {
            pending.add(path)
        }
    }
}
