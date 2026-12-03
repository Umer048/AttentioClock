
package com.muqaddas.attentio_clock

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class AlarmBootReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "AttentioAlarmBoot"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null) return

        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON" -> {

                try {
                    Log.d(TAG, "Restoring scheduled alarms")
                    AlarmDiag.log(context, "Phone restarted or app updated: restoring alarms")

                    AlarmScheduler.scheduleAll(context)

                } catch (error: Exception) {
                    Log.e(TAG, "Alarm restoration failed", error)
                }
            }

            else -> {
                Log.d(TAG, "Ignoring action: ${intent.action}")
            }
        }
    }
}
