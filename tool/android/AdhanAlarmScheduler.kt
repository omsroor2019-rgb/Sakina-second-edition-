package com.abdulaziz.sakinah

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

object AdhanAlarmScheduler {
    const val PREFS_NAME = "sakinah_adhan_native"
    const val KEY_ALARMS = "scheduled_alarms"
    const val KEY_AUDIO_PATH = "audio_path"
    private const val ACTION_ADHAN_ALARM = "com.abdulaziz.sakinah.action.ADHAN_ALARM"

    fun schedule(
        context: Context,
        audioPath: String,
        items: List<Map<String, Any?>>
    ): Int {
        require(audioPath.isNotBlank()) { "مسار ملف الأذان فارغ." }
        val preferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        cancelPendingAlarms(context, preferences.getString(KEY_ALARMS, "[]"))

        val array = JSONArray()
        items.forEach { item ->
            val json = JSONObject()
            item.forEach { (key, value) -> json.put(key, value) }
            array.put(json)
        }

        preferences.edit()
            .putString(KEY_AUDIO_PATH, audioPath)
            .putString(KEY_ALARMS, array.toString())
            .apply()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !canScheduleExact(context)) {
            throw SecurityException("إذن المنبهات الدقيقة غير ممنوح.")
        }

        var scheduled = 0
        for (index in 0 until array.length()) {
            if (scheduleItem(context, array.getJSONObject(index), rebuildLocalTime = false)) {
                scheduled++
            }
        }
        return scheduled
    }

    fun cancel(context: Context) {
        val preferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        cancelPendingAlarms(context, preferences.getString(KEY_ALARMS, "[]"))
        preferences.edit().remove(KEY_ALARMS).remove(KEY_AUDIO_PATH).apply()
    }

    fun restore(context: Context) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !canScheduleExact(context)) {
                return
            }
            val preferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = preferences.getString(KEY_ALARMS, "[]") ?: "[]"
            cancelPendingAlarms(context, raw)
            val alarms = JSONArray(raw)
            for (index in 0 until alarms.length()) {
                scheduleItem(context, alarms.getJSONObject(index), rebuildLocalTime = true)
            }
        } catch (error: Exception) {
            Log.e("SakinahAdhan", "Unable to restore prayer alarms", error)
        }
    }

    private fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return manager.canScheduleExactAlarms()
    }

    private fun cancelPendingAlarms(context: Context, raw: String?) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            val alarms = JSONArray(raw ?: "[]")
            for (index in 0 until alarms.length()) {
                val id = alarms.getJSONObject(index).optInt("id", -1)
                if (id < 0) continue
                val intent = Intent(context, AdhanAlarmReceiver::class.java).setAction(ACTION_ADHAN_ALARM)
                val flags = PendingIntent.FLAG_NO_CREATE or immutableFlag()
                val pending = PendingIntent.getBroadcast(context, id, intent, flags)
                if (pending != null) {
                    alarmManager.cancel(pending)
                    pending.cancel()
                }
            }
        } catch (error: Exception) {
            Log.w("SakinahAdhan", "Unable to cancel previous alarms", error)
        }
    }

    private fun scheduleItem(
        context: Context,
        item: JSONObject,
        rebuildLocalTime: Boolean
    ): Boolean {
        val id = item.optInt("id", -1)
        if (id < 0) return false

        val triggerAt = if (rebuildLocalTime) {
            val calendar = Calendar.getInstance().apply {
                set(Calendar.YEAR, item.optInt("year"))
                set(Calendar.MONTH, item.optInt("month") - 1)
                set(Calendar.DAY_OF_MONTH, item.optInt("day"))
                set(Calendar.HOUR_OF_DAY, item.optInt("hour"))
                set(Calendar.MINUTE, item.optInt("minute"))
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            calendar.timeInMillis
        } else {
            item.optLong("atMillis", 0L)
        }

        if (triggerAt <= System.currentTimeMillis() + 1000L) return false

        val intent = Intent(context, AdhanAlarmReceiver::class.java)
            .setAction(ACTION_ADHAN_ALARM)
            .putExtra("alarm_id", id)
            .putExtra("prayer_label", item.optString("label", "الصلاة"))
        val pending = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag()
        )
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !manager.canScheduleExactAlarms()) {
            throw SecurityException("إذن المنبهات الدقيقة غير ممنوح.")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
        } else {
            manager.setExact(AlarmManager.RTC_WAKEUP, triggerAt, pending)
        }
        return true
    }

    private fun immutableFlag(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
    }
}
