package com.regainai.regain_ai

import android.app.AppOpsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.regainai.regain_ai/blocker"
        private val KNOWN_SOCIAL_PACKAGES = setOf(
            "com.instagram.android",
            "com.google.android.youtube",
            "com.whatsapp",
            "com.snapchat.android",
            "com.twitter.android",
            "com.reddit.frontpage",
            "com.zhiliaoapp.musically",
            "com.ss.android.ugc.trill",
            "com.facebook.katana",
            "org.telegram.messenger",
            "com.discord",
            "com.linkedin.android",
            "com.pinterest"
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasUsageStatsPermission" -> result.success(hasUsageStatsPermission())
                    "openUsageStatsSettings" -> {
                        startActivity(
                            Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        )
                        result.success(true)
                    }
                    "hasOverlayPermission" -> result.success(Settings.canDrawOverlays(this))
                    "openOverlaySettings" -> {
                        val uri = Uri.parse("package:$packageName")
                        startActivity(
                            Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, uri).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        )
                        result.success(true)
                    }
                    "getInstalledLaunchableApps" -> result.success(getInstalledLaunchableApps())
                    "getTodayUsageMinutes" -> result.success(getTodayUsageMinutes())
                    "updateBlockingConfig" -> {
                        val blocked = call.argument<List<String>>("blockedPackages") ?: emptyList()
                        val limits = call.argument<Map<String, Int>>("dailyLimits") ?: emptyMap()
                        val focusActive = call.argument<Boolean>("focusActive") ?: false
                        updateBlockingConfig(blocked, limits, focusActive)
                        result.success(true)
                    }
                    "isBlockerRunning" -> result.success(FocusBlockerService.isRunning)
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasUsageStatsPermission(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun getInstalledLaunchableApps(): List<Map<String, Any>> {
        val pm = packageManager
        val mainIntent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(
                mainIntent,
                PackageManager.ResolveInfoFlags.of(0L)
            )
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(mainIntent, 0)
        }

        val seen = HashSet<String>()
        val items = mutableListOf<Map<String, Any>>()
        for (ri in resolveInfos) {
            val pkg = ri.activityInfo?.packageName ?: continue
            if (pkg == packageName || !seen.add(pkg)) continue
            val label = ri.loadLabel(pm).toString()
            items.add(
                mapOf(
                    "packageName" to pkg,
                    "appName" to label,
                    "isSuggestedSocial" to KNOWN_SOCIAL_PACKAGES.contains(pkg)
                )
            )
        }
        return items.sortedWith(
            compareByDescending<Map<String, Any>> { it["isSuggestedSocial"] as Boolean }
                .thenBy { (it["appName"] as String).lowercase() }
        )
    }

    private fun getTodayUsageMinutes(): Map<String, Int> {
        if (!hasUsageStatsPermission()) return emptyMap()
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            ?: return emptyMap()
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
        ) ?: return emptyMap()

        val map = mutableMapOf<String, Long>()
        for (s in stats) {
            if (s.totalTimeInForeground > 0) {
                map[s.packageName] = (map[s.packageName] ?: 0L) + s.totalTimeInForeground
            }
        }
        return map.mapValues { (_, ms) -> (ms / 60_000L).toInt() }
    }

    private fun updateBlockingConfig(
        blockedPackages: List<String>,
        dailyLimits: Map<String, Int>,
        focusActive: Boolean
    ) {
        val prefs = getSharedPreferences(FocusBlockerService.PREFS_NAME, Context.MODE_PRIVATE)
        val editor = prefs.edit()
        editor.putStringSet(FocusBlockerService.KEY_BLOCKED_PACKAGES, blockedPackages.toSet())
        editor.putBoolean(FocusBlockerService.KEY_FOCUS_ACTIVE, focusActive)

        // Clear old limit entries then write current ones
        for (key in prefs.all.keys) {
            if (key.startsWith(FocusBlockerService.KEY_LIMITS_PREFIX)) {
                editor.remove(key)
            }
        }
        for ((pkg, mins) in dailyLimits) {
            editor.putInt("${FocusBlockerService.KEY_LIMITS_PREFIX}$pkg", mins)
        }
        editor.apply()

        val serviceIntent = Intent(this, FocusBlockerService::class.java)
        val hasLimits = dailyLimits.values.any { it > 0 }
        val shouldRun = blockedPackages.isNotEmpty() && (focusActive || hasLimits)
        if (shouldRun) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(serviceIntent)
            } else {
                startService(serviceIntent)
            }
        } else {
            stopService(serviceIntent)
        }
    }
}
