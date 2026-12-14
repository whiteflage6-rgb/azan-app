package com.azan.app.azan_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder

class AdhanService : Service() {
    private var player: MediaPlayer? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == "STOP") {
            stopAll()
            return START_NOT_STICKY
        }

        val name = intent?.getStringExtra("name") ?: "الأذان"
        val isFajr = intent?.getBooleanExtra("fajr", false) ?: false

        val channelId = "adhan_service_v1"
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            val ch = NotificationChannel(channelId, "تشغيل الأذان", NotificationManager.IMPORTANCE_HIGH)
            ch.setSound(null, null)
            nm.createNotificationChannel(ch)
        }

        val flagsPi = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)

        val stopPi = PendingIntent.getService(
            this, 1,
            Intent(this, AdhanService::class.java).setAction("STOP"),
            flagsPi
        )

        val screenIntent = Intent(this, AdhanActivity::class.java)
            .putExtra("name", name)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val screenPi = PendingIntent.getActivity(this, 2, screenIntent, flagsPi)

        val builder = if (Build.VERSION.SDK_INT >= 26)
            Notification.Builder(this, channelId) else Notification.Builder(this)

        val notif = builder
            .setContentTitle(name)
            .setContentText("حان الآن موعد أذان $name")
            .setSmallIcon(applicationInfo.icon)
            .setOngoing(true)
            .setContentIntent(screenPi)
            .setFullScreenIntent(screenPi, true)
            .addAction(Notification.Action.Builder(null, "إيقاف الأذان", stopPi).build())
            .build()

        startForeground(77, notif)

        // فتح الشاشة مباشرة إن كان مسموحًا
        try { startActivity(screenIntent) } catch (_: Exception) {}

        player?.release()
        val resId = resources.getIdentifier(if (isFajr) "azan2" else "azan1", "raw", packageName)
        player = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            val afd = resources.openRawResourceFd(resId)
            setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            setOnCompletionListener { stopAll() }
            prepare()
            start()
        }
        return START_NOT_STICKY
    }

    private fun stopAll() {
        try { player?.stop() } catch (_: Exception) {}
        player?.release()
        player = null
        sendBroadcast(Intent("com.azan.app.ADHAN_DONE").setPackage(packageName))
        stopForeground(true)
        stopSelf()
    }

    override fun onDestroy() {
        player?.release()
        player = null
        super.onDestroy()
    }
}
