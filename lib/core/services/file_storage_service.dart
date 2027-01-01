import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import '../errors/app_exception.dart';

class SavedPageMedia {
  const SavedPageMedia({
    required this.imagePath,
    required this.thumbnailPath,
    required this.width,
    required this.height,
  });

  final String imagePath;
  final String thumbnailPath;
  final int width;
  final int height;
}

/// Handles disk storage for scanned document pages and thumbnails inside the
/// app documents directory (`covercue_media/<documentId>/`).
class FileStorageService {
  Directory? _mediaRoot;

  Future<Directory> mediaRootDirectory() async {
    if (_mediaRoot != null) return _mediaRoot!;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final root = Directory(
        p.join(docsDir.path, AppConstants.mediaRootFolder),
      );
      if (!await root.exists()) {
        await root.create(recursive: true);
      }
      _mediaRoot = root;
      return root;
    } catch (e) {
      throw StorageException(
        'Could not prepare local media directory.',
        cause: e,
      );
    }
  }

  String _sanitizeSegment(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (cleaned.isEmpty) {
      throw const StorageException('Invalid document storage identifier.');
    }
    return cleaned;
  }

  Future<Directory> documentDirectory(String documentId) async {
    final root = await mediaRootDirectory();
    final safeId = _sanitizeSegment(documentId);
    final dir = Directory(p.join(root.path, safeId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Writes bytes atomically via a temp file before moving into place so
  /// partial writes never corrupt saved policy pages.
  Future<File> writeDocumentBytesAtomic({
    required String documentId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    try {
      final dir = await documentDirectory(documentId);
      final safeName = p.basename(fileName);
      final targetPath = p.join(dir.path, safeName);
      final tempFile = File('$targetPath.tmp');
      await tempFile.writeAsBytes(bytes, flush: true);
      return await tempFile.rename(targetPath);
    } catch (e) {
      throw StorageException(
        'Failed to save file "$fileName" for document "$documentId".',
        cause: e,
      );
    }
  }

  Future<void> deleteDocumentDirectory(String documentId) async {
    try {
      final root = await mediaRootDirectory();
      final safeId = _sanitizeSegment(documentId);
      final dir = Directory(p.join(root.path, safeId));
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (e) {
      throw StorageException(
        'Failed to delete local files for document "$documentId".',
        cause: e,
      );
    }
  }

  /// Compresses and persists a scanned page into
  /// `covercue_media/<documentId>/page_<n>.jpg` (capped ~1600px, quality 80%)
  /// and generates a lightweight `thumb_<n>.jpg` thumbnail.
  ///
  /// Normalized OCR bounding boxes are resolution-independent (0..1), and
  /// `autoCorrectionAngle: true` keeps the stored image upright to match ML Kit.
  Future<SavedPageMedia> persistScannedPage({
    required String documentId,
    required int pageNumber,
    required String sourcePath,
    int maxEdge = 1600,
    int quality = 80,
    int thumbnailWidth = 360,
  }) async {
    final normalizedPath = sourcePath.startsWith('file://')
        ? Uri.parse(sourcePath).toFilePath()
        : sourcePath;
    final sourceFile = File(normalizedPath);
    if (!await sourceFile.exists()) {
      throw StorageException(
        'Scanned image could not be read from "$sourcePath".',
      );
    }

    try {
      final originalBytes = await sourceFile.readAsBytes();
      final pageBytes = await _compressJpegIfSupported(
        bytes: originalBytes,
        minWidth: maxEdge,
        minHeight: maxEdge,
        quality: quality,
      );

      final pageFile = await writeDocumentBytesAtomic(
        documentId: documentId,
        fileName: 'page_$pageNumber.jpg',
        bytes: pageBytes,
      );

      // Decode dimensions of the stored upright compressed image.
      final codec = await ui.instantiateImageCodec(pageBytes);
      final frame = await codec.getNextFrame();
      final width = frame.image.width;
      final height = frame.image.height;
      frame.image.dispose();
      codec.dispose();

      // Generate lightweight JPEG thumbnail.
      final thumbBytes = await _compressJpegIfSupported(
        bytes: pageBytes,
        minWidth: thumbnailWidth,
        minHeight: thumbnailWidth,
        quality: 72,
      );
      final thumbFile = await writeDocumentBytesAtomic(
        documentId: documentId,
        fileName: 'thumb_$pageNumber.jpg',
        bytes: thumbBytes,
      );

      if (kDebugMode) {
        final origKb = (originalBytes.length / 1024).toStringAsFixed(0);
        final compKb = (pageBytes.length / 1024).toStringAsFixed(0);
        final thumbKb = (thumbBytes.length / 1024).toStringAsFixed(0);
        debugPrint(
          'CoverCue: Page $pageNumber compressed ${origKb}KB -> ${compKb}KB (thumb ${thumbKb}KB).',
        );
      }

      return SavedPageMedia(
        imagePath: pageFile.path,
        thumbnailPath: thumbFile.path,
        width: width,
        height: height,
      );
    } catch (e) {
      if (e is StorageException) rethrow;
      throw StorageException(
        'Failed to optimize page $pageNumber for document "$documentId".',
        cause: e,
      );
    }
  }

  Future<Uint8List> _compressJpegIfSupported({
    required Uint8List bytes,
    required int minWidth,
    required int minHeight,
    required int quality,
  }) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return bytes;
    }
    try {
      final result = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: minWidth,
        minHeight: minHeight,
        quality: quality,
        format: CompressFormat.jpeg,
        autoCorrectionAngle: true,
        keepExif: false,
      );
      return result.isNotEmpty ? result : bytes;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('CoverCue: JPEG compression fallback to original: $e');
      }
      return bytes;
    }
  }

  /// Total bytes currently used under `covercue_media/`.
  Future<int> totalMediaBytes() async {
    try {
      final root = await mediaRootDirectory();
      if (!await root.exists()) return 0;
      var total = 0;
      await for (final entity in root.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }
}
