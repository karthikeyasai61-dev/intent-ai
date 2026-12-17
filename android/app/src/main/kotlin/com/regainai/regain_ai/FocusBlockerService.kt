package com.regainai.regain_ai

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import java.util.Calendar

/**
 * Foreground service that checks the current foreground package name via UsageStatsManager
 * and renders a full-screen overlay shield over user-selected distracting apps when:
 * 1) A Focus session is active, OR
 * 2) The app's daily usage has reached the user-configured limit.
 *
 * Privacy: Reads only package foreground events and aggregate daily usage durations.
 * Never collects or stores any content from other apps.
 */
class FocusBlockerService : Service() {

    companion object {
        const val PREFS_NAME = "regain_blocker_prefs"
        const val KEY_BLOCKED_PACKAGES = "blocked_packages"
        const val KEY_LIMITS_PREFIX = "limit_"
        const val KEY_FOCUS_ACTIVE = "focus_active"
        private const val CHANNEL_ID = "regain_focus_shield"
        private const val NOTIFICATION_ID = 4041

        @Volatile
        var isRunning: Boolean = false
            private set
    }

    private val handler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var titleView: TextView? = null
    private var subtitleView: TextView? = null
    private var lastForegroundPackage: String? = null

    private val pollRunnable = object : Runnable {
        override fun run() {
            checkForegroundApp()
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification())
        handler.post(pollRunnable)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacks(pollRunnable)
        removeOverlay()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun checkForegroundApp() {
        if (!Settings.canDrawOverlays(this)) {
            removeOverlay()
            return
        }

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val blockedPackages = prefs.getStringSet(KEY_BLOCKED_PACKAGES, emptySet()) ?: emptySet()
        val focusActive = prefs.getBoolean(KEY_FOCUS_ACTIVE, false)

        if (blockedPackages.isEmpty()) {
            removeOverlay()
            return
        }

        val currentPkg = detectForegroundPackage() ?: lastForegroundPackage
        if (currentPkg != null) {
            lastForegroundPackage = currentPkg
        }

        if (currentPkg == null || currentPkg == packageName) {
            removeOverlay()
            return
        }

        if (!blockedPackages.contains(currentPkg)) {
            removeOverlay()
            return
        }

        val limitMinutes = prefs.getInt("$KEY_LIMITS_PREFIX$currentPkg", 0)
        val usedMinutes = getTodayUsageMinutesFor(currentPkg)
        val limitExceeded = limitMinutes > 0 && usedMinutes >= limitMinutes

        if (focusActive || limitExceeded) {
            val appLabel = resolveAppLabel(currentPkg)
            val reason = if (focusActive) {
                "Focus session in progress. Stay locked in on your study goal."
            } else {
                "Daily limit reached ($usedMinutes / $limitMinutes min used today)."
            }
            showOverlay(appLabel, reason)
        } else {
            removeOverlay()
        }
    }

    private fun detectForegroundPackage(): String? {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return null
        val end = System.currentTimeMillis()
        val begin = end - 15_000L
        val events = usm.queryEvents(begin, end) ?: return null
        val event = UsageEvents.Event()
        var latestPkg: String? = null
        var latestTime = 0L

        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val isResumed = event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ||
                event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND
            if (isResumed && event.timeStamp >= latestTime) {
                latestTime = event.timeStamp
                latestPkg = event.packageName
            }
        }
        return latestPkg
    }

    private fun getTodayUsageMinutesFor(pkg: String): Int {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return 0
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val stats = usm.queryUsageStats(
            UsageStatsManager.INTERVAL_DAILY,
            cal.timeInMillis,
            System.currentTimeMillis()
        ) ?: return 0
        val totalMs = stats
            .filter { it.packageName == pkg }
            .sumOf { it.totalTimeInForeground }
        return (totalMs / 60_000L).toInt()
    }

    private fun resolveAppLabel(pkg: String): String {
        return try {
            val info = packageManager.getApplicationInfo(pkg, 0)
            packageManager.getApplicationLabel(info).toString()
        } catch (_: Exception) {
            pkg
        }
    }

    private fun showOverlay(appLabel: String, reason: String) {
        if (overlayView != null) {
            titleView?.text = "$appLabel is blocked"
            subtitleView?.text = reason
            return
        }

        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#F5090C10"))
            setPadding(72, 72, 72, 72)
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(64, 64, 64, 64)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#11161E"))
                cornerRadius = 48f
                setStroke(2, Color.parseColor("#222B38"))
            }
        }

        val badge = TextView(this).apply {
            text = "REGAIN AI • FOCUS SHIELD"
            setTextColor(Color.parseColor("#10B981"))
            textSize = 12f
            setTypeface(typeface, Typeface.BOLD)
            gravity = Gravity.CENTER
        }

        val title = TextView(this).apply {
            text = "$appLabel is blocked"
            setTextColor(Color.parseColor("#F3F6FA"))
            textSize = 22f
            setTypeface(typeface, Typeface.BOLD)
            gravity = Gravity.CENTER
            setPadding(0, 28, 0, 16)
        }
        titleView = title

        val subtitle = TextView(this).apply {
            text = reason
            setTextColor(Color.parseColor("#94A3B8"))
            textSize = 15f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 48)
        }
        subtitleView = subtitle

        val returnBtn = Button(this).apply {
            text = "Return to Regain AI"
            setTextColor(Color.parseColor("#032219"))
            textSize = 15f
            setTypeface(typeface, Typeface.BOLD)
            setPadding(48, 28, 48, 28)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#10B981"))
                cornerRadius = 32f
            }
            setOnClickListener {
                val launch = packageManager.getLaunchIntentForPackage(packageName)?.apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
                }
                if (launch != null) {
                    startActivity(launch)
                }
                removeOverlay()
            }
        }

        card.addView(badge)
        card.addView(title)
        card.addView(subtitle)
        card.addView(returnBtn)
        container.addView(card)

        val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            overlayType,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT
        )

        try {
            windowManager?.addView(container, params)
            overlayView = container
        } catch (_: Exception) {
            overlayView = null
        }
    }

    private fun removeOverlay() {
        val view = overlayView ?: return
        try {
            windowManager?.removeView(view)
        } catch (_: Exception) {
        } finally {
            overlayView = null
            titleView = null
            subtitleView = null
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Focus Shield",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Monitors selected distracting apps during focus & daily limits."
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val intent = Intent(this, MainActivity::class.java)
        val pending = PendingIntent.getActivity(
            this,
            0,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("Regain AI Focus Shield")
            .setContentText("Protecting your study focus from selected social apps")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentIntent(pending)
            .setOngoing(true)
            .build()
    }
}
