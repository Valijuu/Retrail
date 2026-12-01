package com.retrail.retrail

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.media.AudioManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val incomingRoutes = IncomingRouteFiles(this)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A file is taken once: not again when Android recreates the activity
        // or the task is reopened from Recents with its old intent.
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromHistory) incomingRoutes.accept(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        incomingRoutes.accept(intent)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!incomingRoutes.onPicked(requestCode, resultCode, data)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        incomingRoutes.attach(flutterEngine.dartExecutor.binaryMessenger)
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
