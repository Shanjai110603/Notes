import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../models/reminder_model.dart';

/// Repository managing local scheduled note reminders.
class RemindersRepository {
  final AppDatabase _dbManager;

  RemindersRepository({AppDatabase? dbManager})
    : _dbManager = dbManager ?? AppDatabase.instance;

  Future<Database> get _db => _dbManager.database;

  /// Retrieves upcoming reminders for active (non-trashed) notes.
  Future<List<Map<String, dynamic>>> getUpcomingReminders() async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    return await db.rawQuery(
      '''
      SELECT r.*, n.title as note_title
      FROM ${Tables.reminders} r
      INNER JOIN ${Tables.notes} n ON r.note_id = n.id
      WHERE n.is_trashed = 0 AND r.is_completed = 0 AND r.reminder_time >= ?
      ORDER BY r.reminder_time ASC
    ''',
      [now],
    );
  }

  /// Retrieves overdue reminders for active (non-trashed) notes.
  Future<List<Map<String, dynamic>>> getOverdueReminders() async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    return await db.rawQuery(
      '''
      SELECT r.*, n.title as note_title
      FROM ${Tables.reminders} r
      INNER JOIN ${Tables.notes} n ON r.note_id = n.id
      WHERE n.is_trashed = 0 AND r.is_completed = 0 AND r.reminder_time < ?
      ORDER BY r.reminder_time DESC
    ''',
      [now],
    );
  }

  /// Retrieves reminders for a specific note.
  Future<List<ReminderModel>> getRemindersForNote(String noteId) async {
    final db = await _db;
    final rows = await db.query(
      Tables.reminders,
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'reminder_time ASC',
    );
    return rows.map((r) => ReminderModel.fromMap(r)).toList();
  }

  /// Creates a new reminder.
  Future<ReminderModel> createReminder({
    required String noteId,
    required DateTime reminderTime,
    String repeatInterval = 'none',
  }) async {
    final db = await _db;
    final reminder = ReminderModel(
      id: const Uuid().v4(),
      noteId: noteId,
      reminderTime: reminderTime,
      repeatInterval: repeatInterval,
      createdAt: DateTime.now(),
    );

    await db.insert(Tables.reminders, reminder.toMap());
    return reminder;
  }

  /// Toggles completion status of a reminder.
  Future<void> toggleReminderCompletion(String id, bool isCompleted) async {
    final db = await _db;
    await db.update(
      Tables.reminders,
      {'is_completed': isCompleted ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a reminder.
  Future<void> deleteReminder(String id) async {
    final db = await _db;
    await db.delete(Tables.reminders, where: 'id = ?', whereArgs: [id]);
  }
}
