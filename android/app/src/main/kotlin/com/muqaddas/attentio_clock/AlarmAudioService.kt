
package com.muqaddas.attentio_clock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import java.io.File

class AlarmAudioService : Service() {

    companion object {
        private const val TAG = "AttentioAlarmAudio"

        const val ACTION_START = "com.muqaddas.attentio_clock.ACTION_START"
        const val ACTION_MUTE = "com.muqaddas.attentio_clock.ACTION_MUTE"
        const val ACTION_RESUME = "com.muqaddas.attentio_clock.ACTION_RESUME"
        const val ACTION_STOP = "com.muqaddas.attentio_clock.ACTION_STOP"

        private const val CHANNEL_ID = "attentio_native_alarm"
        private const val CHANNEL_NAME = "AttentioClock Alarm Audio"
        private const val NOTIFICATION_ID = 739999
    }

    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null

    private var currentAlarmId = -1
    private var currentOccurrenceKey = ""
    private var currentTriggerAtMillis = 0L
    private var currentSoundId = "gentle_chimes"
    private var currentCustomSoundPath: String? = null

    private var isMuted = false

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(
        intent: Intent?,
        flags: Int,
        startId: Int
    ): Int {
        when (intent?.action) {
            ACTION_START -> handleStart(intent)
            ACTION_MUTE -> muteAlarm()
            ACTION_RESUME -> resumeAlarm()
            ACTION_STOP -> stopAlarm()
            else -> {
                Log.w(TAG, "Unknown or missing service action")
                stopSelf()
            }
        }

        return START_NOT_STICKY
    }

    private fun handleStart(intent: Intent) {
        if (intent.hasExtra("alarmId")) {
            currentAlarmId = intent.getIntExtra("alarmId", -1)
        }

        if (intent.hasExtra("occurrenceKey")) {
            currentOccurrenceKey =
                intent.getStringExtra("occurrenceKey") ?: ""
        }

        if (intent.hasExtra("triggerAtMillis")) {
            currentTriggerAtMillis =
                intent.getLongExtra("triggerAtMillis", 0L)
        }

        if (intent.hasExtra("soundId")) {
            currentSoundId =
                intent.getStringExtra("soundId") ?: "gentle_chimes"
        }

        if (intent.hasExtra("customSoundPath")) {
            currentCustomSoundPath =
                intent.getStringExtra("customSoundPath")
        }

        isMuted = false

        try {
            startForeground(
                NOTIFICATION_ID,
                buildServiceNotification()
            )

            acquireWakeLock()
            playAlarmSound()

        } catch (error: Exception) {
            Log.e(TAG, "Could not start alarm audio", error)
            stopAlarm()
        }
    }

    private fun playAlarmSound() {
        releaseMediaPlayer()

        try {
            mediaPlayer = createMediaPlayer()

            val player = mediaPlayer

            if (player == null) {
                Log.e(TAG, "Could not create alarm MediaPlayer")
                return
            }

            player.isLooping = true

            player.setOnErrorListener { _, what, extra ->
                Log.e(
                    TAG,
                    "MediaPlayer error: what=$what extra=$extra"
                )
                true
            }

            if (isMuted) {
                player.setVolume(0f, 0f)
            } else {
                player.setVolume(1f, 1f)
            }

            player.start()

        } catch (error: Exception) {
            Log.e(TAG, "Alarm playback failed", error)
            releaseMediaPlayer()
        }
    }

    private fun createMediaPlayer(): MediaPlayer? {
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()

        val customPath = currentCustomSoundPath

        if (!customPath.isNullOrBlank()) {
            val customFile = File(customPath)

            if (customFile.exists() && customFile.isFile) {
                return try {
                    MediaPlayer().apply {
                        setAudioAttributes(audioAttributes)
                        setDataSource(
                            applicationContext,
                            Uri.fromFile(customFile)
                        )
                        isLooping = true
                        prepare()
                    }
                } catch (error: Exception) {
                    Log.e(TAG, "Custom sound failed", error)
                    null
                }
            }
        }

        val resourceId = resources.getIdentifier(
            currentSoundId,
            "raw",
            packageName
        )

        if (resourceId != 0) {
            return createPlayerFromResource(resourceId, audioAttributes)
        }

        Log.w(
            TAG,
            "Sound '$currentSoundId' not found. Using fallback."
        )

        val fallbackId = resources.getIdentifier(
            "gentle_chimes",
            "raw",
            packageName
        )

        if (fallbackId != 0) {
            return createPlayerFromResource(fallbackId, audioAttributes)
        }

        return null
    }

