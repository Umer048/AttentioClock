
package com.muqaddas.attentio_clock

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName =
        "com.muqaddas.attentio_clock/alarm"

    override fun onCreate(savedInstanceState: Bundle?) {
        applyLockScreenFlags()
        super.onCreate(savedInstanceState)
    }

    override fun onResume() {
        super.onResume()
        applyLockScreenFlags()
    }

    private fun applyLockScreenFlags() {
        window.addFlags(
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
        )

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
    }

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->

            try {
                when (call.method) {

                    "scheduleAlarm" -> {
                        val id = call.argument<Int>("id")
                        val hour = call.argument<Int>("hour")
                        val minute = call.argument<Int>("minute")

                        if (id == null || hour == null || minute == null) {
                            result.error(
                                "INVALID_ARGUMENTS",
                                "Alarm ID, hour and minute are required.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        val days =
                            call.argument<List<Int>>("repeatDays")
                                ?: emptyList()

                        val soundId =
                            call.argument<String>("soundId")
                                ?: "gentle_chimes"

                        val customPath =
                            call.argument<String>("customSoundPath")

                        AlarmScheduler.schedule(
                            this,
                            id,
                            hour,
                            minute,
                            days,
                            soundId,
                            customPath
                        )

                        result.success(true)
                    }

                    "cancelAlarm" -> {
                        val id = call.argument<Int>("id")

                        if (id == null) {
                            result.error(
                                "INVALID_ARGUMENTS",
                                "Alarm ID is required.",
                                null
                            )
                            return@setMethodCallHandler
                        }

                        AlarmScheduler.cancel(this, id)
                        result.success(true)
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
            } catch (error: Exception) {
                result.error(
                    "ALARM_ERROR",
                    error.message ?: "An alarm operation failed.",
                    null
                )
            }
        }
    }

    private fun sendAudioAction(action: String) {
        val serviceIntent =
            Intent(this, AlarmAudioService::class.java).apply {
                this.action = action
            }

        startService(serviceIntent)
    }
}
