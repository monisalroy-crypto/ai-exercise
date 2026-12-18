package com.alroy.ai_exercise

import android.app.AppOpsManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar
import java.util.concurrent.TimeUnit

/**
 * Scroll-break nudge. Every 15 minutes (Android's shortest repeat for background work) it looks at which app has
 * been on screen, using "Usage access" that the person turns on in phone Settings. If social or video apps have been
 * on screen for most of the chosen time and one is open now, it shows one kind notification offering a 2-minute move.
 * Nothing is saved apart from the settings and when the last nudge was; nothing leaves the phone.
 */
object ScrollNudge {
    private const val PREFS = "scroll_swap"
    private const val WORK = "scroll_nudge"
    private const val CHANNEL = "scroll_nudge"
    private const val NOTIFICATION_ID = 30

    fun register(engine: FlutterEngine, context: Context) {
        val app = context.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, "ai_exercise/scroll_swap").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "hasUsageAccess" -> result.success(hasUsageAccess(app))
                    "openUsageAccess" -> {
                        openUsageAccess(context)
                        result.success(true)
                    }
                    "configure" -> {
                        val prefs = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                        val on = call.argument<Boolean>("on") ?: false
                        prefs.putBoolean("on", on)
                        prefs.putInt("after", call.argument<Int>("after") ?: 20)
                        prefs.putInt("maxPerDay", call.argument<Int>("maxPerDay") ?: 3)
                        prefs.putInt("quietFrom", call.argument<Int>("quietFrom") ?: (22 * 60 + 30))
                        prefs.putInt("quietTo", call.argument<Int>("quietTo") ?: (7 * 60))
                        prefs.putStringSet("apps", (call.argument<List<String>>("apps") ?: emptyList()).toSet())
                        prefs.apply()
                        val wm = WorkManager.getInstance(app)
                        if (on) {
                            wm.enqueueUniquePeriodicWork(
                                WORK,
                                ExistingPeriodicWorkPolicy.KEEP,
                                PeriodicWorkRequestBuilder<ScrollNudgeWorker>(15, TimeUnit.MINUTES).build(),
                            )
                        } else {
                            wm.cancelUniqueWork(WORK)
                        }
                        result.success(true)
                    }
                    "recentApps" -> result.success(recentApps(app))
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("scroll_swap", e.message, null)
            }
        }
    }

    fun hasUsageAccess(context: Context): Boolean {
        val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= 29) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        }
        return if (mode == AppOpsManager.MODE_DEFAULT) {
            context.checkCallingOrSelfPermission(android.Manifest.permission.PACKAGE_USAGE_STATS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            mode == AppOpsManager.MODE_ALLOWED
        }
    }

    private fun openUsageAccess(context: Context) {
        val direct = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, Uri.parse("package:${context.packageName}"))
        try {
            context.startActivity(direct)
        } catch (e: Exception) {
            context.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
        }
    }

    /** Whether a package counts as scrolling when the person hasn't picked their own list. */
    fun isScrollApp(context: Context, pkg: String): Boolean {
        if (pkg in KNOWN) return true
        return try {
            val info = context.packageManager.getApplicationInfo(pkg, 0)
            Build.VERSION.SDK_INT >= 26 && info.category in setOf(
                ApplicationInfo.CATEGORY_SOCIAL,
                ApplicationInfo.CATEGORY_VIDEO,
                ApplicationInfo.CATEGORY_NEWS,
            )
        } catch (e: Exception) {
            false
        }
    }

    /** Apps used most in the last 7 days, for the "Which apps count" list. Only names and minutes, kept on the phone. */
    private fun recentApps(context: Context): List<Map<String, Any>> {
        if (!hasUsageAccess(context)) return emptyList()
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        val totals = HashMap<String, Long>()
        usm.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, now - TimeUnit.DAYS.toMillis(7), now)
            ?.forEach { totals[it.packageName] = (totals[it.packageName] ?: 0L) + it.totalTimeInForeground }
        val pm = context.packageManager
        return totals.entries
            .filter { it.value > TimeUnit.MINUTES.toMillis(5) && it.key != context.packageName }
            .filter { pm.getLaunchIntentForPackage(it.key) != null }
            .sortedByDescending { it.value }
            .take(25)
            .map {
                val label = try {
                    pm.getApplicationLabel(pm.getApplicationInfo(it.key, 0)).toString()
                } catch (e: Exception) {
                    it.key
                }
                mapOf(
                    "package" to it.key,
                    "label" to label,
                    "minutesPerDay" to (it.value / TimeUnit.MINUTES.toMillis(1) / 7).toInt(),
                    "scroll" to isScrollApp(context, it.key),
                )
            }
    }

    /**
     * Minutes that watched apps were on screen between [from] and [to], and whether one is on screen at [to].
     * [events] are (time, type, package) in time order, starting before [from] so the app open at [from] is known.
     */
    fun scrollMinutes(
        events: List<Triple<Long, Int, String>>,
        from: Long,
        to: Long,
        watched: (String) -> Boolean,
    ): Pair<Double, Boolean> {
        var current: String? = null
        var since = from
        var total = 0L
        fun close(at: Long) {
            val c = current
            if (c != null && watched(c)) {
                val start = maxOf(since, from)
                if (at > start) total += at - start
            }
        }
        for ((time, type, pkg) in events) {
            if (time > to) break
            when (type) {
                UsageEvents.Event.ACTIVITY_RESUMED -> {
                    close(time)
                    current = pkg
                    since = time
                }
                UsageEvents.Event.ACTIVITY_PAUSED, UsageEvents.Event.ACTIVITY_STOPPED -> {
                    if (pkg == current) {
                        close(time)
                        current = null
                        since = time
                    }
                }
                UsageEvents.Event.SCREEN_NON_INTERACTIVE, UsageEvents.Event.DEVICE_SHUTDOWN -> {
                    close(time)
                    current = null
                    since = time
                }
            }
        }
        close(to)
        val openNow = current?.let(watched) ?: false
        return Pair(total / 60000.0, openNow)
    }

    /** Runs the check once. Called by [ScrollNudgeWorker]. */
    fun check(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("on", false) || !hasUsageAccess(context)) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.areNotificationsEnabled()) return

        val cal = Calendar.getInstance()
        val minuteOfDay = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val quietFrom = prefs.getInt("quietFrom", 22 * 60 + 30)
        val quietTo = prefs.getInt("quietTo", 7 * 60)
        val quiet = when {
            quietFrom == quietTo -> false
            quietFrom < quietTo -> minuteOfDay in quietFrom until quietTo
            else -> minuteOfDay >= quietFrom || minuteOfDay < quietTo
        }
        if (quiet) return

        val today = "%04d-%02d-%02d".format(cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH))
        val countToday = if (prefs.getString("day", "") == today) prefs.getInt("count", 0) else 0
        if (countToday >= prefs.getInt("maxPerDay", 3)) return

        val after = prefs.getInt("after", 20).coerceIn(5, 120)
        val now = System.currentTimeMillis()
        // At least 45 minutes, or the chosen time if longer, between nudges.
        if (now - prefs.getLong("last", 0L) < TimeUnit.MINUTES.toMillis(maxOf(45, after).toLong())) return

        val chosen = prefs.getStringSet("apps", emptySet()) ?: emptySet()
        val cache = HashMap<String, Boolean>()
        val watched = { pkg: String ->
            if (chosen.isNotEmpty()) pkg in chosen else cache.getOrPut(pkg) { isScrollApp(context, pkg) }
        }

        val from = now - TimeUnit.MINUTES.toMillis(after.toLong())
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val raw = usm.queryEvents(from - TimeUnit.HOURS.toMillis(3), now)
        val events = ArrayList<Triple<Long, Int, String>>()
        val e = UsageEvents.Event()
        while (raw.hasNextEvent()) {
            raw.getNextEvent(e)
            events.add(Triple(e.timeStamp, e.eventType, e.packageName ?: ""))
        }
        val (minutes, openNow) = scrollMinutes(events, from, now, watched)
        // "Most of the chosen time": 80%, so a quick reply to a message doesn't reset it.
        if (!openNow || minutes < after * 0.8) return

        notify(context, nm, minutes.toInt())
        prefs.edit().putLong("last", now).putString("day", today).putInt("count", countToday + 1).apply()
    }

    private fun notify(context: Context, nm: NotificationManager, minutes: Int) {
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, "Scroll-break nudges", NotificationManager.IMPORTANCE_DEFAULT).apply {
                    description = "Suggests a 2-minute move after a long spell in social or video apps"
                },
            )
        }
        val n = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_quick_move)
            .setContentTitle("Time for a 2-minute move?")
            .setContentText("About $minutes minutes of scrolling. Swap the next 2 for a quick move.")
            .setStyle(
                NotificationCompat.BigTextStyle().bigText(
                    "About $minutes minutes of scrolling. Swap the next 2 for a quick move, then carry on if you like.",
                ),
            )
            .setContentIntent(QuickMoveWidgetProvider.open(context, "two_min", 31, from = "nudge"))
            .addAction(0, "2-minute move", QuickMoveWidgetProvider.open(context, "two_min", 32, from = "nudge"))
            .addAction(0, "Sofa moves", QuickMoveWidgetProvider.open(context, "seated", 33, from = "nudge"))
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setTimeoutAfter(TimeUnit.MINUTES.toMillis(30))
            .build()
        nm.notify(NOTIFICATION_ID, n)
    }

    /** Packages that count as scrolling even if they don't set an app category. Same list as knownScrollApps in Dart. */
    private val KNOWN = setOf(
        "com.instagram.android",
        "com.zhiliaoapp.musically",
        "com.ss.android.ugc.trill",
        "com.google.android.youtube",
        "com.facebook.katana",
        "com.facebook.lite",
        "com.twitter.android",
        "com.reddit.frontpage",
        "com.snapchat.android",
        "com.pinterest",
        "com.instagram.barcelona",
        "tv.twitch.android.app",
        "com.netflix.mediaclient",
        "com.linkedin.android",
        "com.tumblr",
        "org.joinmastodon.android",
        "xyz.blueskyweb.app",
    )
}

class ScrollNudgeWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        try {
            ScrollNudge.check(applicationContext)
        } catch (e: Exception) {
            // Never retry in a loop; the next 15-minute check tries again.
        }
        return Result.success()
    }
}
