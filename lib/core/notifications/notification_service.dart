import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../features/notes/models/reminder_model.dart';
import '../../features/notes/repositories/reminders_repository.dart';

/// Callback handler for notification action button clicks
@pragma('vm:entry-point')
void notificationActionCallback(NotificationResponse response) async {
  final actionId = response.actionId;
  final payload = response.payload;
  if (payload == null || payload.isEmpty) return;

  final parts = payload.split('|');
  final reminderId = parts.first;

  final repo = RemindersRepository();
  if (actionId == 'complete') {
    await repo.toggleReminderCompletion(reminderId, true);
  } else if (actionId == 'snooze') {
    // Snooze 10 minutes from now
    final snoozeTime = DateTime.now().add(const Duration(minutes: 10));
    final noteId = parts.length > 1 ? parts[1] : '';
    final title = parts.length > 2 ? parts[2] : 'Note Reminder';

    final newReminder = await repo.createReminder(
      noteId: noteId,
      reminderTime: snoozeTime,
    );
    await NotificationService.instance.scheduleReminder(
      reminder: newReminder,
      noteTitle: title,
    );
  }
}

/// Service managing offline local notification scheduling with timezone awareness.
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  static NotificationService get instance => _instance;

  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  static const String channelId = 'note_reminders_channel';
  static const String channelName = 'Note Reminders';
  static const String channelDescription =
      'Scheduled alerts for your notes and tasks';

  /// Initializes timezone database and native notification channels.
  Future<void> init() async {
    if (_isInitialized) return;

    tz.initializeTimeZones();
    // Default to local timezone if possible
    try {
      final String timeZoneName = DateTime.now().timeZoneName;
      // If local isn't in database, default to UTC
      if (tz.timeZoneDatabase.locations.containsKey(timeZoneName)) {
        tz.setLocalLocation(tz.getLocation(timeZoneName));
      } else {
        tz.setLocalLocation(tz.UTC);
      }
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(android: androidSettings);

    await _notificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        notificationActionCallback(response);
      },
      onDidReceiveBackgroundNotificationResponse: notificationActionCallback,
    );

    _isInitialized = true;
  }

  /// Checks whether notifications are enabled for this app.
  Future<bool> areNotificationsEnabled() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    final androidImpl = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final enabled = await androidImpl?.areNotificationsEnabled();
    return enabled ?? false;
  }

  /// Requests POST_NOTIFICATIONS permission on Android 13+ with an optional user rationale.
  Future<bool> requestPermissionWithRationale({
    required BuildContext context,
    bool showRationaleFirst = true,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return true;

    final androidImpl = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    final alreadyEnabled =
        await androidImpl?.areNotificationsEnabled() ?? false;
    if (alreadyEnabled) return true;

    if (showRationaleFirst && context.mounted) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Enable Reminders'),
          content: const Text(
            'To receive alerts for your scheduled note reminders and checklists, '
            'Project Notes needs permission to post notifications. All notifications stay 100% offline on your device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Not Now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Enable'),
            ),
          ],
        ),
      );

      if (proceed != true) return false;
    }

    final granted =
        await androidImpl?.requestNotificationsPermission() ?? false;
    return granted;
  }

  /// Converts a string ID into a deterministic 32-bit integer notification ID.
  int _toNotificationId(String id) => id.hashCode & 0x7FFFFFFF;

  /// Schedules a reminder notification using inexact scheduling to honor Play Store policies.
  Future<void> scheduleReminder({
    required ReminderModel reminder,
    required String noteTitle,
    String? noteSnippet,
  }) async {
    await init();

    final scheduledTzDate = tz.TZDateTime.from(reminder.reminderTime, tz.local);
    // If time is already in the past, don't schedule
    if (scheduledTzDate.isBefore(tz.TZDateTime.now(tz.local))) {
      return;
    }

    final int id = _toNotificationId(reminder.id);

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      actions: const [
        AndroidNotificationAction(
          'snooze',
          'Snooze 10m',
          showsUserInterface: false,
        ),
        AndroidNotificationAction(
          'complete',
          'Complete',
          showsUserInterface: false,
        ),
      ],
    );

    final details = NotificationDetails(android: androidDetails);

    DateTimeComponents? matchComponents;
    switch (reminder.repeatInterval) {
      case 'daily':
        matchComponents = DateTimeComponents.time;
        break;
      case 'weekly':
        matchComponents = DateTimeComponents.dayOfWeekAndTime;
        break;
      case 'monthly':
        matchComponents = DateTimeComponents.dayOfMonthAndTime;
        break;
      default:
        matchComponents = null;
    }

    final payload = '${reminder.id}|${reminder.noteId}|$noteTitle';

    await _notificationsPlugin.zonedSchedule(
      id,
      noteTitle.isNotEmpty ? noteTitle : 'Note Reminder',
      noteSnippet ?? 'You have a scheduled reminder.',
      scheduledTzDate,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: matchComponents,
      payload: payload,
    );
  }

  /// Cancels a scheduled reminder notification by reminder ID.
  Future<void> cancelReminder(String reminderId) async {
    await init();
    final int id = _toNotificationId(reminderId);
    await _notificationsPlugin.cancel(id);
  }

  /// Cancels all notifications scheduled for a specific note.
  Future<void> cancelRemindersForNote(String noteId) async {
    final repo = RemindersRepository();
    final reminders = await repo.getRemindersForNote(noteId);
    for (final r in reminders) {
      await cancelReminder(r.id);
    }
  }

  /// Reschedules all active reminders (e.g., after device reboot or app launch).
  Future<void> rescheduleAllActive() async {
    await init();
    final repo = RemindersRepository();
    final upcoming = await repo.getUpcomingReminders();
    for (final row in upcoming) {
      final reminder = ReminderModel.fromMap(row);
      final noteTitle = (row['note_title'] as String?) ?? 'Note Reminder';
      await scheduleReminder(reminder: reminder, noteTitle: noteTitle);
    }
  }
}
