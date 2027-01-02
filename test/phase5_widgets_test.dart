import 'package:covercue/app/theme/app_theme.dart';
import 'package:covercue/features/ai_assistant/domain/models/chat_models.dart';
import 'package:covercue/features/ai_assistant/presentation/source_references_sheet.dart';
import 'package:covercue/features/dashboard/presentation/home_dashboard_screen.dart';
import 'package:covercue/features/documents/domain/models/document_models.dart';
import 'package:covercue/shared/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('SourceReferenceCard shows page, section, quote, and triggers tap',
      (WidgetTester tester) async {
    var tapped = false;
    const reference = SourceReference(
      documentId: 'demo_covercue_001',
      documentTitle: 'Sample Health Insurance Policy',
      pageNumber: 2,
      chunkId: 'demo_p2_c0',
      sectionTitle: 'EXCLUSIONS',
      quotedText: 'Routine dental treatment is not covered.',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SourceReferenceCard(
              reference: reference,
              onTapOverride: () => tapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Page 2'), findsOneWidget);
    expect(find.text('EXCLUSIONS'), findsOneWidget);
    expect(
      find.text('"Routine dental treatment is not covered."'),
      findsOneWidget,
    );

    await tester.tap(find.byType(SourceReferenceCard));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('DocumentListCard renders DEMO DATA badge and document status',
      (WidgetTester tester) async {
    final now = DateTime.parse('2027-01-01T10:00:00.000Z');
    final doc = DocumentRecord(
      id: 'demo_covercue_001',
      userId: 'local_demo_agent',
      title: 'Sample Health Insurance Policy',
      filePath: '',
      documentType: DocumentType.health,
      isDemoData: true,
      createdAt: now,
      updatedAt: now,
      processingStatus: ProcessingStatus.ready,
      syncStatus: SyncStatus.localOnly,
      pageCount: 3,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: DocumentListCard(
              document: doc,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Sample Health Insurance Policy'), findsOneWidget);
    expect(find.text('DEMO DATA'), findsOneWidget);
    expect(find.text('Saved locally'), findsOneWidget);
    expect(find.textContaining('Health · 3p'), findsOneWidget);
  });
}
