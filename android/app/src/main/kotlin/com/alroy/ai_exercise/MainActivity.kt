package com.alroy.ai_exercise

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.SmsManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity is needed for the Health Connect permission screen.
class MainActivity : FlutterFragmentActivity() {
    private var smsPermissionResult: MethodChannel.Result? = null
    private val backupFolder = BackupFolderChannel(this)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        GenAiChannel.register(flutterEngine)
        BeatChannel.register(flutterEngine)
        backupFolder.register(flutterEngine)
        ScrollNudge.register(flutterEngine, this)
        // Text message for the "exercising alone" check. Sent only to the number the person typed, only after
        // they turned the option on and Android's permission was given.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ai_exercise/sms").setMethodCallHandler { call, result ->
            when (call.method) {
                "has" -> result.success(hasSmsPermission())
                "request" -> {
                    if (hasSmsPermission()) {
                        result.success(true)
                    } else {
                        smsPermissionResult?.success(false)
                        smsPermissionResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.SEND_SMS), SMS_REQUEST)
                    }
                }
                "send" -> {
                    val number = call.argument<String>("number")
                    val text = call.argument<String>("text")
                    if (number.isNullOrBlank() || text.isNullOrBlank() || !hasSmsPermission()) {
                        result.success(false)
                    } else {
                        try {
                            val sms = if (Build.VERSION.SDK_INT >= 31) {
                                getSystemService(SmsManager::class.java)
                            } else {
                                @Suppress("DEPRECATION") SmsManager.getDefault()
                            }
                            sms.sendMultipartTextMessage(number, null, sms.divideMessage(text), null, null)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasSmsPermission() =
        ContextCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED

    @Deprecated("Android's folder picker still answers here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!backupFolder.onActivityResult(requestCode, resultCode, data)) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == SMS_REQUEST) {
            smsPermissionResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            smsPermissionResult = null
        }
    }

    companion object {
        private const val SMS_REQUEST = 4021
    }
}
