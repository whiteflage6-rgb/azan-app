package com.azan.app.azan_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.json.JSONArray

object AdhanScheduler {
    private const val PREFS = "adhan_prefs"
    private const val KEY = "alarms"
    const val ACTION = "com.azan.app.ADHAN_ALARM"

    private fun piFlags(): Int =
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    private fun alarmPi(ctx: Context, id: Int, name: String, fajr: Boolean): PendingIntent {
        val i = Intent(ctx, AdhanReceiver::class.java)
            .setAction(ACTION)
            .putExtra("name", name)
            .putExtra("fajr", fajr)
        return PendingIntent.getBroadcast(ctx, id, i, piFlags())
    }

    fun replaceAll(ctx: Context, newJson: String) {
        val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val old = sp.getString(KEY, null)
        if (old != null) cancelList(ctx, old)
        sp.edit().putString(KEY, newJson).apply()
        scheduleList(ctx, newJson)
    }

    fun rescheduleSaved(ctx: Context) {
        val sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val json = sp.getString(KEY, null) ?: return
        scheduleList(ctx, json)
    }

    private fun cancelList(ctx: Context, json: String) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            val arr = JSONArray(json)
            for (k in 0 until arr.length()) {
                val o = arr.getJSONObject(k)
                am.cancel(alarmPi(ctx, o.getInt("id"), o.getString("name"), o.getBoolean("fajr")))
            }
        } catch (_: Exception) {}
    }

    private fun scheduleList(ctx: Context, json: String) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        val openApp = PendingIntent.getActivity(
            ctx, 0,
            Intent(ctx, MainActivity::class.java),
            piFlags()
        )
        try {
            val arr = JSONArray(json)
            for (k in 0 until arr.length()) {
                val o = arr.getJSONObject(k)
                val time = o.getLong("time")
                if (time <= now) continue
                val pi = alarmPi(ctx, o.getInt("id"), o.getString("name"), o.getBoolean("fajr"))
                am.setAlarmClock(AlarmManager.AlarmClockInfo(time, openApp), pi)
            }
        } catch (_: Exception) {}
    }
}
