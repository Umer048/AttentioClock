
package com.muqaddas.attentio_clock

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL =
            "com.muqaddas.attentio_clock/alarm"

        private const val PREFS =
            "attentio_pending_native_alarm"

        private const val PENDING_KEY =
            "pending_alarm"
    }

    private var alarmChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Save alarm information BEFORE Flutter starts.
        saveAlarmIntent(intent)

        super.onCreate(savedInstanceState)

        applyAlarmWindowFlags()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        // Save first so the event is not lost if Flutter is not ready.
        saveAlarmIntent(intent)

        val alarmData = extractAlarmData(intent)

        if (alarmData != null) {
            val channel = alarmChannel

            if (channel != null) {
                channel.invokeMethod("alarmTriggered", alarmData)

                // Flutter is already listening; remove the pending copy.
                clearPendingAlarm()
            }
        }

        applyAlarmWindowFlags()
    }

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(flutterEngine)

        alarmChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        )

        alarmChannel?.setMethodCallHandler { call, result ->

            when (call.method) {

                "getPendingAlarm" -> {
                    try {
                        val prefs = getSharedPreferences(
                            PREFS,
                            MODE_PRIVATE
                        )

                        val pendingAlarm =
                            prefs.getString(PENDING_KEY, null)

                        if (pendingAlarm == null) {
                            result.success(null)
                        } else {
                            val json = JSONObject(pendingAlarm)
                            val data = HashMap<String, Any?>()
                            val keys = json.keys()

                            while (keys.hasNext()) {
                                val key = keys.next()
                                val value = json.get(key)

                                data[key] =
                                    if (value == JSONObject.NULL) {
                                        null
                                    } else {
                                        value
                                    }
                            }

                            // Remove only after successfully reading it.
                            prefs.edit()
                                .remove(PENDING_KEY)
                                .commit()

                            result.success(data)
                        }

                    } catch (error: Exception) {
                        result.error(
                            "ALARM_DATA_ERROR",
                            error.message,
                            null
                        )
                    }
                }

                "scheduleAlarm" -> {
                    val alarmId =
                        call.argument<Int>("alarmId")

                    val hour =
                        call.argument<Int>("hour")

                    val minute =
                        call.argument<Int>("minute")

                    val repeatDays =
                        call.argument<List<Int>>("repeatDays")

                    val soundId =
                        call.argument<String>("soundId")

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
                            result.success(
                                AlarmScheduler.schedule(
                                    context = this,
                                    alarmId = alarmId,
                                    hour = hour,
                                    minute = minute,
                                    repeatDays = repeatDays,
                                    soundId = soundId,
                                    customSoundPath = customSoundPath
                                )
                            )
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
                    val alarmId =
                        call.argument<Int>("alarmId")

                    if (alarmId == null) {
                        result.error(
                            "INVALID_ARGUMENTS",
                            "Missing alarm ID",
                            null
                        )
                    } else {
                        result.success(
                            AlarmScheduler.cancel(this, alarmId)
                        )
                    }
                }

                "cancelAllAlarms" -> {
                    result.success(
                        AlarmScheduler.cancelAll(this)
                    )
                }

                "canScheduleExactAlarms" -> {
                    result.success(
                        canScheduleExactAlarms()
                    )
                }

                "requestExactAlarmPermission" -> {
                    try {
                        if (
                            Build.VERSION.SDK_INT >=
                            Build.VERSION_CODES.S &&
                            !canScheduleExactAlarms()
                        ) {
                            val settingsIntent = Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:$packageName")
                            )

                            startActivity(settingsIntent)
                        }

                        result.success(true)

                    } catch (error: Exception) {
                        result.error(
                            "EXACT_ALARM_PERMISSION_ERROR",
                            error.message,
                            null
                        )
                    }
                }

                "canPostNotifications" -> {
                    result.success(
                        canPostNotifications()
                    )
                }

                "openNotificationSettings" -> {
                    try {
                        val settingsIntent = Intent(
                            Settings.ACTION_APP_NOTIFICATION_SETTINGS
                        ).apply {
                            putExtra(
                                Settings.EXTRA_APP_PACKAGE,
                                packageName
                            )
                        }

                        startActivity(settingsIntent)
                        result.success(true)

                    } catch (error: Exception) {
                        result.error(
                            "NOTIFICATION_SETTINGS_ERROR",
                            error.message,
                            null
                        )
                    }
                }

                "canUseFullScreenIntent" -> {
                    result.success(
                        canUseFullScreenIntent()
                    )
                }

                "requestFullScreenIntentPermission" -> {
                    try {
                        if (
                            Build.VERSION.SDK_INT >= 34 &&
                            !canUseFullScreenIntent()
                        ) {
                            val settingsIntent = Intent(
                                Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                Uri.parse("package:$packageName")
                            )

                            startActivity(settingsIntent)
                        }

                        result.success(true)

                    } catch (error: Exception) {
                        result.error(
                            "FULL_SCREEN_PERMISSION_ERROR",
                            error.message,
                            null
                        )
                    }
                }

                "startAlarm" -> {
                    val soundId =
                        call.argument<String>("soundId")
                            ?: "gentle_chimes"

                    val customPath =
                        call.argument<String>("customSoundPath")

                    val serviceIntent =
                        Intent(
                            this,
                            AlarmAudioService::class.java
                        ).apply {
                            action = AlarmAudioService.ACTION_START

                            putExtra("soundId", soundId)
                            putExtra("customSoundPath", customPath)
                        }

                    try {
                        if (
                            Build.VERSION.SDK_INT >=
                            Build.VERSION_CODES.O
                        ) {
                            startForegroundService(serviceIntent)
                        } else {
                            startService(serviceIntent)
                        }

                        result.success(true)

                    } catch (error: Exception) {
                        result.error(
                            "AUDIO_START_FAILED",
                            error.message,
                            null
                        )
                    }
                }

                "muteAlarm" -> {
                    sendAudioAction(
                        AlarmAudioService.ACTION_MUTE,
                        result
                    )
                }

                "resumeAlarm" -> {
                    sendAudioAction(
                        AlarmAudioService.ACTION_RESUME,
                        result
                    )
                }

                "stopAlarm" -> {
                    sendAudioAction(
                        AlarmAudioService.ACTION_STOP,
                        result
                    )
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun canScheduleExactAlarms(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            return true
        }

        val alarmManager =
            getSystemService(ALARM_SERVICE) as AlarmManager

        return alarmManager.canScheduleExactAlarms()
    }

    private fun canPostNotifications(): Boolean {
        if (Build.VERSION.SDK_INT < 33) {
            return true
        }

        return checkSelfPermission(
            android.Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun canUseFullScreenIntent(): Boolean {
        if (Build.VERSION.SDK_INT < 34) {
            return true
        }

        val notificationManager =
            getSystemService(NOTIFICATION_SERVICE)
                    as NotificationManager

        return notificationManager.canUseFullScreenIntent()
    }

    private fun sendAudioAction(
        action: String,
        result: MethodChannel.Result
    ) {
        try {
            val serviceIntent =
                Intent(
                    this,
                    AlarmAudioService::class.java
                ).apply {
                    this.action = action
                }

            startService(serviceIntent)
            result.success(true)

        } catch (error: Exception) {
            result.error(
                "AUDIO_ACTION_FAILED",
                error.message,
                null
            )
        }
    }

    private fun saveAlarmIntent(intent: Intent?) {
        val data = extractAlarmData(intent) ?: return

        val saved = getSharedPreferences(
            PREFS,
            MODE_PRIVATE
        ).edit()
            .putString(
                PENDING_KEY,
                JSONObject(data).toString()
            )
            .commit()

        if (!saved) {
            android.util.Log.e(
                "AttentioClock",
                "Could not persist pending alarm data"
            )
        }
    }

    private fun clearPendingAlarm() {
        getSharedPreferences(
            PREFS,
            MODE_PRIVATE
        ).edit()
            .remove(PENDING_KEY)
            .commit()
    }

    private fun extractAlarmData(
        intent: Intent?
    ): HashMap<String, Any?>? {

        if (
            intent == null ||
            !intent.hasExtra("nativeAlarmId")
        ) {
            return null
        }

        val alarmId =
            intent.getIntExtra("nativeAlarmId", -1)

        val occurrenceKey =
            intent.getStringExtra("nativeOccurrenceKey") ?: ""

        if (
            alarmId !in 0..99999 ||
            occurrenceKey.isBlank()
        ) {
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
                    intent.getLongExtra(
                        "nativeTriggerAtMillis",
                        0L
                    )
        )
    }

    private fun applyAlarmWindowFlags() {
        if (
            Build.VERSION.SDK_INT >=
            Build.VERSION_CODES.O_MR1
        ) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)

        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }

        window.addFlags(
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        )
    }
}
