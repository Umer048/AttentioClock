
package com.muqaddas.attentio_clock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.database.ContentObserver
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.IBinder
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat
import java.io.File

class AlarmAudioService : Service() {

    companion object {
        private const val TAG = "AttentioAlarmAudio"

        const val ACTION_START =
            "com.muqaddas.attentio_clock.ACTION_START"
        const val ACTION_MUTE =
            "com.muqaddas.attentio_clock.ACTION_MUTE"
        const val ACTION_RESUME =
            "com.muqaddas.attentio_clock.ACTION_RESUME"
        const val ACTION_STOP =
            "com.muqaddas.attentio_clock.ACTION_STOP"

        private const val CHANNEL_ID = "attentio_native_alarm"
        private const val CHANNEL_NAME = "AttentioClock Alarm Audio"
        private const val NOTIFICATION_ID = 739999

        // True while an alarm is ringing. MainActivity uses this to ignore
        // the hardware volume buttons so the alarm cannot be turned down.
        @Volatile
        var isRinging = false
    }

    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null

    private var currentAlarmId = -1
    private var currentOccurrenceKey = ""
    private var currentTriggerAtMillis = 0L
    private var currentSoundId = "gentle_chimes"
    private var currentCustomSoundPath: String? = null

    private var isMuted = false

    // ---- Alarm volume lock ----
    private var audioManager: AudioManager? = null
    private var originalAlarmVolume = -1
    private var volumeLockActive = false
    private val volumeHandler = Handler(Looper.getMainLooper())
    private var volumeObserver: ContentObserver? = null

