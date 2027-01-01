import 'package:covercue/features/documents/domain/models/document_models.dart';
import 'package:covercue/features/documents/presentation/documents_library_screen.dart';
import 'package:covercue/shared/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('filterAndSortDocuments', () {
    final t1 = DateTime.parse('2027-01-01T10:00:00Z');
    final t2 = DateTime.parse('2027-01-02T10:00:00Z');
    final t3 = DateTime.parse('2027-01-03T10:00:00Z');

    final docs = [
      DocumentRecord(
        id: 'h1',
        userId: 'u',
        title: 'Zebra Health Plan',
        filePath: '',
        documentType: DocumentType.health,
        isDemoData: true,
        createdAt: t1,
        updatedAt: t1,
        processingStatus: ProcessingStatus.ready,
        syncStatus: SyncStatus.localOnly,
        pageCount: 3,
      ),
      DocumentRecord(
        id: 'a1',
        userId: 'u',
        title: 'Alpha Motor Policy',
        filePath: '',
        documentType: DocumentType.auto,
        isDemoData: false,
        createdAt: t2,
        updatedAt: t2,
        processingStatus: ProcessingStatus.ready,
        syncStatus: SyncStatus.synced,
        pageCount: 2,
      ),
      DocumentRecord(
        id: 'l1',
        userId: 'u',
        title: 'Family Term Life',
        filePath: '',
        documentType: DocumentType.life,
        isDemoData: false,
        createdAt: t3,
        updatedAt: t3,
        processingStatus: ProcessingStatus.ready,
        syncStatus: SyncStatus.localOnly,
        pageCount: 4,
      ),
    ];

    final extracted = {
      'h1': 'Aarav Sharma COVERCUE-DEMO-001 Accidental Death Benefit ₹10,00,000',
      'a1': 'Zero depreciation bumper to bumper cover.',
      'l1': 'Nominee payout and maturity schedule.',
    };

    test('matches extracted OCR text as well as titles', () {
      final result = filterAndSortDocuments(
        documents: docs,
        query: 'Aarav',
        category: null,
        extractedTextByDocId: extracted,
        sortByTitle: false,
        newestFirst: true,
      );
      expect(result.map((d) => d.id), ['h1']);
    });

    test('filters by category', () {
      final result = filterAndSortDocuments(
        documents: docs,
        query: '',
        category: DocumentType.auto,
        extractedTextByDocId: extracted,
        sortByTitle: false,
        newestFirst: true,
      );
      expect(result.map((d) => d.id), ['a1']);
    });

    test('sorts by newest, oldest, and title', () {
      final newest = filterAndSortDocuments(
        documents: docs,
        query: '',
        category: null,
        extractedTextByDocId: extracted,
        sortByTitle: false,
        newestFirst: true,
      );
      expect(newest.map((d) => d.id), ['l1', 'a1', 'h1']);

      final oldest = filterAndSortDocuments(
        documents: docs,
        query: '',
        category: null,
        extractedTextByDocId: extracted,
        sortByTitle: false,
        newestFirst: false,
      );
      expect(oldest.map((d) => d.id), ['h1', 'a1', 'l1']);

      final byTitle = filterAndSortDocuments(
        documents: docs,
        query: '',
        category: null,
        extractedTextByDocId: extracted,
        sortByTitle: true,
        newestFirst: true,
      );
      expect(byTitle.map((d) => d.id), ['a1', 'l1', 'h1']);
    });
  });
}
