/// Processing stages for a scanned document.
enum ProcessingStatus {
  captured('Captured'),
  optimizing('Optimizing images'),
  extractingText('Extracting text (OCR)'),
  indexing('Indexing passages'),
  ready('Ready'),
  failed('Failed');

  const ProcessingStatus(this.label);
  final String label;

  static ProcessingStatus fromName(String? value) =>
      ProcessingStatus.values.firstWhere(
        (e) => e.name == value,
        orElse: () => ProcessingStatus.captured,
      );
}

/// Sync state for local-first records.
enum SyncStatus {
  localOnly('Saved locally'),
  pendingSync('Waiting for sync'),
  synced('Synced'),
  syncFailed('Sync failed');

  const SyncStatus(this.label);
  final String label;

  static SyncStatus fromName(String? value) => SyncStatus.values.firstWhere(
        (e) => e.name == value,
        orElse: () => SyncStatus.localOnly,
      );
}

/// Insurance policy document categories.
enum DocumentType {
  health('Health'),
  life('Life'),
  auto('Auto'),
  home('Home'),
  other('Other');

  const DocumentType(this.label);
  final String label;

  static DocumentType fromName(String? value) => DocumentType.values.firstWhere(
        (e) => e.name == value,
        orElse: () => DocumentType.other,
      );
}

enum ChatRole {
  user,
  assistant,
  system;

  static ChatRole fromName(String? value) => ChatRole.values.firstWhere(
        (e) => e.name == value,
        orElse: () => ChatRole.user,
      );
}

enum ChatMessageStatus {
  local('Saved locally'),
  queuedOffline('Waiting for connection'),
  sending('Thinking...'),
  completed('Completed'),
  cached('Cached'),
  failed('Failed');

  const ChatMessageStatus(this.label);
  final String label;

  static ChatMessageStatus fromName(String? value) =>
      ChatMessageStatus.values.firstWhere(
        (e) => e.name == value,
        orElse: () => ChatMessageStatus.local,
      );
}

enum SyncOperationType {
  aiQuestion,
  upsertDocument,
  upsertConversation,
  upsertMessage;

  static SyncOperationType fromName(String? value) =>
      SyncOperationType.values.firstWhere(
        (e) => e.name == value,
        orElse: () => SyncOperationType.upsertDocument,
      );
}

enum SyncOperationStatus {
  pending,
  inProgress,
  completed,
  failed;

  static SyncOperationStatus fromName(String? value) =>
      SyncOperationStatus.values.firstWhere(
        (e) => e.name == value,
        orElse: () => SyncOperationStatus.pending,
      );
}
