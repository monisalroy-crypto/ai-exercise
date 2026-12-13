package com.alroy.ai_exercise

import com.google.mlkit.genai.common.DownloadStatus
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.prompt.Generation
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

// On-device Gemini Nano (ML Kit GenAI Prompt API). Nothing leaves the phone. Any failure answers "unavailable" or null
// so the app falls back to its plain text.
object GenAiChannel {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "ai_exercise/genai").setMethodCallHandler { call, result ->
            scope.launch {
                try {
                    val model = Generation.getClient()
                    when (call.method) {
                        "status" -> result.success(
                            when (model.checkStatus()) {
                                FeatureStatus.AVAILABLE -> "available"
                                FeatureStatus.DOWNLOADABLE -> "downloadable"
                                FeatureStatus.DOWNLOADING -> "downloading"
                                else -> "unavailable"
                            }
                        )
                        "download" -> {
                            var done = false
                            model.download().collect { s ->
                                if (s is DownloadStatus.DownloadCompleted) done = true
                            }
                            result.success(done)
                        }
                        "generate" -> {
                            val prompt = call.argument<String>("prompt") ?: ""
                            val response = model.generateContent(prompt)
                            result.success(response.candidates.firstOrNull()?.text)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Throwable) {
                    result.success(if (call.method == "status") "unavailable" else null)
                }
            }
        }
    }
}
