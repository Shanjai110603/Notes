package com.projectnotes.project_notes

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Quick Capture Widget — a compact 2×1 home screen widget providing
 * one-tap access to create a new note, checklist, or voice memo.
 */
class QuickCaptureWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        private fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_capture)

            // New Note button
            views.setOnClickPendingIntent(
                R.id.widget_btn_new_note,
                buildActionPendingIntent(context, "new_note", 0)
            )

            // New Checklist button
            views.setOnClickPendingIntent(
                R.id.widget_btn_new_checklist,
                buildActionPendingIntent(context, "new_checklist", 1)
            )

            // Voice Memo button
            views.setOnClickPendingIntent(
                R.id.widget_btn_new_audio,
                buildActionPendingIntent(context, "new_audio", 2)
            )

            // Daily Note button
            views.setOnClickPendingIntent(
                R.id.widget_btn_daily_note,
                buildActionPendingIntent(context, "daily_note", 3)
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun buildActionPendingIntent(
            context: Context,
            action: String,
            requestCode: Int
        ): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                putExtra("action", action)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }
}
