
package com.muqaddas.attentio_clock

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat

class AlarmReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "AttentioClock"
        private const val CHANNEL_ID = "attentio_alarm_ringing_v1"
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

        // Show a high-priority alarm notification carrying
        // the exact scheduled occurrence information.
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

        // Start native looping alarm audio.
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
        } catch (error: Exception) {
            Log.e(TAG, "Could not start alarm audio service", error)
        }

        // Schedule the next occurrence for repeating alarms.
        try {
            AlarmScheduler.scheduleNextRepeat(context, alarmId)
        } catch (error: Exception) {
            Log.e(TAG, "Could not schedule next alarm occurrence", error)
        }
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

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Full-screen notifications for ringing alarms"
                setSound(null, null)
                enableVibration(true)
                lockscreenVisibility =
                    android.app.Notification.VISIBILITY_PUBLIC
            }

            manager.createNotificationChannel(channel)
        }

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

        val notification = NotificationCompat.Builder(
            context,
            CHANNEL_ID
        )
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("AttentioClock")
            .setContentText("Your alarm is ringing")
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setFullScreenIntent(pendingIntent, true)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setAutoCancel(false)
            .setSilent(true)
            .build()

        manager.notify(
            NOTIFICATION_ID_BASE + alarmId,
            notification
        )
    }
}
