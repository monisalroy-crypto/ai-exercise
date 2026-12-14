package com.alroy.ai_exercise

import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// A short click at a steady pace for brisk walking. Plays on the music stream, so it mixes with the person's
/// own music and follows the media volume. Stops when the walk is paused, finished or the screen closes.
object BeatChannel {
    private val handler = Handler(Looper.getMainLooper())
    private var tone: ToneGenerator? = null
    private var tick: Runnable? = null

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "ai_exercise/beat").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val ms = call.argument<Int>("intervalMs") ?: 0
                    if (ms < 300 || ms > 1500) {
                        result.success(false)
                    } else {
                        result.success(start(ms.toLong()))
                    }
                }
                "stop" -> {
                    stop()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun start(intervalMs: Long): Boolean {
        stop()
        val gen = try {
            ToneGenerator(AudioManager.STREAM_MUSIC, 70)
        } catch (e: RuntimeException) {
            return false
        }
        tone = gen
        val r = object : Runnable {
            override fun run() {
                tone?.startTone(ToneGenerator.TONE_PROP_BEEP, 40)
                handler.postDelayed(this, intervalMs)
            }
        }
        tick = r
        handler.post(r)
        return true
    }

    fun stop() {
        tick?.let { handler.removeCallbacks(it) }
        tick = null
        tone?.release()
        tone = null
    }
}
