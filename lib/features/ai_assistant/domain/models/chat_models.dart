import '../../../../shared/models/enums.dart';

class SourceReference {
  const SourceReference({
    required this.documentId,
    required this.documentTitle,
    required this.pageNumber,
    required this.chunkId,
    required this.quotedText,
    this.sectionTitle,
    this.boundingBox,
  });

  final String documentId;
  final String documentTitle;
  final int pageNumber;
  final String chunkId;
  final String quotedText;
  final String? sectionTitle;
  final List<double>? boundingBox;

  Map<String, dynamic> toJson() => {
        'documentId': documentId,
        'documentTitle': documentTitle,
        'pageNumber': pageNumber,
        'chunkId': chunkId,
        'quotedText': quotedText,
        'sectionTitle': sectionTitle,
        'boundingBox': boundingBox,
      };

  factory SourceReference.fromJson(Map<String, dynamic> json) =>
      SourceReference(
        documentId: (json['documentId'] as String?) ?? '',
        documentTitle: (json['documentTitle'] as String?) ?? '',
        pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
        chunkId: (json['chunkId'] as String?) ?? '',
        quotedText: (json['quotedText'] as String?) ?? '',
        sectionTitle: json['sectionTitle'] as String?,
        boundingBox: json['boundingBox'] == null
            ? null
            : (json['boundingBox'] as List<dynamic>)
                .map((e) => (e as num).toDouble())
                .toList(),
      );
}

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.documentId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String documentId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  ChatConversation copyWith({
    String? title,
    DateTime? updatedAt,
  }) =>
      ChatConversation(
        id: id,
        documentId: documentId,
        title: title ?? this.title,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'documentId': documentId,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ChatConversation.fromJson(Map<String, dynamic> json) =>
      ChatConversation(
        id: json['id'] as String,
        documentId: json['documentId'] as String,
        title: (json['title'] as String?) ?? 'Policy chat',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.role,
    required this.content,
    required this.createdAt,
    required this.status,
    this.sources = const [],
    this.followUpQuestions = const [],
    this.evidenceNote,
    this.errorMessage,
  });

  final String id;
  final String conversationId;
  final ChatRole role;
  final String content;
  final DateTime createdAt;
  final ChatMessageStatus status;
  final List<SourceReference> sources;
  final List<String> followUpQuestions;
  final String? evidenceNote;
  final String? errorMessage;

  ChatMessage copyWith({
    String? content,
    ChatMessageStatus? status,
    List<SourceReference>? sources,
    List<String>? followUpQuestions,
    String? evidenceNote,
    String? errorMessage,
    bool clearError = false,
  }) =>
      ChatMessage(
        id: id,
        conversationId: conversationId,
        role: role,
        content: content ?? this.content,
        createdAt: createdAt,
        status: status ?? this.status,
        sources: sources ?? this.sources,
        followUpQuestions: followUpQuestions ?? this.followUpQuestions,
        evidenceNote: evidenceNote ?? this.evidenceNote,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'conversationId': conversationId,
        'role': role.name,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'status': status.name,
        'sources': sources.map((s) => s.toJson()).toList(),
        'followUpQuestions': followUpQuestions,
        'evidenceNote': evidenceNote,
        'errorMessage': errorMessage,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        conversationId: json['conversationId'] as String,
        role: ChatRole.fromName(json['role'] as String?),
        content: (json['content'] as String?) ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        status: ChatMessageStatus.fromName(json['status'] as String?),
        sources: (json['sources'] as List<dynamic>? ?? const [])
            .map(
              (e) => SourceReference.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
        followUpQuestions:
            (json['followUpQuestions'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .where((e) => e.trim().isNotEmpty)
                .toList(),
        evidenceNote: json['evidenceNote'] as String?,
        errorMessage: json['errorMessage'] as String?,
      );
}

/// Verified structured response returned by an [AiRepository].
class AiAnswerResult {
  const AiAnswerResult({
    required this.answer,
    required this.foundEvidence,
    required this.verifiedCitations,
    this.followUpQuestions = const [],
    this.evidenceNote,
    this.discardedCitationCount = 0,
  });

  final String answer;
  final bool foundEvidence;
  final List<SourceReference> verifiedCitations;
  final List<String> followUpQuestions;
  final String? evidenceNote;
  final int discardedCitationCount;
}
