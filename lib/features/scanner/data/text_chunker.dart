import '../../documents/domain/models/document_models.dart';

/// Pure-Dart semantic chunker turning OCR pages into overlapping [TextChunk]s
/// while preserving section headings, offsets, page numbers, and union
/// bounding boxes for accurate tap-to-highlight citation jumps.
class TextChunker {
  const TextChunker({
    this.maxCharsPerChunk = 520,
    this.overlapLines = 1,
  });

  final int maxCharsPerChunk;
  final int overlapLines;

  List<TextChunk> chunkPages({
    required String documentId,
    required List<DocumentPage> pages,
  }) {
    final chunks = <TextChunk>[];
    for (final page in pages) {
      chunks.addAll(chunkPage(documentId: documentId, page: page));
    }
    return chunks;
  }

  List<TextChunk> chunkPage({
    required String documentId,
    required DocumentPage page,
  }) {
    final lines = page.ocrBlocks.where((l) => l.text.trim().isNotEmpty).toList();
    if (lines.isEmpty) {
      final raw = page.extractedText.trim();
      if (raw.isEmpty) return const [];
      return _chunkPlainText(
        documentId: documentId,
        pageNumber: page.pageNumber,
        text: raw,
      );
    }

    final chunks = <TextChunk>[];
    var currentSection = _inferHeading(lines.first);
    var bufferLines = <OcrLineBox>[];
    var bufferLength = 0;
    var charCursor = 0;
    var chunkStartOffset = 0;
    var chunkIndex = 0;

    void flush() {
      if (bufferLines.isEmpty) return;
      final content = bufferLines.map((l) => l.text.trim()).join('\n');
      final endOffset = chunkStartOffset + content.length;
      final box = mergeNormalizedBoxes(bufferLines.map((l) => l.boundingBox));
      chunks.add(
        TextChunk(
          id: '${documentId}_p${page.pageNumber}_c$chunkIndex',
          documentId: documentId,
          pageNumber: page.pageNumber,
          content: content,
          startOffset: chunkStartOffset,
          endOffset: endOffset,
          sectionTitle: currentSection,
          boundingBox: box,
        ),
      );
      chunkIndex++;
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.text.trim();
      final heading = _inferHeading(line);

      // Flush cleanly when a new policy section heading starts or when there is
      // a large vertical blank gap (e.g. separating body text from a page footer).
      final hasLargeGap = bufferLines.isNotEmpty &&
          bufferLines.last.boundingBox.length == 4 &&
          line.boundingBox.length == 4 &&
          (line.boundingBox[0] - bufferLines.last.boundingBox[2]) > 0.08;
      if ((heading != null || hasLargeGap) &&
          bufferLines.isNotEmpty &&
          (bufferLength > 60 || hasLargeGap)) {
        flush();
        bufferLines = <OcrLineBox>[];
        bufferLength = 0;
        chunkStartOffset = charCursor;
      }
      if (heading != null) {
        currentSection = heading;
      }

      if (bufferLines.isNotEmpty &&
          bufferLength + trimmed.length + 1 > maxCharsPerChunk) {
        flush();
        final carryStart =
            (bufferLines.length - overlapLines).clamp(0, bufferLines.length);
        final carry = bufferLines.sublist(carryStart);
        final carryLen = carry.fold<int>(
          0,
          (sum, l) => sum + l.text.trim().length + 1,
        );
        bufferLines = carry;
        bufferLength = carryLen;
        chunkStartOffset = (charCursor - carryLen).clamp(0, charCursor);
      }

      if (bufferLines.isEmpty) {
        chunkStartOffset = charCursor;
      }
      bufferLines.add(line);
      bufferLength += trimmed.length + 1;
      charCursor += trimmed.length + 1;
    }

    flush();
    return chunks;
  }

  List<TextChunk> _chunkPlainText({
    required String documentId,
    required int pageNumber,
    required String text,
  }) {
    final chunks = <TextChunk>[];
    final paragraphs = text
        .split(RegExp(r'\n{2,}'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    var cursor = 0;
    var buffer = StringBuffer();
    var chunkStart = 0;
    var index = 0;

    void flush() {
      final content = buffer.toString().trim();
      if (content.isEmpty) return;
      chunks.add(
        TextChunk(
          id: '${documentId}_p${pageNumber}_c$index',
          documentId: documentId,
          pageNumber: pageNumber,
          content: content,
          startOffset: chunkStart,
          endOffset: chunkStart + content.length,
        ),
      );
      index++;
      buffer = StringBuffer();
    }

    for (final para in paragraphs) {
      if (buffer.isNotEmpty && buffer.length + para.length + 2 > maxCharsPerChunk) {
        flush();
        chunkStart = cursor;
      }
      if (buffer.isNotEmpty) buffer.write('\n\n');
      buffer.write(para);
      cursor += para.length + 2;
    }
    flush();
    return chunks;
  }

  String? _inferHeading(OcrLineBox line) {
    final text = line.text.trim();
    if (text.length < 3 || text.length > 68) return null;
    if (line.isBlockHeading) return text;
    if (RegExp(r'^(section|clause|part|article)\s+\d+', caseSensitive: false)
        .hasMatch(text)) {
      return text;
    }
    if (RegExp(r'^\d+(\.\d+)*\s+[A-Z]').hasMatch(text) && !text.endsWith('.')) {
      return text;
    }
    return null;
  }
}
