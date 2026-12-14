package com.alroy.ai_exercise_watch

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

/// Live heart rate from the watch's own sensor while a session screen listens. Readings with no skin contact or
/// marked unreliable are dropped. Wear OS 6 (Android 16) and later use the "heart rate" permission; older
/// versions use "body sensors".
class HeartRateChannel(private val activity: Activity) : EventChannel.StreamHandler, SensorEventListener {
    private var sink: EventChannel.EventSink? = null
    private val sensors = activity.getSystemService(Context.SENSOR_SERVICE) as SensorManager

    fun register(engine: FlutterEngine) {
        EventChannel(engine.dartExecutor.binaryMessenger, "ai_exercise/heart").setStreamHandler(this)
    }

    private val permission: String
        get() = if (Build.VERSION.SDK_INT >= 36) "android.permission.health.READ_HEART_RATE" else Manifest.permission.BODY_SENSORS

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        if (activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
            start()
        } else {
            activity.requestPermissions(arrayOf(permission), REQUEST)
        }
    }

    override fun onCancel(arguments: Any?) {
        sensors.unregisterListener(this)
        sink = null
    }

    /// Call from the activity's onRequestPermissionsResult.
    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode == REQUEST && grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED && sink != null) {
            start()
        }
    }

    private fun start() {
        val hr = sensors.getDefaultSensor(Sensor.TYPE_HEART_RATE) ?: return
        sensors.registerListener(this, hr, SensorManager.SENSOR_DELAY_NORMAL)
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.accuracy == SensorManager.SENSOR_STATUS_NO_CONTACT ||
            event.accuracy == SensorManager.SENSOR_STATUS_UNRELIABLE
        ) {
            return
        }
        val bpm = event.values.firstOrNull() ?: return
        if (bpm > 0) sink?.success(bpm.toInt())
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    companion object {
        private const val REQUEST = 5011
    }
}
