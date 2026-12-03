
package com.muqaddas.attentio_clock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.app.KeyguardManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import org.json.JSONObject
import androidx.core.app.NotificationCompat

class AlarmReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "AttentioClock"
        private const val CHANNEL_ID = "attentio_alarm_ringing_v2"
        private const val CHANNEL_NAME = "AttentioClock Ringing Alarms"
        private const val NOTIFICATION_ID_BASE = 740000
    }

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null) return

        val alarmId = intent.getIntExtra("alarmId", -1)

        if (alarmId !in 0..99999) {
            Log.e(TAG, "Invalid alarm ID received")
            return
        }

        val soundId =
            intent.getStringExtra("soundId") ?: "gentle_chimes"

        val customPath =
            intent.getStringExtra("customSoundPath")

        val occurrenceKey =
            intent.getStringExtra("occurrenceKey") ?: ""

        val triggerAtMillis =
            intent.getLongExtra("triggerAtMillis", 0L)

        if (occurrenceKey.isBlank() || triggerAtMillis <= 0L) {
            Log.e(TAG, "Missing occurrence information for alarm $alarmId")
            return
        }

        Log.d(TAG, "Alarm $alarmId received: $occurrenceKey")
        AlarmDiag.log(context, "RINGING alarm $alarmId ($occurrenceKey) received by Android")

        // Remember this ringing alarm. Even if Android blocks the screen from
        // opening, the ringing screen appears as soon as the app is opened
        // or the phone is unlocked.
        try {
            val pending = JSONObject().apply {
                put("alarmId", alarmId)
                put("soundId", soundId)
                put("customSoundPath", customPath ?: JSONObject.NULL)
                put("occurrenceKey", occurrenceKey)
                put("triggerAtMillis", triggerAtMillis)
            }

            context.getSharedPreferences(
                "attentio_pending_native_alarm",
                Context.MODE_PRIVATE
            ).edit().putString("pending_alarm", pending.toString()).commit()
        } catch (error: Exception) {
            Log.e(TAG, "Could not save pending alarm", error)
        }

        // Start the native alarm audio foreground service.
        val serviceIntent =
            Intent(context, AlarmAudioService::class.java).apply {
                action = AlarmAudioService.ACTION_START
                putExtra("alarmId", alarmId)
                putExtra("soundId", soundId)
                putExtra("customSoundPath", customPath)
                putExtra("occurrenceKey", occurrenceKey)
                putExtra("triggerAtMillis", triggerAtMillis)
            }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }

            Log.d(TAG, "Alarm audio service start requested")
            AlarmDiag.log(context, "Alarm sound started")
        } catch (error: Exception) {
            Log.e(TAG, "Could not start alarm audio service", error)
            AlarmDiag.log(context, "SOUND FAILED: ${error.javaClass.simpleName}")
        }

        // Show alarm notification independently of audio startup.
        try {
            showAlarmNotification(
                context = context,
                alarmId = alarmId,
                soundId = soundId,
                customPath = customPath,
                occurrenceKey = occurrenceKey,
                triggerAtMillis = triggerAtMillis
            )
        } catch (error: Exception) {
            Log.e(TAG, "Could not show alarm notification", error)
        }

        // Locked / screen-off: wake the screen and open the ringing screen
        // directly. Needs "Display over other apps" so Android allows an
        // activity to start from the background (backup for full-screen intent).
        try {
            launchRingingScreenIfLocked(
                context, alarmId, soundId, customPath,
                occurrenceKey, triggerAtMillis
            )
        } catch (error: Exception) {
            Log.e(TAG, "Could not launch ringing screen directly", error)
        }

        // Schedule the next occurrence for repeating alarms.
        try {
            AlarmScheduler.scheduleNextRepeat(context, alarmId)
        } catch (error: Exception) {
            Log.e(TAG, "Could not schedule next alarm occurrence", error)
        }
    }

    @Suppress("DEPRECATION")
    private fun launchRingingScreenIfLocked(
        context: Context,
        alarmId: Int,
        soundId: String,
        customPath: String?,
        occurrenceKey: String,
        triggerAtMillis: Long
    ) {
        val keyguard =
            context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val power =
            context.getSystemService(Context.POWER_SERVICE) as PowerManager

        val locked = keyguard.isKeyguardLocked || !power.isInteractive
        if (!locked) return

        // Turn the screen on.
        try {
            val wl = power.newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                        PowerManager.ACQUIRE_CAUSES_WAKEUP or
                        PowerManager.ON_AFTER_RELEASE,
                "AttentioClock:AlarmScreenWake"
            )
            wl.acquire(15_000L)
        } catch (error: Exception) {
            Log.e(TAG, "Could not wake screen", error)
        }

        val canOverlay = Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                Settings.canDrawOverlays(context)

        if (!canOverlay) {
            Log.w(TAG, "Overlay permission missing; relying on full-screen intent")
            AlarmDiag.log(context, "Display-over-other-apps is OFF (screen may not open)")
            return
        }

        val activityIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("nativeAlarmId", alarmId)
            putExtra("nativeSoundId", soundId)
            putExtra("nativeCustomSoundPath", customPath)
            putExtra("nativeOccurrenceKey", occurrenceKey)
            putExtra("nativeTriggerAtMillis", triggerAtMillis)
        }

        context.startActivity(activityIntent)
        Log.d(TAG, "Ringing screen launched directly for alarm $alarmId")
        AlarmDiag.log(context, "Ringing screen opened directly")
    }

    private fun showAlarmNotification(
        context: Context,
        alarmId: Int,
        soundId: String,
        customPath: String?,
        occurrenceKey: String,
        triggerAtMillis: Long
    ) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE)
                    as NotificationManager

        createNotificationChannel(manager)

        val openAppIntent = Intent(
            context,
            MainActivity::class.java
        ).apply {
            flags =
                Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP

            putExtra("nativeAlarmId", alarmId)
            putExtra("nativeSoundId", soundId)
            putExtra("nativeCustomSoundPath", customPath)
            putExtra("nativeOccurrenceKey", occurrenceKey)
            putExtra("nativeTriggerAtMillis", triggerAtMillis)
        }

        val pendingIntent = PendingIntent.getActivity(
            context,
            alarmId,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE
        )

        val notificationBuilder = NotificationCompat.Builder(
            context,
            CHANNEL_ID
        )
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("AttentioClock")
            .setContentText("Your alarm is ringing")
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setAutoCancel(false)
            .setDefaults(0)
            .setWhen(triggerAtMillis)
            .setShowWhen(true)

        // Always attach the full-screen intent. If Android 14+ special access
        // is missing, Android simply shows a normal heads-up notification.
        notificationBuilder.setFullScreenIntent(pendingIntent, true)

        val canUseFullScreen = if (Build.VERSION.SDK_INT >= 34) {
            manager.canUseFullScreenIntent()
        } else {
            true
        }

        manager.notify(
            NOTIFICATION_ID_BASE + alarmId,
            notificationBuilder.build()
        )

        Log.d(
            TAG,
            "Alarm notification posted for alarm $alarmId; " +
                    "fullScreenAllowed=$canUseFullScreen"
        )
    }

    private fun createNotificationChannel(
        manager: NotificationManager
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Full-screen notifications for ringing alarms"
                setSound(null, null)
                enableVibration(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }

            manager.createNotificationChannel(channel)
        }
    }
}
