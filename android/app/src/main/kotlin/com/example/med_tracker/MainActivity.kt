package com.example.med_tracker

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.med_tracker/alarm_audio"
    private val backupChannelName = "com.example.med_tracker/backup"
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var audioFocusRequest: AudioFocusRequest? = null

    private var pendingBackupResult: MethodChannel.Result? = null
    private var pendingExportSourcePath: String? = null
    private var pendingImportDestPath: String? = null

    companion object {
        private const val REQ_EXPORT_BACKUP = 4101
        private const val REQ_IMPORT_BACKUP = 4102
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startAlarm" -> {
                        startAlarmSoundAndVibration()
                        result.success(true)
                    }
                    "stopAlarm" -> {
                        stopAlarmSoundAndVibration()
                        result.success(true)
                    }
                    "setKeepScreenOn" -> {
                        val on = call.arguments as? Boolean ?: false
                        runOnUiThread {
                            if (on) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, backupChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "exportDatabase" -> {
                        val sourcePath = call.argument<String>("sourcePath")
                        val suggestedName = call.argument<String>("suggestedName")
                            ?: "jcares_backup.db"
                        if (sourcePath.isNullOrEmpty()) {
                            result.error("INVALID_ARGS", "Missing sourcePath", null)
                            return@setMethodCallHandler
                        }
                        if (pendingBackupResult != null) {
                            result.error("BUSY", "Another backup operation is in progress", null)
                            return@setMethodCallHandler
                        }
                        pendingBackupResult = result
                        pendingExportSourcePath = sourcePath
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/octet-stream"
                            putExtra(Intent.EXTRA_TITLE, suggestedName)
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_EXPORT_BACKUP)
                    }
                    "importDatabase" -> {
                        val destPath = call.argument<String>("destPath")
                        if (destPath.isNullOrEmpty()) {
                            result.error("INVALID_ARGS", "Missing destPath", null)
                            return@setMethodCallHandler
                        }
                        if (pendingBackupResult != null) {
                            result.error("BUSY", "Another backup operation is in progress", null)
                            return@setMethodCallHandler
                        }
                        pendingBackupResult = result
                        pendingImportDestPath = destPath
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_IMPORT_BACKUP)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_EXPORT_BACKUP || requestCode == REQ_IMPORT_BACKUP) {
            val result = pendingBackupResult
            pendingBackupResult = null

            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pendingExportSourcePath = null
                pendingImportDestPath = null
                result?.success(false)
                return
            }

            val uri = data.data!!
            try {
                if (requestCode == REQ_EXPORT_BACKUP) {
                    val srcPath = pendingExportSourcePath
                    pendingExportSourcePath = null
                    val srcFile = if (srcPath != null) File(srcPath) else null
                    if (srcFile == null || !srcFile.exists()) {
                        result?.error("NOT_FOUND", "Database snapshot not found", null)
                        return
                    }
                    contentResolver.openOutputStream(uri)?.use { outStream ->
                        srcFile.inputStream().use { inStream ->
                            inStream.copyTo(outStream)
                        }
                        outStream.flush()
                    } ?: run {
                        result?.error("OPEN_FAILED", "Could not open destination file", null)
                        return
                    }
                    result?.success(true)
                } else {
                    val dstPath = pendingImportDestPath
                    pendingImportDestPath = null
                    if (dstPath == null) {
                        result?.error("INVALID_STATE", "Missing destination path", null)
                        return
                    }
                    val dstFile = File(dstPath)
                    dstFile.parentFile?.mkdirs()
                    contentResolver.openInputStream(uri)?.use { inStream ->
                        dstFile.outputStream().use { outStream ->
                            inStream.copyTo(outStream)
                            outStream.flush()
                        }
                    } ?: run {
                        result?.error("OPEN_FAILED", "Could not read selected file", null)
                        return
                    }
                    result?.success(true)
                }
            } catch (e: Exception) {
                result?.error("IO_ERROR", e.message ?: "Backup I/O failed", null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun startAlarmSoundAndVibration() {
        stopAlarmSoundAndVibration()

        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val alarmVol = audioManager?.getStreamVolume(AudioManager.STREAM_ALARM) ?: 1
        val mediaVol = audioManager?.getStreamVolume(AudioManager.STREAM_MUSIC) ?: 1

        // Prefer Android's ALARM stream (plays even on silent/DND). If the user
        // has their Alarm volume slider at 0 while Media volume is up, fall back
        // to USAGE_MEDIA so the alarm is still audible.
        val usage = if (alarmVol == 0 && mediaVol > 0) {
            AudioAttributes.USAGE_MEDIA
        } else {
            AudioAttributes.USAGE_ALARM
        }

        val attrs = AudioAttributes.Builder()
            .setUsage(usage)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && audioManager != null) {
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                    .setAudioAttributes(attrs)
                    .build()
                audioFocusRequest = req
                audioManager.requestAudioFocus(req)
            }
        } catch (_: Exception) {
        }

        var started = false
        // 1. Primary: play bundled alarm_sound.wav from res/raw
        try {
            val afd = resources.openRawResourceFd(R.raw.alarm_sound)
            if (afd != null) {
                mediaPlayer = MediaPlayer().apply {
                    setAudioAttributes(attrs)
                    setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    isLooping = true
                    setVolume(1.0f, 1.0f)
                    prepare()
                    start()
                }
                afd.close()
                started = true
            }
        } catch (_: Exception) {
            mediaPlayer?.release()
            mediaPlayer = null
        }

        // 2. Fallback: device default alarm/ringtone
        if (!started) {
            try {
                val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

                if (uri != null) {
                    mediaPlayer = MediaPlayer().apply {
                        setAudioAttributes(attrs)
                        setDataSource(applicationContext, uri)
                        isLooping = true
                        setVolume(1.0f, 1.0f)
                        prepare()
                        start()
                    }
                }
            } catch (_: Exception) {
            }
        }

        // Pulsing alarm vibration
        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                manager.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }

            val pattern = longArrayOf(0, 600, 400, 600, 1000)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator?.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(pattern, 0)
            }
        } catch (_: Exception) {
        }
    }

    private fun stopAlarmSoundAndVibration() {
        try {
            mediaPlayer?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (_: Exception) {
        }
        mediaPlayer = null

        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                audioFocusRequest?.let { audioManager?.abandonAudioFocusRequest(it) }
                audioFocusRequest = null
            }
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        stopAlarmSoundAndVibration()
        super.onDestroy()
    }
}
