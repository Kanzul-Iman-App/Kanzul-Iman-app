package com.kanzuliman.holy_quran

import android.hardware.GeomagneticField
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    // Magnetic declination for the Qibla compass (qibla_screen.dart): the
    // compass reports magnetic north; true = magnetic + declination.
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GEOMAG_CHANNEL)
        .setMethodCallHandler { call, result ->
          if (call.method != "declination") {
            result.notImplemented()
            return@setMethodCallHandler
          }
          val lat = call.argument<Double>("lat")
          val lng = call.argument<Double>("lng")
          if (lat == null || lng == null) {
            result.error("bad_args", "lat and lng are required", null)
            return@setMethodCallHandler
          }
          try {
            val field = GeomagneticField(
                lat.toFloat(), lng.toFloat(), 0f, System.currentTimeMillis())
            // Degrees, east positive.
            result.success(field.declination.toDouble())
          } catch (e: Exception) {
            result.error("failed", e.message, null)
          }
        }
  }

  companion object {
    private const val GEOMAG_CHANNEL = "kanzul_iman/geomag"
  }
}
