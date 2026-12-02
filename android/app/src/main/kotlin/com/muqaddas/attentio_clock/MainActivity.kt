
package com.muqaddas.attentio_clock

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "AttentioMainActivity"
        private const val CHANNEL = "com.muqaddas.attentio_clock/alarm"
        private const val PREFS = "attentio_pending_native_alarm"
        private const val PENDING_KEY = "pending_alarm"
        private const val ALARM_NOTIFICATION_BASE = 740000
    }

    private var alarmChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        Log.i(TAG, "onCreate: checking launch intent")

        saveAlarmIntent(intent)

        // Must be set BEFORE super.onCreate so the activity can appear
        // above the lock screen and wake the display immediately.
        applyAlarmWindowFlags()

        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)

        Log.i(TAG, "onNewIntent received")

        // Re-apply lock-screen flags for an already running activity.
        applyAlarmWindowFlags()

        // Persist alarm information even if Flutter is not ready.
        saveAlarmIntent(intent)

        val alarmData = extractAlarmData(intent)

        if (alarmData != null) {
            Log.i(TAG, "Alarm intent received: ${alarmData["alarmId"]}")

            if (alarmChannel != null) {
                Log.i(TAG, "Sending alarmTriggered to Flutter")
                alarmChannel?.invokeMethod("alarmTriggered", alarmData)
            } else {
                Log.w(TAG, "Flutter channel not ready; alarm remains pending")
            }
        } else {
            Log.w(TAG, "Intent did not contain valid native alarm data")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        Log.i(TAG, "Configuring alarm MethodChannel")

        alarmChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        )

        alarmChannel?.setMethodCallHandler { call, result ->

            when (call.method) {

                "getPendingAlarm" -> {
                    try {
                        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
                        val pending = prefs.getString(PENDING_KEY, null)

                        if (pending == null) {
                            Log.i(TAG, "getPendingAlarm: no pending alarm")
                            result.success(null)
                        } else {
                            val json = JSONObject(pending)

                            val data = hashMapOf<String, Any?>(
                                "alarmId" to json.optInt("alarmId", -1),
                                "soundId" to json.optString(
                                    "soundId",
                                    "gentle_chimes"
                                ),
                                "customSoundPath" to
                                        if (json.isNull("customSoundPath")) {
                                            null
                                        } else {
                                            json.optString("customSoundPath")
                                        },
                                "occurrenceKey" to
                                        json.optString("occurrenceKey", ""),
                                "triggerAtMillis" to
                                        json.optLong("triggerAtMillis", 0L)
                            )

                            Log.i(
                                TAG,
                                "getPendingAlarm: returning alarm ${data["alarmId"]}, occurrence ${data["occurrenceKey"]}"
                            )

                            // Do not remove pending data here.
                            // Flutter removes it after opening the ringing screen.
                            result.success(data)
                        }
                    } catch (error: Exception) {
                        Log.e(TAG, "getPendingAlarm failed", error)

                        result.error(
                            "ALARM_DATA_ERROR",
                            error.message,
                            null
                        )
                    }
                }

                "acknowledgeAlarm" -> {
                    val occurrenceKey =
                        call.argument<String>("occurrenceKey")

                    if (occurrenceKey.isNullOrBlank()) {
                        result.error(
                            "INVALID_ARGUMENT",
                            "Missing occurrence key",
                            null
                        )
                    } else {
                        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
                        val pending = prefs.getString(PENDING_KEY, null)

                        try {
                            if (pending != null) {
                                val json = JSONObject(pending)

                                // Only clear the exact alarm Flutter opened.
                                if (
                                    json.optString("occurrenceKey") ==
                                    occurrenceKey
                                ) {
                                    val alarmId = json.optInt("alarmId", -1)

                                    prefs.edit()
                                        .remove(PENDING_KEY)
                                        .commit()

                                    if (alarmId in 0..99999) {
                                        val manager =
                                            getSystemService(
                                                NOTIFICATION_SERVICE
                                            ) as NotificationManager

                                        manager.cancel(
                                            ALARM_NOTIFICATION_BASE + alarmId
                                        )
                                    }

                                    Log.i(
                                        TAG,
                                        "Alarm $alarmId acknowledged; ringing notification dismissed"
                                    )
                                } else {
                                    Log.w(
                                        TAG,
                                        "Acknowledgement occurrence did not match pending alarm"
                                    )
                                }
                            }

                            result.success(true)
                        } catch (error: Exception) {
                            Log.e(TAG, "acknowledgeAlarm failed", error)

                            result.error(
                                "ALARM_ACK_ERROR",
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
                    val repeatDays = call.argument<List<Int>>("repeatDays")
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
                            Log.e(TAG, "scheduleAlarm failed", error)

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
                        result.success(AlarmScheduler.cancel(this, alarmId))
                    }
                }

                "cancelAllAlarms" -> {
                    result.success(AlarmScheduler.cancelAll(this))
                }

                "canScheduleExactAlarms" -> {
                    result.success(canScheduleExactAlarms())
                }

                "requestExactAlarmPermission" -> {
                    try {
                        if (
                            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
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
                    result.success(canPostNotifications())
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

                "canDrawOverlays" -> {
                    result.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                                Settings.canDrawOverlays(this)
                    )
                }

                "requestOverlayPermission" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                            !Settings.canDrawOverlays(this)
                        ) {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName")
                                )
                            )
                        }
                        result.success(true)
                    } catch (error: Exception) {
                        result.error("OVERLAY_PERMISSION_ERROR", error.message, null)
                    }
                }

                "canUseFullScreenIntent" -> {
                    result.success(canUseFullScreenIntent())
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
                        call.argument<String>("soundId") ?: "gentle_chimes"

                    val customPath =
                        call.argument<String>("customSoundPath")

                    val serviceIntent =
                        Intent(this, AlarmAudioService::class.java).apply {
                            action = AlarmAudioService.ACTION_START
                            putExtra("soundId", soundId)
                            putExtra("customSoundPath", customPath)
                        }

                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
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
                    sendAudioAction(AlarmAudioService.ACTION_MUTE, result)
                }

                "resumeAlarm" -> {
                    sendAudioAction(AlarmAudioService.ACTION_RESUME, result)
                }

                "stopAlarm" -> {
                    sendAudioAction(AlarmAudioService.ACTION_STOP, result)
                }

                else -> result.notImplemented()
            }
        }

        Log.i(TAG, "Alarm MethodChannel configured successfully")
    }

    private fun canScheduleExactAlarms(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true

        val alarmManager = getSystemService(ALARM_SERVICE) as AlarmManager
        return alarmManager.canScheduleExactAlarms()
    }

    private fun canPostNotifications(): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true

        return checkSelfPermission(
            android.Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun canUseFullScreenIntent(): Boolean {
        if (Build.VERSION.SDK_INT < 34) return true

        val manager =
            getSystemService(NOTIFICATION_SERVICE) as NotificationManager

        return manager.canUseFullScreenIntent()
    }

    private fun sendAudioAction(
        action: String,
        result: MethodChannel.Result
    ) {
        try {
            val serviceIntent =
                Intent(this, AlarmAudioService::class.java).apply {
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

        val saved = getSharedPreferences(PREFS, MODE_PRIVATE)
            .edit()
            .putString(PENDING_KEY, JSONObject(data).toString())
            .commit()

        Log.i(
            TAG,
            "saveAlarmIntent: alarm ${data["alarmId"]}, saved=$saved"
        )
    }

    private fun extractAlarmData(
        intent: Intent?
    ): HashMap<String, Any?>? {
        if (intent == null || !intent.hasExtra("nativeAlarmId")) {
            return null
        }

        val alarmId = intent.getIntExtra("nativeAlarmId", -1)

        val occurrenceKey =
            intent.getStringExtra("nativeOccurrenceKey") ?: ""

        if (alarmId !in 0..99999 || occurrenceKey.isBlank()) {
            Log.w(TAG, "Invalid alarm ID or occurrence key in intent")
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
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }

        window.addFlags(
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        )
    }
}
