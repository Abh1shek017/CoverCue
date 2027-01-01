import 'dart:math' as math;

import '../../../../shared/models/enums.dart';

/// Computes the union of normalized `[ymin, xmin, ymax, xmax]` boxes (values in `0..1`).
List<double>? mergeNormalizedBoxes(Iterable<List<double>?> boxes) {
  double? minY;
  double? minX;
  double? maxY;
  double? maxX;

  for (final box in boxes) {
    if (box == null || box.length != 4) continue;
    final y0 = box[0].clamp(0.0, 1.0);
    final x0 = box[1].clamp(0.0, 1.0);
    final y1 = box[2].clamp(0.0, 1.0);
    final x1 = box[3].clamp(0.0, 1.0);
    minY = minY == null ? y0 : math.min(minY, y0);
    minX = minX == null ? x0 : math.min(minX, x0);
    maxY = maxY == null ? y1 : math.max(maxY, y1);
    maxX = maxX == null ? x1 : math.max(maxX, x1);
  }

  if (minY == null || minX == null || maxY == null || maxX == null) {
    return null;
  }
  return [minY, minX, maxY, maxX];
}

/// OCR block/line with text and normalized bounding box `[ymin, xmin, ymax, xmax]`.
class OcrLineBox {
  const OcrLineBox({
    required this.text,
    required this.boundingBox,
    this.isBlockHeading = false,
  });

  final String text;
  final List<double> boundingBox;
  final bool isBlockHeading;

  Map<String, dynamic> toJson() => {
        'text': text,
        'boundingBox': boundingBox,
        'isBlockHeading': isBlockHeading,
      };

  factory OcrLineBox.fromJson(Map<String, dynamic> json) => OcrLineBox(
        text: (json['text'] as String?) ?? '',
        boundingBox: (json['boundingBox'] as List<dynamic>? ?? const [])
            .map((e) => (e as num).toDouble())
            .toList(),
        isBlockHeading: (json['isBlockHeading'] as bool?) ?? false,
      );
}

class DocumentRecord {
  const DocumentRecord({
    required this.id,
    required this.userId,
    required this.title,
    required this.filePath,
    required this.documentType,
    required this.isDemoData,
    required this.createdAt,
    required this.updatedAt,
    required this.processingStatus,
    required this.syncStatus,
    required this.pageCount,
    this.thumbnailPath,
    this.errorMessage,
    this.failedStage,
  });

  final String id;
  final String userId;
  final String title;
  final String filePath;
  final String? thumbnailPath;
  final DocumentType documentType;
  final bool isDemoData;
  final DateTime createdAt;
  final DateTime updatedAt;
  final ProcessingStatus processingStatus;
  final SyncStatus syncStatus;
  final int pageCount;
  final String? errorMessage;
  final ProcessingStatus? failedStage;

  DocumentRecord copyWith({
    String? title,
    String? filePath,
    String? thumbnailPath,
    DocumentType? documentType,
    DateTime? updatedAt,
    ProcessingStatus? processingStatus,
    SyncStatus? syncStatus,
    int? pageCount,
    String? errorMessage,
    bool clearError = false,
    ProcessingStatus? failedStage,
    bool clearFailedStage = false,
  }) {
    return DocumentRecord(
      id: id,
      userId: userId,
      title: title ?? this.title,
      filePath: filePath ?? this.filePath,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      documentType: documentType ?? this.documentType,
      isDemoData: isDemoData,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      processingStatus: processingStatus ?? this.processingStatus,
      syncStatus: syncStatus ?? this.syncStatus,
      pageCount: pageCount ?? this.pageCount,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      failedStage:
          clearFailedStage ? null : (failedStage ?? this.failedStage),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'title': title,
        'filePath': filePath,
        'thumbnailPath': thumbnailPath,
        'documentType': documentType.name,
        'isDemoData': isDemoData,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'processingStatus': processingStatus.name,
        'syncStatus': syncStatus.name,
        'pageCount': pageCount,
        'errorMessage': errorMessage,
        'failedStage': failedStage?.name,
      };

  factory DocumentRecord.fromJson(Map<String, dynamic> json) => DocumentRecord(
        id: json['id'] as String,
        userId: (json['userId'] as String?) ?? 'local_demo_agent',
        title: (json['title'] as String?) ?? 'Untitled Document',
        filePath: (json['filePath'] as String?) ?? '',
        thumbnailPath: json['thumbnailPath'] as String?,
        documentType: DocumentType.fromName(json['documentType'] as String?),
        isDemoData: (json['isDemoData'] as bool?) ?? false,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
        processingStatus:
            ProcessingStatus.fromName(json['processingStatus'] as String?),
        syncStatus: SyncStatus.fromName(json['syncStatus'] as String?),
        pageCount: (json['pageCount'] as num?)?.toInt() ?? 0,
        errorMessage: json['errorMessage'] as String?,
        failedStage: json['failedStage'] == null
            ? null
            : ProcessingStatus.fromName(json['failedStage'] as String?),
      );
}

class DocumentPage {
  const DocumentPage({
    required this.id,
    required this.documentId,
    required this.pageNumber,
    required this.imagePath,
    required this.thumbnailPath,
    required this.imageWidth,
    required this.imageHeight,
    required this.extractedText,
    required this.ocrBlocks,
  });

