package com.example.metronome

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat

class MetronomeForegroundService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null
    private val channelId = "metronome_channel"
    private val notificationId = 1

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        acquireWakeLock()
    }


    override fun onBind(intent: Intent?): IBinder? {
        return null
    }

    override fun onDestroy() {
        releaseWakeLock()
        super.onDestroy()
    }

  private fun createNotificationChannel() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      val channel = NotificationChannel(
        channelId,
        "Metronome Service",
        NotificationManager.IMPORTANCE_LOW
      ).apply {
        description = "Keeps metronome audio active"
        setShowBadge(false)
      }

      val notificationManager = getSystemService(NotificationManager::class.java)
      notificationManager.createNotificationChannel(channel)
    }
  }

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    try {
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        // Android 12+ (API 31+) requiere foregroundServiceType
        startForeground(
          notificationId,
          createNotification(),
          android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
        )
      } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        // Android 8.0+ (API 26-30) requiere startForeground
        startForeground(notificationId, createNotification())
      } else {
        // Android 7.1 y anteriores
        startForeground(notificationId, createNotification())
      }
    } catch (e: Exception) {
      // Si falla, intentar sin tipo específico (compatibilidad)
      try {
        startForeground(notificationId, createNotification())
      } catch (e2: Exception) {
        // Si aún falla, continuar sin foreground (no crítico)
      }
    }
    return START_STICKY
  }

    private fun createNotification(): Notification {
        val intent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            intent,
            PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, channelId)
            .setContentTitle("Metrónomo Activo")
            .setContentText("Reproduciendo metrónomo sincronizado")
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private fun acquireWakeLock() {
        val powerManager = getSystemService(POWER_SERVICE) as PowerManager
        wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Metronome::WakeLock"
        )
        wakeLock?.acquire(10 * 60 * 1000L /*10 minutes*/)
    }

    private fun releaseWakeLock() {
        wakeLock?.let {
            if (it.isHeld) {
                it.release()
            }
        }
        wakeLock = null
    }
}

