
package com.muqaddas.attentio_clock

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.muqaddas.attentio_clock/alarm"
        private const val PREFS = "attentio_pending_native_alarm"
        private const val PENDING_KEY = "pending_alarm"
    }

    private var alarmChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        applyAlarmWindowFlags()
        super.onCreate(savedInstanceState)
        saveAlarmIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        saveAlarmIntent(intent)

        val alarmData = extractAlarmData(intent)
        if (alarmData != null) {
            alarmChannel?.invokeMethod("alarmTriggered", alarmData)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        alarmChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        )

        alarmChannel?.setMethodCallHandler { call, result ->

            when (call.method) {

                "getPendingAlarm" -> {
                    val prefs = getSharedPreferences(
                        PREFS,
                        MODE_PRIVATE
                    )

                    val pendingAlarm =
                        prefs.getString(PENDING_KEY, null)

                    if (pendingAlarm == null) {
                        result.success(null)
                    } else {
                        try {
                            val json = org.json.JSONObject(pendingAlarm)
                            val data = HashMap<String, Any?>()

                            val keys = json.keys()
                            while (keys.hasNext()) {
                                val key = keys.next()
                                data[key] = json.get(key)
                            }

                            prefs.edit()
                                .remove(PENDING_KEY)
                                .apply()

                            result.success(data)
                        } catch (error: Exception) {
                            result.error(
                                "ALARM_DATA_ERROR",
                                error.message,
                                null
                            )
                        }
                    }
                }

                "scheduleAlarm" -> {
                    val alarmId = call.argument<Int>("alarmId")
                    val hour = call.argument<Int>("hour")
                    val minute = call.argument<Int>("minute")
                    val repeatDays =
                        call.argument<List<Int>>("repeatDays")
                    val soundId = call.argument<String>("soundId")
                    val customSoundPath =
                        call.argument<String>("customSoundPath")

                    if (
                        alarmId == null ||
                        hour == null ||
                        minute == null ||
                        repeatDays == null ||
                        soundId == null
                    ) {
                        result.error(
                            "INVALID_ARGUMENTS",
                            "Missing alarm scheduling information",
                            null
                        )
                    } else {
                        try {
                            AlarmScheduler.schedule(
                                context = this,
                                alarmId = alarmId,
                                hour = hour,
                                minute = minute,
                                repeatDays = repeatDays,
                                soundId = soundId,
                                customSoundPath = customSoundPath
                            )
                            result.success(true)
                        } catch (error: Exception) {
                            result.error(
                                "SCHEDULE_FAILED",
                                error.message,
                                null
                            )
                        }
                    }
                }

                "cancelAlarm" -> {
                    val alarmId = call.argument<Int>("alarmId")

                    if (alarmId == null) {
                        result.error(
                            "INVALID_ARGUMENTS",
                            "Missing alarm ID",
                            null
                        )
                    } else {
                        AlarmScheduler.cancel(this, alarmId)
                        result.success(true)
                    }
                }

                "cancelAllAlarms" -> {
                    AlarmScheduler.cancelAll(this)
                    result.success(true)
                }

                "startAlarm" -> {
                    val soundId =
                        call.argument<String>("soundId")
                            ?: "gentle_chimes"

                    val customPath =
                        call.argument<String>("customSoundPath")

                    val serviceIntent =
                        Intent(this, AlarmAudioService::class.java).apply {
                            action = AlarmAudioService.ACTION_START
                            putExtra("soundId", soundId)
                            putExtra("customSoundPath", customPath)
                        }

                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(serviceIntent)
                    } else {
                        startService(serviceIntent)
                    }

                    result.success(true)
                }

                "muteAlarm" -> {
                    sendAudioAction(AlarmAudioService.ACTION_MUTE)
                    result.success(true)
                }

                "resumeAlarm" -> {
                    sendAudioAction(AlarmAudioService.ACTION_RESUME)
                    result.success(true)
                }

                "stopAlarm" -> {
                    sendAudioAction(AlarmAudioService.ACTION_STOP)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun sendAudioAction(action: String) {
        val serviceIntent =
            Intent(this, AlarmAudioService::class.java).apply {
                this.action = action
            }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(serviceIntent)
        } else {
            startService(serviceIntent)
        }
    }

    private fun saveAlarmIntent(intent: Intent?) {
        val data = extractAlarmData(intent) ?: return

        val json = org.json.JSONObject(data).toString()

        getSharedPreferences(PREFS, MODE_PRIVATE)
            .edit()
            .putString(PENDING_KEY, json)
            .apply()
    }

    private fun extractAlarmData(
        intent: Intent?
    ): HashMap<String, Any?>? {
        if (intent == null) return null

        if (!intent.hasExtra("nativeAlarmId")) return null

        val alarmId = intent.getIntExtra("nativeAlarmId", -1)
        val occurrenceKey =
            intent.getStringExtra("nativeOccurrenceKey") ?: ""

        if (alarmId !in 0..99999 || occurrenceKey.isBlank()) {
            return null
        }

        return hashMapOf(
            "alarmId" to alarmId,
            "soundId" to (
                    intent.getStringExtra("nativeSoundId")
                        ?: "gentle_chimes"
                    ),
            "customSoundPath" to
                    intent.getStringExtra("nativeCustomSoundPath"),
            "occurrenceKey" to occurrenceKey,
            "triggerAtMillis" to
                    intent.getLongExtra("nativeTriggerAtMillis", 0L)
        )
    }

    private fun applyAlarmWindowFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
    }
}
