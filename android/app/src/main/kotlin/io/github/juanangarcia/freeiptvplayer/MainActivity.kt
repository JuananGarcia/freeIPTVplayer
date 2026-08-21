package io.github.juanangarcia.freeiptvplayer

import android.content.pm.PackageManager
import android.content.res.Configuration
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val CHANNEL = "io.github.juanangarcia.freeiptvplayer/platform"

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "deviceTraits" -> result.success(deviceTraits())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Reports raw platform traits and lets Dart decide what they mean.
     *
     * The decision deliberately does not live here: on the Dart side it is a
     * pure function with unit tests, and there is no test harness for this
     * class.
     */
    private fun deviceTraits(): Map<String, Boolean> {
        val uiMode =
            resources.configuration.uiMode and Configuration.UI_MODE_TYPE_MASK
        return mapOf(
            "isLeanback" to
                packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK),
            "isFireTv" to
                packageManager.hasSystemFeature("amazon.hardware.fire_tv"),
            "isTelevisionUiMode" to
                (uiMode == Configuration.UI_MODE_TYPE_TELEVISION),
            "hasTouchscreen" to
                packageManager.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN),
        )
    }
}
