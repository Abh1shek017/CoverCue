import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/file_storage_service.dart';
import '../../../shared/models/enums.dart';
import '../../scanner/data/text_chunker.dart';
import '../domain/models/document_models.dart';
import 'hive_document_repository.dart';

/// Seeds a completely fictional sample health insurance policy
/// (`COVERCUE-DEMO-001`) with crisp locally rendered PNG pages and aligned
/// OCR bounding boxes so every viewer, search, and citation feature works
/// offline immediately.
class DemoDataSeeder {
  DemoDataSeeder({
    required this.documentRepo,
    required this.fileStorage,
    this.chunker = const TextChunker(),
  });

  final HiveDocumentRepository documentRepo;
  final FileStorageService fileStorage;
  final TextChunker chunker;

  static const String demoDocumentId = 'demo_covercue_001';
  static const String demoPolicyNumber = 'COVERCUE-DEMO-001';

  bool get isDemoSeeded => documentRepo.getDocument(demoDocumentId) != null;

  Future<DocumentRecord> seedIfNeeded() async {
    final existing = documentRepo.getDocument(demoDocumentId);
    if (existing != null) return existing;
    return seedDemoPolicy();
  }

  Future<DocumentRecord> seedDemoPolicy() async {
    final now = DateTime.now();

    final pageSpecs = <_DemoPageSpec>[
      const _DemoPageSpec(
        pageNumber: 1,
        header: 'COVERCUE SAMPLE HEALTH POLICY',
        subHeader: 'FICTIONAL DEMONSTRATION DOCUMENT · POLICY NO: COVERCUE-DEMO-001',
        sections: [
          _DemoSection(
            heading: 'POLICYHOLDER & SCHEDULE',
            lines: [
              'Policyholder Name: Aarav Sharma',
              'Policy Number: COVERCUE-DEMO-001',
              'Plan Type: Family Health Shield (Demo Tier)',
              'Policy Start Date: 01 January 2027',
              'Policy Expiry Date: 31 December 2027',
              'Nominee: Meera Sharma (Spouse)',
            ],
          ),
          _DemoSection(
            heading: 'KEY COVERAGE LIMITS',
            lines: [
              'Annual Hospitalization Sum Insured: ₹5,00,000',
              'Accidental Death Benefit: ₹10,00,000 payable to nominee.',
              'Pre-Hospitalization Expenses: Covered up to 30 days.',
              'Post-Hospitalization Expenses: Covered up to 60 days.',
              'Annual Preventive Health Checkup: Up to ₹3,000 per year.',
            ],
          ),
        ],
      ),
      const _DemoPageSpec(
        pageNumber: 2,
        header: 'EXCLUSIONS & WAITING PERIODS',
        subHeader: 'COVERCUE-DEMO-001 · SECTION 2',
        sections: [
          _DemoSection(
            heading: 'WAITING PERIODS',
            lines: [
              'Initial waiting period: 30 days from policy inception (except accidents).',
              'Pre-existing conditions: Covered after 24 months of continuous renewal.',
              'Specified surgical procedures: 12-month waiting period.',
            ],
          ),
          _DemoSection(
            heading: 'KEY EXCLUSIONS',
            lines: [
              'Cosmetic, aesthetic, or non-medically necessary procedures.',
              'Expenses arising from self-inflicted injury or unlawful acts.',
              'Routine dental treatment unless required due to an accident.',
              'International travel treatment outside India is not covered.',
              'Experimental therapies without standard clinical approval.',
            ],
          ),
        ],
      ),
      const _DemoPageSpec(
        pageNumber: 3,
        header: 'PREMIUM SCHEDULE & CLAIM PROCEDURE',
        subHeader: 'COVERCUE-DEMO-001 · SECTION 3',
        sections: [
          _DemoSection(
            heading: 'PREMIUM SCHEDULE',
            lines: [
              'Annual Base Premium: ₹14,500',
              'Accidental Benefit Rider: ₹1,800',
              'Applicable Taxes (GST): ₹2,934',
              'Total Annual Premium Paid: ₹19,234',
              'Grace Period for Renewal: 30 days from 31 December 2027.',
            ],
          ),
          _DemoSection(
            heading: 'HOW TO FILE A CLAIM',
            lines: [
              '1. Notify the demo claims desk within 24 hours of emergency admission.',
              '2. For planned hospitalization, submit pre-authorization 48 hours prior.',
              '3. Submit hospital discharge summary, itemized bills, and policy number COVERCUE-DEMO-001.',
              '4. Cashless claims are settled directly at listed network hospitals.',
              '5. Reimbursement claims must be submitted within 15 days of discharge.',
            ],
          ),
        ],
      ),
    ];

    final pages = <DocumentPage>[];
    for (final spec in pageSpecs) {
      final rendered = await _renderDemoPage(spec);
      final pageFile = await fileStorage.writeDocumentBytesAtomic(
        documentId: demoDocumentId,
        fileName: 'page_${spec.pageNumber}.png',
        bytes: rendered.bytes,
      );
      final thumbFile = await fileStorage.writeDocumentBytesAtomic(
        documentId: demoDocumentId,
        fileName: 'thumb_${spec.pageNumber}.png',
        bytes: rendered.bytes,
      );

      pages.add(
        DocumentPage(
          id: '${demoDocumentId}_p${spec.pageNumber}',
          documentId: demoDocumentId,
          pageNumber: spec.pageNumber,
          imagePath: pageFile.path,
          thumbnailPath: thumbFile.path,
          imageWidth: rendered.width,
          imageHeight: rendered.height,
          extractedText: rendered.fullText,
          ocrBlocks: rendered.ocrLines,
        ),
      );
    }

    final doc = DocumentRecord(
      id: demoDocumentId,
      userId: AppConstants.prefDemoUserId,
      title: 'Sample Health Insurance Policy',
      filePath: pages.first.imagePath,
      thumbnailPath: pages.first.thumbnailPath,
      documentType: DocumentType.health,
      isDemoData: true,
      createdAt: now,
      updatedAt: now,
      processingStatus: ProcessingStatus.ready,
      syncStatus: SyncStatus.localOnly,
      pageCount: pages.length,
    );

    final chunks = chunker.chunkPages(documentId: demoDocumentId, pages: pages);
    await documentRepo.saveDocument(doc);
    await documentRepo.savePages(demoDocumentId, pages);
    await documentRepo.saveChunks(demoDocumentId, chunks);

    return doc;
  }

