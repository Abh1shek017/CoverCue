import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../shared/models/enums.dart';
import '../../documents/data/hive_document_repository.dart';
import '../../documents/domain/models/document_models.dart';
import '../../offline/application/offline_providers.dart';
import '../../offline/domain/models/sync_operation.dart';
import '../data/mlkit_ocr_data_source.dart';
import '../data/mlkit_scanner_data_source.dart';
import '../data/text_chunker.dart';

class ProcessingState {
  const ProcessingState({
    required this.documentId,
    required this.currentStage,
    this.completedStages = const {},
    this.totalPages = 0,
    this.processedPages = 0,
    this.chunkCount = 0,
    this.errorMessage,
    this.failedStage,
    this.isRunning = false,
  });

  final String documentId;
  final ProcessingStatus currentStage;
  final Set<ProcessingStatus> completedStages;
  final int totalPages;
  final int processedPages;
  final int chunkCount;
  final String? errorMessage;
  final ProcessingStatus? failedStage;
  final bool isRunning;

  bool get isReady => currentStage == ProcessingStatus.ready;
  bool get isFailed => currentStage == ProcessingStatus.failed;

  ProcessingState copyWith({
    ProcessingStatus? currentStage,
    Set<ProcessingStatus>? completedStages,
    int? totalPages,
    int? processedPages,
    int? chunkCount,
    String? errorMessage,
    bool clearError = false,
    ProcessingStatus? failedStage,
    bool clearFailedStage = false,
    bool? isRunning,
  }) =>
      ProcessingState(
        documentId: documentId,
        currentStage: currentStage ?? this.currentStage,
        completedStages: completedStages ?? this.completedStages,
        totalPages: totalPages ?? this.totalPages,
        processedPages: processedPages ?? this.processedPages,
        chunkCount: chunkCount ?? this.chunkCount,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        failedStage:
            clearFailedStage ? null : (failedStage ?? this.failedStage),
        isRunning: isRunning ?? this.isRunning,
      );
}

final documentRepositoryProvider = Provider<HiveDocumentRepository>(
  (ref) => HiveDocumentRepository(ref.watch(localStorageServiceProvider)),
);

/// Incremented whenever document records change so Home & Library auto-refresh.
class DocumentsRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final documentsRevisionProvider =
    NotifierProvider<DocumentsRevisionNotifier, int>(
  DocumentsRevisionNotifier.new,
);

final scannerDataSourceProvider = Provider<MlKitScannerDataSource>(
  (ref) => MlKitScannerDataSource(),
);

final ocrDataSourceProvider = Provider<MlKitOcrDataSource>(
  (ref) => MlKitOcrDataSource(),
);

final textChunkerProvider = Provider<TextChunker>(
  (ref) => const TextChunker(),
);

/// Coordinates the real 5-stage document processing pipeline:
/// 1. Document captured
/// 2. Image optimized & thumbnails generated
/// 3. Offline OCR text extraction with normalized bounding boxes
/// 4. Semantic chunking / indexing
/// 5. Ready for AI questions
class DocumentProcessingController extends Notifier<Map<String, ProcessingState>> {
  final _uuid = const Uuid();
  final Map<String, List<String>> _pendingSourcePaths = {};

  @override
  Map<String, ProcessingState> build() => const {};

  /// Creates a local [DocumentRecord] for newly scanned page paths and returns its ID.
  Future<String> createCapturedDocument({
    required List<String> rawImagePaths,
    String? title,
    DocumentType documentType = DocumentType.health,
  }) async {
    final docId = _uuid.v4();
    final now = DateTime.now();
    final cleanTitle = (title == null || title.trim().isEmpty)
        ? 'Scanned Policy ${_formatDate(now)}'
        : title.trim();

    final record = DocumentRecord(
      id: docId,
      userId: AppConstants.prefDemoUserId,
      title: cleanTitle,
      filePath: rawImagePaths.first,
      documentType: documentType,
      isDemoData: false,
      createdAt: now,
      updatedAt: now,
      processingStatus: ProcessingStatus.captured,
      syncStatus: SyncStatus.localOnly,
      pageCount: rawImagePaths.length,
    );

    await ref.read(documentRepositoryProvider).saveDocument(record);
    ref.read(documentsRevisionProvider.notifier).bump();
    _pendingSourcePaths[docId] = List<String>.from(rawImagePaths);

    _setState(
      docId,
      ProcessingState(
        documentId: docId,
        currentStage: ProcessingStatus.captured,
        completedStages: const {ProcessingStatus.captured},
        totalPages: rawImagePaths.length,
      ),
    );
    return docId;
  }

