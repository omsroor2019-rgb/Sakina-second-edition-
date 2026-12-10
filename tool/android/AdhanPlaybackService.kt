package com.abdulaziz.sakinah

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import java.io.File

class AdhanPlaybackService : Service() {
    private var mediaPlayer: MediaPlayer? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopAudio()
            stopForeground(true)
            stopSelf(startId)
            return START_NOT_STICKY
        }

        val path = intent?.getStringExtra(EXTRA_AUDIO_PATH)
        val label = intent?.getStringExtra("prayer_label") ?: "الصلاة"
        if (path.isNullOrBlank() || !File(path).isFile) {
            stopSelf(startId)
            return START_NOT_STICKY
        }

        stopAudio()
        createNotificationChannel()
        val notification = buildNotification(label)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        try {
            val player = MediaPlayer()
            mediaPlayer = player
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            player.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            player.setDataSource(path)
            player.setOnPreparedListener { prepared ->
                prepared.start()
            }
            player.setOnCompletionListener {
                stopAudio()
                stopForeground(true)
                stopSelf(startId)
            }
            player.setOnErrorListener { _, _, _ ->
                stopAudio()
                stopForeground(true)
                stopSelf(startId)
                true
            }
            player.prepareAsync()
        } catch (_: Exception) {
            stopAudio()
            stopForeground(true)
            stopSelf(startId)
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        stopAudio()
        super.onDestroy()
    }

    private fun stopAudio() {
        val current = mediaPlayer
        mediaPlayer = null
        if (current != null) {
            try {
                if (current.isPlaying) current.stop()
            } catch (_: Exception) {
            }
            try {
                current.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "أذان سكينة",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "إشعار يظهر أثناء تشغيل الأذان الكامل"
            setSound(null, null)
            enableVibration(false)
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun buildNotification(label: String): Notification {
        val stopIntent = Intent(this, AdhanPlaybackService::class.java).setAction(ACTION_STOP)
        val stopPending = PendingIntent.getService(
            this,
            7913,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag()
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }
        builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("حان وقت " + label)
            .setContentText("يجري الآن تشغيل الأذان الكامل")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(android.R.drawable.ic_media_pause, "إيقاف الأذان", stopPending)
        return builder.build()
    }

    private fun immutableFlag(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
    }

    companion object {
        const val ACTION_PLAY = "com.abdulaziz.sakinah.action.PLAY_ADHAN"
        const val ACTION_STOP = "com.abdulaziz.sakinah.action.STOP_ADHAN"
        const val EXTRA_AUDIO_PATH = "audio_path"
        private const val CHANNEL_ID = "sakinah_adhan_playback"
        private const val NOTIFICATION_ID = 7912
    }
}
