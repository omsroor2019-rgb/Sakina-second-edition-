package com.abdulaziz.sakinah

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.io.File

class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val preferences = context.getSharedPreferences(
            AdhanAlarmScheduler.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        val audioPath = preferences.getString(AdhanAlarmScheduler.KEY_AUDIO_PATH, null)
        if (audioPath.isNullOrBlank() || !File(audioPath).isFile) return

        val serviceIntent = Intent(context, AdhanPlaybackService::class.java)
            .setAction(AdhanPlaybackService.ACTION_PLAY)
            .putExtra(AdhanPlaybackService.EXTRA_AUDIO_PATH, audioPath)
            .putExtra("prayer_label", intent?.getStringExtra("prayer_label") ?: "الصلاة")
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        } catch (_: Exception) {
            // Android may block background playback on heavily restricted devices.
        }
    }
}
