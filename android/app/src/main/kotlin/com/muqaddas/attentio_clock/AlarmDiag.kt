package com.muqaddas.attentio_clock

import android.content.Context
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

// Small on-phone event log, so problems can be seen without a computer.
object AlarmDiag {

    private const val PREFS = "attentio_diag"
    private const val KEY = "log"
    private const val MAX_LINES = 40

    @Synchronized
    fun log(context: Context, message: String) {
        try {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val time = SimpleDateFormat("dd MMM HH:mm:ss", Locale.US).format(Date())
            val old = prefs.getString(KEY, "") ?: ""

            val lines = (old.split("\n").filter { it.isNotBlank() } +
                    "$time  $message").takeLast(MAX_LINES)

            prefs.edit().putString(KEY, lines.joinToString("\n")).commit()
        } catch (_: Exception) {
        }
    }

    fun read(context: Context): String {
        return try {
            val text = context
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY, "") ?: ""

            if (text.isBlank()) "(no events yet)" else text
        } catch (_: Exception) {
            "(could not read events)"
        }
    }
}
