
package com.muqaddas.attentio_clock

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

object AlarmScheduler {

    private const val TAG = "AttentioAlarmScheduler"
    private const val PREFS = "attentio_native_alarms"
    private const val KEY_ALARMS = "alarms"

    fun schedule(
        context: Context,
        alarmId: Int,
        hour: Int,
        minute: Int,
        repeatDays: List<Int>,
        soundId: String,
        customSoundPath: String?
    ): Boolean {
        if (alarmId !in 0..99999 ||
            hour !in 0..23 ||
            minute !in 0..59
        ) {
            Log.e(TAG, "Invalid alarm details")
            return false
        }

        if (repeatDays.any { it !in 1..7 }) {
            Log.e(TAG, "Invalid repeat days")
            return false
        }

        if (!canScheduleExactAlarms(context)) {
            Log.e(TAG, "Exact alarm permission unavailable")
            return false
        }

        return try {
            cancelPendingIntent(context, alarmId)

            val normalizedDays = repeatDays.distinct().sorted()

            val alarmData = JSONObject().apply {
                put("alarmId", alarmId)
                put("hour", hour)
                put("minute", minute)
                put("repeatDays", JSONArray(normalizedDays))
                put("soundId", soundId)
                put("customSoundPath", customSoundPath ?: JSONObject.NULL)
            }

            val prefs = context.getSharedPreferences(
                PREFS,
                Context.MODE_PRIVATE
            )

            val allAlarms = readAlarms(prefs)
            allAlarms.put(alarmId.toString(), alarmData)

            prefs.edit()
                .putString(KEY_ALARMS, allAlarms.toString())
                .apply()

            scheduleNext(context, alarmData)
            true
        } catch (error: Exception) {
            Log.e(TAG, "Could not schedule alarm $alarmId", error)
            false
        }
    }

    fun cancel(context: Context, alarmId: Int): Boolean {
        return try {
            cancelPendingIntent(context, alarmId)

            val prefs = context.getSharedPreferences(
                PREFS,
                Context.MODE_PRIVATE
            )

            val allAlarms = readAlarms(prefs)
            allAlarms.remove(alarmId.toString())

            prefs.edit()
                .putString(KEY_ALARMS, allAlarms.toString())
                .apply()

            true
        } catch (error: Exception) {
            Log.e(TAG, "Could not cancel alarm $alarmId", error)
            false
        }
    }

    fun cancelAll(context: Context): Boolean {
        return try {
            val prefs = context.getSharedPreferences(
                PREFS,
                Context.MODE_PRIVATE
            )

            val allAlarms = readAlarms(prefs)
            val ids = allAlarms.keys()

            while (ids.hasNext()) {
                val id = ids.next().toIntOrNull() ?: continue
                cancelPendingIntent(context, id)
            }

            prefs.edit()
                .remove(KEY_ALARMS)
                .apply()

            true
        } catch (error: Exception) {
            Log.e(TAG, "Could not cancel all alarms", error)
            false
        }
    }

    fun scheduleAll(context: Context) {
        if (!canScheduleExactAlarms(context)) {
            Log.w(TAG, "Exact alarm permission unavailable during restore")
            return
        }

        try {
            val prefs = context.getSharedPreferences(
                PREFS,
                Context.MODE_PRIVATE
            )

            val allAlarms = readAlarms(prefs)
            val ids = allAlarms.keys()

            while (ids.hasNext()) {
                val id = ids.next()
                val alarmData = allAlarms.optJSONObject(id) ?: continue

                try {
                    scheduleNext(context, alarmData)
                } catch (error: Exception) {
                    Log.e(TAG, "Could not restore alarm $id", error)
                }
            }
        } catch (error: Exception) {
            Log.e(TAG, "Could not restore alarms", error)
        }
    }

    fun scheduleNextRepeat(context: Context, alarmId: Int) {
        try {
            val prefs = context.getSharedPreferences(
                PREFS,
                Context.MODE_PRIVATE
            )

            val allAlarms = readAlarms(prefs)
            val alarmData = allAlarms.optJSONObject(
                alarmId.toString()
            ) ?: return

            val repeatDays = alarmData.optJSONArray("repeatDays")
                ?: JSONArray()

            if (repeatDays.length() == 0) {
                allAlarms.remove(alarmId.toString())

                prefs.edit()
                    .putString(KEY_ALARMS, allAlarms.toString())
                    .apply()

                return
            }

            scheduleNext(context, alarmData)
        } catch (error: Exception) {
            Log.e(TAG, "Could not schedule next repeat for $alarmId", error)
        }
    }