  final String id;
  final String documentId;
  final int pageNumber; // 1-indexed
  final String imagePath;
  final String thumbnailPath;
  final int imageWidth;
  final int imageHeight;
  final String extractedText;
  final List<OcrLineBox> ocrBlocks;

  DocumentPage copyWith({
    String? imagePath,
    String? thumbnailPath,
    int? imageWidth,
    int? imageHeight,
    String? extractedText,
    List<OcrLineBox>? ocrBlocks,
  }) {
    return DocumentPage(
      id: id,
      documentId: documentId,
      pageNumber: pageNumber,
      imagePath: imagePath ?? this.imagePath,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      imageWidth: imageWidth ?? this.imageWidth,
      imageHeight: imageHeight ?? this.imageHeight,
      extractedText: extractedText ?? this.extractedText,
      ocrBlocks: ocrBlocks ?? this.ocrBlocks,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'documentId': documentId,
        'pageNumber': pageNumber,
        'imagePath': imagePath,
        'thumbnailPath': thumbnailPath,
        'imageWidth': imageWidth,
        'imageHeight': imageHeight,
        'extractedText': extractedText,
        'ocrBlocks': ocrBlocks.map((b) => b.toJson()).toList(),
      };

  factory DocumentPage.fromJson(Map<String, dynamic> json) => DocumentPage(
        id: json['id'] as String,
        documentId: json['documentId'] as String,
        pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
        imagePath: (json['imagePath'] as String?) ?? '',
        thumbnailPath: (json['thumbnailPath'] as String?) ?? '',
        imageWidth: (json['imageWidth'] as num?)?.toInt() ?? 0,
        imageHeight: (json['imageHeight'] as num?)?.toInt() ?? 0,
        extractedText: (json['extractedText'] as String?) ?? '',
        ocrBlocks: (json['ocrBlocks'] as List<dynamic>? ?? const [])
            .map(
              (e) => OcrLineBox.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
      );
}

class TextChunk {
  const TextChunk({
    required this.id,
    required this.documentId,
    required this.pageNumber,
    required this.content,
    required this.startOffset,
    required this.endOffset,
    this.sectionTitle,
    this.boundingBox,
  });

  final String id;
  final String documentId;
  final int pageNumber;
  final String content;
  final int startOffset;
  final int endOffset;
  final String? sectionTitle;
  final List<double>? boundingBox;

  Map<String, dynamic> toJson() => {
        'id': id,
        'documentId': documentId,
        'pageNumber': pageNumber,
        'content': content,
        'startOffset': startOffset,
        'endOffset': endOffset,
        'sectionTitle': sectionTitle,
        'boundingBox': boundingBox,
      };

  factory TextChunk.fromJson(Map<String, dynamic> json) => TextChunk(
        id: json['id'] as String,
        documentId: json['documentId'] as String,
        pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
        content: (json['content'] as String?) ?? '',
        startOffset: (json['startOffset'] as num?)?.toInt() ?? 0,
        endOffset: (json['endOffset'] as num?)?.toInt() ?? 0,
        sectionTitle: json['sectionTitle'] as String?,
        boundingBox: json['boundingBox'] == null
            ? null
            : (json['boundingBox'] as List<dynamic>)
                .map((e) => (e as num).toDouble())
                .toList(),
      );
}