    private val volumeCheck = object : Runnable {
        override fun run() {
            if (!volumeLockActive) return
            enforceMaxAlarmVolume()
            volumeHandler.postDelayed(this, 400)
        }
    }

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
                stopSelf(startId)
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
            // Promote the service before doing audio preparation.
            val notification = buildServiceNotification()

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }

            acquireWakeLock()
            startVolumeLock()
            playAlarmSound()

        } catch (error: Exception) {
            Log.e(TAG, "Could not start alarm audio", error)
            stopAlarm()
        }
    }

    private fun playAlarmSound() {
        releaseMediaPlayer()

        val player = createMediaPlayer()

        if (player == null) {
            Log.e(TAG, "No playable alarm sound or fallback found")
            stopAlarm()
            return
        }

        try {
            player.isLooping = true

            if (isMuted) {
                player.setVolume(0f, 0f)
            } else {
                player.setVolume(1f, 1f)
            }

            player.setOnErrorListener { _, what, extra ->
                Log.e(
                    TAG,
                    "MediaPlayer error: what=$what extra=$extra"
                )
                true
            }

            mediaPlayer = player
            player.start()

            Log.d(TAG, "Alarm audio started")

        } catch (error: Exception) {
            Log.e(TAG, "Alarm playback failed", error)

            try {
                player.release()
            } catch (_: Exception) {
            }

            mediaPlayer = null
            stopAlarm()
        }
    }

    private fun createMediaPlayer(): MediaPlayer? {
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()

        // Try the custom sound first.
        val customPath = currentCustomSoundPath

        if (!customPath.isNullOrBlank()) {
            val customFile = File(customPath)

            if (customFile.exists() && customFile.isFile) {
                val customPlayer = createPreparedPlayer(audioAttributes) {
                    setDataSource(
                        applicationContext,
                        Uri.fromFile(customFile)
                    )
                }

                if (customPlayer != null) {
                    return customPlayer
                }

                Log.w(TAG, "Custom sound failed; trying selected sound")
            } else {
                Log.w(TAG, "Custom sound file does not exist")
            }
        }

        // Try the selected bundled sound.
        val resourceId = resources.getIdentifier(
            currentSoundId,
            "raw",
            packageName
        )

        if (resourceId != 0) {
            val selectedPlayer =
                createPlayerFromResource(resourceId, audioAttributes)

            if (selectedPlayer != null) {
                return selectedPlayer
            }
        }

        // Final fallback.
        Log.w(TAG, "Trying gentle_chimes fallback")

        val fallbackId = resources.getIdentifier(
            "gentle_chimes",
            "raw",
            packageName
        )

        if (fallbackId != 0) {
            return createPlayerFromResource(
                fallbackId,
                audioAttributes
            )
        }

        return null
    }

    private fun createPlayerFromResource(
        resourceId: Int,
        audioAttributes: AudioAttributes
    ): MediaPlayer? {
        return createPreparedPlayer(audioAttributes) {
            val afd = resources.openRawResourceFd(resourceId)
                ?: throw IllegalStateException(
                    "Audio resource unavailable"
                )

            afd.use {
                setDataSource(
                    it.fileDescriptor,
                    it.startOffset,
                    it.length
                )
            }
        }
    }

    private fun createPreparedPlayer(
        audioAttributes: AudioAttributes,
        configure: MediaPlayer.() -> Unit
    ): MediaPlayer? {
        val player = MediaPlayer()

        return try {
            player.setAudioAttributes(audioAttributes)
            player.configure()
            player.isLooping = true
            player.prepare()
            player

        } catch (error: Exception) {
            Log.e(TAG, "Could not prepare audio player", error)

            try {
                player.release()
            } catch (_: Exception) {
            }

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
            val player = mediaPlayer

            if (player == null) {
                playAlarmSound()
            } else {
                player.setVolume(1f, 1f)

                if (!player.isPlaying) {
                    player.start()
                }
            }
        } catch (error: Exception) {
            Log.e(TAG, "Could not resume alarm", error)
            playAlarmSound()
        }
    }

    private fun stopAlarm() {
        stopVolumeLock()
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

    // Sets the ALARM volume to maximum and keeps it there while ringing.
    private fun startVolumeLock() {
        try {
            val manager = audioManager
                ?: (getSystemService(Context.AUDIO_SERVICE) as AudioManager)
                    .also { audioManager = it }

            if (originalAlarmVolume < 0) {
                originalAlarmVolume =
                    manager.getStreamVolume(AudioManager.STREAM_ALARM)
            }

            volumeLockActive = true
            isRinging = true
            enforceMaxAlarmVolume()

            if (volumeObserver == null) {
                val observer = object : ContentObserver(volumeHandler) {
                    override fun onChange(selfChange: Boolean) {
                        enforceMaxAlarmVolume()
                    }
                }

                contentResolver.registerContentObserver(
                    Settings.System.CONTENT_URI,
                    true,
                    observer
                )
                volumeObserver = observer
            }

            // Backup check, because some phones do not notify observers.
            volumeHandler.removeCallbacks(volumeCheck)
            volumeHandler.postDelayed(volumeCheck, 400)

            Log.d(TAG, "Alarm volume locked at maximum")
        } catch (error: Exception) {
            Log.e(TAG, "Could not lock alarm volume", error)
        }
    }

    private fun enforceMaxAlarmVolume() {
        if (!volumeLockActive) return

        try {
            val manager = audioManager ?: return
            val max = manager.getStreamMaxVolume(AudioManager.STREAM_ALARM)

            if (manager.getStreamVolume(AudioManager.STREAM_ALARM) < max) {
                manager.setStreamVolume(AudioManager.STREAM_ALARM, max, 0)
            }
        } catch (error: Exception) {
            Log.e(TAG, "Could not raise alarm volume", error)
        }
    }

    // Unlocks the volume and gives the user their own alarm volume back.
    private fun stopVolumeLock() {
        volumeLockActive = false
        isRinging = false

        volumeHandler.removeCallbacks(volumeCheck)

        try {
            volumeObserver?.let { contentResolver.unregisterContentObserver(it) }
        } catch (_: Exception) {
        }
        volumeObserver = null

        try {
            if (originalAlarmVolume >= 0) {
                audioManager?.setStreamVolume(
                    AudioManager.STREAM_ALARM,
                    originalAlarmVolume,
                    0
                )
            }
        } catch (_: Exception) {
        }

        originalAlarmVolume = -1
    }

    private fun releaseMediaPlayer() {
        try {
            mediaPlayer?.let { player ->
                try {
                    if (player.isPlaying) {
                        player.stop()
                    }
                } catch (_: Exception) {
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
            .setContentIntent(pendingIntent)
            .build()
    }

    // The user swiped the app away from recent apps while the alarm rings:
    // make the sound loud again and bring the ringing screen back.
    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)

        if (!isRinging) return

        Log.w(TAG, "App was closed while the alarm was ringing")
        AlarmDiag.log(this, "App closed while ringing: alarm restored")

        try {
            resumeAlarm()
        } catch (error: Exception) {
            Log.e(TAG, "Could not resume alarm after task removal", error)
        }

        try {
            val reopen = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra("nativeAlarmId", currentAlarmId)
                putExtra("nativeSoundId", currentSoundId)
                putExtra("nativeCustomSoundPath", currentCustomSoundPath)
                putExtra("nativeOccurrenceKey", currentOccurrenceKey)
                putExtra("nativeTriggerAtMillis", currentTriggerAtMillis)
            }

            startActivity(reopen)
        } catch (error: Exception) {
            Log.e(TAG, "Could not reopen ringing screen", error)
        }
    }

    override fun onDestroy() {
        stopVolumeLock()
        releaseMediaPlayer()
        releaseWakeLock()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }
}
