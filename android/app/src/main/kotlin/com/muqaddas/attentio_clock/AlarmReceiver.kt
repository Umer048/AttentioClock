
package com.muqaddas.attentio_clock

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

class AlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null) return

        val alarmId = intent.getIntExtra("alarmId", -1)
        val soundId =
            intent.getStringExtra("soundId") ?: "gentle_chimes"
        val customPath =
            intent.getStringExtra("customSoundPath")

        val serviceIntent =
            Intent(context, AlarmAudioService::class.java).apply {
                action = AlarmAudioService.ACTION_START
                putExtra("soundId", soundId)
                putExtra("customSoundPath", customPath)
            }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        } catch (error: Exception) {
            Log.e(
                "AttentioClock",
                "Could not start alarm audio service",
                error
            )
        }

        // Schedule the next occurrence for repeating alarms.
        if (alarmId != -1) {
            AlarmScheduler.scheduleNextRepeat(context, alarmId)
        }
    }
}
