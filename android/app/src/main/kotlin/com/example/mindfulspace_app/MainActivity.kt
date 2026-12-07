package com.example.mindfulspace_app

import androidx.core.content.pm.PackageInfoCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mindfulspace/package")
            .setMethodCallHandler { call, result ->
                if (call.method != "version") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val info = packageManager.getPackageInfo(packageName, 0)
                result.success(mapOf(
                    "version" to info.versionName,
                    "build" to PackageInfoCompat.getLongVersionCode(info)
                ))
            }
    }
}
