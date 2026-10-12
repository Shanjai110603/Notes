package com.projectnotes.project_notes

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

/**
 * Recent Notes Collection Widget — displays recent notes with individual tap-to-open
 * targets and a header button to quickly create a new note.
 */
class RecentNotesWidgetProvider : AppWidgetProvider() {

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

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_recent_notes)

                // Add button pending intent
                val addIntent = Intent(context, MainActivity::class.java).apply {
                    putExtra("action", "new_note")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                }
                val addPendingIntent = PendingIntent.getActivity(
                    context,
                    appWidgetId * 10,
                    addIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_recent_btn_add, addPendingIntent)

                if (notes.isEmpty()) {
                    views.setViewVisibility(R.id.widget_recent_empty, View.VISIBLE)
                    views.setViewVisibility(R.id.widget_recent_item_1, View.GONE)
                    views.setViewVisibility(R.id.widget_recent_item_2, View.GONE)
                    views.setViewVisibility(R.id.widget_recent_item_3, View.GONE)
                } else {
                    views.setViewVisibility(R.id.widget_recent_empty, View.GONE)

                    val itemLayouts = intArrayOf(
                        R.id.widget_recent_item_1,
                        R.id.widget_recent_item_2,
                        R.id.widget_recent_item_3
                    )
                    val titleViews = intArrayOf(
                        R.id.widget_recent_title_1,
                        R.id.widget_recent_title_2,
                        R.id.widget_recent_title_3
                    )
                    val previewViews = intArrayOf(
                        R.id.widget_recent_preview_1,
                        R.id.widget_recent_preview_2,
                        R.id.widget_recent_preview_3
                    )

                    for (i in itemLayouts.indices) {
                        if (i < notes.size) {
                            val note = notes[i]
                            views.setViewVisibility(itemLayouts[i], View.VISIBLE)
                            views.setTextViewText(
                                titleViews[i],
                                note.title.ifEmpty { "Untitled Note" }
                            )
                            views.setTextViewText(
                                previewViews[i],
                                note.snippet.ifEmpty { "No additional text" }
                            )

                            val itemIntent = Intent(context, MainActivity::class.java).apply {
                                putExtra("action", "open_note")
                                putExtra("note_id", note.id)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                            }
                            val itemPendingIntent = PendingIntent.getActivity(
                                context,
                                appWidgetId * 10 + (i + 1),
                                itemIntent,
                                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                            )
                            views.setOnClickPendingIntent(itemLayouts[i], itemPendingIntent)
                        } else {
                            views.setViewVisibility(itemLayouts[i], View.GONE)
                        }
                    }
                }

                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }
    }
}