    private fun scheduleNext(
        context: Context,
        alarmData: JSONObject
    ) {
        val alarmId = alarmData.getInt("alarmId")
        val hour = alarmData.getInt("hour")
        val minute = alarmData.getInt("minute")

        val repeatDaysJson = alarmData.optJSONArray("repeatDays")
            ?: JSONArray()

        val repeatDays = mutableListOf<Int>()

        for (i in 0 until repeatDaysJson.length()) {
            repeatDays.add(repeatDaysJson.getInt(i))
        }

        val nextTime = findNextTime(
            hour,
            minute,
            repeatDays
        ) ?: return

        val occurrenceKey = String.format(
            Locale.US,
            "%04d-%02d-%02d",
            nextTime.get(Calendar.YEAR),
            nextTime.get(Calendar.MONTH) + 1,
            nextTime.get(Calendar.DAY_OF_MONTH)
        )

        val triggerAtMillis = nextTime.timeInMillis

        val intent = Intent(
            context,
            AlarmReceiver::class.java
        ).apply {
            putExtra("alarmId", alarmId)
            putExtra(
                "soundId",
                alarmData.optString("soundId", "gentle_chimes")
            )

            val customPath = alarmData.opt("customSoundPath")
            if (customPath != null && customPath != JSONObject.NULL) {
                putExtra("customSoundPath", customPath.toString())
            }

            putExtra("occurrenceKey", occurrenceKey)
            putExtra("triggerAtMillis", triggerAtMillis)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            alarmId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE
        )

        val alarmManager = context.getSystemService(
            Context.ALARM_SERVICE
        ) as AlarmManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            alarmManager.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent
            )
        } else {
            alarmManager.setExact(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent
            )
        }

        Log.d(
            TAG,
            "Alarm $alarmId scheduled for $occurrenceKey at $triggerAtMillis"
        )
    }

    private fun findNextTime(
        hour: Int,
        minute: Int,
        repeatDays: List<Int>
    ): Calendar? {
        val now = Calendar.getInstance()

        if (repeatDays.isEmpty()) {
            return Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)

                if (timeInMillis <= now.timeInMillis) {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
            }
        }

        val validDays = repeatDays.toSet()

        for (offset in 0..7) {
            val candidate = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }

            val androidDay = candidate.get(Calendar.DAY_OF_WEEK)

            // Flutter: Monday=0 ... Sunday=6
            // Native:  Monday=1 ... Sunday=7
            val nativeDay = when (androidDay) {
                Calendar.SUNDAY -> 7
                else -> androidDay - 1
            }

            if (nativeDay in validDays &&
                candidate.timeInMillis > now.timeInMillis
            ) {
                return candidate
            }
        }

        return null
    }

    private fun cancelPendingIntent(
        context: Context,
        alarmId: Int
    ) {
        val intent = Intent(
            context,
            AlarmReceiver::class.java
        )

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            alarmId,
            intent,
            PendingIntent.FLAG_NO_CREATE or
                    PendingIntent.FLAG_IMMUTABLE
        )

        if (pendingIntent != null) {
            val alarmManager = context.getSystemService(
                Context.ALARM_SERVICE
            ) as AlarmManager

            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
    }

    private fun canScheduleExactAlarms(
        context: Context
    ): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            return true
        }

        val alarmManager = context.getSystemService(
            Context.ALARM_SERVICE
        ) as AlarmManager

        return alarmManager.canScheduleExactAlarms()
    }

    private fun readAlarms(
        prefs: android.content.SharedPreferences
    ): JSONObject {
        return try {
            JSONObject(
                prefs.getString(KEY_ALARMS, "{}") ?: "{}"
            )
        } catch (error: Exception) {
            Log.e(TAG, "Could not read saved alarms", error)
            JSONObject()
        }
    }
}
