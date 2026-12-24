package com.example.clicksone_app

import android.content.Context
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.os.Build
import android.telephony.TelephonyManager
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The client's country for the team's dashboard ("From"): the SIM's
        // country, else the network's, else the phone's language setting.
        // No permission is needed.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "clicksone.device/region")
            .setMethodCallHandler { call, result ->
                if (call.method == "country") {
                    result.success(runCatching { deviceCountry() }.getOrNull())
                } else {
                    result.notImplemented()
                }
            }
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

    private fun deviceCountry(): String? {
        val telephony = getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
        return listOf(
            telephony?.simCountryIso,
            telephony?.networkCountryIso,
            Locale.getDefault().country,
        ).firstOrNull { !it.isNullOrBlank() && it.length == 2 }?.uppercase()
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
