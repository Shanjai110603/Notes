package com.projectnotes.project_notes

import android.content.Intent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "com.projectnotes.project_notes/security"
    private var methodChannel: MethodChannel? = null
    private var pendingAction: String? = null
    private var pendingNoteId: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setFlagSecure" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(true)
                }
                "getInitialAction" -> {
                    val action = pendingAction ?: intent?.getStringExtra("action")
                    pendingAction = null
                    intent?.removeExtra("action")
                    result.success(action)
                }
                "getInitialNoteId" -> {
                    val noteId = pendingNoteId ?: intent?.getStringExtra("note_id")
                    pendingNoteId = null
                    intent?.removeExtra("note_id")
                    result.success(noteId)
                }
                "updateWidgetData" -> {
                    val jsonString = call.argument<String>("notesJson") ?: "[]"
                    WidgetDataManager.saveNotes(applicationContext, jsonString)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = intent.getStringExtra("action")
        val noteId = intent.getStringExtra("note_id")
        if (action != null) {
            val channel = methodChannel
            if (channel != null) {
                val data = HashMap<String, String?>().apply {
                    put("action", action)
                    put("noteId", noteId)
                }
                channel.invokeMethod("onActionReceived", data)
                intent.removeExtra("action")
                intent.removeExtra("note_id")
            } else {
                pendingAction = action
                pendingNoteId = noteId
            }
        }
    }
}
