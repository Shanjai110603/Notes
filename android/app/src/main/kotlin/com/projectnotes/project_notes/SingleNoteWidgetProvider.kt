package com.projectnotes.project_notes

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Sticky Note / Single Note Widget — renders a pinned note or recent note
 * directly onto the home screen with one-tap deep linking to the editor.
 */
class SingleNoteWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateAll(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        fun updateAll(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val notes = WidgetDataManager.getNotes(context)
            val note = notes.firstOrNull { it.isPinned } ?: notes.firstOrNull()

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_single_note)

                if (note != null) {
                    views.setTextViewText(R.id.widget_single_note_title, note.title.ifEmpty { "Untitled" })
                    views.setTextViewText(
                        R.id.widget_single_note_body,
                        note.snippet.ifEmpty { "Tap to view and edit note..." }
                    )
                    views.setTextViewText(R.id.widget_single_note_date, note.date)

                    // Deep link directly to this note
                    val intent = Intent(context, MainActivity::class.java).apply {
                        putExtra("action", "open_note")
                        putExtra("note_id", note.id)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    }
                    val pendingIntent = PendingIntent.getActivity(
                        context,
                        appWidgetId,
                        intent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    views.setOnClickPendingIntent(R.id.widget_single_note_root, pendingIntent)
                } else {
                    views.setTextViewText(R.id.widget_single_note_title, "Project Notes")
                    views.setTextViewText(
                        R.id.widget_single_note_body,
                        "Tap to open Project Notes and create your first note."
                    )
                    views.setTextViewText(R.id.widget_single_note_date, "")

                    val intent = Intent(context, MainActivity::class.java).apply {
                        putExtra("action", "new_note")
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    }
                    val pendingIntent = PendingIntent.getActivity(
                        context,
                        appWidgetId,
                        intent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    views.setOnClickPendingIntent(R.id.widget_single_note_root, pendingIntent)
                }

                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }
    }
}
