package com.azan.app.azan_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            AdhanScheduler.ACTION -> {
                val svc = Intent(context, AdhanService::class.java)
                    .putExtra("name", intent.getStringExtra("name") ?: "الأذان")
                    .putExtra("fajr", intent.getBooleanExtra("fajr", false))
                if (Build.VERSION.SDK_INT >= 26) {
                    context.startForegroundService(svc)
                } else {
                    context.startService(svc)
                }
            }
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON" -> {
                AdhanScheduler.rescheduleSaved(context)
            }
        }
    }
}
