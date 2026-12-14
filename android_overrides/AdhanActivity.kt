package com.azan.app.azan_app

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

class AdhanActivity : Activity() {

    private val doneReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            finish()
        }
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            km.requestDismissKeyguard(this, null)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        window.addFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN)

        val name = intent?.getStringExtra("name") ?: "الأذان"
        val match = ViewGroup.LayoutParams.MATCH_PARENT
        val wrap = ViewGroup.LayoutParams.WRAP_CONTENT

        fun spacer(w: Float): View {
            val v = View(this)
            v.layoutParams = LinearLayout.LayoutParams(match, 0, w)
            return v
        }

        val frame = FrameLayout(this)
        frame.setBackgroundColor(Color.parseColor("#14501F"))

        val bg = ImageView(this)
        bg.scaleType = ImageView.ScaleType.CENTER_CROP
        val bgId = resources.getIdentifier("adhan_bg", "drawable", packageName)
        if (bgId != 0) bg.setImageResource(bgId)
        frame.addView(bg, FrameLayout.LayoutParams(match, match))

        val column = LinearLayout(this)
        column.orientation = LinearLayout.VERTICAL
        column.gravity = Gravity.CENTER_HORIZONTAL

        val title = TextView(this)
        title.text = "حان الآن موعد أذان"
        title.setTextColor(Color.parseColor("#FFD66B"))
        title.textSize = 20f
        title.gravity = Gravity.CENTER
        title.setShadowLayer(8f, 0f, 2f, Color.BLACK)

        val prayer = TextView(this)
        prayer.text = name
        prayer.setTextColor(Color.WHITE)
        prayer.textSize = 48f
        prayer.setTypeface(prayer.typeface, Typeface.BOLD)
        prayer.gravity = Gravity.CENTER
        prayer.setShadowLayer(10f, 0f, 3f, Color.BLACK)

        val stop = Button(this)
        stop.text = "إيقاف الأذان"
        stop.textSize = 14f
        stop.isAllCaps = false
        stop.setTextColor(Color.parseColor("#14501F"))
        val shape = GradientDrawable()
        shape.setColor(Color.parseColor("#FFD66B"))
        shape.cornerRadius = dp(20).toFloat()
        stop.background = shape
        stop.alpha = 0.5f
        stop.minWidth = 0
        stop.minHeight = 0
        stop.minimumWidth = 0
        stop.minimumHeight = 0
        stop.setPadding(dp(22), dp(8), dp(22), dp(8))
        stop.setOnClickListener {
            startService(
                Intent(this@AdhanActivity, AdhanService::class.java).setAction("STOP")
            )
            finish()
        }

        column.addView(spacer(0.54f))
        column.addView(title, LinearLayout.LayoutParams(wrap, wrap))
        column.addView(prayer, LinearLayout.LayoutParams(wrap, wrap))
        column.addView(spacer(0.32f))
        column.addView(stop, LinearLayout.LayoutParams(wrap, wrap))
        column.addView(spacer(0.06f))

        frame.addView(column, FrameLayout.LayoutParams(match, match))
        setContentView(frame)

        val filter = IntentFilter("com.azan.app.ADHAN_DONE")
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(doneReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(doneReceiver, filter)
        }
    }

    override fun onDestroy() {
        try { unregisterReceiver(doneReceiver) } catch (_: Exception) {}
        super.onDestroy()
    }
}