    private fun createPlayerFromResource(
        resourceId: Int,
        audioAttributes: AudioAttributes
    ): MediaPlayer? {
        return try {
            MediaPlayer().apply {
                setAudioAttributes(audioAttributes)

                val afd = resources.openRawResourceFd(resourceId)
                    ?: throw IllegalStateException("Audio resource unavailable")

                afd.use {
                    setDataSource(
                        it.fileDescriptor,
                        it.startOffset,
                        it.length
                    )
                }

                isLooping = true
                prepare()
            }
        } catch (error: Exception) {
            Log.e(TAG, "Could not load audio resource: $resourceId", error)
            null
        }
    }

    private fun muteAlarm() {
        isMuted = true

        try {
            mediaPlayer?.setVolume(0f, 0f)
        } catch (error: Exception) {
            Log.e(TAG, "Could not mute alarm", error)
        }
    }

    private fun resumeAlarm() {
        isMuted = false

        try {
            if (mediaPlayer == null) {
                playAlarmSound()
            } else {
                mediaPlayer?.setVolume(1f, 1f)

                if (mediaPlayer?.isPlaying == false) {
                    mediaPlayer?.start()
                }
            }
        } catch (error: Exception) {
            Log.e(TAG, "Could not resume alarm", error)
            playAlarmSound()
        }
    }

    private fun stopAlarm() {
        releaseMediaPlayer()
        releaseWakeLock()

        try {
            val manager =
                getSystemService(Context.NOTIFICATION_SERVICE)
                        as NotificationManager

            manager.cancel(NOTIFICATION_ID)

            if (currentAlarmId in 0..99999) {
                manager.cancel(740000 + currentAlarmId)
            }
        } catch (error: Exception) {
            Log.e(TAG, "Could not cancel alarm notification", error)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }

        stopSelf()
    }

    private fun releaseMediaPlayer() {
        try {
            mediaPlayer?.let { player ->
                if (player.isPlaying) {
                    player.stop()
                }

                player.reset()
                player.release()
            }
        } catch (error: Exception) {
            Log.e(TAG, "MediaPlayer cleanup error", error)
        } finally {
            mediaPlayer = null
        }
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock?.isHeld == true) return

            val powerManager =
                getSystemService(Context.POWER_SERVICE) as PowerManager

            wakeLock = powerManager.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "AttentioClock:AlarmAudioWakeLock"
            ).apply {
                acquire(12 * 60 * 60 * 1000L)
            }

        } catch (error: Exception) {
            Log.e(TAG, "Could not acquire wake lock", error)
        }
    }

    private fun releaseWakeLock() {
        try {
            wakeLock?.let {
                if (it.isHeld) {
                    it.release()
                }
            }
        } catch (error: Exception) {
            Log.e(TAG, "Wake lock cleanup error", error)
        } finally {
            wakeLock = null
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps alarm audio running"
                setSound(null, null)
                setShowBadge(false)
            }

            val manager =
                getSystemService(Context.NOTIFICATION_SERVICE)
                        as NotificationManager

            manager.createNotificationChannel(channel)
        }
    }

    private fun buildServiceNotification(): Notification {
        val openAppIntent = Intent(
            this,
            MainActivity::class.java
        ).apply {
            flags =
                Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP

            putExtra("nativeAlarmId", currentAlarmId)
            putExtra("nativeSoundId", currentSoundId)
            putExtra("nativeCustomSoundPath", currentCustomSoundPath)
            putExtra("nativeOccurrenceKey", currentOccurrenceKey)
            putExtra("nativeTriggerAtMillis", currentTriggerAtMillis)
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            2000000 + currentAlarmId.coerceAtLeast(0),
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle("AttentioClock")
            .setContentText("Alarm audio is active")
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setSilent(true)
            .setContentIntent(pendingIntent)
            .build()
    }

    override fun onDestroy() {
        releaseMediaPlayer()
        releaseWakeLock()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }
}
