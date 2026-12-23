package com.example.clicksone_app

import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.os.Build
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "clicksone.apex_intro/video")
            .setMethodCallHandler { call, result ->
                if (call.method == "supportsFullHd") {
                    // Codec queries are slow on a busy startup main thread.
                    Thread {
                        val supported = runCatching { supportsFullIntro() }.getOrDefault(true)
                        Log.d("ApexIntro", "Full HD intro decoder available: $supported")
                        runOnUiThread { result.success(supported) }
                    }.start()
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun supportsFullIntro(): Boolean {
        val codecs = MediaCodecList(MediaCodecList.REGULAR_CODECS)
        val mime = MediaFormat.MIMETYPE_VIDEO_AVC
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            val format = MediaFormat.createVideoFormat(mime, 1080, 1920).apply {
                setInteger(MediaFormat.KEY_FRAME_RATE, 48)
            }
            return codecs.findDecoderForFormat(format) != null
        }
        return codecs.codecInfos.any { codec ->
            if (codec.isEncoder || !codec.isHardwareAccelerated ||
                !codec.supportedTypes.contains(mime)
            ) {
                return@any false
            }
            val video = codec.getCapabilitiesForType(mime).videoCapabilities
            // Same test as ExoPlayer: declared performance points decide when
            // present; size limits alone accept streams the decoder can't keep up with.
            val points = video.supportedPerformancePoints
            if (!points.isNullOrEmpty()) {
                val intro = MediaCodecInfo.VideoCapabilities.PerformancePoint(1080, 1920, 48)
                points.any { it.covers(intro) }
            } else {
                video.areSizeAndRateSupported(1080, 1920, 48.0)
            }
        }
    }
}
