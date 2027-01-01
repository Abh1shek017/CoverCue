import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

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

  /// Copies a scanned image into `covercue_media/<documentId>/page_<n>.jpg`,
  /// decodes its exact dimensions, and generates a lightweight thumbnail
  /// (`thumb_<n>.png`) for smooth Dashboard/Library scrolling.
  Future<SavedPageMedia> persistScannedPage({
    required String documentId,
    required int pageNumber,
    required String sourcePath,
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
      final bytes = await sourceFile.readAsBytes();
      final pageFile = await writeDocumentBytesAtomic(
        documentId: documentId,
        fileName: 'page_$pageNumber.jpg',
        bytes: bytes,
      );

      // Decode dimensions and generate resized thumbnail using dart:ui.
      final fullCodec = await ui.instantiateImageCodec(bytes);
      final fullFrame = await fullCodec.getNextFrame();
      final width = fullFrame.image.width;
      final height = fullFrame.image.height;
      fullFrame.image.dispose();
      fullCodec.dispose();

      final thumbCodec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: width > thumbnailWidth ? thumbnailWidth : width,
      );
      final thumbFrame = await thumbCodec.getNextFrame();
      final thumbData =
          await thumbFrame.image.toByteData(format: ui.ImageByteFormat.png);
      thumbFrame.image.dispose();
      thumbCodec.dispose();

      var thumbPath = pageFile.path;
      if (thumbData != null) {
        final thumbFile = await writeDocumentBytesAtomic(
          documentId: documentId,
          fileName: 'thumb_$pageNumber.png',
          bytes: thumbData.buffer.asUint8List(),
        );
        thumbPath = thumbFile.path;
      }

      return SavedPageMedia(
        imagePath: pageFile.path,
        thumbnailPath: thumbPath,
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
