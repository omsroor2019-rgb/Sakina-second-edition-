package com.abdulaziz.sakinah

import android.Manifest
import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.abdulaziz.sakinah/adhan"
    private val notificationPermissionRequestCode = 7812
    private var pendingNotificationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canScheduleExactAlarms" -> result.success(hasExactAlarmPermission())

                    "requestExactAlarmPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !hasExactAlarmPermission()) {
                            try {
                                val intent = Intent(
                                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                    Uri.parse("package:" + packageName)
                                )
                                startActivity(intent)
                                result.success(false)
                            } catch (error: Exception) {
                                result.error("EXACT_ALARM_SETTINGS_FAILED", error.message, null)
                            }
                        } else {
                            result.success(true)
                        }
                    }

                    "requestNotificationPermission" -> requestNotificationPermission(result)

                    "scheduleAdhan" -> {
                        val audioPath = call.argument<String>("audioPath")
                        val rawItems = call.argument<List<*>>("alarms") ?: emptyList<Any?>()
                        if (audioPath.isNullOrBlank()) {
                            result.error("MISSING_AUDIO", "مسار ملف الأذان غير متوفر.", null)
                        } else {
                            try {
                                val items = rawItems.mapNotNull { raw ->
                                    val map = raw as? Map<*, *> ?: return@mapNotNull null
                                    map.entries.associate { entry -> entry.key.toString() to entry.value }
                                }
                                val count = AdhanAlarmScheduler.schedule(this, audioPath, items)
                                result.success(count)
                            } catch (error: Exception) {
                                result.error("SCHEDULE_FAILED", error.message, null)
                            }
                        }
                    }

                    "cancelAdhan" -> {
                        try {
                            AdhanAlarmScheduler.cancel(this)
                            result.success(true)
                        } catch (error: Exception) {
                            result.error("CANCEL_FAILED", error.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun hasExactAlarmPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val manager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return manager.canScheduleExactAlarms()
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        if (pendingNotificationResult != null) {
            result.error("PERMISSION_REQUEST_IN_PROGRESS", "طلب إذن الإشعارات قيد التنفيذ.", null)
            return
        }
        pendingNotificationResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            notificationPermissionRequestCode
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == notificationPermissionRequestCode) {
            pendingNotificationResult?.success(
                grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
            )
            pendingNotificationResult = null
        }
    }
}
