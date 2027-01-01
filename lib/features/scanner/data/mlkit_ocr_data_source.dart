import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/errors/app_exception.dart';
import '../../documents/domain/models/document_models.dart';

class OcrExtractionResult {
  const OcrExtractionResult({
    required this.fullText,
    required this.lines,
    required this.imageWidth,
    required this.imageHeight,
  });

  final String fullText;
  final List<OcrLineBox> lines;
  final int imageWidth;
  final int imageHeight;
}

/// Offline on-device OCR using Google ML Kit Text Recognition.
class MlKitOcrDataSource {
  Future<OcrExtractionResult> extractText({
    required String imagePath,
    required int imageWidth,
    required int imageHeight,
  }) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      throw const OcrException(
        'Offline ML Kit OCR is supported on Android and iOS devices.',
      );
    }

    final file = File(imagePath);
    if (!await file.exists()) {
      throw OcrException('Scanned image file not found at "$imagePath".');
    }

    var width = imageWidth;
    var height = imageHeight;
    if (width <= 0 || height <= 0) {
      final size = await _readImageDimensions(file);
      width = size.$1;
      height = size.$2;
    }

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognized = await recognizer.processImage(inputImage);

      final lines = <OcrLineBox>[];
      final buffer = StringBuffer();

      for (final block in recognized.blocks) {
        for (var i = 0; i < block.lines.length; i++) {
          final line = block.lines[i];
          final trimmed = line.text.trim();
          if (trimmed.isEmpty) continue;

          final rect = line.boundingBox;
          final normalized = _normalizeRect(rect, width, height);
          final isHeading =
              i == 0 && _looksLikeHeading(trimmed, rect.height, height);

          lines.add(
            OcrLineBox(
              text: trimmed,
              boundingBox: normalized,
              isBlockHeading: isHeading,
            ),
          );

          if (buffer.isNotEmpty) {
            buffer.write(i == 0 ? '\n\n' : '\n');
          }
          buffer.write(trimmed);
        }
      }

      return OcrExtractionResult(
        fullText: buffer.toString(),
        lines: lines,
        imageWidth: width,
        imageHeight: height,
      );
    } catch (e) {
      throw OcrException(
        'Failed to extract text from scanned page.',
        cause: e,
      );
    } finally {
      try {
        await recognizer.close();
      } catch (_) {}
    }
  }

  List<double> _normalizeRect(ui.Rect rect, int width, int height) {
    if (width <= 0 || height <= 0) return const [0, 0, 1, 1];
    final y0 = (rect.top / height).clamp(0.0, 1.0);
    final x0 = (rect.left / width).clamp(0.0, 1.0);
    final y1 = (rect.bottom / height).clamp(0.0, 1.0);
    final x1 = (rect.right / width).clamp(0.0, 1.0);
    return [y0, x0, y1, x1];
  }

  bool _looksLikeHeading(String text, double lineHeight, int imageHeight) {
    if (text.length > 72 || text.length < 3) return false;
    final letters = text.replaceAll(RegExp(r'[^A-Za-z]'), '');
    if (letters.isEmpty) return false;
    final upperCount =
        letters.split('').where((c) => c == c.toUpperCase()).length;
    final mostlyUpper = upperCount / letters.length >= 0.78;
    final tallLine = imageHeight > 0 && (lineHeight / imageHeight) >= 0.022;
    return mostlyUpper || (tallLine && !text.endsWith('.'));
  }

  Future<(int, int)> _readImageDimensions(File file) async {
    final bytes = await file.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final w = frame.image.width;
    final h = frame.image.height;
    frame.image.dispose();
    codec.dispose();
    return (w, h);
  }
}
