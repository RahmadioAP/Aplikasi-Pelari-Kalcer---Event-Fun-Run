package com.pelariKalcer.app

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.pelariKalcer/device",
        ).setMethodCallHandler { call, result ->
            if (call.method == "isAndroidEmulator") {
                result.success(
                    Build.FINGERPRINT.startsWith("generic") ||
                        Build.MODEL.contains("sdk_gphone", ignoreCase = true) ||
                        Build.HARDWARE.contains("ranchu", ignoreCase = true) ||
                        Build.HARDWARE.contains("goldfish", ignoreCase = true),
                )
            } else {
                result.notImplemented()
            }
        }
    }
}
