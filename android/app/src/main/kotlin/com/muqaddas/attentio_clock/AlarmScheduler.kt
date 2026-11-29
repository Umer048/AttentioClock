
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

object AlarmScheduler {

    private const val PREFS = "attentio_native_alarms"

    fun schedule(
        context: Context,
        alarmId: Int,
        hour: Int,
        minute: Int,
        repeatDays: List<Int>,
        soundId: String,
        customSoundPath: String?
    ) {
        require(alarmId in 0..99999) { "Invalid alarm ID" }
        require(hour in 0..23) { "Invalid alarm hour" }
        require(minute in 0..59) { "Invalid alarm minute" }
        require(repeatDays.all { it in 1..7 }) {
            "Repeat days must be Monday=1 through Sunday=7"
        }

        val data = JSONObject().apply {
            put("alarmId", alarmId)
            put("hour", hour)
            put("minute", minute)
            put("repeatDays", JSONArray(repeatDays.distinct().sorted()))
            put("soundId", soundId)
            put("customSoundPath", customSoundPath ?: "")
        }

        // Schedule first. Save only if Android accepts the alarm.
        scheduleNext(context, data)

        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(alarmId.toString(), data.toString())
            .apply()
    }

    fun cancel(context: Context, alarmId: Int) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        val manager =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        val intent = Intent(context, AlarmReceiver::class.java)

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            alarmId,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )

        if (pendingIntent != null) {
            manager.cancel(pendingIntent)
            pendingIntent.cancel()
        }

        prefs.edit().remove(alarmId.toString()).apply()
    }

    fun cancelAll(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        val alarmIds = prefs.all.keys.mapNotNull { it.toIntOrNull() }

        alarmIds.forEach { alarmId ->
            cancel(context, alarmId)
        }
    }

    fun scheduleAll(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        for ((key, value) in prefs.all) {
            if (value !is String) continue

            try {
                val data = JSONObject(value)
                scheduleNext(context, data)
            } catch (error: Exception) {
                Log.e(
                    "AttentioClock",
                    "Could not restore alarm $key",
                    error
                )
            }
        }
    }

    fun scheduleNextRepeat(context: Context, alarmId: Int) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val saved = prefs.getString(alarmId.toString(), null) ?: return

        try {
            val data = JSONObject(saved)
            val days = data.getJSONArray("repeatDays")

            if (days.length() == 0) {
                prefs.edit().remove(alarmId.toString()).apply()
                return
            }

            scheduleNext(context, data)
        } catch (error: Exception) {
            Log.e(
                "AttentioClock",
                "Repeat scheduling failed",
                error
            )
        }
    }

    private fun scheduleNext(context: Context, data: JSONObject) {
        val alarmId = data.getInt("alarmId")
        require(alarmId in 0..99999) { "Invalid alarm ID" }

        val hour = data.getInt("hour")
        val minute = data.getInt("minute")
        val days = data.getJSONArray("repeatDays")

        val triggerAt = findNextTime(hour, minute, days)

        val intent = Intent(context, AlarmReceiver::class.java).apply {
            putExtra("alarmId", alarmId)
            putExtra(
                "soundId",
                data.optString("soundId", "gentle_chimes")
            )
            putExtra(
                "customSoundPath",
                data.optString("customSoundPath", "")
            )
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            alarmId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE
        )

        val manager =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        if (
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            !manager.canScheduleExactAlarms()
        ) {
            throw SecurityException(
                "Exact alarm permission is not granted."
            )
        }

        manager.setExactAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            triggerAt,
            pendingIntent
        )
    }

    private fun findNextTime(
        hour: Int,
        minute: Int,
        repeatDays: JSONArray
    ): Long {
        require(hour in 0..23) { "Invalid alarm hour" }
        require(minute in 0..59) { "Invalid alarm minute" }

        val now = Calendar.getInstance()

        if (repeatDays.length() == 0) {
            val target = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }

            if (!target.after(now)) {
                target.add(Calendar.DAY_OF_YEAR, 1)
            }

            return target.timeInMillis
        }

        val selectedDays = mutableSetOf<Int>()

        for (i in 0 until repeatDays.length()) {
            val day = repeatDays.optInt(i)

            if (day in 1..7) {
                // Monday=1 ... Sunday=7
                // Android Calendar: Sunday=1 ... Saturday=7
                selectedDays.add(if (day == 7) 1 else day + 1)
            }
        }

        require(selectedDays.isNotEmpty()) {
            "No valid repeat day selected"
        }

        for (offset in 0..7) {
            val target = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }

            if (
                target.get(Calendar.DAY_OF_WEEK) in selectedDays &&
                target.after(now)
            ) {
                return target.timeInMillis
            }
        }

        throw IllegalArgumentException("Could not find next alarm time")
    }
}
