package com.alroy.ai_exercise

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

/** Home-screen widget with three buttons: a 1-minute move, a 2-minute move and sofa moves. No personal data. */
class QuickMoveWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.quick_move_widget).apply {
                setOnClickPendingIntent(R.id.quick_one, open(context, "one_min", 1))
                setOnClickPendingIntent(R.id.quick_two, open(context, "two_min", 2))
                setOnClickPendingIntent(R.id.quick_sofa, open(context, "seated", 3))
                setOnClickPendingIntent(R.id.quick_root, open(context, "two_min", 4))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    companion object {
        /** Opens a micro workout through the app's aiexercise://open/... link (a profile PIN still applies). */
        fun open(context: Context, microId: String, requestCode: Int, from: String = "widget"): PendingIntent {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse("aiexercise://open/micro/$microId?from=$from"))
                .setPackage(context.packageName)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
    }
}
