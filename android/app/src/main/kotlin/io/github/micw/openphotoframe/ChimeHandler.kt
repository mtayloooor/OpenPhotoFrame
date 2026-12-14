package io.github.micw.openphotoframe

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Plays the drawing chime (res/raw/drawing_chime.wav, a two-note bell made for
 * this fork) when a drawing or a reaction arrives. Volume is 0..1 of the
 * media volume.
 */
class ChimeHandler(private val context: Context) {
    companion object {
        private const val TAG = "ChimeHandler"
        private const val CHANNEL = "io.github.micw.openphotoframe/chime"
    }

    private var player: MediaPlayer? = null

    fun configureChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val volume = (call.argument<Double>("volume") ?: 0.6).toFloat().coerceIn(0f, 1f)
                    result.success(play(volume))
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun play(volume: Float): Boolean {
        return try {
            player?.release()
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val p = MediaPlayer.create(context, R.raw.drawing_chime, attrs, 0) ?: return false
            p.setVolume(volume, volume)
            p.setOnCompletionListener { it.release(); if (player === it) player = null }
            p.start()
            player = p
            true
        } catch (e: Exception) {
            Log.e(TAG, "Could not play the chime", e)
            false
        }
    }
}