  /// Runs or resumes the processing pipeline from the earliest incomplete stage.
  Future<void> runPipeline(String documentId) async {
    final existing = state[documentId];
    if (existing?.isRunning == true) return;

    final repo = ref.read(documentRepositoryProvider);
    final fileStorage = ref.read(fileStorageServiceProvider);
    final ocr = ref.read(ocrDataSourceProvider);
    final chunker = ref.read(textChunkerProvider);

    var doc = repo.getDocument(documentId);
    if (doc == null) {
      _setState(
        documentId,
        ProcessingState(
          documentId: documentId,
          currentStage: ProcessingStatus.failed,
          failedStage: ProcessingStatus.captured,
          errorMessage: 'Document record not found in local storage.',
        ),
      );
      return;
    }

    var pages = repo.getPages(documentId);
    final completed = <ProcessingStatus>{ProcessingStatus.captured};
    if (doc.processingStatus == ProcessingStatus.ready) {
      _setState(
        documentId,
        ProcessingState(
          documentId: documentId,
          currentStage: ProcessingStatus.ready,
          completedStages: const {
            ProcessingStatus.captured,
            ProcessingStatus.optimizing,
            ProcessingStatus.extractingText,
            ProcessingStatus.indexing,
            ProcessingStatus.ready,
          },
          totalPages: pages.length,
          processedPages: pages.length,
          chunkCount: repo.getChunks(documentId).length,
        ),
      );
      return;
    }

    var activeStage = ProcessingStatus.optimizing;

    try {
      // Capture original crisp temp paths (Option 3: OCR reads full-resolution
      // original when available, while disk stores the compressed JPEG).
      final ocrSourcePaths = _pendingSourcePaths[documentId] ?? const <String>[];

      // Stage 2: Compress & persist page media + thumbnails
      if (pages.isEmpty) {
        activeStage = ProcessingStatus.optimizing;
        final sources = ocrSourcePaths.isNotEmpty ? ocrSourcePaths : [doc.filePath];
        _setState(
          documentId,
          ProcessingState(
            documentId: documentId,
            currentStage: activeStage,
            completedStages: Set.of(completed),
            totalPages: sources.length,
            processedPages: 0,
            isRunning: true,
          ),
        );
        doc = doc.copyWith(
          processingStatus: activeStage,
          updatedAt: DateTime.now(),
          clearError: true,
          clearFailedStage: true,
        );
        await repo.saveDocument(doc);

        final savedPages = <DocumentPage>[];
        for (var i = 0; i < sources.length; i++) {
          final pageNum = i + 1;
          final media = await fileStorage.persistScannedPage(
            documentId: documentId,
            pageNumber: pageNum,
            sourcePath: sources[i],
          );
          savedPages.add(
            DocumentPage(
              id: '${documentId}_p$pageNum',
              documentId: documentId,
              pageNumber: pageNum,
              imagePath: media.imagePath,
              thumbnailPath: media.thumbnailPath,
              imageWidth: media.width,
              imageHeight: media.height,
              extractedText: '',
              ocrBlocks: const [],
            ),
          );
          _updateProgress(documentId, processedPages: pageNum);
        }

        pages = savedPages;
        await repo.savePages(documentId, pages);
        doc = doc.copyWith(
          filePath: pages.first.imagePath,
          thumbnailPath: pages.first.thumbnailPath,
          pageCount: pages.length,
          updatedAt: DateTime.now(),
        );
        await repo.saveDocument(doc);
      }
      completed.add(ProcessingStatus.optimizing);

      // Stage 3: Offline OCR on original crisp scan (falls back to saved copy on retry)
      final needsOcr = pages.any(
        (p) => p.extractedText.isEmpty && p.ocrBlocks.isEmpty,
      );
      if (needsOcr) {
        activeStage = ProcessingStatus.extractingText;
        _setState(
          documentId,
          ProcessingState(
            documentId: documentId,
            currentStage: activeStage,
            completedStages: Set.of(completed),
            totalPages: pages.length,
            processedPages: 0,
            isRunning: true,
          ),
        );
        doc = doc.copyWith(
          processingStatus: activeStage,
          updatedAt: DateTime.now(),
          clearError: true,
          clearFailedStage: true,
        );
        await repo.saveDocument(doc);

        final updatedPages = <DocumentPage>[];
        for (var i = 0; i < pages.length; i++) {
          final page = pages[i];
          if (page.extractedText.isNotEmpty || page.ocrBlocks.isNotEmpty) {
            updatedPages.add(page);
            _updateProgress(documentId, processedPages: i + 1);
            continue;
          }

          var ocrPath = page.imagePath;
          if (i < ocrSourcePaths.length) {
            final raw = ocrSourcePaths[i];
            final normalized =
                raw.startsWith('file://') ? Uri.parse(raw).toFilePath() : raw;
            if (await File(normalized).exists()) {
              ocrPath = normalized;
            }
          }

          final result = await ocr.extractText(
            imagePath: ocrPath,
            imageWidth: ocrPath == page.imagePath ? page.imageWidth : 0,
            imageHeight: ocrPath == page.imagePath ? page.imageHeight : 0,
          );
          updatedPages.add(
            page.copyWith(
              extractedText: result.fullText,
              ocrBlocks: result.lines,
              // Keep stored compressed image dimensions aligned with the file on disk.
              imageWidth: page.imageWidth > 0 ? page.imageWidth : result.imageWidth,
              imageHeight:
                  page.imageHeight > 0 ? page.imageHeight : result.imageHeight,
            ),
          );
          _updateProgress(documentId, processedPages: i + 1);
        }
        pages = updatedPages;
        await repo.savePages(documentId, pages);
      }
      _pendingSourcePaths.remove(documentId);
      completed.add(ProcessingStatus.extractingText);

      // Stage 4: Semantic chunking & indexing
      activeStage = ProcessingStatus.indexing;
      _setState(
        documentId,
        ProcessingState(
          documentId: documentId,
          currentStage: activeStage,
          completedStages: Set.of(completed),
          totalPages: pages.length,
          processedPages: pages.length,
          isRunning: true,
        ),
      );
      doc = doc.copyWith(
        processingStatus: activeStage,
        updatedAt: DateTime.now(),
      );
      await repo.saveDocument(doc);

      final chunks = chunker.chunkPages(documentId: documentId, pages: pages);
      await repo.saveChunks(documentId, chunks);
      completed
        ..add(ProcessingStatus.indexing)
        ..add(ProcessingStatus.ready);

      // Stage 5: Ready (queue optional Firestore metadata backup if signed in)
      final canCloudSync = ref.read(cloudSyncSourceProvider).isAvailable;
      doc = doc.copyWith(
        processingStatus: ProcessingStatus.ready,
        syncStatus: canCloudSync ? SyncStatus.pendingSync : SyncStatus.localOnly,
        updatedAt: DateTime.now(),
        clearError: true,
        clearFailedStage: true,
      );
      await repo.saveDocument(doc);
      ref.read(documentsRevisionProvider.notifier).bump();

      if (canCloudSync) {
        await ref.read(syncQueueRepositoryProvider).enqueue(
              SyncOperation(
                id: 'sync_doc_${doc.id}',
                operationType: SyncOperationType.upsertDocument,
                entityId: doc.id,
                payloadJson: '{}',
                status: SyncOperationStatus.pending,
                createdAt: DateTime.now(),
              ),
            );
      }

      _setState(
        documentId,
        ProcessingState(
          documentId: documentId,
          currentStage: ProcessingStatus.ready,
          completedStages: completed,
          totalPages: pages.length,
          processedPages: pages.length,
          chunkCount: chunks.length,
        ),
      );
    } catch (e) {
      final message = e.toString().replaceFirst(RegExp(r'^[A-Za-z]+:\s*'), '');
      final currentDoc = doc;
      if (currentDoc != null) {
        final failedDoc = currentDoc.copyWith(
          processingStatus: ProcessingStatus.failed,
          failedStage: activeStage,
          errorMessage: message,
          updatedAt: DateTime.now(),
        );
        await repo.saveDocument(failedDoc);
        ref.read(documentsRevisionProvider.notifier).bump();
      }

      _setState(
        documentId,
        ProcessingState(
          documentId: documentId,
          currentStage: ProcessingStatus.failed,
          completedStages: completed,
          totalPages: pages.length,
          processedPages: state[documentId]?.processedPages ?? 0,
          failedStage: activeStage,
          errorMessage: message,
        ),
      );
    }
  }

  void _updateProgress(String documentId, {required int processedPages}) {
    final current = state[documentId];
    if (current == null) return;
    _setState(documentId, current.copyWith(processedPages: processedPages));
  }

  void _setState(String documentId, ProcessingState next) {
    state = {...state, documentId: next};
  }

  String _formatDate(DateTime dt) {
    final y = dt.year;
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

final documentProcessingControllerProvider = NotifierProvider<
    DocumentProcessingController, Map<String, ProcessingState>>(
  DocumentProcessingController.new,
);
