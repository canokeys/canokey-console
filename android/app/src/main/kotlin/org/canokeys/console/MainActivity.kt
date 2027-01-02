package org.canokeys.console

import android.app.PendingIntent
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import im.nfc.flutter_nfc_kit.FlutterNfcKitPlugin

class MainActivity : FlutterActivity() {
    private var audioPlayer: MediaPlayer? = null
    private var resumed = false
    private var scanVibrator: Vibrator? = null
    private val feedbackHandler = Handler(Looper.getMainLooper())
    private val feedbackTimeout = Runnable { stopScanFeedback() }

    @Suppress("DEPRECATION")
    private fun startScanFeedback() {
        if (!resumed || scanVibrator != null) return
        if (Settings.System.getInt(contentResolver, Settings.System.HAPTIC_FEEDBACK_ENABLED, 1) == 0) return
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            getSystemService(Vibrator::class.java)
        }
        if (vibrator == null || !vibrator.hasVibrator()) return
        val amplitude = if (vibrator.hasAmplitudeControl()) SCAN_AMPLITUDE else VibrationEffect.DEFAULT_AMPLITUDE
        // Some devices end a continuous motor run after 1 s, even when a
        // longer effect was requested. A short off step restarts the motor.
        val effect = VibrationEffect.createWaveform(
            longArrayOf(490L, 10L), intArrayOf(amplitude, 0), 0
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            vibrator.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH))
        } else {
            val attributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            vibrator.vibrate(effect, attributes)
        }
        scanVibrator = vibrator
        // Bound the repeating effect even if Flutter never sends a stop.
        feedbackHandler.postDelayed(feedbackTimeout, MAX_FEEDBACK_MS)
    }

    private fun stopScanFeedback() {
        val vibrator = scanVibrator ?: return
        feedbackHandler.removeCallbacks(feedbackTimeout)
        scanVibrator = null
        try {
            vibrator.cancel()
        } catch (error: SecurityException) {
            Log.w("CanoKeyNFC", "Cannot cancel scan vibration", error)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HAPTICS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> startScanFeedback()
                "stop" -> stopScanFeedback()
                else -> return@setMethodCallHandler result.notImplemented()
            }
            result.success(null)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val kind = call.argument<String>("kind")
                    val set = call.argument<Int>("set")
                    if (kind !in AUDIO_KINDS || set == null || set !in 0 until AUDIO_SET_COUNT) {
                        result.error("invalid_audio", "Invalid NFC interaction sound", null)
                    } else {
                        playAudio("${kind}${set + 1}.aac")
                        result.success(null)
                    }
                }

                "stop" -> {
                    releaseAudioPlayer()
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        val adapter: NfcAdapter? = NfcAdapter.getDefaultAdapter(this)
        val pendingIntent: PendingIntent = PendingIntent.getActivity(
            this, 0, Intent(this, javaClass).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_MUTABLE
        )
        adapter?.enableForegroundDispatch(this, pendingIntent, null, null)
    }

    override fun onPause() {
        resumed = false
        stopScanFeedback()
        super.onPause()
        releaseAudioPlayer()
        val adapter: NfcAdapter? = NfcAdapter.getDefaultAdapter(this)
        adapter?.disableForegroundDispatch(this)
    }

    override fun onNewIntent(intent: Intent) {
        val tag: Tag? = intent.getParcelableExtra(NfcAdapter.EXTRA_TAG)
        tag?.apply(FlutterNfcKitPlugin::handleTag)
    }

    private fun playAudio(assetName: String) {
        releaseAudioPlayer()
        try {
            val descriptor = assets.openFd(assetName)
            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                        .build()
                )
                setDataSource(
                    descriptor.fileDescriptor,
                    descriptor.startOffset,
                    descriptor.length
                )
                setOnPreparedListener(MediaPlayer::start)
                setOnCompletionListener { completed ->
                    if (audioPlayer === completed) audioPlayer = null
                    completed.release()
                }
                setOnErrorListener { failed, what, extra ->
                    Log.w(TAG, "Failed to play $assetName: $what/$extra")
                    if (audioPlayer === failed) audioPlayer = null
                    failed.release()
                    true
                }
            }
            descriptor.close()
            audioPlayer = player
            player.prepareAsync()
        } catch (error: Exception) {
            Log.w(TAG, "Failed to load $assetName", error)
            releaseAudioPlayer()
        }
    }

    private fun releaseAudioPlayer() {
        val player = audioPlayer ?: return
        audioPlayer = null
        player.setOnPreparedListener(null)
        player.setOnCompletionListener(null)
        player.setOnErrorListener(null)
        player.release()
    }

    companion object {
        private const val TAG = "CanoKeyAudio"
        private const val HAPTICS_CHANNEL = "org.canokeys.console/nfcHaptics"
        private const val MAX_FEEDBACK_MS = 60_000L
        private const val SCAN_AMPLITUDE = 96
        private const val AUDIO_CHANNEL = "org.canokeys.console/audio"
        private const val AUDIO_SET_COUNT = 3
        private val AUDIO_KINDS = setOf("poll", "finish", "error")
    }
}
