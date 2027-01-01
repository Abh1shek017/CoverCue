import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

import '../../../core/errors/app_exception.dart';

/// Wraps native Google ML Kit Document Scanner (camera edge detection,
/// crop, flash, retake, gallery import, multi-page capture).
class MlKitScannerDataSource {
  Future<List<String>> scanDocument({int pageLimit = 20}) async {
    if (kIsWeb || !Platform.isAndroid && !Platform.isIOS) {
      throw const ScannerException(
        'Camera document scanning is supported on Android and iOS devices.',
      );
    }

    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.jpeg},
        pageLimit: pageLimit,
        mode: ScannerMode.full,
        isGalleryImport: true,
      ),
    );

    try {
      final result = await scanner.scanDocument();
      return result.images ?? const <String>[];
    } on PlatformException catch (e) {
      final msg = e.message?.toLowerCase() ?? '';
      // Treating explicit user cancel as an empty list instead of an error.
      if (msg.contains('cancel') || e.code.toLowerCase().contains('cancel')) {
        return const <String>[];
      }
      throw ScannerException(
        e.message ?? 'Document scanner failed to capture pages.',
        cause: e,
      );
    } catch (e) {
      throw ScannerException(
        'Could not launch the document scanner.',
        cause: e,
      );
    } finally {
      try {
        await scanner.close();
      } catch (_) {
        // Ignore teardown issues after scanner dismissal.
      }
    }
  }
}
