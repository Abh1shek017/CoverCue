/// Application-wide constants for CoverCue.
abstract final class AppConstants {
  static const String appName = 'CoverCue';

  /// Intentionally left empty until a tagline is chosen.
  static const String appTagline = '';

  static const String mediaRootFolder = 'covercue_media';

  // Hive CE box names
  static const String boxPreferences = 'preferences';
  static const String boxDocuments = 'documents';
  static const String boxDocumentPages = 'document_pages';
  static const String boxTextChunks = 'text_chunks';
  static const String boxConversations = 'conversations';
  static const String boxMessages = 'messages';
  static const String boxSyncQueue = 'sync_queue';

  static const List<String> allBoxes = [
    boxPreferences,
    boxDocuments,
    boxDocumentPages,
    boxTextChunks,
    boxConversations,
    boxMessages,
    boxSyncQueue,
  ];

  // Preference keys
  static const String prefThemeMode = 'theme_mode';
  static const String prefHasSeenOnboarding = 'has_seen_onboarding';
  static const String prefDemoUserId = 'local_demo_agent';

  // Input / request limits
  static const int maxQuestionLength = 600;
  static const Duration aiRequestTimeout = Duration(seconds: 30);

  // Cloud metadata backup is disabled (100% local-first storage).
  // The sync queue is reserved strictly for offline AI questions.
  static const bool enableCloudBackup = false;
}
