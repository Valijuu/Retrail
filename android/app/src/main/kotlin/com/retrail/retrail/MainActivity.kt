package com.retrail.retrail

import android.content.Context
import android.content.Intent
import android.os.Bundle
import com.fluttercavalry.open_file_handler.OpenFileHandlerPlugin
import android.media.AudioManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleOpenedFile(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleOpenedFile(intent)
    }

    /// A GPX file opened with, or shared to, Retrail (#169). It is copied into
    /// the app cache; Dart reads it with a size limit and deletes the copy.
    private fun handleOpenedFile(intent: Intent) {
        if (intent.action != Intent.ACTION_VIEW && intent.action != Intent.ACTION_SEND) return
        @Suppress("DEPRECATION")
        val uri = intent.data ?: intent.getParcelableExtra(Intent.EXTRA_STREAM)
        if (uri != null) OpenFileHandlerPlugin.handleOpenURI(uri, alwaysCopy = true)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The countdown cue speaks only while the ringer is on (#81): silent
        // and vibrate mode get the vibration alone.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "retrail/audio")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isRingerNormal" -> {
                        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        result.success(audio.ringerMode == AudioManager.RINGER_MODE_NORMAL)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
