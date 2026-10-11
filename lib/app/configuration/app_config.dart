/// Centralized application configuration and branding tokens.
/// Defines working title, version metadata, package identifier,
/// and core offline runtime capabilities.
class AppConfig {
  static const String appName = 'Project Notes';
  static const String appVersion = '1.0.0';
  static const int buildNumber = 1;
  static const String packageIdentifier = 'com.projectnotes.project_notes';
  static const String developerContact = 'privacy@projectnotes.local';

  // Feature flags
  static const bool offlineOnly = true;
  static const bool telemetryEnabled = false;
  static const bool adsEnabled = false;

  // Limits and thresholds
  static const int maxRevisionsPerNote = 50;
  static const int autosaveDebounceMs = 800;
  static const int searchDebounceMs = 300;
  static const int maxRecentNotes = 20;
}