  Future<_RenderedDemoPage> _renderDemoPage(_DemoPageSpec spec) async {
    const width = 900.0;
    const height = 1260.0;
    const margin = 64.0;
    const contentWidth = width - margin * 2;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, width, height));

    // Paper canvas
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, width, height),
      ui.Paint()..color = const Color(0xFFFFFFFF),
    );
    // Subtle top accent bar
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, width, 14),
      ui.Paint()..color = const Color(0xFF2B211E),
    );

    final ocrLines = <OcrLineBox>[];
    final textBuffer = StringBuffer();
    var cursorY = 66.0;

    void drawTextLine(
      String text, {
      required double fontSize,
      required FontWeight fontWeight,
      required Color color,
      bool isHeading = false,
      double bottomGap = 14,
    }) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: fontWeight,
            height: 1.35,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: contentWidth);

      painter.paint(canvas, Offset(margin, cursorY));
      final box = [
        (cursorY / height).clamp(0.0, 1.0),
        (margin / width).clamp(0.0, 1.0),
        ((cursorY + painter.height) / height).clamp(0.0, 1.0),
        ((margin + painter.width) / width).clamp(0.0, 1.0),
      ];
      ocrLines.add(
        OcrLineBox(text: text, boundingBox: box, isBlockHeading: isHeading),
      );
      if (textBuffer.isNotEmpty) {
        textBuffer.write(isHeading ? '\n\n' : '\n');
      }
      textBuffer.write(text);
      cursorY += painter.height + bottomGap;
    }

    // Demo watermark pill
    final badgeRect = ui.RRect.fromRectAndRadius(
      const ui.Rect.fromLTWH(margin, 44, 148, 30),
      const ui.Radius.circular(15),
    );
    canvas.drawRRect(badgeRect, ui.Paint()..color = const Color(0xFFF6E6B8));
    final badgeText = TextPainter(
      text: const TextSpan(
        text: 'DEMO DATA',
        style: TextStyle(
          color: Color(0xFF1E1A18),
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    badgeText.paint(
      canvas,
      Offset(
        margin + (148 - badgeText.width) / 2,
        44 + (30 - badgeText.height) / 2,
      ),
    );

    cursorY = 104.0;
    drawTextLine(
      spec.header,
      fontSize: 30,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF1E1A18),
      isHeading: true,
      bottomGap: 8,
    );
    drawTextLine(
      spec.subHeader,
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: const Color(0xFFB88228),
      bottomGap: 24,
    );

    // Hairline divider
    canvas.drawLine(
      Offset(margin, cursorY),
      Offset(width - margin, cursorY),
      ui.Paint()
        ..color = const Color(0xFFE6E1DA)
        ..strokeWidth = 2,
    );
    cursorY += 32;

    for (final section in spec.sections) {
      drawTextLine(
        section.heading,
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF2B211E),
        isHeading: true,
        bottomGap: 14,
      );
      for (final line in section.lines) {
        drawTextLine(
          line,
          fontSize: 20,
          fontWeight: FontWeight.w400,
          color: const Color(0xFF322A25),
          bottomGap: 16,
        );
      }
      cursorY += 28;
    }

    // Footer
    final footerPainter = TextPainter(
      text: TextSpan(
        text: 'Fictional sample created by CoverCue · Page ${spec.pageNumber} of 3',
        style: const TextStyle(
          color: Color(0xFF706863),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: contentWidth);
    footerPainter.paint(canvas, const Offset(margin, height - 64));

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    return _RenderedDemoPage(
      bytes: byteData!.buffer.asUint8List(),
      width: width.toInt(),
      height: height.toInt(),
      fullText: textBuffer.toString(),
      ocrLines: ocrLines,
    );
  }
}

class _DemoPageSpec {
  const _DemoPageSpec({
    required this.pageNumber,
    required this.header,
    required this.subHeader,
    required this.sections,
  });

  final int pageNumber;
  final String header;
  final String subHeader;
  final List<_DemoSection> sections;
}

class _DemoSection {
  const _DemoSection({
    required this.heading,
    required this.lines,
  });

  final String heading;
  final List<String> lines;
}

class _RenderedDemoPage {
  const _RenderedDemoPage({
    required this.bytes,
    required this.width,
    required this.height,
    required this.fullText,
    required this.ocrLines,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final String fullText;
  final List<OcrLineBox> ocrLines;
}
