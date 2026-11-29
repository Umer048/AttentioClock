
package com.muqaddas.attentio_clock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat

class AlarmAudioService : Service() {

    companion object {
        const val ACTION_START =
            "com.muqaddas.attentio_clock.START_ALARM"

        const val ACTION_MUTE =
            "com.muqaddas.attentio_clock.MUTE_ALARM"

        const val ACTION_RESUME =
            "com.muqaddas.attentio_clock.RESUME_ALARM"

        const val ACTION_STOP =
            "com.muqaddas.attentio_clock.STOP_ALARM"

        private const val CHANNEL_ID = "attentio_native_alarm"
        private const val NOTIFICATION_ID = 7312
    }

    private var player: MediaPlayer? = null
    private var currentSoundId: String? = null
    private var currentCustomPath: String? = null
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

            ACTION_START -> {
                val soundId =
                    intent.getStringExtra("soundId")
                        ?: "gentle_chimes"

                val customPath =
                    intent.getStringExtra("customSoundPath")

                try {
                    startForegroundCompat()

                    if (
                        player != null &&
                        currentSoundId == soundId &&
                        currentCustomPath == customPath &&
                        player?.isPlaying == true
                    ) {
                        return START_NOT_STICKY
                    }

                    startLoopingAudio(soundId, customPath)

                } catch (error: Exception) {
                    Log.e(
                        "AttentioClock",
                        "Could not start alarm service.",
                        error
                    )

                    stopAudio()
                    stopForegroundCompat()
                    stopSelf(startId)
                }
            }

            ACTION_MUTE -> {
                if (player == null) {
                    stopForegroundCompat()
                    stopSelf(startId)
                    return START_NOT_STICKY
                }

                isMuted = true
                player?.setVolume(0f, 0f)
            }

            ACTION_RESUME -> {
                if (player == null) {
                    stopForegroundCompat()
                    stopSelf(startId)
                    return START_NOT_STICKY
                }

                isMuted = false
                player?.setVolume(1f, 1f)
            }

            ACTION_STOP -> {
                stopAudio()
                stopForegroundCompat()
                stopSelf()
            }

            else -> {
                if (player == null) {
                    stopForegroundCompat()
                    stopSelf(startId)
                }
            }
        }

        return START_NOT_STICKY
    }

    private fun startForegroundCompat() {
        val notification = buildNotification()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun createAlarmAudioAttributes(): AudioAttributes {
        return AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
    }

    private fun startLoopingAudio(
        soundId: String,
        customPath: String?
    ) {
        stopAudio()

        currentSoundId = soundId
        currentCustomPath = customPath

        val newPlayer = MediaPlayer()

        try {
            newPlayer.setAudioAttributes(
                createAlarmAudioAttributes()
            )

            newPlayer.setWakeMode(
                applicationContext,
                PowerManager.PARTIAL_WAKE_LOCK
            )

            var loadedCustomFile = false

            if (!customPath.isNullOrBlank()) {
                try {
                    newPlayer.setDataSource(customPath)
                    loadedCustomFile = true
                } catch (error: Exception) {
                    Log.w(
                        "AttentioClock",
                        "Custom sound could not be loaded. Using selected built-in sound.",
                        error
                    )

                    newPlayer.reset()

                    newPlayer.setAudioAttributes(
                        createAlarmAudioAttributes()
                    )

                    newPlayer.setWakeMode(
                        applicationContext,
                        PowerManager.PARTIAL_WAKE_LOCK
                    )
                }
            }

            if (!loadedCustomFile) {
                val resourceId = resources.getIdentifier(
                    soundId,
                    "raw",
                    packageName
                )

                val selectedResource =
                    if (resourceId != 0) {
                        resourceId
                    } else {
                        R.raw.gentle_chimes
                    }

                resources.openRawResourceFd(selectedResource).use { descriptor ->
                    newPlayer.setDataSource(
                        descriptor.fileDescriptor,
                        descriptor.startOffset,
                        descriptor.length
                    )
                }
            }

            newPlayer.isLooping = true

            newPlayer.setOnErrorListener { mp, what, extra ->
                Log.e(
                    "AttentioClock",
                    "MediaPlayer error: what=$what, extra=$extra"
                )

                try {
                    mp.release()
                } catch (_: Exception) {
                    // Ignore release errors.
                }

                if (player === mp) {
                    player = null
                    currentSoundId = null
                    currentCustomPath = null
                    stopForegroundCompat()
                    stopSelf()
                }

                true
            }

            newPlayer.prepare()

            newPlayer.setVolume(
                if (isMuted) 0f else 1f,
                if (isMuted) 0f else 1f
            )

            newPlayer.start()

            player = newPlayer

        } catch (error: Exception) {
            Log.e(
                "AttentioClock",
                "Could not play selected alarm sound. Trying fallback.",
                error
            )

            try {
                newPlayer.release()
            } catch (_: Exception) {
                // Ignore release errors.
            }

            player = null

            try {
                startFallbackAudio()
            } catch (fallbackError: Exception) {
                Log.e(
                    "AttentioClock",
                    "Fallback alarm sound also failed.",
                    fallbackError
                )

                stopAudio()
                stopForegroundCompat()
                stopSelf()
            }
        }
    }

    private fun startFallbackAudio() {
        val fallback = MediaPlayer()

        try {
            fallback.setAudioAttributes(
                createAlarmAudioAttributes()
            )

            fallback.setWakeMode(
                applicationContext,
                PowerManager.PARTIAL_WAKE_LOCK
            )

            resources.openRawResourceFd(R.raw.gentle_chimes).use { descriptor ->
                fallback.setDataSource(
                    descriptor.fileDescriptor,
                    descriptor.startOffset,
                    descriptor.length
                )
            }

            fallback.isLooping = true

            fallback.setOnErrorListener { mp, what, extra ->
                Log.e(
                    "AttentioClock",
                    "Fallback player error: what=$what, extra=$extra"
                )

                try {
                    mp.release()
                } catch (_: Exception) {
                    // Ignore release errors.
                }

                if (player === mp) {
                    player = null
                    currentSoundId = null
                    currentCustomPath = null
                    stopForegroundCompat()
                    stopSelf()
                }

                true
            }

            fallback.prepare()

            fallback.setVolume(
                if (isMuted) 0f else 1f,
                if (isMuted) 0f else 1f
            )

            fallback.start()

            player = fallback
            currentSoundId = "gentle_chimes"
            currentCustomPath = null

        } catch (error: Exception) {
            try {
                fallback.release()
            } catch (_: Exception) {
                // Ignore release errors.
            }

            throw error
        }
    }

    private fun stopAudio() {
        try {
            player?.let {
                if (it.isPlaying) {
                    it.stop()
                }

                it.reset()
                it.release()
            }
        } catch (_: Exception) {
            // Player may already have stopped.
        }

        player = null
        currentSoundId = null
        currentCustomPath = null
        isMuted = false
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "AttentioClock Alarm Audio",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps the alarm audio running."
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            }

            val manager =
                getSystemService(Context.NOTIFICATION_SERVICE)
                        as NotificationManager

            manager.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val openAppIntent = Intent(
            this,
            MainActivity::class.java
        ).apply {
            flags =
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            7313,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle("AttentioClock")
            .setContentText("Alarm is ringing")
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setSilent(true)
            .setContentIntent(pendingIntent)
            .build()
    }

    override fun onDestroy() {
        stopAudio()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
