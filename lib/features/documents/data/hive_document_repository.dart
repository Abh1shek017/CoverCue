import '../../../core/constants/app_constants.dart';
import '../../../core/services/local_storage_service.dart';
import '../domain/models/document_models.dart';

class HiveDocumentRepository {
  HiveDocumentRepository(this._storage);

  final LocalStorageService _storage;

  List<DocumentRecord> getAllDocuments() {
    final box = _storage.box(AppConstants.boxDocuments);
    final docs = box.values
        .whereType<Map>()
        .map((m) => DocumentRecord.fromJson(Map<String, dynamic>.from(m)))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return docs;
  }

  DocumentRecord? getDocument(String id) {
    final raw = _storage.box(AppConstants.boxDocuments).get(id);
    if (raw is! Map) return null;
    return DocumentRecord.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<void> saveDocument(DocumentRecord doc) async {
    await _storage.box(AppConstants.boxDocuments).put(doc.id, doc.toJson());
  }

  Future<void> savePages(String documentId, List<DocumentPage> pages) async {
    final box = _storage.box(AppConstants.boxDocumentPages);
    // Replace existing pages for this document cleanly.
    final keysToDelete = box.keys.where((key) {
      final raw = box.get(key);
      return raw is Map && raw['documentId'] == documentId;
    }).toList();
    if (keysToDelete.isNotEmpty) {
      await box.deleteAll(keysToDelete);
    }
    await box.putAll({for (final page in pages) page.id: page.toJson()});
  }

  List<DocumentPage> getPages(String documentId) {
    final box = _storage.box(AppConstants.boxDocumentPages);
    final pages = box.values
        .whereType<Map>()
        .where((m) => m['documentId'] == documentId)
        .map((m) => DocumentPage.fromJson(Map<String, dynamic>.from(m)))
        .toList()
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    return pages;
  }

  Future<void> saveChunks(String documentId, List<TextChunk> chunks) async {
    final box = _storage.box(AppConstants.boxTextChunks);
    final keysToDelete = box.keys.where((key) {
      final raw = box.get(key);
      return raw is Map && raw['documentId'] == documentId;
    }).toList();
    if (keysToDelete.isNotEmpty) {
      await box.deleteAll(keysToDelete);
    }
    await box.putAll({for (final chunk in chunks) chunk.id: chunk.toJson()});
  }

  List<TextChunk> getChunks(String documentId) {
    final box = _storage.box(AppConstants.boxTextChunks);
    final chunks = box.values
        .whereType<Map>()
        .where((m) => m['documentId'] == documentId)
        .map((m) => TextChunk.fromJson(Map<String, dynamic>.from(m)))
        .toList()
      ..sort((a, b) {
        final byPage = a.pageNumber.compareTo(b.pageNumber);
        if (byPage != 0) return byPage;
        return a.startOffset.compareTo(b.startOffset);
      });
    return chunks;
  }

  Future<void> deleteDocument(String documentId) async {
    await _storage.box(AppConstants.boxDocuments).delete(documentId);

    final pagesBox = _storage.box(AppConstants.boxDocumentPages);
    final pageKeys = pagesBox.keys.where((key) {
      final raw = pagesBox.get(key);
      return raw is Map && raw['documentId'] == documentId;
    }).toList();
    if (pageKeys.isNotEmpty) {
      await pagesBox.deleteAll(pageKeys);
    }

    final chunksBox = _storage.box(AppConstants.boxTextChunks);
    final chunkKeys = chunksBox.keys.where((key) {
      final raw = chunksBox.get(key);
      return raw is Map && raw['documentId'] == documentId;
    }).toList();
    if (chunkKeys.isNotEmpty) {
      await chunksBox.deleteAll(chunkKeys);
    }
  }
}
