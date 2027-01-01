import 'dart:math' as math;

import '../../../core/constants/app_constants.dart';
import '../../../core/services/local_storage_service.dart';
import '../domain/models/sync_operation.dart';
import '../../../shared/models/enums.dart';

/// Persists pending/retryable [SyncOperation] entries in Hive CE.
class HiveSyncQueueRepository {
  HiveSyncQueueRepository(this._storage);

  final LocalStorageService _storage;

  static const int defaultMaxRetries = 5;

  /// Enqueues an operation idempotently. If an operation with the same [id]
  /// already exists and is completed or in progress, it is left untouched.
  Future<void> enqueue(SyncOperation operation) async {
    final box = _storage.box(AppConstants.boxSyncQueue);
    final existing = box.get(operation.id);
    if (existing is Map) {
      final status = SyncOperationStatus.fromName(existing['status'] as String?);
      if (status == SyncOperationStatus.completed ||
          status == SyncOperationStatus.inProgress) {
        return;
      }
    }
    await box.put(operation.id, operation.toJson());
  }

  List<SyncOperation> getAll() {
    final box = _storage.box(AppConstants.boxSyncQueue);
    final ops = box.values
        .whereType<Map>()
        .map((m) => SyncOperation.fromJson(Map<String, dynamic>.from(m)))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return ops;
  }

  SyncOperation? getById(String id) {
    final raw = _storage.box(AppConstants.boxSyncQueue).get(id);
    if (raw is! Map) return null;
    return SyncOperation.fromJson(Map<String, dynamic>.from(raw));
  }

  bool hasActiveOperation({
    required String entityId,
    required SyncOperationType type,
  }) {
    return getAll().any(
      (op) =>
          op.entityId == entityId &&
          op.operationType == type &&
          (op.status == SyncOperationStatus.pending ||
              op.status == SyncOperationStatus.inProgress),
    );
  }

  /// Returns operations eligible to run right now (respecting backoff).
  List<SyncOperation> getEligible({
    DateTime? now,
    int maxRetries = defaultMaxRetries,
    bool ignoreBackoff = false,
  }) {
    final clock = now ?? DateTime.now();
    return getAll().where((op) {
      if (op.status == SyncOperationStatus.completed ||
          op.status == SyncOperationStatus.inProgress) {
        return false;
      }
      if (op.retryCount >= maxRetries && !ignoreBackoff) {
        return false;
      }
      if (ignoreBackoff || op.status == SyncOperationStatus.pending) {
        return true;
      }
      final last = op.lastAttemptAt;
      if (last == null) return true;
      final wait = backoffDuration(op.retryCount);
      return clock.difference(last) >= wait;
    }).toList();
  }

  /// Exponential retry backoff: 2s, 4s, 8s, 16s, 32s (capped at 60s).
  static Duration backoffDuration(int retryCount) {
    final clamped = retryCount.clamp(1, 6);
    final seconds = math.min(60, math.pow(2, clamped).toInt());
    return Duration(seconds: seconds);
  }

  Future<void> markInProgress(String id) async {
    final op = getById(id);
    if (op == null) return;
    await _storage.box(AppConstants.boxSyncQueue).put(
          id,
          op
              .copyWith(
                status: SyncOperationStatus.inProgress,
                lastAttemptAt: DateTime.now(),
              )
              .toJson(),
        );
  }

  Future<void> markCompleted(String id) async {
    final op = getById(id);
    if (op == null) return;
    await _storage.box(AppConstants.boxSyncQueue).put(
          id,
          op
              .copyWith(
                status: SyncOperationStatus.completed,
                lastAttemptAt: DateTime.now(),
                clearError: true,
              )
              .toJson(),
        );
  }

  Future<void> markFailed(
    String id,
    String error, {
    bool stopRetrying = false,
  }) async {
    final op = getById(id);
    if (op == null) return;
    await _storage.box(AppConstants.boxSyncQueue).put(
          id,
          op
              .copyWith(
                status: SyncOperationStatus.failed,
                retryCount:
                    stopRetrying ? defaultMaxRetries : op.retryCount + 1,
                lastAttemptAt: DateTime.now(),
                lastError: error,
              )
              .toJson(),
        );
  }

  Future<void> resetForManualRetry(String id) async {
    final op = getById(id);
    if (op == null) return;
    await _storage.box(AppConstants.boxSyncQueue).put(
          id,
          op
              .copyWith(
                status: SyncOperationStatus.pending,
                retryCount: 0,
                clearError: true,
              )
              .toJson(),
        );
  }

  /// Recovers any operation stuck in `inProgress` after a force-close/crash.
  Future<void> recoverInterruptedOperations() async {
    final box = _storage.box(AppConstants.boxSyncQueue);
    for (final op in getAll()) {
      if (op.status == SyncOperationStatus.inProgress) {
        await box.put(
          op.id,
          op.copyWith(status: SyncOperationStatus.pending).toJson(),
        );
      }
    }
  }

  Future<void> cancelAllActive() async {
    final box = _storage.box(AppConstants.boxSyncQueue);
    final keysToDelete = getAll()
        .where((op) => op.status != SyncOperationStatus.completed)
        .map((op) => op.id)
        .toList();
    if (keysToDelete.isNotEmpty) {
      await box.deleteAll(keysToDelete);
    }
  }

  /// Removes any queued/failed/inProgress operations linked to [documentId]
  /// (used when a user deletes a document so orphan sync ops are never left behind).
  Future<void> removeForDocument(String documentId) async {
    final box = _storage.box(AppConstants.boxSyncQueue);
    final keysToDelete = getAll().where((op) {
      if (op.entityId == documentId) return true;
      return op.payloadJson.contains('"$documentId"');
    }).map((op) => op.id).toList();
    if (keysToDelete.isNotEmpty) {
      await box.deleteAll(keysToDelete);
    }
  }

  Future<void> pruneCompleted({int keepLatest = 30}) async {
    final completed = getAll()
        .where((op) => op.status == SyncOperationStatus.completed)
        .toList();
    if (completed.length <= keepLatest) return;
    final toRemove = completed.take(completed.length - keepLatest);
    await _storage
        .box(AppConstants.boxSyncQueue)
        .deleteAll(toRemove.map((op) => op.id).toList());
  }
}
