package com.projectnotes.project_notes

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

data class WidgetNote(
    val id: String,
    val title: String,
    val snippet: String,
    val date: String,
    val isPinned: Boolean
)

object WidgetDataManager {
    private const val PREFS_NAME = "project_notes_widget_prefs"
    private const val KEY_NOTES_JSON = "cached_notes_json"

    fun saveNotes(context: Context, jsonString: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_NOTES_JSON, jsonString).apply()
        updateAllWidgets(context)
    }

    fun getNotes(context: Context): List<WidgetNote> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val jsonStr = prefs.getString(KEY_NOTES_JSON, null) ?: return emptyList()
        val list = mutableListOf<WidgetNote>()
        try {
            val array = JSONArray(jsonStr)
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                list.add(
                    WidgetNote(
                        id = obj.optString("id", ""),
                        title = obj.optString("title", "Untitled Note"),
                        snippet = obj.optString("snippet", ""),
                        date = obj.optString("date", ""),
                        isPinned = obj.optBoolean("isPinned", false)
                    )
                )
            }
        } catch (_: Exception) {}
        return list
    }

    fun updateAllWidgets(context: Context) {
        try {
            val appWidgetManager = AppWidgetManager.getInstance(context)

            // Update Single Note widgets
            val singleNoteIds = appWidgetManager.getAppWidgetIds(
                ComponentName(context, SingleNoteWidgetProvider::class.java)
            )
            if (singleNoteIds.isNotEmpty()) {
                SingleNoteWidgetProvider.updateAll(context, appWidgetManager, singleNoteIds)
            }

            // Update Recent Notes widgets
            val recentNotesIds = appWidgetManager.getAppWidgetIds(
                ComponentName(context, RecentNotesWidgetProvider::class.java)
            )
            if (recentNotesIds.isNotEmpty()) {
                RecentNotesWidgetProvider.updateAll(context, appWidgetManager, recentNotesIds)
            }
        } catch (_: Exception) {}
    }
}
