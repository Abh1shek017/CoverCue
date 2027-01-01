import '../../../../shared/models/enums.dart';

class SyncOperation {
  const SyncOperation({
    required this.id,
    required this.operationType,
    required this.entityId,
    required this.payloadJson,
    required this.status,
    required this.createdAt,
    this.lastAttemptAt,
    this.retryCount = 0,
    this.lastError,
  });

  final String id; // Client-generated UUID idempotency key
  final SyncOperationType operationType;
  final String entityId;
  final String payloadJson;
  final SyncOperationStatus status;
  final DateTime createdAt;
  final DateTime? lastAttemptAt;
  final int retryCount;
  final String? lastError;

  SyncOperation copyWith({
    SyncOperationStatus? status,
    DateTime? lastAttemptAt,
    int? retryCount,
    String? lastError,
    bool clearError = false,
  }) =>
      SyncOperation(
        id: id,
        operationType: operationType,
        entityId: entityId,
        payloadJson: payloadJson,
        status: status ?? this.status,
        createdAt: createdAt,
        lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
        retryCount: retryCount ?? this.retryCount,
        lastError: clearError ? null : (lastError ?? this.lastError),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'operationType': operationType.name,
        'entityId': entityId,
        'payloadJson': payloadJson,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'lastAttemptAt': lastAttemptAt?.toIso8601String(),
        'retryCount': retryCount,
        'lastError': lastError,
      };

  factory SyncOperation.fromJson(Map<String, dynamic> json) => SyncOperation(
        id: json['id'] as String,
        operationType:
            SyncOperationType.fromName(json['operationType'] as String?),
        entityId: (json['entityId'] as String?) ?? '',
        payloadJson: (json['payloadJson'] as String?) ?? '{}',
        status: SyncOperationStatus.fromName(json['status'] as String?),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        lastAttemptAt: json['lastAttemptAt'] == null
            ? null
            : DateTime.tryParse(json['lastAttemptAt'] as String),
        retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
        lastError: json['lastError'] as String?,
      );
}
