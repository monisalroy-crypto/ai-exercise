package com.alroy.ai_exercise_watch

import androidx.wear.tiles.TileService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val heart by lazy { HeartRateChannel(this) }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        heart.onPermissionResult(requestCode, grantResults)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        heart.register(flutterEngine)
        // The Flutter side sends the tile's words; save them and ask Wear OS to redraw the tile.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ai_exercise/tile").setMethodCallHandler { call, result ->
            if (call.method == "update") {
                getSharedPreferences(TodayTileService.PREFS, MODE_PRIVATE).edit()
                    .putString("day", call.argument<String>("day"))
                    .putString("title", call.argument<String>("title"))
                    .putString("line", call.argument<String>("line"))
                    .apply()
                try {
                    TileService.getUpdater(this).requestUpdate(TodayTileService::class.java)
                } catch (_: Exception) {
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }
}
