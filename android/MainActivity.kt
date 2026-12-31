package com.anegri.moju

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "moju/network")
            .setMethodCallHandler { call, result ->
                val action = when (call.method) {
                    "hotspot" -> "android.settings.TETHER_SETTINGS"
                    "wifi" -> Settings.ACTION_WIFI_SETTINGS
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                // Some manufacturers expose tethering only under wireless settings.
                val opened = listOf(action, Settings.ACTION_WIRELESS_SETTINGS, Settings.ACTION_SETTINGS)
                    .any { target ->
                        try {
                            startActivity(Intent(target))
                            true
                        } catch (_: ActivityNotFoundException) {
                            false
                        } catch (_: SecurityException) {
                            false
                        }
                    }
                result.success(opened)
            }
    }
}
