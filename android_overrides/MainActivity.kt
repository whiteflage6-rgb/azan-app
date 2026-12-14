package com.azan.app.azan_app

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "azan/vibrate")
            .setMethodCallHandler { call, result ->
                if (call.method == "vibrate") {
                    val ms = (call.arguments as? Int ?: 40).toLong()
                    val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                    if (Build.VERSION.SDK_INT >= 26) {
                        v.vibrate(VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE))
                    } else {
                        @Suppress("DEPRECATION")
                        v.vibrate(ms)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(messenger, "azan/adhan")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        try {
                            AdhanScheduler.replaceAll(this, call.arguments as String)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("schedule_failed", e.message, null)
                        }
                    }
                    "testNow" -> {
                        try {
                            val fajr = call.arguments as? Boolean ?: false
                            val i = android.content.Intent(this, AdhanService::class.java)
                                .putExtra("name", if (fajr) "الفجر" else "الظهر")
                                .putExtra("fajr", fajr)
                            if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("test_failed", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
